#!/usr/bin/env python3
"""Every node TalkBack can reach on the current screen: text, content-desc, clickable, bounds.
Lines whose spoken words look like an SF Symbol name (a.b or a.b.c, lowercase) are marked !!.
Usage: a11y_dump.py [serial]"""
import os, re, subprocess, sys
ADB = os.path.expanduser('~/Library/Android/sdk/platform-tools/adb')
S = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('PX_SERIAL', '64141JEBF06808')
subprocess.run([ADB, '-s', S, 'shell', 'uiautomator dump /data/local/tmp/a11y.xml'], capture_output=True)
x = subprocess.run([ADB, '-s', S, 'exec-out', 'cat /data/local/tmp/a11y.xml'], capture_output=True).stdout.decode('utf-8', 'replace')
SF = re.compile(r'^[a-z0-9]+(\.[a-z0-9]+)+$')
VERSION = re.compile(r'^[0-9.]+$')  # "0.0.1" is a version number, not a symbol
bad = 0
for m in re.finditer(r'<node [^>]*>', x):
    n = m.group(0)
    t = (re.search(r' text="([^"]*)"', n) or [None, ''])[1]
    d = (re.search(r'content-desc="([^"]*)"', n) or [None, ''])[1]
    if not (t or d):
        continue
    c = 'click' if 'clickable="true"' in n else ''
    b = (re.search(r'bounds="([^"]*)"', n) or [None, ''])[1]
    flag = '!!' if any(SF.match(w.strip()) and not VERSION.match(w.strip()) for w in (t, d) if w) else '  '
    bad += flag == '!!'
    print(f'{flag} text={t[:40]!r} desc={d[:40]!r} {c} {b}')
print(f'{bad} symbol names spoken')
