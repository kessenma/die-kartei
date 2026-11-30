#!/usr/bin/env python3
"""Swap the drawn symbolsets into an existing Die Kartei debug APK (visual spike only).

    patch_apk.py <base.apk> <symbolset dir without prefix> <out.apk>

Copies every entry, replacing assets/.../Symbols/<name>.symbolset/<name>.svg for each symbolset in
the dir; keeps each entry's compression (resources.arsc must stay stored). Then zipalign + debug
signing, so `adb install -r` keeps the app's data.
"""
import subprocess
import sys
import zipfile
from pathlib import Path

base, symdir, out = map(Path, sys.argv[1:4])
PREFIX = "assets/die/kartei/Resources/Module.xcassets/Symbols/"
repl = {}
for d in symdir.glob("*.symbolset"):
    name = d.name[: -len(".symbolset")]
    repl[f"{PREFIX}{d.name}/{name}.svg"] = (d / f"{name}.svg").read_bytes()

tmp = out.with_suffix(".unsigned.apk")
hit = 0
with zipfile.ZipFile(base) as zin, zipfile.ZipFile(tmp, "w") as zout:
    for info in zin.infolist():
        if info.filename.startswith("META-INF/") and info.filename.endswith((".SF", ".RSA", ".MF")):
            continue
        data = repl.get(info.filename)
        if data is not None:
            hit += 1
        else:
            data = zin.read(info.filename)
        zi = zipfile.ZipInfo(info.filename, date_time=info.date_time)
        zi.compress_type = info.compress_type
        zi.external_attr = info.external_attr
        zout.writestr(zi, data)
print(f"replaced {hit}/{len(repl)} symbol files")
bt = sorted((Path.home() / "Library/Android/sdk/build-tools").iterdir())[-1]
aligned = out.with_suffix(".aligned.apk")
subprocess.run([str(bt / "zipalign"), "-f", "-p", "4", str(tmp), str(aligned)], check=True)
subprocess.run([str(bt / "apksigner"), "sign", "--ks", str(Path.home() / ".android/debug.keystore"),
                "--ks-pass", "pass:android", "--ks-key-alias", "androiddebugkey", "--key-pass", "pass:android",
                "--out", str(out), str(aligned)], check=True)
tmp.unlink(); aligned.unlink()
print("signed", out)
