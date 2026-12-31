#!/usr/bin/env python3
"""Makes the flash image of a program for a chip of Espressif.

    esp_image.py --chip CHIP [--flash-size 4MB] [--flash-mode dio]
                 [--flash-freq 40m] [--fill] PROGRAM.elf IMAGE.bin

The image is the contents of the flash from address 0, so it is written to
address 0. It has two parts:

1. What the boot loader in the ROM copies to the memory of the chip, at the boot
   offset: a header, the sections of the ELF file that have an address there,
   a checksum and, for newer chips, a SHA-256.
2. Sections with an address in a window through which the processor sees the
   flash. Page n of a window is page n of the flash; the program sets that up
   itself. Part 1 has to end before them.

The size of the flash comes from the symbol __flash_size, if the program has
one. --fill makes the file as large as the flash; simulators want that.

The defaults for the mode and the clock of the flash work on all boards.
"""
import argparse
import hashlib
import struct
import sys

SHF_ALLOC, SHT_SYMTAB, SHT_NOBITS = 2, 2, 8


class Elf:
    """A 32-bit little-endian ELF file. The sections count and not the program
    headers, because the linker may put a gap without contents and the section
    behind it into one segment."""

    def __init__(self, path):
        data = open(path, 'rb').read()
        if data[:6] != b'\x7fELF\x01\x01':
            sys.exit(f'{path}: not a 32-bit little-endian ELF file')
        self.entry, _, table = struct.unpack_from('<III', data, 24)
        size, count = struct.unpack_from('<HH', data, 46)
        heads = [struct.unpack_from('<10I', data, table + n * size) for n in range(count)]
        self.parts = []
        self.symbols = {}
        for _, kind, flags, address, offset, length, link, _, _, step in heads:
            if kind == SHT_SYMTAB:
                names = heads[link][4]
                for at in range(offset, offset + length, step):
                    name, value = struct.unpack_from('<II', data, at)
                    end = data.index(0, names + name)
                    self.symbols[data[names + name:end].decode()] = value
            elif kind != SHT_NOBITS and flags & SHF_ALLOC and length:
                self.parts.append((address, data[offset:offset + length]))


class Flash:
    """How the ROM has to read the flash"""

    def __init__(self, megabytes=4, mode='dio', clock='40m'):
        self.megabytes, self.mode, self.clock = megabytes, mode, clock


class Chip:
    """What the chips have in common; the differences are in the classes below"""
    boot = 0            # where the ROM looks for the header
    max_segments = 16
    ram = ()            # (first, last + 1): addresses the ROM can copy to
    windows = ()        # (first, last + 1): flash seen through the cache
    sizes = {1: 0, 2: 1, 4: 2, 8: 3, 16: 4}      # MB: number in the header
    modes = {'qio': 0, 'qout': 1, 'dio': 2, 'dout': 3}
    clocks = {'80m': 0xF, '40m': 0, '26m': 1, '20m': 2}

    def header(self, entry, count, flash):
        return struct.pack('<BBBBI', 0xE9, count, self.modes[flash.mode],
                           self.sizes[flash.megabytes] << 4 | self.clocks[flash.clock], entry)

    def finish(self, image):
        return image

    def boot_part(self, entry, parts, flash):
        if not 0 < len(parts) <= self.max_segments:
            sys.exit(f'{len(parts)} parts for the memory; the ROM takes 1 to {self.max_segments}')
        out = self.header(entry, len(parts), flash)
        checksum = 0xEF
        for address, data in parts:
            if address % 4:
                sys.exit(f'the part at {address:#x} does not start at a word')
            data += bytes(-len(data) % 4)
            out += struct.pack('<II', address, len(data)) + data
            for byte in data:
                checksum ^= byte
        out += bytes(-(len(out) + 1) % 16) + bytes([checksum])
        return self.finish(out)


class Esp8266(Chip):
    """Header: components/esptool_py of ESP8266_RTOS_SDK, "image version 1\""""
    ram = ((0x40100000, 0x40108000), (0x3FFE8000, 0x3FFFC000))
    windows = ((0x40200000, 0x40300000),)
    sizes = {1: 2, 2: 3, 4: 4, 8: 8, 16: 9}


class Esp32(Chip):
    """Header: esp_image_header_t in components/bootloader_support/include/
    esp_app_format.h of ESP-IDF"""
    number = 0          # esp_chip_id_t
    boot = 0x1000
    ram = ((0x40080000, 0x400A0000), (0x3FFB0000, 0x40000000))
    windows = ((0x400C0000, 0x40400000), (0x3F400000, 0x3F800000))

    def header(self, entry, count, flash):
        #  No WP pin, default drive strength, any revision, with a hash
        return (super().header(entry, count, flash)
                + struct.pack('<B3xHBHH4xB', 0xEE, self.number, 0, 0, 0xFFFF, 1))

    def finish(self, image):
        return image + hashlib.sha256(image).digest()


class Esp32s3(Esp32):
    number = 9
    boot = 0
    ram = ((0x40378000, 0x403DD700), (0x3FC88000, 0x3FCED700))
    windows = ((0x42000000, 0x44000000), (0x3C000000, 0x3E000000))
    sizes = {**Esp32.sizes, 32: 5}


class Esp32c3(Esp32):
    number = 5
    boot = 0
    ram = ((0x3FC80000, 0x3FCE0000), (0x4037C000, 0x403E0000))
    windows = ((0x42000000, 0x42800000), (0x3C000000, 0x3C800000))


CHIPS = {'esp32': Esp32(), 'esp32c3': Esp32c3(), 'esp32s3': Esp32s3(), 'esp8266': Esp8266()}


def join(parts):
    """Parts in the order of their addresses, small gaps closed"""
    result = []
    for address, data in sorted(parts):
        if result:
            first, before = result[-1]
            gap = address - first - len(before)
            if gap < 0:
                sys.exit(f'two parts at {address:#x}')
            if gap < 16:
                result[-1] = first, before + bytes(gap) + data
                continue
        result.append((address, data))
    return result


def build(chip, elf, flash=Flash(), fill=False):
    """-> the contents of the flash from address 0"""
    memory, mapped = [], []
    for address, data in elf.parts:
        end = address + len(data)
        window = [first for first, last in chip.windows if first <= address and end <= last]
        if window:
            mapped.append((address - window[0], data))
        elif any(first <= address and end <= last for first, last in chip.ram):
            memory.append((address, data))
        else:
            sys.exit(f'nothing of the chip is at {address:#x} .. {end:#x}')
    memory = join(memory)
    if not any(a <= elf.entry < a + len(d) for a, d in memory):
        sys.exit(f'the ROM does not copy the entry point {elf.entry:#x}')

    image = b'\xff' * chip.boot + chip.boot_part(elf.entry, memory, flash)
    for offset, data in join(mapped):
        if offset < len(image):
            sys.exit(f'the part for the memory ends at {len(image):#x} of the flash, '
                     f'behind the start of the next part at {offset:#x}')
        image += b'\xff' * (offset - len(image)) + data
    limit = flash.megabytes << 20
    if len(image) > limit:
        sys.exit(f'{len(image)} bytes are too many for a flash of {flash.megabytes} MB')
    return image + b'\xff' * (limit - len(image)) if fill else image


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--chip', required=True, choices=sorted(CHIPS))
    p.add_argument('--flash-size', help='1MB, 2MB ...')
    p.add_argument('--flash-mode', default='dio', choices=['dio', 'dout'],
                   help='four lines need a bit in the flash that nobody sets here')
    p.add_argument('--flash-freq', default='40m', choices=[x for x in sorted(Chip.clocks) if x != '80m'],
                   help='80 MHz need a higher voltage on the ESP32')
    p.add_argument('--fill', action='store_true')
    p.add_argument('elf')
    p.add_argument('image')
    args = p.parse_args()
    chip = CHIPS[args.chip]
    elf = Elf(args.elf)
    if args.flash_size:
        megabytes = int(args.flash_size.removesuffix('MB'))
    else:
        megabytes = elf.symbols.get('__flash_size', 4 << 20) >> 20
    if megabytes not in chip.sizes:
        p.error(f'--flash-size: one of {", ".join(f"{x}MB" for x in chip.sizes)}')
    image = build(chip, elf, Flash(megabytes, args.flash_mode, args.flash_freq), args.fill)
    with open(args.image, 'wb') as f:
        f.write(image)
    print(f'{args.image}: {len(image)} bytes for address 0 of the flash')


if __name__ == '__main__':
    main()
