"""Compares what the library gave with what AIR 32 did. Usage: compare.py <cases.json> <ours.jsonl> [-v regex] [-n count]
For each group: how many numbers, how many are the same to the last bit, and the largest difference of the others, as a
part of the number (relative) and as it is (absolute)."""
import json, math, re, struct, sys, os
here = os.path.dirname(os.path.abspath(__file__))
cases = {c['id']: c for c in json.load(open(sys.argv[1]))}
air = json.load(open(os.path.join(here, '../../answers/running.json')))
ours = {}
for line in open(sys.argv[2], encoding='utf-8', errors='replace'):
	line = line.strip()
	if line.startswith('{'):
		one = json.loads(line); ours[one['id']] = one['says']
show = re.compile(sys.argv[sys.argv.index('-v') + 1]) if '-v' in sys.argv else None
most = int(sys.argv[sys.argv.index('-n') + 1]) if '-n' in sys.argv else 12
# What is allowed: relative or absolute, whichever is larger. See README.md, "How exact it is".
LIMIT = float(os.environ.get('LIMIT', '1e-6'))

def numbers(case, text):
	if case.get('target') == 'vector': return struct.unpack('>%dd' % (len(text) // 16), bytes.fromhex(text))
	return struct.unpack('>%df' % (len(text) // 8), bytes.fromhex(text))
def group(name):
	parts = name.split('.')
	return '.'.join(parts[:2]) if parts[0] in ('one', 'two', 'int', 'logic', 'matrix', 'own', 'shape', 'flow', 'drawn', 'shown', 'ends', 'sample') else parts[0]
def far(a, b):
	if a == b or (a != a and b != b): return 0, 0
	if a != a or b != b or math.isinf(a) or math.isinf(b): return math.inf, math.inf
	return abs(a - b) / max(abs(a), abs(b)), abs(a - b)
def plain(value):
	"""What Shader.data shows, without what is OpenFL's own way to say it: names of classes, and places in OpenGL."""
	if value is None or value['type'] == 'null': return None
	if value['type'] == 'Array': return [plain(v) for v in value['value']]
	if 'fields' in value:
		if value['type'].endswith('ShaderData') and not value['fields']: return None
		all = {k: plain(v) for k, v in value['fields'].items()}
		for k, v in value.get('own', {}).items():
			if k == 'value': all['own.value'] = plain(v)
			elif k in ('channels', 'width', 'height'): all['own.' + k] = v
		return all
	if value['type'] in ('int', 'Number', 'uint'): return float('%.6g' % float(value['value'].replace('Infinity', 'inf').replace('NaN', 'nan')))
	return value['value']
def shown(says):
	if 'set' in says: return [[plain(one.get('data')), one.get('error', {}).get('id'), one.get('same')] for one in says['set']]
	return plain(says['data']) if 'data' in says else 'nothing'
def limit(name):
	if re.search(r'Sin|Cos|Tan', name) and not re.search(r'ASin|ACos|ATan', name): return 1e-4 if 'Tan' in name else 3e-5
	return 1e-5 if re.search(r'Exp|Pow|Log', name) else LIMIT
def excuse(name, theirs, given, pixel):
	"""What OpenGL leaves to the driver, so that no program can count on it."""
	if any(0 < abs(v) < 1.1754943508222875e-38 for v in pixel + [theirs]): return 'numbers below 1.2e-38 are 0'
	if any(v != v for v in pixel + [theirs]): return 'NaN'
	if re.search(r'Pow|DotProduct', name) and any(math.isinf(v) for v in given + [theirs]): return 'infinity in pow and dot'
	if re.search(r'Sin|Cos|Tan', name) and any(abs(v) > 1e4 for v in given + [theirs]): return 'sin, cos and tan beyond 10,000'
	if 'Mod' in name and (abs(given[0] / given[1]) > 16777216 or abs(given[1]) > 1e34): return 'mod with a quotient beyond 16,777,216'
	if 'Mod' in name and abs(abs(theirs) - abs(given[1])) < 2e-6 * abs(given[0]): return 'mod where the divisor goes a whole number of times, but for a hair'
# Where OpenFL does something else than AIR, whatever the program is
KNOWN = [
	(r'^param\..*\.other|^param\..*\.value\.(NaN|true|false|3)$', 'values of another type, which AIR refuses to run'),
	(r'^param\.0[8d]\.(value|bits)', 'an int beyond 32 bits'),
	(r'^param\.(0f|10)\.default$', 'a bool that is neither 0 nor 1 by default'),
	(r'^param\.(0[d-f]|10)\.(given|short|long|mask|value)', 'a bool that is neither 0 nor 1, which is 1 in C++'),
	(r'^drawn\.fill\..*matrix\.(zero|flat)', 'a fill whose matrix has no inverse, where AIR gives the place in the whole target'),
	(r'^drawn\.fill\.matrix\.(slanted|leaning)\.SampleNearest', 'a picture on a slant, which AIR reads 1/8 of a pixel further left'),
	(r'^drawn\.blend\.place', '_OutCoord in a blend mode, which is always 0.5 in AIR'),
	(r'^shown\.between', 'an object between pixels, which AIR moves to the next pixel'),
]
excused = {}
data = [0, 0]
groups, wrong = {}, []
for name, case in cases.items():
	if name not in ours: continue
	a, b = air[name]['says'], ours[name]
	g = groups.setdefault(group(name), dict(cases=0, numbers=0, same=0, rel=0, abs=0, bad=0, said=0))
	g['cases'] += 1
	if shown(a) != 'nothing':
		data[0] += 1
		if shown(a) == shown(b): data[1] += 1
		else: wrong.append((name + '.data', 'data\n    AIR  %s\n    here %s' % (shown(a), shown(b))))
	if a.get('died') or 'set' in a: continue
	ea, eb = a.get('error'), b.get('error')
	if ea or eb:
		# A job that Flash refuses to start does nothing in OpenFL
		if ea and ea['where'] == 'start' and not eb and not b.get('out', '').strip('0'): continue
		if ea and eb and ea['where'] == eb['where'] == 'load' and ea['id'] == eb['id']: continue
		g['said'] += 1; wrong.append((name, 'AIR %s, here %s' % (ea and (ea['where'], ea['id']), eb and (eb['where'], eb['message'][:90])))); continue
	if 'out' not in a: continue
	if case.get('target') == 'bitmap' or case.get('way'):
		x, y = bytes.fromhex(a['out']), bytes.fromhex(b['out'])
		# AIR's filters leave an alpha in a bitmap that has none, over the same colors. OpenFL keeps it opaque.
		if (case.get('behind') or {}).get('transparent') is False: x = bytes(255 if i % 4 == 0 else v for i, v in enumerate(x))
		# Colors are kept multiplied by their alpha, so that is what is compared
		def kept(pixels): return [v if i % 4 == 0 else v * pixels[i - i % 4] / 255 for i, v in enumerate(pixels)]
		off = max([abs(i - j) for i, j in zip(kept(x), kept(y))] + [0 if len(x) == len(y) else 999])
		g['numbers'] += len(x); g['same'] += sum(i == j for i, j in zip(x, y)); g['abs'] = max(g['abs'], off)
		if off > 2: g['bad'] += 1; wrong.append((name, 'by %.1f\n    AIR  %s\n    here %s' % (off, ' '.join(re.findall('.{8}', a['out'])), ' '.join(re.findall('.{8}', b['out'])))))
		continue
	x, y = numbers(case, a['out']), numbers(case, b.get('out', ''))
	if len(x) != len(y): g['bad'] += 1; wrong.append((name, 'AIR gives %d numbers, here %d' % (len(x), len(y)))); continue
	bad = []
	given = [numbers({}, case['inputs'][n]['data']) for n in case.get('inputs', {}) if case['inputs'][n].get('kind') in ('bytes', None)]
	for i, (p, q) in enumerate(zip(x, y)):
		g['numbers'] += 1
		rel, diff = far(p, q)
		if rel == 0: g['same'] += 1; continue
		if min(rel, diff) > limit(name):
			if diff <= 1.01 / 255 and any(n.get('kind') == 'bitmap' for n in case.get('inputs', {}).values()):
				excused['a bitmap, by one of 255'] = excused.get('a bitmap, by one of 255', 0) + 1; continue
			why = excuse(name, p, [n[i] for n in given if i < len(n)], [v for n in given for v in n[i - i % 4:i - i % 4 + 4]])
			if why: excused[why] = excused.get(why, 0) + 1; continue
			bad.append((i, p, q))
		if rel < math.inf: g['rel'] = max(g['rel'], rel) if diff > 1e-30 else g['rel']; g['abs'] = max(g['abs'], diff)
	if bad:
		g['bad'] += len(bad)
		wrong.append((name, '%d of %d: ' % (len(bad), len(x)) + '; '.join('[%d] AIR %.9g here %.9g' % z for z in bad[:6])))
known = {}
for name, text in list(wrong):
	for pattern, why in KNOWN:
		if re.search(pattern, name) and not name.endswith('.data'):
			g = groups[group(name)]
			known[why] = known.get(why, 0) + 1
			g['known'] = g.get('known', 0) + 1
			g['bad'], g['said'] = 0 if g['known'] == sum(1 for n, t in wrong if not n.endswith('.data') and group(n) == group(name)) else g['bad'], 0
			break
if not show:
	print('%-28s %5s %7s %7s %9s %9s %5s %5s' % ('', 'cases', 'numbers', 'same', 'relative', 'absolute', 'bad', 'said'))
	for name, g in groups.items(): print('%-28s %5d %7d %7d %9.2g %9.2g %5d %5d' % (name, g['cases'], g['numbers'], g['same'], g['rel'], g['abs'], g['bad'], g['said']))
	print('Shader.data: %d cases, %d the same' % tuple(data))
	for why, count in known.items(): print('as OpenFL does it: %d cases, %s' % (count, why))
	for why, count in excused.items(): print('left to the driver: %d, %s' % (count, why))
	print('missing', sum(1 for n, c in cases.items() if n not in ours and 'sweep' not in c and 'damaged' not in c))
n = 0
for name, text in wrong:
	if show and show.search(name):
		n += 1
		if n <= most: print(name, text)
