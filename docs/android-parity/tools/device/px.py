#!/usr/bin/env python3
"""Drive the Pixel over adb. Usage: px.py <cmd> [args]...  (several cmds separated by ' ; ')
cmds: ui | tap TEXT | xy X Y | shot NAME | back | swipe up|down | wait S | type TEXT | fatal"""
import os, re, subprocess, sys, time
ADB = os.path.expanduser('~/Library/Android/sdk/platform-tools/adb')
S = os.environ.get('PX_SERIAL', '64141JEBF06808')
D = os.path.dirname(os.path.abspath(__file__))

def adb(*a, **kw):
    return subprocess.run([ADB, '-s', S, *a], capture_output=True, **kw)

def nodes():
    for _ in range(4):
        adb('shell', 'rm -f /data/local/tmp/ui.xml; uiautomator dump /data/local/tmp/ui.xml')
        x = adb('exec-out', 'cat /data/local/tmp/ui.xml').stdout.decode('utf-8', 'replace')
        if '<hierarchy' in x: break
        time.sleep(1)
    out = []
    for m in re.finditer(r'<node [^>]*>', x):
        n = m.group(0)
        t = (re.search(r' text="([^"]*)"', n) or [None, ''])[1]
        d = (re.search(r'content-desc="([^"]*)"', n) or [None, ''])[1]
        b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n)
        lab = t or d
        if lab and b:
            x1, y1, x2, y2 = map(int, b.groups())
            out.append((lab, (x1 + x2) // 2, (y1 + y2) // 2))
    return out

def run(cmd):
    p = cmd.split(None, 1); c = p[0]; a = p[1] if len(p) > 1 else ''
    if c == 'ui':
        print(' | '.join(f'{t[:40]}@{x},{y}' for t, x, y in nodes()))
    elif c == 'tap':
        ns = nodes()
        hit = [n for n in ns if n[0] == a] or [n for n in ns if a.lower() in n[0].lower()]
        if not hit: print(f'!! no "{a}"'); return False
        adb('shell', 'input', 'tap', str(hit[0][1]), str(hit[0][2])); time.sleep(1.5)
        print(f'tapped {hit[0][0][:30]}@{hit[0][1]},{hit[0][2]}')
    elif c == 'xy':
        adb('shell', 'input', 'tap', *a.split()); time.sleep(1.5)
    elif c == 'shot':
        open(f'{D}/{a}.png', 'wb').write(adb('exec-out', 'screencap', '-p').stdout); print(f'{D}/{a}.png')
    elif c == 'back':
        adb('shell', 'input', 'keyevent', '4'); time.sleep(1.2)
    elif c == 'swipe':
        y1, y2 = (1800, 700) if a == 'up' else (700, 1800)
        adb('shell', 'input', 'swipe', '540', str(y1), '540', str(y2), '300'); time.sleep(1)
    elif c == 'wait':
        time.sleep(float(a))
    elif c == 'type':
        adb('shell', 'input', 'text', a.replace(' ', '%s')); time.sleep(0.8)
    elif c == 'fatal':
        l = adb('logcat', '-d').stdout.decode('utf-8', 'replace').splitlines()
        bad = [x for x in l if 'FATAL' in x or ('E AndroidRuntime' in x) or ' F libc' in x or ' F DEBUG' in x]
        print('\n'.join(bad[-15:]) or 'no fatal'); print('pid', adb('shell', 'pidof', 'com.kessenma.diekartei').stdout.decode().strip() or 'NOT RUNNING')
    return True

for cmd in ' '.join(sys.argv[1:]).split(' ; '):
    if cmd.strip():
        if run(cmd.strip()) is False: break
