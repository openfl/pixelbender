"""Plays Ruffle's tests of Pixel Bender on OpenFL with this library, in Chrome.

python ruffle.py <Ruffle's tests/tests/swfs/avm2> [1 or 2, the version of WebGL] [parts of names]

It reads their scripts, their data and what they expect, and nothing else of Ruffle.
The program has to be there: haxelib run lime build html5, in this folder."""
import base64, difflib, glob, html, io, json, os, re, struct, subprocess, sys, zlib

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
ROOT = HERE + '/../..'
BIN = ROOT + '/build/ruffle/html5/bin'
CHROME = os.environ.get('CHROME', 'C:/Program Files/Google/Chrome/Application/chrome.exe')
CLASSES = 'Bitmap BitmapData ByteArray Matrix MovieClip Point Rectangle Shader ShaderData ShaderFilter ShaderInput ShaderJob ShaderParameter Sprite URLLoader URLRequest'.split()

# These set the stage's scaleMode in their movie, not in their script
NO_SCALE = ['pixelbender_effect_glassDisplace']

def read(path): return open(path, 'rb').read()

def convert(folder, script=None):
	"""A script of AS3 as a function of JavaScript, without its types"""
	text = script or read(folder + '/Test.as').decode('utf-8-sig').replace('\r', '')
	images = {}
	def embed(found):
		data = base64.b64encode(taken(folder + '/test.swf', found[1][6:]) if found[1].startswith('movie:') else read(folder + '/' + found[1])).decode()
		if re.search('png$|jpeg$', found[1]): images[data] = 1
		return 'var %s = embed("%s");' % (found[2], data)
	text = re.sub(r'(?m)^\s*\[SWF.*$', '', text)
	text = re.sub(r'\[Embed\(\s*source\s*=\s*"([^"]+)"[^\]]*\]\s*(?:(?:public|private|static)\s+)*(?:var|const)\s+(\w+)\s*:\s*Class;', embed, text)
	# What is said stays as it is, and so do comments
	kept = []
	def keep(found): kept.append(found[0]); return '"%d"' % (len(kept) - 1) if found[0][0] == '"' else ''
	s = re.sub(r'"(?:[^"\\\n]|\\.)*"|//[^\n]*', keep, text)
	s = re.sub(r'(?m)^\s*import .*$', '', s)
	s = re.sub(r'\b(public|private|static|override)\s+', '', s)
	s = re.sub(r'\bconst\b', 'var', s)
	s = s.replace('Object.prototype.toString.call(', 'describe(')
	s = re.sub(r'\bsuper\(\);', '', s)
	s = re.sub(r'\bVector\.<\w+>\s*\(', 'VectorNumber(', s)
	s = re.sub(r'\bfor each\s*\(var (\w+)(?:\s*:\s*\w+)? in ([^)]*)\)', r'for (var \1 of each(\2))', s)
	s = re.sub(r'\bfor\s*\(var (\w+)(?:\s*:\s*\w+)? in ([^)]*)\)', r'for (var \1 of names(\2))', s)
	s = re.sub(r'\b(\w+) is (\w+)\b', r'is(\1, \2)', s)
	s = re.sub(r' as ByteArray\b', '', s)
	s = re.sub(r'\bvar (\w+)\s*:\s*(u?int)\s*=\s*([^;]+);', r'var \1 = \2(\3);', s)
	s = re.sub(r'\bvar (\w+)\s*:\s*(?:[\w.<>]+|\*)', r'var \1', s)
	s = re.sub(r'\bcatch\s*\((\w+)(?:\s*:\s*[\w*]+)?\)\s*\{', r'catch (\1) { \1 = caught(\1);', s)
	# A value that is no Array becomes null on its way into one
	s = re.sub(r'(\bfunction \w+\([^)]*\b(\w+)\s*:\s*Array\)[^{]*\{)', r'\1 if (\2 === undefined) \2 = null;', s)
	s = re.sub(r'\b(function\b\s*\w*\s*\()([^)]*)\)(\s*:\s*[\w.<>*]+)?', lambda f: f[1] + re.sub(r'(\w+)\s*:\s*(?:[\w.<>]+|\*)', r'\1', f[2]) + ')', s)
	s = re.sub(r'\b(new|,) (%s)\b' % '|'.join(CLASSES), r'\1 AS_\2', s)
	s = re.sub(r'^\s*package\s*\{', '', s)
	s = re.sub(r'\bclass Test( extends \w+)?\s*\{', '', s, count=1)
	s = re.sub(r'\}\s*\}\s*$', '', s)
	text = re.sub(r'"(\d+)"', lambda f: kept[int(f[1])], s)
	return 'function TEST(root) { var Event = AS_Event, addChild = root.addChild, stage = root.stage;\n%s\nTest(root); }' % text, list(images)

def unpacked(path):
	b = read(path)
	return b[:8] + zlib.decompress(b[8:]) if b[:3] == b'CWS' else b

def taken(path, what):
	"""The picture or the data that is in a movie"""
	b = unpacked(path)
	at = b.index(b'\xff\xd8\xff\xe0' if what == 'jpeg' else b'\xa5\x01\0\0\0')
	return b[at:at + struct.unpack('<I', b[at - 4:at])[0]] if what == 'jpeg' else b[at:at + 608]

def movie(path):
	"""The size and the color of a movie's stage"""
	b = unpacked(path)
	n = b[8] >> 3
	bits = ''.join('{:08b}'.format(x) for x in b[8:28])
	r = [int(bits[5 + i * n:5 + (i + 1) * n], 2) for i in range(4)]
	at, color = 8 + (5 + 4 * n + 7) // 8 + 4, 'ffffff'
	while at < len(b) - 2:
		tag = struct.unpack('<H', b[at:at + 2])[0]; at += 2; size = tag & 63
		if size == 63: size = struct.unpack('<I', b[at:at + 4])[0]; at += 4
		if tag >> 6 == 9: color = b[at:at + 3].hex(); break
		at += size
	return (r[1] - r[0]) // 20, (r[3] - r[2]) // 20, color

def pixels(data):
	"""The pixels of a PNG file, as rows of (red, green, blue)"""
	at, packed, table = 8, b'', None
	while at < len(data):
		size, kind = struct.unpack('>I4s', data[at:at + 8]); body = data[at + 8:at + 8 + size]; at += size + 12
		if kind == b'IHDR': width, height, depth, color = struct.unpack('>IIBB', body[:10])
		elif kind == b'PLTE': table = body
		elif kind == b'IDAT': packed += body
	n = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[color]; raw = zlib.decompress(packed); line = (width * n * depth + 7) // 8; last = bytearray(line); rows = []
	for y in range(height):
		how = raw[y * (line + 1)]; now = bytearray(raw[y * (line + 1) + 1:(y + 1) * (line + 1)])
		for x in range(line):
			a = now[x - n] if x >= n else 0; b = last[x]; c = last[x - n] if x >= n else 0
			if how == 1: now[x] = now[x] + a & 255
			elif how == 2: now[x] = now[x] + b & 255
			elif how == 3: now[x] = now[x] + (a + b >> 1) & 255
			elif how == 4:
				p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
				now[x] = now[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c) & 255
		last = now
		if depth < 8: now = [(now[x * depth // 8] >> 8 - depth - x * depth % 8 & (1 << depth) - 1) * (1 if color == 3 else 255 // ((1 << depth) - 1)) for x in range(width)]
		if color == 3: rows.append([tuple(table[v * 3:v * 3 + 3]) for v in now])
		elif n < 3: rows.append([(now[x],) * 3 for x in range(0, width * n, n)])
		else: rows.append([tuple(now[x:x + 3]) for x in range(0, line, n)])
	return rows

def play(name, folder, webgl):
	script = HERE + '/%s.as' % name
	code, images = convert(folder, open(script, encoding='utf-8').read() if os.path.exists(script) else None)
	for file in glob.glob(folder + '/*.pbj'): open(BIN + '/' + os.path.basename(file), 'wb').write(read(file))
	width, height, color = movie(folder + '/test.swf')
	expected = folder + '/output.expected.png'
	# Where Ruffle plays a movie in a larger window, all of the stage is shown, as large as it can be
	stage = width, height
	if os.path.exists(expected): width, height = struct.unpack('>II', read(expected)[16:24])
	page = open(BIN + '/index.html', encoding='utf-8').read()
	page = re.sub(r'(lime\.embed \("Play", "openfl-content", )\d+, \d+', r'\g<1>%d, %d' % (width, height), page)
	assert 'content", %d, %d' % (width, height) in page
	load = 'var waiting = %d; %s' % (len(images), ''.join('images["%s"] = new Image(); images["%s"].onload = ready; images["%s"].src = "data:image;base64,%s";' % (i, i, i, i) for i in images))
	page = page.replace('<script type="text/javascript" src="./Play.js">', '<script>var WEBGL = %d; function ready() { waiting--; }</script><script src="%s.js"></script><script type="text/javascript" src="./Play.js">' % (webgl, name))
	call = re.search(r'lime\.embed \([^;]*;', page)[0]
	page = page.replace(call, 'var later = setInterval(function() { if (waiting <= 0) { clearInterval(later); %s } }, 5);' % call)
	open(BIN + '/%s.js' % name, 'w', encoding='utf-8').write(open(HERE + '/play.js').read() + load + '\nvar STAGE = [%d, %d], COLOR = 0x%s, NO_SCALE = %d;\n' % (*stage, color, name in NO_SCALE) + code)
	open(BIN + '/%s.html' % name, 'w', encoding='utf-8').write(page)
	done = subprocess.run([CHROME, '--headless', '--disable-gpu', '--no-first-run', '--user-data-dir=' + os.path.abspath(ROOT + '/build/chrome'), '--allow-file-access-from-files',
		'--virtual-time-budget=20000', '--window-size=1400,1100', '--enable-logging=stderr', '--dump-dom', 'file:///%s/%s.html' % (os.path.abspath(BIN).replace('\\', '/'), name)], capture_output=True, timeout=120)
	console = [re.sub(r'^.*?CONSOLE:\d+\] ', '', l) for l in done.stderr.decode('utf-8', 'replace').split('\n') if 'CONSOLE' in l]
	found = re.search(r'(?s)ANSWER\n(.*?)\nEND', html.unescape(done.stdout.decode('utf-8', 'replace').replace('\r\n', '\n')))
	if not found: return dict(said='NOTHING ' + ' '.join(console[:4])[:600], picture=None)
	return json.loads(found[1])

# Where OpenFL 9.7 does something else than AIR, whatever the program is
KNOWN = [
	("a job that cannot run does nothing, where AIR throws an error", lambda a, b: re.search(r'Error: 216\d|Error #216\d|Error while starting|Sprite: ArgumentError', a or '') or re.search(r'Success, output: 0 floats|No error', b or '')),
	("EOFError has its own name", lambda a, b: a == (b or '').replace('EOFError', 'Error')),
	("a job that cannot run does nothing, where AIR throws an error", lambda a, b: a is None and b == 'Result: ffffffff'),
	("a bool is true or false, where AIR has 1 or 0", lambda a, b: re.match(r'  pBool\d?=', a or b) and a == (b or '').replace('true', '1').replace('false', '0')),
	("generateFilterRect() and applyFilter() know no ShaderFilter", lambda a, b: re.match(r'Dest rect|Unexpected pixel 0|alpha \d+, row|There may be more', a or b)),
	("index is that of the uniform", lambda a, b: re.match(r'\s*index: ', a or '')),
]

def lines(text): return [l.rstrip() for l in text.replace('\r', '').rstrip('\n').split('\n') if not re.match(r'\s+at ', l)]

if __name__ == '__main__':
	sys.stdout.reconfigure(encoding='utf-8')
	tests, args = sys.argv[1], sys.argv[2:]
	webgl = 1
	if args and args[0] in '12': webgl = int(args.pop(0))
	out = ROOT + '/build/ruffle/out'; os.makedirs(out, exist_ok=True)
	good = total = 0
	for folder in sorted(glob.glob(tests + '/pixelbender_*')):
		folder = folder.replace('\\', '/'); name = os.path.basename(folder)
		if args and not any(a in name for a in args): continue
		if not os.path.exists(folder + '/Test.as') and not os.path.exists(HERE + '/%s.as' % name): print('%-46s has no script' % name); continue
		answer = play(name, folder, webgl); total += 1
		want, got = lines(read(folder + '/output.txt').decode('utf-8')), lines(answer['said'])
		open(out + '/%s.txt' % name, 'w', encoding='utf-8').write(answer['said'])
		wrong = []
		# Line by line, where as many are there
		if len(want) == len(got): wrong = [(i, a, b) for i, (a, b) in enumerate(zip(want, got)) if a != b]
		for what, a, b, c, d in [] if len(want) == len(got) else difflib.SequenceMatcher(None, want, got, False).get_opcodes():
			if what != 'equal': wrong += [(a + i, want[a + i] if a + i < b else None, got[c + i] if c + i < d else None) for i in range(max(b - a, d - c))]
		text = 'text %d of %d lines' % (len(want) - sum(a is not None for i, a, b in wrong), len(want)); picture = ''; fine = not wrong
		if answer['picture'] and os.path.exists(folder + '/output.expected.png'):
			drawn = base64.b64decode(answer['picture'].split(',')[1]); open(out + '/%s.png' % name, 'wb').write(drawn)
			toml = open(folder + '/test.toml', encoding='utf-8').read()
			tolerance, outliers = (int((re.search(r'(?m)^%s = (\d+)' % word, toml) or [0, 0])[1]) for word in ('tolerance', 'max_outliers'))
			theirs, ours = pixels(read(folder + '/output.expected.png')), pixels(drawn)
			if len(theirs) != len(ours) or len(theirs[0]) != len(ours[0]): picture = 'picture of another size'; fine = False
			else:
				off = [max(abs(a - b) for a, b in zip(p, q)) for r, s in zip(theirs, ours) for p, q in zip(r, s)]
				beyond = sum(o > tolerance for o in off)
				picture = 'picture %d of %d pixels off by more than %d (%d may be), most %d' % (beyond, len(off), tolerance, outliers, max(off)); fine = fine and beyond <= outliers
		good += fine
		reasons = {}
		for i, a, b in wrong:
			why = next((why for why, test in KNOWN if test(a, b)), None)
			reasons[why] = reasons.get(why, 0) + 1
		print('%-46s %s  %s  %s' % (name, 'passes' if fine else 'FAILS ', text, picture))
		for why, count in reasons.items():
			if why: print('    %d lines: %s' % (count, why))
		for i, a, b in [w for w in wrong if not any(test(w[1], w[2]) for why, test in KNOWN)][:int(os.environ.get('SHOW', 3))]: print('    line %d: want %r\n             got %r' % (i + 1, a and a[:150], b and b[:300]))
	print('%d of %d pass, WebGL %d' % (good, total, webgl))
