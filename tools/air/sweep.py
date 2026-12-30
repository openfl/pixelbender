"""Cases that only load: which encodings Adobe's player takes. Writes cases for ask.py: python -B sweep.py <cases.json>"""
import json, struct, sys

HEAD = 'a501000000' + 'a4010074'
DST = 'a1020400000f64737400'
COORD = 'a1010200000c5f4f7574436f6f726400'
TEX = 'a300046100'
FLOATS, INTS = [0, 0x80], [0, 0x80]
cases = []


def add(id, code, at, **more): cases.append(dict(id=id, code=code, sweep=[dict(at=a, values=v) for a, v in at], **more))


# Each instruction of eight bytes, with each kind of register, mask, matrix and size; the swizzle is .rgba
base = HEAD + 'a1020400000f64737400' + TEX
n = len(base) // 2
for op in list(range(0x01, 0x32)) + list(range(0x37, 0x3f)):
	add('sweep.op%02x' % op, base + '%02x' % op + '0200' + '00' + '0400' + '1b' + '00', [(n + 2, FLOATS), (n + 3, list(range(256))), (n + 5, INTS)])
# With no swizzle bits, as format.pbj writes them for a matrix
for op in (0x01, 0x03, 0x1d, 0x20, 0x21, 0x22, 0x3b):
	add('sweep.op%02x.none' % op, base + '%02x' % op + '0200' + '00' + '0400' + '00' + '00', [(n + 2, FLOATS), (n + 3, list(range(256))), (n + 5, INTS)])
# Each first byte that an instruction can have
add('sweep.first', base + '00' + '0200f3' + '04001b00', [(n, list(range(256)))])
# load: mask byte, kind of register
add('sweep.load', base + '32' + '0200' + '00' + '3f800000', [(n + 2, FLOATS), (n + 3, list(range(256)))])
# select: kinds of all four registers, mask byte
add('sweep.select', base + '33' + '020000' + '04001b00' + '05001b00' + '06001b00', [(n + 2, FLOATS), (n + 3, list(range(256))), (n + 5, INTS), (n + 9, FLOATS), (n + 13, FLOATS)])
# if: kind of register, swizzle
add('sweep.if', base + '34' + '000000' + '040000' + '00' + '3600000000000000', [(n + 5, FLOATS), (n + 6, list(range(256)))])
add('sweep.if.bytes', base + '34' + '000000' + '048000' + '00' + '3600000000000000', [(n + 1, [0, 1]), (n + 2, [0, 1]), (n + 3, [0, 0xf0, 1, 2, 3]), (n + 7, [0, 1])])
# parameters: type, mask, kind of register, in and out
for q in (1, 2):
	p = HEAD + 'a1%02x' % q + '01' + '0200' + '0f' + '7000' + ('' if q == 2 else DST)
	m = len(HEAD) // 2
	add('sweep.param%d' % q, p, [(m + 2, list(range(0, 20))), (m + 4, FLOATS), (m + 5, list(range(256)))])
# textures: index and channels
add('sweep.texture', HEAD + 'a300047400' + DST, [(len(HEAD) // 2 + 1, [0, 1, 2, 15, 16, 17, 31, 32, 255]), (len(HEAD) // 2 + 2, list(range(0, 10)) + [255])])
# register numbers
for op in (0x1d, 0x20):
	add('sweep.register%02x' % op, base + '%02x' % op + '0200' + ('f3' if op == 0x1d else '0c') + '0400' + '1b' + '00', [(n + 1, [0, 1, 31, 32, 63, 64, 127, 128, 254, 255]), (n + 2, [0, 1, 2, 4, 8, 15, 16, 32, 64, 127]), (n + 4, [0, 255]), (n + 5, [0, 1, 127])])
json.dump(cases, open(sys.argv[1], 'w'), indent=0)
print(len(cases), 'cases')
