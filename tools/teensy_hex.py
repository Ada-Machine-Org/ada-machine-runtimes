#!/usr/bin/env python3
"""Makes the Intel HEX file that the Teensy loader writes to a board.

    teensy_hex.py [--board NAME] PROGRAM.elf [PROGRAM.hex]

Before that it checks what a board needs to start, and what could lock it:

    Teensy 3   the 16 bytes at 0x400, which the chip reads as its security and
               start settings. A wrong byte at 0x40C can lock the chip for good,
               so nothing but the values of PJRC passes.
    Teensy 4   the FlexSPI configuration block and the image vector table that
               the boot ROM reads
    both       the first stack pointer and entry, and the size

llvm-objcopy or arm-eabi-objcopy, from PATH, writes the file; then it is read
again and compared with the program. Prints the command for teensy_loader_cli.
"""
import argparse
import os
import shutil
import struct
import subprocess
import sys

#  Size of the flash that the loader leaves to a program, as in the table of
#  teensy_loader_cli, and the memories that may hold the first stack
BOARDS = {
    'teensylc': (0, 63488, 0x1FFFF800, 0x2000),
    'teensy32': (0, 262144, 0x1FFF8000, 0x10000),
    'teensy35': (0, 524288, 0x1FFF0000, 0x40000),
    'teensy36': (0, 1048576, 0x1FFF0000, 0x40000),
    'teensy40': (0x60000000, 2031616, 0x20000000, 0x80000),
    'teensy41': (0x60000000, 8126464, 0x20000000, 0x80000),
    'teensy_micromod': (0x60000000, 16515072, 0x20000000, 0x80000),
}
FLASH_CHIP = {0x200000: 'teensy40', 0x800000: 'teensy41', 0x1000000: 'teensy_micromod'}

SECURITY = {
    'teensylc': bytes([0xFF] * 12 + [0xDE, 0xF9, 0xFF, 0xFF]),
    'default': bytes([0xFF] * 12 + [0xDE, 0xF9, 0xFF, 0xFF]),
}


def fail(text):
    sys.exit(f'teensy_hex.py: {text}')


def contents(path):
    """What an ELF file wants in the flash: [(address, bytes)], by section,
    because the space between two sections has no contents"""
    data = open(path, 'rb').read()
    if data[:6] != b'\x7fELF\x01\x01' or struct.unpack_from('<H', data, 18)[0] != 40:
        fail(f'{path} is not a program for Arm')
    ph, sh = struct.unpack_from('<II', data, 28)
    ph_size, ph_count, sh_size, sh_count = struct.unpack_from('<4H', data, 42)
    loads = [struct.unpack_from('<5I', data, ph + n * ph_size) for n in range(ph_count)]
    out = []
    for n in range(sh_count):
        kind, flags, _, start, size = struct.unpack_from('<5I', data, sh + n * sh_size + 4)
        if kind in (0, 8) or not flags & 2 or not size:    # no contents, or not in memory
            continue
        for load, first, _, address, filled in loads:
            if load == 1 and first <= start and start + size <= first + filled:
                out.append((address + start - first, data[start:start + size]))
                break
        else:
            fail(f'a section without a place in the flash in {path}')
    return sorted(out)


class Image:
    def __init__(self, parts):
        self.parts = parts
        for (a, x), (b, _) in zip(parts, parts[1:]):
            if a + len(x) > b:
                fail(f'two parts of the program at {b:#x}')
        if not parts:
            fail('the program is empty')

    def read(self, address, size):
        """Bytes that are not set read as 0xFF, as in the chip."""
        out = bytearray(b'\xff' * size)
        for start, data in self.parts:
            for i in range(max(start, address), min(start + len(data), address + size)):
                out[i - address] = data[i - start]
        return bytes(out)

    def words(self, address, count):
        return struct.unpack(f'<{count}I', self.read(address, 4 * count))

    def end(self):
        return max(a + len(d) for a, d in self.parts)


def check_vectors(image, address, board):
    first, size, ram, ram_size = BOARDS[board]
    stack, entry = image.words(address, 2)
    if not ram < stack <= ram + ram_size or stack % 8:
        fail(f'the first stack pointer is {stack:#x}')
    if not entry & 1 or not first <= entry - 1 < image.end():
        fail(f'the entry is {entry:#x}')


def check_teensy3(image, board):
    field = image.read(0x400, 16)
    good = SECURITY.get(board, SECURITY['default'])
    if not any(a <= 0x400 and a + len(d) >= 0x410 for a, d in image.parts):
        fail('nothing is stored at 0x400 .. 0x40F')
    if field != good:
        fail(f'the bytes at 0x400 are {field.hex(" ")}, not {good.hex(" ")}: '
             'they could lock the chip')
    check_vectors(image, 0, board)


def check_teensy4(image, board):
    first = BOARDS[board][0]
    tag, version = image.words(first, 2)
    if tag != 0x42464346 or version >> 24 != 0x56:
        fail('no FlexSPI configuration block at 0x60000000')
    header, vectors, _, _, data, itself, _, _ = image.words(first + 0x1000, 8)
    if header & 0xFFFFFF != 0x2000D1 or itself != first + 0x1000:
        fail('no image vector table at 0x60001000')
    start, length, plugin = image.words(data, 3)
    if start != first or length < image.end() - first or plugin:
        fail(f'the boot data say {start:#x}, {length} bytes')
    if vectors % 128:
        fail(f'the vector table is at {vectors:#x}')
    check_vectors(image, vectors, board)


def read_hex(path):
    out, base = {}, 0
    for line in open(path):
        raw = bytes.fromhex(line.strip()[1:])
        if line[0] != ':' or sum(raw) & 0xFF or len(raw) != raw[0] + 5:
            fail(f'{path} is damaged')
        address, kind, data = raw[1] << 8 | raw[2], raw[3], raw[4:-1]
        if kind == 0:
            out.update({base + address + i: b for i, b in enumerate(data)})
        elif kind == 2:
            base = int.from_bytes(data, 'big') << 4
        elif kind == 4:
            base = int.from_bytes(data, 'big') << 16
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--board', choices=BOARDS, help='default for a Teensy 4: as the program says')
    p.add_argument('elf')
    p.add_argument('hex', nargs='?')
    args = p.parse_args()
    target = args.hex or os.path.splitext(args.elf)[0] + '.hex'

    image = Image(contents(args.elf))
    teensy4 = image.parts[0][0] >= 0x60000000
    says = FLASH_CHIP.get(image.words(0x60000050, 1)[0]) if teensy4 else None
    board = args.board or says
    if not board:
        fail('for which board? Use --board')
    if teensy4 != (BOARDS[board][0] != 0) or (teensy4 and board != says):
        fail(f'the program is not for {board}')
    first, size, _, _ = BOARDS[board]
    if image.parts[0][0] < first or image.end() > first + size:
        fail(f'{image.end() - first} bytes, but {board} has {size}')
    (check_teensy4 if teensy4 else check_teensy3)(image, board)

    objcopy = shutil.which('llvm-objcopy') or shutil.which('arm-eabi-objcopy')
    if not objcopy:
        fail('llvm-objcopy or arm-eabi-objcopy must be in PATH')
    subprocess.run([objcopy, '-O', 'ihex', args.elf, target], check=True)
    wanted = {a + i: b for a, d in image.parts for i, b in enumerate(d)}
    if read_hex(target) != wanted:
        os.remove(target)
        fail(f'{objcopy} wrote something else than the program')
    print(f'{target}: {len(wanted)} bytes, {100 * (image.end() - first) // size} % of {board}')
    print(f'teensy_loader_cli --mcu={board.upper()} -w -v {target}')


if __name__ == '__main__':
    main()
