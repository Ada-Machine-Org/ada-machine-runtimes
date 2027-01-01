#!/usr/bin/env python3
"""Builds the tests as images for boards, with a sheet that says how to flash
them and what the LED has to show.

    board.py [--out DIR] [--svd DIR] [BOARD...]     default: all of boards/

boards/<board>.toml:

    title, family, profiles
    [settings]      configuration variables of the runtime;
                    [settings_<profile>]: more for one profile
    [led]           svd: chip, for the addresses; init: register writes
                    ["PERIPHERAL.REGISTER", mask, value] before the first use,
                    a "+0x3000" behind the name is added to the address;
                    without svd, an address instead of the name;
                    on, off: one write each. A write changes the
                    bits of the mask only; without one, use 0xFFFFFFFF.
                    turns: loops of a wait in the light runtime
                    for 0.1 s, or a value for each profile
    [image]         format: hex, bin or uf2; uf2_family, not for the boot ROMs
                    of Raspberry Pi; esp: chip for tools/esp_image.py, for bin;
                    elf: nothing but the ELF file, for a debugger;
                    teensy: name for tools/teensy_hex.py, for hex
    flash           text: how to write the image {image} to the board
    tests, without  the only tests for this board, or tests that do not fit (optional)
    note            text: more about the board (optional)

The SVDs are those of the release that tools/svd.toml names, or those in --svd.
"""
import argparse
import glob
import os
import struct
import subprocess
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_leaves  # noqa: E402
import gen_registers  # noqa: E402
import rts  # noqa: E402
import svd  # noqa: E402

ROOT = os.path.dirname(HERE)

LED = '''with Interfaces; use Interfaces;

--  Written by tools/board.py from boards/{board}.toml

package Board_LED is
   Turns_Per_Tenth : constant := {turns};
   procedure Initialize;
   procedure Set (On : Boolean);
end Board_LED;
'''
LED_BODY = '''with System.Storage_Elements; use System.Storage_Elements;

--  Written by tools/board.py from boards/{board}.toml

package body Board_LED is

   subtype Reg is Unsigned_{width};

   procedure Write (Where : Integer_Address; Mask, Value : Reg) is
      Item : Reg with Volatile, Import, Address => To_Address (Where);
      Last : Reg with Volatile, Unreferenced;
   begin
      if Mask = Reg'Last then
         Item := Value;
      else
         Item := (Item and not Mask) or Value;
      end if;

      --  A peripheral whose clock was just switched on is ready after this

      Last := Item;
   end Write;

   procedure Initialize is
   begin
{init}
   end Initialize;

   procedure Set (On : Boolean) is
   begin
      if On then
{on}
      else
{off}
      end if;
   end Set;

end Board_LED;
'''


def led_sources(board, led, folder, svds):
    chip = svd.Chip(glob.glob(f'{svds}/**/{led["svd"]}.svd', recursive=True)[0]) if 'svd' in led else None
    sizes = set()

    def write(w, indent):
        if not chip:
            sizes.add(32)
            return f'{" " * indent}Write (16#{w[0]:X}#, 16#{w[1]:X}#, 16#{w[2]:X}#);'
        name, _, offset = w[0].partition('+')
        register = chip.registers[name]
        sizes.add(register.size)
        address = register.address + int(offset or '0', 0)
        return f'{" " * indent}Write (16#{address:X}#, 16#{w[1]:X}#, 16#{w[2]:X}#);  --  {w[0]}'
    lines = dict(init='\n'.join(write(w, 6) for w in led['init']), on=write(led['on'], 9), off=write(led['off'], 9))
    [width] = sizes     # one for all
    rts.write(f'{folder}/board_led.ads', LED.format(board=board, turns=led['turns']))
    rts.write(f'{folder}/board_led.adb', LED_BODY.format(board=board, width=width, **lines))


def check_list(test):
    """The names of the checks in their order; tools/rts.py keeps the file right"""
    names = open(f'{ROOT}/tests/{test}/checks.txt').read().splitlines()
    return f'### Checks of {test}\n\n' + '\n'.join(f'{n}. {x}' for n, x in enumerate(names, 1)) + '\n'


def segments(elf):
    """[(load address, bytes)] of an ELF file, in order"""
    d = open(elf, 'rb').read()
    wide = d[4] == 2
    if wide:
        off, size, count = struct.unpack_from('<Q', d, 32)[0], *struct.unpack_from('<HH', d, 54)
    else:
        off, size, count = struct.unpack_from('<I', d, 28)[0], *struct.unpack_from('<HH', d, 42)
    out = []
    for i in range(count):
        if wide:
            kind, _, o, _, pa, n = struct.unpack_from('<IIQQQQ', d, off + i * size)
        else:
            kind, o, _, pa, n = struct.unpack_from('<IIIII', d, off + i * size)
        if kind == 1 and n:
            out.append((pa, d[o:o + n]))
    return sorted(out)


def uf2(elf, family):
    """The image as UF2: blocks of 256 bytes, aligned, gaps filled with 0"""
    pages = {}
    for address, data in segments(elf):
        for i, b in enumerate(data):
            page = pages.setdefault((address + i) & ~255, bytearray(256))
            page[(address + i) & 255] = b
    out = b''
    for n, address in enumerate(sorted(pages)):
        head = struct.pack('<8I', 0x0A324655, 0x9E5D5157, 0x2000, address, 256, n, len(pages), family)
        out += head + bytes(pages[address]) + bytes(220) + struct.pack('<I', 0x0AB16F30)
    return out


def make_image(elf, image, target):
    kind = image['format']
    if kind == 'elf':
        return      # is copied anyway
    if 'esp' in image:
        subprocess.run([sys.executable, f'{HERE}/esp_image.py', '--chip', image['esp'], elf, target],
                       check=True, stdout=subprocess.DEVNULL)
    elif kind == 'uf2' and 'uf2_family' not in image:
        subprocess.run([sys.executable, f'{HERE}/uf2.py', elf, target], check=True, stdout=subprocess.DEVNULL)
    elif kind == 'uf2':
        open(target, 'wb').write(uf2(elf, image['uf2_family']))
    elif 'teensy' in image:
        subprocess.run([sys.executable, f'{HERE}/teensy_hex.py', '--board', image['teensy'], elf, target],
                       check=True, stdout=subprocess.DEVNULL)
    else:
        subprocess.run(['llvm-objcopy', '-O', {'hex': 'ihex', 'bin': 'binary'}[kind], elf, target], check=True)


SHEET = '''# {title}

{note}Images: {images}. Runtime settings: {settings}.

## Flash an image

{flash}

## What the LED has to show

| LED | Meaning |
|---|---|
| half a second on, half a second off, for ever | all checks passed |
| N short flashes, a pause, again | check N failed, see the list |
| on, does not change | the program stopped in the middle |
| off | the program did not start, or the LED is another one |

In the images of `light_tasking` and `embedded` the flashes also test the clock: 60 of them take 60 seconds. In `light` they are only about right.

With a debug probe the text of the test can be read from the memory (SEGGER RTT); the `.elf` files are there for that.

## Please report

| Image | LED | 60 flashes take |
|---|---|---|
{rows}

{checks}'''


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--out', default=f'{rts.OUT}/boards')
    p.add_argument('--svd')
    p.add_argument('boards', nargs='*')
    args = p.parse_args()
    svds = args.svd or gen_registers.svds()
    boards = args.boards or sorted(f[:-5] for f in os.listdir(f'{ROOT}/boards') if f.endswith('.toml'))
    tests = sorted(t for t in os.listdir(f'{ROOT}/tests') if os.path.exists(f'{ROOT}/tests/{t}/test.toml'))
    for name in boards:
        board = gen_leaves.load(f'boards/{name}.toml')
        target = f'{args.out}/{name}'
        os.makedirs(target, exist_ok=True)
        shared = [f'{k}={v}' for k, v in board.get('settings', {}).items()]
        images, used = [], set()
        for profile in board['profiles']:
            leaf = f'{profile}_{board["family"]}'
            led = f'{rts.OUT}/board_led/{name}-{profile}'
            led_sources(name, {**board['led'], 'turns': gen_leaves.by_profile(board['led']['turns'], profile)}, led, svds)
            settings = shared + [f'{k}={v}' for k, v in board.get(f'settings_{profile}', {}).items()]
            for t in tests:
                spec = gen_leaves.load(f'tests/{t}/test.toml')
                if profile not in spec.get('profiles', gen_leaves.PROFILES) \
                        or board['family'] in spec.get('not_for', []) \
                        or board['family'] not in spec.get('families', [board['family']]) \
                        or t not in board.get('tests', tests) or t in board.get('without', []) \
                        or not spec.get('common', True) or not spec.get('board', True):
                    continue
                more = spec.get('settings', [])
                r = subprocess.run([sys.executable, f'{HERE}/rts.py', 'build', leaf, t, *settings, *more,
                                    '--name', f'board-{name}-{leaf}' + ''.join('-' + m.replace('=', '_') for m in more), '--signal', f'{ROOT}/tests/signal_led',
                                    '--extra', led], capture_output=True, text=True)
                if r.returncode:
                    sys.exit(f'{name} {leaf} {t}\n{r.stdout}{r.stderr}')
                elf = r.stdout.splitlines()[-1]
                base = f'{target}/{profile}-{t}'
                image = f'{base}.{board["image"]["format"]}'
                make_image(elf, board['image'], image)
                open(f'{base}.elf', 'wb').write(open(elf, 'rb').read())
                used.add(t)
                images.append(os.path.basename(image))
        note = board.get('note', '').strip()
        open(f'{target}/README.md', 'w').write(SHEET.format(
            title=board['title'], note=note + '\n\n' if note else '', images=', '.join(f'`{i}`' for i in images),
            settings=', '.join(f'`{s}`' for s in shared) or 'the defaults', flash=board['flash'].strip(),
            rows='\n'.join(f'| `{i}` | | |' for i in images), checks='\n'.join(check_list(t) for t in sorted(used))))
        print(name, len(images), 'images', flush=True)


if __name__ == '__main__':
    main()
