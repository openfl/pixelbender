"""Puts cases to Adobe's player (AIR 32) and keeps the answers: python -B ask.py <cases.json> <answers.json>

Only cases that have no answer yet are asked, so the same question is never put twice. An answer belongs to the whole
case, by a hash of it. Set in the environment:

AIR_SDK  Adobe's AIR SDK 32 with its compiler, which also needs Java
ONDESK   a script of Python that starts a program where nobody sees its window: ondesk.py <program> <arguments>. Without
         it an error box of the player would come up on the desktop."""
import hashlib, json, os, shutil, subprocess, sys, tempfile, threading

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
AIR = os.environ.get('AIR_SDK')
DESK = os.environ.get('ONDESK')
LOW = subprocess.BELOW_NORMAL_PRIORITY_CLASS


def key(case):
	return hashlib.sha256(json.dumps({k: v for k, v in case.items() if k not in ('id', 'note')}, sort_keys=True).encode()).hexdigest()[:16]


def program():
	"""Compiles Ask.as once, into build/"""
	out = HERE + '/../../build/air'
	stamp = hashlib.sha256(open(HERE + '/Ask.as', 'rb').read()).hexdigest()
	os.makedirs(out, exist_ok=True)
	if os.path.exists(out + '/stamp') and open(out + '/stamp').read() == stamp: return out
	shutil.copy(HERE + '/Ask.as', out)
	line = ['java', '-classpath', AIR + '/lib/compiler.jar', 'com.adobe.flash.compiler.clients.ASC', '-le', AIR + '/frameworks/libs/air/airglobal.swc', '-swf', 'Ask,100,100,30', '-outdir', '.', 'Ask.as']
	p = subprocess.run(line, cwd=out, capture_output=True, text=True, creationflags=LOW)
	if not os.path.exists(out + '/Ask.swf') or 'error' in (p.stdout + p.stderr).lower(): sys.exit('did not compile:\n' + p.stdout + p.stderr)
	# ASC writes an old version number, with which the player acts as it did then
	swf = bytearray(open(out + '/Ask.swf', 'rb').read()); swf[3] = 43
	open(out + '/Ask.swf', 'wb').write(swf)
	open(out + '/stamp', 'w').write(stamp)
	return out


def play(cases, seconds):
	made = program()
	d = tempfile.mkdtemp(prefix='pbair').replace('\\', '/')
	try:
		shutil.copy(made + '/Ask.swf', d)
		json.dump(cases, open(d + '/cases.json', 'w'))
		open(d + '/app.xml', 'w').write('<?xml version="1.0" encoding="utf-8"?>\n<application xmlns="http://ns.adobe.com/air/application/32.0"><id>pixelbender.ask.p%d</id><filename>ask</filename><versionNumber>1.0.0</versionNumber><supportedProfiles>extendedDesktop desktop</supportedProfiles><initialWindow><content>Ask.swf</content><visible>false</visible><renderMode>cpu</renderMode></initialWindow></application>\n' % os.getpid())
		line = ([sys.executable, '-I', DESK] if DESK else []) + [AIR + '/bin/adl.exe', d + '/app.xml', d, '--', d + '/cases.json', d + '/answers.txt']
		q = subprocess.Popen(line, cwd=d, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, creationflags=LOW)
		try: said = q.communicate(timeout=seconds)[0]
		except subprocess.TimeoutExpired:
			subprocess.run(['taskkill', '/T', '/F', '/PID', str(q.pid)], capture_output=True)
			said = q.communicate()[0]
			print('the player was ended after %d seconds' % seconds)
		said = [l for l in said.decode('utf-8', 'replace').splitlines() if l]
		got = [json.loads(l) for l in open(d + '/answers.txt', encoding='utf-8') if l.endswith('\n')] if os.path.exists(d + '/answers.txt') else []
		got = {g['id']: g['says'] for g in got}
		if not said or said[-1] != 'END':
			# The last one it named has no answer: that program ended the player
			last = [l[5:] for l in said if l.startswith('CASE ')][-1:]
			print('the player did not come to its end:', said[-2:])
			if last and last[0] not in got: got[last[0]] = {'died': True}
		return got
	finally: shutil.rmtree(d, ignore_errors=True)


def main():
	cases, path = json.load(open(sys.argv[1], encoding='utf-8')), sys.argv[2]
	kept = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
	names = [c['id'] for c in cases]
	if len(set(names)) != len(names): sys.exit('two cases have one name: %s' % sorted({n for n in names if names.count(n) > 1})[:5])
	new = [c for c in cases if kept.get(c['id'], {}).get('key') != key(c)]
	print(len(cases), 'cases,', len(new), 'to ask')
	if new and not AIR: sys.exit('AIR_SDK has to say where the AIR SDK is')
	if new:
		left = new
		for _ in range(int(os.environ.get('DEATHS', '20'))):
			got = play(left, int(os.environ.get('SECONDS_ON_AIR', '300')))
			for c in left:
				if c['id'] in got: kept[c['id']] = {'key': key(c), 'says': got[c['id']]}
			left = [c for c in left if c['id'] not in got]
			if not left or not got: break
		print(len(new) - len(left), 'answers')
	kept = {n: kept[n] for n in names if n in kept}
	with open(path, 'w', encoding='utf-8', newline='\n') as f:
		f.write('{\n' + ',\n'.join(json.dumps(n) + ': ' + json.dumps(kept[n], sort_keys=True, ensure_ascii=False) for n in kept) + '\n}\n')
	return 0 if len(kept) == len(names) else 1


if __name__ == '__main__': sys.exit(main())
