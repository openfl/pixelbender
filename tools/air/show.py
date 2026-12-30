"""Shows answers in words: python show.py <cases.json> <answers.json> <pattern> [columns]"""
import json, re, struct, sys


def f32(h): return struct.unpack('>f', bytes.fromhex(h))[0]


def word(h):
	v = f32(h)
	if v != v: return 'nan' if h == '7fc00000' else 'nan:' + h
	return repr(float('%.9g' % v)) if v != 0 else ('-0' if h[0] == '8' else '0')


def words(h, n=8): return [word(h[i:i + 8]) for i in range(0, len(h), 8)]


if __name__ == '__main__':
	cases = {c['id']: c for c in json.load(open(sys.argv[1], encoding='utf-8'))}
	for i, a in json.load(open(sys.argv[2], encoding='utf-8')).items():
		if not re.search(sys.argv[3], i): continue
		s = a['says']
		if 'out' in s:
			t = cases[i].get('target')
			w = [s['out'][k:k + 8] for k in range(0, len(s['out']), 8)] if t == 'bitmap' else [repr(struct.unpack('>d', bytes.fromhex(s['out'][k:k + 16]))[0]) for k in range(0, len(s['out']), 16)] if t == 'vector' else words(s['out'])
			print(i, ' '.join(w))
		if 'error' in s: print(i, s['error']['where'], s['error']['message'])
		if 'data' in s and len(sys.argv) > 4: print('   ', json.dumps(s['data']))
