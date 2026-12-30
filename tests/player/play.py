"""Plays cases on OpenFL with this library and keeps what it gives, for compare.py.

python play.py <neko | windows | web1 | web2> <cases.json> <answers.jsonl> [names that they begin with, with commas]

The program has to be there: haxelib run lime build neko (or windows, or html5), in this folder. web1 is WebGL 1, web2 is
WebGL 2, both in Chrome without a window. Set in the environment, if need be:

CHROME   Chrome's program
MESA     a folder with the DLLs of Mesa's software driver, for a desktop without a graphics card
ONDESK   a script of Python that starts a program where nobody sees its window: ondesk.py <program> <arguments>"""
import html, json, os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
ROOT = os.path.abspath(HERE + '/../..').replace('\\', '/')
CHROME = os.environ.get('CHROME', 'C:/Program Files/Google/Chrome/Application/chrome.exe')
MESA = os.environ.get('MESA')
ONDESK = os.environ.get('ONDESK')
SECONDS = int(os.environ.get('SECONDS', 600))
AT_ONCE = 1000
LOW = getattr(subprocess, 'BELOW_NORMAL_PRIORITY_CLASS', 0)


def desktop(target, cases, out):
	folder = ROOT + '/build/player/%s/bin' % target
	for name in os.listdir(MESA) if MESA else []:
		if name.endswith('.dll') and not os.path.exists(folder + '/' + name): shutil.copy(MESA + '/' + name, folder)
	few = ROOT + '/build/playing.json'
	json.dump(cases, open(few, 'w'))
	settings = {k: v for k, v in os.environ.items() if k != 'SDL_VIDEODRIVER'}
	settings.update(CASES=few, ANSWERS=os.path.abspath(out))
	if MESA: settings.update(GALLIUM_DRIVER='llvmpipe', LP_NUM_THREADS='2')
	hidden = [sys.executable, '-I', ONDESK] if ONDESK else []
	run = subprocess.run(hidden + [os.path.abspath(folder + '/Player.exe')], cwd=folder, env=settings, timeout=SECONDS, creationflags=LOW)
	return run.returncode


def web(version, cases, out):
	folder = ROOT + '/build/player/html5/bin'
	page = open(folder + '/index.html', encoding='utf-8').read()
	# OpenFL takes WebGL 2 where it is there
	hide = 'var LOWER = %d, get = HTMLCanvasElement.prototype.getContext; HTMLCanvasElement.prototype.getContext = function(kind, options) { if (kind == "webgl2" && LOWER) return null; if (/webgl/.test(kind)) document.title = kind; return get.call(this, kind, options); };' % (version == 1)
	with open(out, 'w', encoding='utf-8') as answers:
		for at in range(0, len(cases), AT_ONCE):
			open(folder + '/cases.js', 'w').write(hide + 'window.CASES = ' + json.dumps(cases[at:at + AT_ONCE]) + ';')
			script = '<script type="text/javascript" src="./Player.js">'
			assert script in page
			open(folder + '/play.html', 'w', encoding='utf-8').write(page.replace(script, '<script src="cases.js"></script>' + script))
			run = subprocess.run([CHROME, '--headless', '--disable-gpu', '--no-first-run', '--user-data-dir=' + os.path.abspath(ROOT + '/build/chrome'), '--allow-file-access-from-files',
				'--virtual-time-budget=600000', '--dump-dom', 'file:///' + folder + '/play.html'], capture_output=True, timeout=SECONDS, creationflags=LOW)
			text = html.unescape(run.stdout.decode('utf-8', 'replace').replace('\r\n', '\n'))
			found = re.search(r'(?s)ANSWERS\n(.*?)\nEND', text)
			if not found: print('no answers from', at, text[:300]); return 1
			kind = re.search('<title>(.*?)</title>', text)[1]
			if (kind == 'webgl2') != (version == 2): print('it drew with', kind); return 1
			answers.write(found[1] + '\n')
	return 0


if __name__ == '__main__':
	way, cases, out = sys.argv[1:4]
	names = tuple(sys.argv[4].split(',')) if len(sys.argv) > 4 else ('',)
	# Those that only load are for tests/reader
	cases = [c for c in json.load(open(cases, encoding='utf-8')) if c['id'].startswith(names) and 'sweep' not in c and 'damaged' not in c]
	sys.exit(web(int(way[3]), cases, out) if way.startswith('web') else desktop(way, cases, out))
