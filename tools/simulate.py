"""Runs an image in a simulator and returns what it wrote to the console.

The console is the FIFO of System.Console in memory (the layout of SEGGER RTT).
It is read through the monitor of the simulator, as a debug probe does on a
board, so the image is the one that goes to the board.

The table [simulator] of families/<family>.toml says how to run an image:

    kind      "qemu" (default), "simavr", "avr" for tools/avr_sim.py, "rp2"
              for tools/rp2sim, or "renode"
    binary    the program; the environment variable RTS_<KIND> replaces it
    machine   argument of -M; for Renode a file of tools/renode/, without .repl
    args      more arguments; {elf} is the image, {entry} the address where it
              starts, {flash} the file of the next key. Default: -kernel {elf}
    flash     a program of this directory with its arguments, which makes the
              contents of the flash, {flash}, from {elf}
    icount    2 ** icount nanoseconds is the time of an instruction, default 4;
              0: time passes as it does here, for machines with several cores
    pointer   bytes of an address, default 4
    data      added to an address for the monitor (AVR: 0x800000), default 0
    device    the setting that names the chip, for simulators that ask for it
    chip, mhz for run_rp2: "rp2040" or "rp2350", and clk_sys without a setting
    only      settings for which the simulator is true to the chip, for example
              { Device = ["atmega328p"] }; else the test is skipped
    by        a setting that chooses between simulators: for by = "Device" and
              Device = x, the keys of the table [simulator.x] count as well

and only for Renode:

    models    a C# file of tools/renode/ with peripherals of our own. A line
              "MODEL ERROR" in the log means that the program did what the chip
              does not allow; the test then fails.
    memory_start  of a Cortex-M: an access to the 2 KB below is a fault. The
              chip answers it with a bus error, Renode only logs it; so the
              MPU of the simulator forbids it. That tests the fault handler,
              not the bus of the chip.
    commands  for the monitor, after the image has been loaded
    final     for the monitor, at the end: command = regular expression that
              the answer has to match; {NAME} stands for the value of a setting

There may be several, as [[simulator]]: the first that knows the chip is taken,
or the first of the kind in the environment variable RTS_SIMULATOR.
"""
import fcntl
import json
import os
import re
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))


def symbol(elf, name):
    out = subprocess.run(['llvm-nm', elf], capture_output=True, text=True, check=True).stdout
    for line in out.splitlines():
        part = line.split()
        if len(part) == 3 and part[2] == name:
            return int(part[0], 16)
    return None


def entry(elf):
    out = subprocess.run(['llvm-readelf', '-h', elf], capture_output=True, text=True, check=True).stdout
    return re.search(r'Entry point address:\s+(0x[0-9A-Fa-f]+)', out)[1]


class Monitor:
    """The human monitor of QEMU on a socket"""

    def __init__(self, path):
        self.sock = socket.socket(socket.AF_UNIX)
        for _ in range(100):
            try:
                self.sock.connect(path)
                break
            except OSError:
                time.sleep(0.05)
        self.read()

    def read(self):
        data = b''
        while not data.endswith(b'(qemu) '):
            part = self.sock.recv(65536)
            if not part:
                raise EOFError
            data += part
        return data.decode(errors='replace')

    def command(self, text):
        self.sock.sendall(text.encode() + b'\n')
        return self.read()

    def memory(self, address, size, space='x'):
        """Bytes of the memory. "x" is what the processor sees, "xp" physical."""
        words = (size + 3) // 4
        text = self.command(f'{space} /{words}xw {address:#x}')
        values = []
        for line in text.splitlines():
            m = re.match(r'^[0-9a-fx]+: (.*)$', line.strip())
            if m:
                values += [int(x, 16) for x in m[1].split()]
        return struct.pack(f'<{len(values)}I', *values)[:size]


class Console:
    """Reads the up buffer of the control block, in steps. With "store" (a
    function: address, bytes) it frees the buffer for more, as a debugger does;
    otherwise the program can write only as much as the buffer holds."""

    def __init__(self, memory, address, width=4, store=None):
        self.memory, self.address, self.width = memory, address, width
        self.store = store
        self.text = b''
        self.read_offset = 0

    def poll(self):
        w = self.width
        #  id (16), number of up and down buffers (int), then for each:
        #  name, buffer, size, write offset, read offset, flags (int)
        int_size, code = (2, '<HHHHH') if w == 2 else (4, '<QQIII' if w == 8 else '<IIIII')
        start = 16 + 2 * int_size
        head = self.memory(self.address, start + 2 * w + 3 * int_size)
        if head[:10] != b'SEGGER RTT':
            return
        if w == 2 and self.memory(self.address, len(head)) != head:
            return              #  between the two bytes of an offset
        _, buffer, size, wr, rd = struct.unpack(code, head[start:])
        if self.store:
            self.read_offset = rd       # 0 again after a restart
        if wr == self.read_offset or not size:
            return
        data = self.memory(buffer, size)
        if wr > self.read_offset:
            self.text += data[self.read_offset:wr]
        else:
            self.text += data[self.read_offset:] + data[:wr]
        self.read_offset = wr
        if self.store:
            self.store(self.address + start + 2 * w + 2 * int_size, wr.to_bytes(int_size, 'little'))


class Result:
    """The result of a test without a console: one variable of 16 bits, which has
    bit 15 set when the test has ended (key "result" of test.toml)"""

    def __init__(self, memory, address, good):
        self.memory, self.address, self.good = memory, address, good
        self.text = b''

    def poll(self):
        value = struct.unpack('<H', self.memory(self.address, 2))[0]
        if value & 0x8000:
            self.text = b'DONE\n' if value == self.good else b'FAILED %#x\n' % value


def reader(memory, elf, spec, width=4, store=None):
    if 'result' in spec:
        r = spec['result']
        return Result(memory, symbol(elf, r['symbol']), r['good'])
    return Console(memory, symbol(elf, '_SEGGER_RTT'), width, store)


def excluded(simulator, spec):
    """Whether "not_in" of the test names the kind or the program of the simulator"""
    names = {simulator.get('kind', 'qemu'), simulator.get('binary')}
    return bool(names & set(spec.get('not_in', [])))


def run(elf, simulator, settings, spec, timeout):
    """-> {"console": text, "simulator": name} or {"skip": reason}"""
    compiler = os.environ.get('RTS_COMPILER', 'llvm')
    if isinstance(simulator, list):
        known = [s for s in simulator
                 if all(settings[n] in v for n, v in s.get('only', {}).items())
                 and not excluded(s, spec)
                 and compiler in s.get('compilers', [compiler])
                 and os.environ.get('RTS_SIMULATOR', s.get('kind', 'qemu')) == s.get('kind', 'qemu')]
        simulator = known[0] if known else None
    if not simulator:
        return {'skip': 'no simulator for this chip, or none that can show this'}
    if 'by' in simulator:
        simulator = {**simulator, **simulator.get(str(settings[simulator['by']]), {})}
    if excluded(simulator, spec):
        return {'skip': f'{simulator.get("kind", "qemu")} cannot show this'}
    for name, values in simulator.get('only', {}).items():
        if settings[name] not in values:
            return {'skip': f'no simulator for {name}={settings[name]}'}
    if 'result' not in spec and symbol(elf, '_SEGGER_RTT') is None:
        return {'skip': 'the image has no console'}
    kind = simulator.get('kind', 'qemu')
    return globals()[f'run_{kind}'](elf, simulator, settings, spec, timeout)


class Renode:
    """The monitor of Renode on a socket. Time passes only in "step", so a test
    gives the same result on a slow and on a fast computer."""

    def __init__(self, port):
        self.sock = socket.create_connection(('127.0.0.1', port), timeout=120)
        self.count = 0
        self.command('')

    def command(self, text):
        self.count += 1
        end = f'@{self.count}@'
        self.sock.sendall(f'{text}\necho "{end}"\n'.encode())
        data = b''
        #  The monitor repeats what it gets; there the mark is in quotes
        while f'\n{end}'.encode() not in data.replace(b'\r', b''):
            try:
                part = self.sock.recv(65536)
            except TimeoutError:
                raise TimeoutError(f'no answer to "{text}"') from None
            if not part:
                raise EOFError
            data += part
        answer = data.decode(errors='replace').replace('\r', '')
        if 'There was an error executing' in answer:
            raise RuntimeError(answer)
        return answer

    def step(self, seconds):
        self.command(f'emulation RunFor "{seconds}"')

    def memory(self, address, size):
        #  "sysbus ReadBytes" once more in the echo, with other brackets
        text = self.command(f'sysbus ReadBytes {address:#x} {size}')
        text = text[text.index('['):text.rindex(']')]
        return bytes(int(x, 16) for x in re.findall(r'0x([0-9A-Fa-f]{2})\b', text))

    def store(self, address, data):
        for n, x in enumerate(data):
            self.command(f'sysbus WriteByte {address + n:#x} {x:#x}')


LOG_LIMIT = 50_000_000


def write_log(process, path):
    """Writes what the simulator says, up to a limit, and then ends it: if a
    program runs away, each access is reported, gigabytes in minutes"""
    with open(path, 'wb') as f:
        while part := process.stdout.read1(65536):
            f.write(part)
            f.flush()
            if f.tell() > LOG_LIMIT:
                f.write(b'\n[too much output: simulator stopped]\n')
                process.kill()
                break


def forbid_below(simulator):
    """Commands that set up the MPU for the key memory_start"""
    if 'memory_start' not in simulator:
        return []
    #  Region 0 allows the first 512 MB, where some chips have a part of their RAM
    #  and Renode expects only flash; region 1 allows the registers of the
    #  processor, region 2 forbids the 2 KB. All else as without an MPU.
    regions = [(0, 0x03000039), (0xE0000000, 0x13000027), (simulator['memory_start'] - 0x800, 0x10000015)]
    values = []
    for number, (base, attributes) in enumerate(regions):
        values += [(0xE000ED98, number), (0xE000ED9C, base), (0xE000EDA0, attributes)]
    values.append((0xE000ED94, 5))
    return [f'sysbus WriteDoubleWord {address:#x} {value:#x}' for address, value in values]


def start_renode(path):
    """Starts Renode, with its output in the file path. Returns the process, the
    thread that writes the file, and the port of the monitor.

    Another program can take the port before Renode does, for example the Renode
    of a test that starts at the same time. Then Renode ends, and a connection
    would reach the other one, which never answers. So this waits until Renode
    itself says that it has the port, and else tries another port."""
    for _ in range(5):
        with socket.socket() as s:
            s.bind(('127.0.0.1', 0))
            port = s.getsockname()[1]
        cmd = [os.environ.get('RTS_RENODE', 'renode'), '--plain', '--disable-gui', '--port', str(port)]
        open(path, 'w').close()
        process = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                   stdin=subprocess.DEVNULL)
        log = threading.Thread(target=write_log, args=(process, path))
        log.start()
        end = time.monotonic() + 60
        while process.poll() is None and time.monotonic() < end:
            with open(path, errors='replace') as f:
                if re.search(rf'telnet mode on port {port}\b', f.read()):
                    return process, log, port
            time.sleep(0.1)
        process.kill()
        process.wait()
        log.join()
    with open(path, errors='replace') as f:
        raise OSError('Renode does not start: ' + f.read()[-2000:])


def run_renode(elf, simulator, settings, spec, timeout):
    """timeout is in seconds of the simulated chip"""
    machine = f'{os.path.dirname(os.path.abspath(__file__))}/renode/{simulator["machine"]}.repl'
    try:
        process, log, port = start_renode(f'{elf[:-4]}.simulator.log')
    except OSError as e:
        return {'console': f'[the simulator stopped] {e}\n', 'simulator': f'Renode {simulator["machine"]}'}
    text, over = '', None
    try:
        renode = Renode(port)
        if 'models' in simulator:
            renode.command(f'include @{os.path.dirname(machine)}/{simulator["models"]}')
        for c in ('mach create "chip"', f'machine LoadPlatformDescription @{machine}',
                  f'sysbus LoadELF @{elf}', *forbid_below(simulator),
                  *simulator.get('commands', [])):
            renode.command(c)
        console = Console(renode.memory, symbol(elf, '_SEGGER_RTT'), store=renode.store)
        renode.command('emulation SetAdvanceImmediately true')    # not in real time
        if timeout > 1000:
            renode.command('emulation SetGlobalQuantum "0.1"')    # many times faster while all sleep
        passed, step = 0, max(0.1, timeout / 500)
        while passed < timeout:
            renode.step(step)
            passed += step
            console.poll()
            text = console.text.decode('latin-1')
            if over is None and re.search(spec.get('end', r'^(DONE|FAILED)'), text, re.M):
                over = passed + spec.get('linger', 0)
            if over is not None and passed >= over:
                break
        if 'DONE' not in text:
            text += '\n[pc at the end] ' + renode.command('cpu PC').split('\n')[-3] + '\n'
        for command, pattern in simulator.get('final', {}).items():
            pattern = re.sub(r'\{(\w+)\}', lambda m: str(settings[m[1]]), pattern)
            answer = renode.command(command)
            if not re.search(pattern, answer):
                text += f'\nFAILED {command}: {answer.strip()}\n[not {pattern}]\n'
    except (EOFError, OSError, RuntimeError, ValueError) as e:
        text += f'\n[the simulator stopped] {e}\n'
    finally:
        process.terminate()
        try:
            process.wait(10)
        except subprocess.TimeoutExpired:      # Renode may be too busy to listen
            process.kill()
            process.wait()
        log.join()
    with open(f'{elf[:-4]}.simulator.log', errors='replace') as f:
        errors = [x.strip() for x in f if 'MODEL ERROR' in x]
    if errors:
        text += '\nFAILED\n' + '\n'.join(errors[:20]) + '\n'
    return {'console': text.replace('\r', ''), 'simulator': f'Renode {simulator["machine"]}'}


def log_problems(log, simulator, settings, spec):
    """What the simulator itself says about the program. "refuse" in "log" are
    the lines that must not be there, "restart" those that only a test with
    "restarts" may have. "clock" finds the frequency of the
    processor, of which the last one has to be the one of the runtime."""
    rules = simulator.get('log')
    if not rules:
        return []
    refuse = rules['refuse'] + ([] if spec.get('restarts') else rules.get('restart', []))
    with open(log, errors='replace') as f:
        lines = f.read().splitlines()
    problems = [x for x in lines if any(re.search(r, x) for r in refuse)]
    clocks = [int(m[1]) for x in lines if (m := re.search(rules['clock'], x))]
    wanted = settings['CPU_MHz'] or rules['mhz']
    if not clocks or clocks[-1] != wanted * 1_000_000:
        problems.append(f'the clock is {clocks[-1:]} Hz, not {wanted} MHz')
    return list(dict.fromkeys(problems))[:20]


def run_qemu(elf, simulator, settings, spec, timeout):
    path = tempfile.mkdtemp(prefix='rts-') + '/monitor'
    words = {'{elf}': elf, '{entry}': entry(elf), '{flash}': f'{elf[:-4]}.flash.bin'}

    def expand(args):
        return [re.sub(r'\{\w+\}', lambda m: words[m[0]], a) for a in args]

    if 'flash' in simulator:
        tool = expand(simulator['flash'])
        subprocess.run([sys.executable, f'{HERE}/{tool[0]}'] + tool[1:], check=True)
    args = expand(simulator.get('args', ['-kernel', '{elf}']))
    #  The time of the chip then passes with its instructions, and not at all
    #  while it waits: the load of this computer changes nothing
    if simulator.get('icount', 4):
        args += ['-icount', f'shift={simulator.get("icount", 4)},align=off,sleep=off']
    cmd = [os.environ.get('RTS_QEMU', simulator['binary']), '-M', simulator['machine'],
           '-display', 'none', '-serial', 'none', '-monitor', f'unix:{path},server,nowait'] + args
    log = open(f'{elf[:-4]}.simulator.log', 'w')
    process = subprocess.Popen(cmd, stdout=log, stderr=log)
    end = time.time() + 4 * timeout
    text, over = '', None
    try:
        monitor = Monitor(path)
        offset = simulator.get('data', 0)
        console = reader(lambda a, n: monitor.memory(a & 0xffff | offset if offset else a, n),
                         elf, spec, simulator.get('pointer', 4))
        while time.time() < end:
            console.poll()
            text = console.text.decode('latin-1')
            if over is None and re.search(spec.get('end', r'^(DONE|FAILED)'), text, re.M):
                over = time.time() + spec.get('linger', simulator.get('linger', 0))
            #  A program in a loop of faults would fill the disk
            if os.path.getsize(log.name) > 10_000_000:
                break
            if over is not None and time.time() >= over:
                break
            time.sleep(0.1)
        registers = monitor.command('info registers')
        registers = re.sub(r'\x1b\[[A-Z]', '', registers)[-2000:]
        registers = '\n'.join(x for x in registers.splitlines() if re.match(r'^(R\d|XPSR|.?pc|PC=|A\d|PS=|EPC1|EXC|.?x\d|mcause|mepc)', x.strip()))
        text += '' if 'DONE' in text else '\n[registers at the end]\n' + registers + '\n'
    except (EOFError, OSError):
        text += '\n[the simulator stopped]\n'
    finally:
        process.terminate()
        process.wait()
        log.close()
    problems = log_problems(log.name, simulator, settings, spec)
    text += ''.join(f'\nFAILED simulator: {x}' for x in problems) + '\n' * bool(problems)
    return {'console': text.replace('\r', ''), 'simulator': os.path.basename(cmd[0]) + ' ' + simulator['machine']}


def run_rp2(elf, simulator, settings, spec, timeout):
    """rp2040js or rp2350js; "npm ci --ignore-scripts" in tools/rp2sim gets them"""
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'rp2sim')
    packages = os.environ.get('RTS_RP2JS', f'{here}/node_modules')
    chip = simulator['chip']
    if not shutil.which('node') or not os.path.isdir(f'{packages}/{chip}js'):
        return {'skip': f'node or {chip}js is missing: see tools/rp2sim'}
    end = spec.get('end', r'^(DONE|FAILED)')
    try:     # "timeout" is simulated time, which may pass faster or slower. The
             # longest test takes more than a minute on a slow computer.
        r = subprocess.run(['node', f'{here}/run.cjs', packages, chip, elf, str(timeout), end,
                            str(settings['XOSC_Hz'] / 1e6)], capture_output=True, text=True, timeout=400)
    except subprocess.TimeoutExpired:
        return {'console': 'FAILED simulator: no end after 400 s', 'simulator': f'{chip}js'}
    with open(f'{elf[:-4]}.simulator.log', 'w') as f:
        f.write(r.stdout + r.stderr)
    if r.returncode:
        return {'console': f'FAILED simulator\n{r.stderr}', 'simulator': f'{chip}js'}
    result = json.loads(r.stdout)
    text, clocks = result['console'], result['clocks']
    wanted = {'sys': settings['SYSCLK_MHz'] or simulator['mhz'], 'timer': 1, 'usb': 48, 'adc': 48}
    wanted['peri'] = wanted['sys']
    problems = [f'clk_{k} is {clocks[k]} MHz, not {v}' for k, v in wanted.items()
                if abs(clocks[k] - v) > 1e-6]
    problems += result['errors'] + ([result['stopped']] if result['stopped'] else [])
    if 'DONE' not in text:
        text += f'\n[stopped at {result["pc"]} after {result["nanos"] / 1e6} ms]\n'
    if problems:
        text += '\n' + ''.join(f'FAILED simulator: {x}\n' for x in problems)
    return {'console': text, 'simulator': f'{chip}js, clk_sys {clocks["sys"]} MHz'}


class Gdb:
    """The part of the remote protocol of GDB for the memory"""

    def __init__(self, port):
        self.sock = socket.socket()
        for _ in range(100):
            try:
                self.sock.connect(('127.0.0.1', port))
                break
            except OSError:
                self.sock = socket.socket()
                time.sleep(0.05)
        self.sock.settimeout(10)
        self.data = b''

    def send(self, text):
        self.sock.sendall(f'${text}#{sum(text.encode()) & 255:02x}'.encode())

    def receive(self):
        while not (m := re.search(rb'\$([^#]*)#..', self.data)):
            part = self.sock.recv(65536)
            if not part:
                raise EOFError
            self.data += part
        self.data = self.data[m.end():]
        self.sock.sendall(b'+')
        return m[1].decode('latin-1')

    def memory(self, address, size):
        data, address = b'', address & 0xffff | 0x800000
        while len(data) < size:         #  simavr has a small buffer
            self.send(f'm{address + len(data):x},{min(64, size - len(data)):x}')
            data += bytes.fromhex(self.receive())
        return data

    def store(self, address, data):
        self.send(f'M{address & 0xffff | 0x800000:x},{len(data):x}:{data.hex()}')
        if self.receive() != 'OK':
            raise OSError('the simulator does not write the memory')


def run_simavr(elf, simulator, settings, spec, timeout):
    """simavr stands still while it is asked, and runs for a while in between"""
    chip = settings[simulator['device']]
    #  Its port is always this one, so there can be only one at a time
    port = 1234
    turn = open(f'{tempfile.gettempdir()}/rts-simavr.lock', 'w')
    fcntl.flock(turn, fcntl.LOCK_EX)
    with socket.socket() as s:
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        s.bind(('127.0.0.1', port))
    log = open(f'{elf[:-4]}.simulator.log', 'w')
    cmd = [os.environ.get('RTS_SIMAVR', 'simavr'), '-m', chip, '-f', str(settings.get('CPU_Hz') or 16000000),
           '-g', 'image.hex']
    #  It takes only .text and .data from an ELF file, and no long path
    folder = os.path.dirname(elf)
    subprocess.run(['llvm-objcopy', '-O', 'ihex', elf, f'{folder}/image.hex'], check=True)
    process = subprocess.Popen(cmd, stdout=log, stderr=log, cwd=folder)
    #  The time of this computer, as for QEMU: simavr looks for a message of
    #  the debugger all the time, and how long that takes differs a lot
    end = time.time() + 4 * timeout
    text = ''
    try:
        gdb = Gdb(port)
        console = reader(gdb.memory, elf, spec, 2, gdb.store)
        pause, before = 0.1, ''
        while time.time() < end:
            gdb.send('c')
            time.sleep(pause)
            gdb.sock.sendall(b'\x03')
            state = gdb.receive()       # flags, stack pointer, program counter
            #  If simavr is stopped in a "sleep", it starts the whole wait
            #  again. It never gets to the end of a wait that is longer than
            #  our pause, so the pause grows while the processor stays there
            pause = min(2 * pause, 1.6) if state == before else 0.1
            before = state
            console.poll()
            text = console.text.decode('latin-1')
            if re.search(spec.get('end', r'^(DONE|FAILED)'), text, re.M):
                break
    except (EOFError, OSError):
        text += '\n[the simulator stopped]\n'
    finally:
        process.terminate()
        process.wait()
        turn.close()
    return {'console': text, 'simulator': f'simavr {chip}'}


def run_steps(cpu, console, cycles, end):
    """Runs a processor of avr_sim.py until the text says that it is done"""
    from avr_sim import Stop
    text, more = '', True
    while more and cpu.clock < cycles:
        why = ''
        try:
            more = cpu.run(2000)
        except Stop as e:
            more, why = False, f'\n[stopped at {cpu.pc * 2:#x}: {e}]\n'
        console.poll()
        text = console.text.decode('latin-1') + why
        if end and re.search(end, text, re.M):
            break
    return text


def run_avr(elf, simulator, settings, spec, timeout):
    """Our own simulator; the time is that of the chip (16 MHz)"""
    from avr_sim import Avr
    chip = settings[simulator['device']]
    cpu = Avr(chip, elf)
    text = run_steps(cpu, reader(cpu.read, elf, spec, 2, cpu.write),
                     spec.get('cycles', 200e6), spec.get('end', r'^(DONE|FAILED)'))
    return {'console': text, 'simulator': f'avr_sim {chip}'}
