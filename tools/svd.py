"""Reads what the tools need from an SVD: registers, bits, interrupts, memories.

    chip = svd.Chip(path)
    chip.register('CPU', 'MCUSR', 'MCUCSR')     the first of them, or None

Only as much of the format as the SVDs of ada-machine-svd use. svdgen, which
writes the Ada packages, has its own and complete reader.
"""
import xml.etree.ElementTree as ElementTree


def number(text, default=None):
    if text is None:
        return default
    text = text.strip().lower()
    return int(text[1:], 2) if text.startswith('#') else int(text, 0)


class Register:
    def __init__(self, name, address, size, fields):
        self.name, self.address, self.size = name, address, size
        self.fields = fields            # name: (mask, {name of a value: value at its place})

    def mask(self, *names):
        """The bits of the first of these fields, or 0"""
        return next((self.fields[n][0] for n in names if n in self.fields), 0)

    def value(self, field, name):
        return self.fields[field][1][name]


class Chip:
    def __init__(self, path):
        root = ElementTree.parse(path).getroot()
        self.name = root.findtext('name')
        self.registers, self.interrupts = {}, {}
        every = {p.findtext('name'): p for p in root.iter('peripheral')}
        for name, p in every.items():
            for i in p.findall('interrupt'):
                n, value = i.findtext('name'), number(i.findtext('value'))
                assert self.interrupts.setdefault(n, value) == value, (path, n)
            source = p
            while source.find('registers') is None and source.get('derivedFrom'):
                source = every[source.get('derivedFrom')]
            size = number(source.findtext('size') or root.findtext('size'), 32)
            if source.find('registers') is not None:
                self._read(name + '.', source.find('registers'), number(p.findtext('baseAddress')), size)
        extra = root.find('vendorExtensions')
        self.signature = extra.findtext('signature') if extra is not None else None
        self.memories = [dict(m.attrib, start=number(m.get('start')), size=number(m.get('size')))
                         for m in extra.iter('memory')] if extra is not None else []

    def _read(self, prefix, parent, base, size):
        for e in parent:
            if e.tag not in ('register', 'cluster'):
                continue
            assert not e.get('derivedFrom'), prefix + e.findtext('name')
            for k in range(number(e.findtext('dim'), 1)):
                name = prefix + e.findtext('name').replace('[%s]', str(k)).replace('%s', str(k))
                place = base + number(e.findtext('addressOffset')) + k * number(e.findtext('dimIncrement'), 0)
                if e.tag == 'cluster':
                    self._read(name + '.', e, place, size)
                else:
                    self.registers[name] = Register(
                        name, place, number(e.findtext('size'), size),
                        {f.findtext('name'): self._field(f) for f in e.iter('field')})

    @staticmethod
    def _field(f):
        if f.findtext('bitRange'):
            high, low = (int(x) for x in f.findtext('bitRange').strip('[]').split(':'))
        elif f.findtext('lsb'):
            high, low = int(f.findtext('msb')), int(f.findtext('lsb'))
        else:
            low = int(f.findtext('bitOffset'))
            high = low + int(f.findtext('bitWidth') or 1) - 1
        values = {v.findtext('name'): number(v.findtext('value')) << low
                  for v in f.iter('enumeratedValue') if v.findtext('value')}
        return ((1 << high - low + 1) - 1) << low, values

    def register(self, peripheral, *names):
        """The first of these registers that the chip has, or None"""
        return next((self.registers[r] for n in names if (r := f'{peripheral}.{n}') in self.registers), None)
