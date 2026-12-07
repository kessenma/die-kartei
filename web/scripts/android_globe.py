#!/usr/bin/env python3
"""Data for the dotted globe in the Android port post (/research/swift-on-android/).

Writes web/public/assets/data/android-globe.json: land dots on a Fibonacci sphere, each with
its country's Android share of mobile page views (StatCounter Global Stats, one month).

    python3 web/scripts/android_globe.py              # fetch StatCounter, then build
    python3 web/scripts/android_globe.py --offline    # rebuild from the saved shares

Inputs:
  - Natural Earth 1:110m countries (public domain), downloaded to a scratch dir.
  - StatCounter's CSV export, one request per country, saved as src/data/android_globe_shares.json
    (the post reads its numbers from there) so the figure can be rebuilt without the network.

Output: {"month", "n", "dots": [[index, share], ...]}. `index` is the dot's place on an
n-point Fibonacci sphere (the page rebuilds lat/lon from it); `share` is Android's percent,
rounded, or -1 for land without data.
"""
import csv
import io
import json
import math
import os
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
SHARES = os.path.join(HERE, "..", "src", "data", "android_globe_shares.json")
OUT = os.path.join(HERE, "..", "public", "assets", "data", "android-globe.json")
NE_URL = ("https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/"
          "ne_110m_admin_0_countries.geojson")
SCRATCH = os.environ.get("TMPDIR", "/tmp")
MONTH = "2026-11"
N = 16000  # points on the whole sphere; about 29 % land on


def load_countries():
    path = os.path.join(SCRATCH, "ne_110m_admin_0_countries.geojson")
    if not os.path.exists(path):
        urllib.request.urlretrieve(NE_URL, path)
    with open(path) as f:
        return json.load(f)["features"]


def fetch_shares(codes):
    ym = MONTH.replace("-", "")
    shares = {}
    for c in codes:
        url = ("https://gs.statcounter.com/chart.php?device=Mobile&device_hidden=mobile"
               f"&statType_hidden=os_combined&region_hidden={c}&granularity=monthly"
               f"&statType=Operating%20System&region=x&fromInt={ym}&toInt={ym}"
               f"&fromMonthYear={MONTH}&toMonthYear={MONTH}&csv=1")
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        text = urllib.request.urlopen(req, timeout=20).read().decode()
        rows = {r[0]: float(r[1]) for r in csv.reader(io.StringIO(text)) if len(r) == 2 and r[0] != "OS"}
        if "Android" in rows:
            shares[c] = {"android": rows["Android"], "ios": rows.get("iOS", 0.0)}
        time.sleep(0.4)
    return shares


def rings(geom):
    polys = geom["coordinates"] if geom["type"] == "MultiPolygon" else [geom["coordinates"]]
    return polys  # each: [outer, hole, ...]


def inside(lon, lat, ring):
    hit = False
    j = len(ring) - 1
    for i in range(len(ring)):
        xi, yi = ring[i]
        xj, yj = ring[j]
        if (yi > lat) != (yj > lat) and lon < (xj - xi) * (lat - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


def main():
    feats = load_countries()
    code = lambda f: f["properties"]["ISO_A2_EH"]
    if "--offline" in sys.argv:
        with open(SHARES) as f:
            shares = json.load(f)["shares"]
    else:
        codes = sorted({code(f) for f in feats if code(f) not in ("-99", "")})
        shares = fetch_shares(codes + ["ww"])
        world = shares.pop("ww")
        with open(SHARES, "w") as f:
            json.dump({"source": "StatCounter Global Stats, mobile OS share of page views",
                       "month": MONTH, "world": world, "shares": shares}, f, indent=1, sort_keys=True)

    shapes = []
    for f in feats:
        for poly in rings(f["geometry"]):
            xs = [p[0] for p in poly[0]]
            ys = [p[1] for p in poly[0]]
            shapes.append((code(f), (min(xs), max(xs), min(ys), max(ys)), poly))

    golden = math.pi * (3 - math.sqrt(5))
    dots = []
    for i in range(N):
        y = 1 - 2 * (i + 0.5) / N
        lat = math.degrees(math.asin(y))
        lon = math.degrees((golden * i) % (2 * math.pi)) - 180
        for c, (x0, x1, y0, y1), poly in shapes:
            if x0 <= lon <= x1 and y0 <= lat <= y1 and inside(lon, lat, poly[0]) \
                    and not any(inside(lon, lat, h) for h in poly[1:]):
                s = shares.get(c) if c != "AQ" else None  # Antarctica: a few base stations
                dots.append([i, round(s["android"]) if s else -1])
                break

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump({"month": MONTH, "n": N, "dots": dots}, f, separators=(",", ":"))
    print(f"{len(dots)} land dots, {len(shares)} countries with data -> {os.path.relpath(OUT)}")


if __name__ == "__main__":
    main()
