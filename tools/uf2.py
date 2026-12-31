#!/usr/bin/env python3
"""Turns an image for RP2040 or RP2350 into a UF2 file.

    uf2.py IMAGE.elf [OUTPUT.uf2] [--chip rp2040|rp2350] [--no-e10]
    uf2.py --info FILE.uf2

Copy the result to the drive that the board shows while BOOTSEL is held at
power-on. The chip is found in the image: an RP2040 image begins with the
second boot stage, an RP2350 image has an image definition in its first 4 KB.

For the RP2350 the file begins with one block of the family "absolute" for the
address 0x10ffff00. It is the workaround for erratum RP2350-E10, a fault of the
boot ROM of stepping A2 when a UF2 file is copied to the drive. The boot ROM of
stepping A4 skips the block. The one of A2 does not know the mark that says so:
expect that it writes to the last 4 KB of the flash, and keep no data there.
--no-e10 leaves the block out. The output is the same as that of
"picotool uf2 convert", with --abs-block unless --no-e10 is given.
"""
import argparse
import struct
import sys

START_0, START_1, END = 0x0A324655, 0x9E5D5157, 0x0AB16F30
FAMILY_PRESENT, EXTENSION_PRESENT = 0x2000, 0x8000
FAMILIES = {0xE48BFF56: 'rp2040', 0xE48BFF59: 'rp2350', 0xE48BFF57: 'absolute'}
IGNORE_BLOCK = 0x9957E304           # UF2_EXTENSION_RP2_IGNORE_BLOCK
E10_ADDRESS = 0x10FFFF00
FLASH, FLASH_END = 0x10000000, 0x12000000
PAGE, SECTOR = 256, 4096


def segments(elf):
    """The parts of the image that go into the flash: (address, bytes)"""
    if elf[:6] != b'\x7fELF\x01\x01':
        sys.exit('not a 32-bit little-endian ELF file')
    offset, = struct.unpack_from('<I', elf, 28)
    size, count = struct.unpack_from('<HH', elf, 42)
    for i in range(count):
        kind, start, _, load, length = struct.unpack_from('<5I', elf, offset + i * size)
        if kind != 1 or not length:
            continue
        if not FLASH <= load <= load + length <= FLASH_END:
            sys.exit(f'{load:#x} .. {load + length:#x} is not in the flash')
        yield load, elf[start:start + length]


def pages(parts):
    """All pages, with zeros between them where the boot ROM needs it: it counts
    blocks to find out which sector to erase, so a sector must have no gaps."""
    result = {}
    for address, data in parts:
        for i, byte in enumerate(data):
            a = address + i
            result.setdefault(a - a % PAGE, bytearray(PAGE))[a % PAGE] = byte
    if not result:
        sys.exit('the image is empty')
    last = max(result)
    for sector in {a - a % SECTOR for a in result}:
        for a in range(sector, min(sector + SECTOR, last), PAGE):
            result.setdefault(a, bytearray(PAGE))
    return sorted(result.items())


def crc_ok(page):
    crc = 0xFFFFFFFF
    for byte in page[:252]:
        crc ^= byte << 24
        for _ in range(8):
            crc = (crc << 1 ^ 0x04C11DB7 if crc & 0x80000000 else crc << 1) & 0xFFFFFFFF
    return crc == struct.unpack('<I', page[252:])[0]


def find_chip(image):
    if image[0][0] != FLASH:
        sys.exit('the image does not begin at the start of the flash')
    if crc_ok(image[0][1]):
        return 'rp2040'
    head = b''.join(data for address, data in image if address < FLASH + SECTOR)
    at = head.find(struct.pack('<I', 0xFFFFDED3))
    if at >= 0 and at % 4 == 0 and struct.unpack_from('<I', head, at + 4)[0] == 0x10210142:
        return 'rp2350'
    sys.exit('neither a second boot stage for RP2040 nor an image definition for RP2350')


def block(address, number, count, family, data, extension=None):
    flags = FAMILY_PRESENT
    data = bytes(data)
    if extension is not None:
        flags |= EXTENSION_PRESENT
        data += struct.pack('<I', extension)
    return (struct.pack('<8I', START_0, START_1, flags, address, PAGE, number, count, family)
            + data.ljust(476, b'\0') + struct.pack('<I', END))


def info(name):
    data = open(name, 'rb').read()
    if len(data) % 512:
        sys.exit('the length is not a multiple of 512')
    seen = {}
    for i in range(0, len(data), 512):
        head = struct.unpack_from('<8I', data, i)
        if head[:2] != (START_0, START_1) or struct.unpack_from('<I', data, i + 508)[0] != END:
            sys.exit(f'block {i // 512} is not a UF2 block')
        family = FAMILIES.get(head[7], hex(head[7]))
        seen.setdefault(family, []).append(head[3])
    for family, a in seen.items():
        print(f'{family}: {len(a)} blocks, {min(a):#010x} .. {max(a) + PAGE:#010x}')


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--chip', choices=['rp2040', 'rp2350'])
    p.add_argument('--no-e10', action='store_true')
    p.add_argument('--info', action='store_true')
    p.add_argument('image')
    p.add_argument('output', nargs='?')
    args = p.parse_args()
    if args.info:
        info(args.image)
        return
    with open(args.image, 'rb') as f:
        image = pages(segments(f.read()))
    chip = find_chip(image)
    if args.chip not in (None, chip):
        sys.exit(f'this is an image for {chip}')
    family = next(k for k, v in FAMILIES.items() if v == chip)
    out = b''
    if chip == 'rp2350' and not args.no_e10:
        out += block(E10_ADDRESS, 0, 2, 0xE48BFF57, b'\xef' * PAGE, IGNORE_BLOCK)
    for n, (address, data) in enumerate(image):
        out += block(address, n, len(image), family, data)
    name = args.output or (args.image[:-4] if args.image.endswith('.elf') else args.image) + '.uf2'
    with open(name, 'wb') as f:
        f.write(out)
    print(f'{name}: {chip}, {len(image)} pages')


if __name__ == '__main__':
    main()
