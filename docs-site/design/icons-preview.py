#!/usr/bin/env python3
"""Render the docs icon proposal (ICONS.md) as one PNG: feature cards, sidebar, tag badges.

Usage: python3 docs-site/design/icons-preview.py [out.png]
Needs network for Lucide's icon-nodes.json (unpkg) and the Google fonts, and the Hermes-bundled
Chromium for the screenshot (or set CHROME=/path/to/chrome).
"""
import glob, json, os, subprocess, sys, tempfile, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'icons-preview.png')
NODES = json.load(urllib.request.urlopen('https://unpkg.com/lucide-static@1.87.0/icon-nodes.json'))

# The spike's own drawings (branch icons-spike, design/icons/candidates/a-klar): same 24 grid,
# stroke 2 and round caps as Lucide, so they sit in the same set.
KARTEI = {
    'k-cards': '<path d="M12 9L19 9A2 2 0 0 1 21 11L21 19A2 2 0 0 1 19 21L5 21A2 2 0 0 1 3 19L3 11A2 2 0 0 1 5 9Z"/><path d="M3 13h18"/><path d="M5 5h14"/>',
    'k-checklist': '<path d="M3 6L4.293 7.293A1 1 0 0 0 5.707 7.293L9 4"/><path d="M3 12L4.293 13.293A1 1 0 0 0 5.707 13.293L9 10"/><path d="M3 18L4.293 19.293A1 1 0 0 0 5.707 19.293L9 16"/><path d="M13 6h8"/><path d="M13 12h8"/><path d="M13 18h8"/>',
    'k-book': '<path d="M10.793 5.793L9.586 4.586A2 2 0 0 0 8.172 4L4 4A2 2 0 0 0 2 6L2 16A2 2 0 0 0 4 18L8.172 18A2 2 0 0 1 9.586 18.586L12 21L14.414 18.586A2 2 0 0 1 15.828 18L20 18A2 2 0 0 0 22 16L22 6A2 2 0 0 0 20 4L15.828 4A2 2 0 0 0 14.414 4.586L12 7Z"/><path d="M12 7v14"/>',
}


def svg(name, size=18, cls=''):
    if name in KARTEI:
        inner = KARTEI[name]
    else:
        inner = ''.join(
            '<%s %s/>' % (tag, ' '.join('%s="%s"' % (k, v) for k, v in attrs.items()))
            for tag, attrs in NODES[name])
    return ('<svg class="%s" width="%d" height="%d" viewBox="0 0 24 24" fill="none" stroke="currentColor" '
            'stroke-width="2" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % (cls, size, size, inner))


# (title, blurb, lucide icon, kartei icon or None, tint) — tints are the app's Home tile colours.
CARDS = [
    ('Karten · Flashcards', 'The Goethe word lists, your own decks, pictures.', 'gallery-vertical-end', 'k-cards', '#0a84ff'),
    ('Grammatik · Grammar', 'The four cases, prepositions, articles and verbs.', 'list-checks', 'k-checklist', '#af52de'),
    ('Lesen · Reading', 'Stories at your level, papers and links, photos of text.', 'book-open', 'k-book', '#ff2d55'),
    ('Sprechen · Speaking', "Conversation practice, Stammtisch, phrases, Coach's Notes.", 'messages-square', None, '#34c759'),
    ('Schreiben & Zeichnen', 'Journal and essays, the Schreibblatt, drawing your words.', 'square-pen', None, '#2f4fa0'),
    ('Tastatur · Keyboard', 'Write German in any app, and the Mac\'s Schreibhilfe.', 'keyboard', None, '#556074'),
    ('Hören · Listening', 'Numbers, dictation, and the gist of a story.', 'headphones', None, '#9a6a0c'),
    ('Spiele · Games', 'Galgenmännchen and Card Matching.', 'gamepad-2', None, '#30b0c7'),
    ('Beruf · Job prep', 'Job ads, the words they share, interview practice.', 'briefcase', None, '#30b0c7'),
    ('Deutschkurs · Your class', 'Courses, handouts, and homework worksheets.', 'graduation-cap', None, '#a2845e'),
    ('Fortschritt · Progress', 'Level, daily goal, the pyramid, your streak.', 'pyramid', None, '#1a6cf0'),
]

SIDEBAR = [
    ('house', 'Die Kartei'), ('search', 'Finden · Find a feature'),
    ('-', 'Erste Schritte · Start'), ('signpost', 'Erste Schritte'), ('cpu', 'Das Modell'),
    ('-', 'Funktionen · Features'), ('gallery-vertical-end', 'Karten'), ('list-checks', 'Grammatik'),
    ('book-open', 'Lesen'), ('messages-square', 'Sprechen'), ('square-pen', 'Schreiben & Zeichnen'),
    ('keyboard', 'Tastatur'), ('headphones', 'Hören'), ('gamepad-2', 'Spiele'), ('briefcase', 'Beruf'),
    ('graduation-cap', 'Deutschkurs'), ('pyramid', 'Fortschritt'),
    ('-', 'Die App · The app'), ('settings', 'Einstellungen & Sync'), ('laptop', 'Mac'),
    ('-', 'Entwicklung · Building'), ('map', 'Roadmap'), ('smartphone', 'Android'),
]

NEEDS = [
    ('wifi-off', 'No AI', 'background:rgba(46,158,91,.12);color:#1f7a43'),
    ('sparkles', 'Apple Intelligence', 'background:rgba(26,108,240,.12);color:#1652b8'),
    ('brain', 'German tutor', 'background:rgba(217,162,27,.15);color:#8a6100'),
    ('image', 'Pictures', 'background:rgba(214,69,69,.10);color:#a62b2b'),
]
OTHER = [('tablet', 'iPad'), ('laptop', 'Mac'), ('pencil', 'Apple Pencil'),
         ('file-up', 'Your own material'), ('cloud-upload', 'Leaves your device'), ('construction', 'In progress')]
SKILLS = ['Lesen', 'Hören', 'Sprechen', 'Schreiben', 'Wortschatz', 'Grammatik']
GLYPHS = [('■', 'Karten', '#0a84ff'), ('▲', 'Grammatik', '#af52de'), ('●', 'Lesen', '#ff2d55'),
          ('◐', 'Sprechen', '#34c759'), ('◔', 'Phrasen', '#ff9500'), ('◧', 'Spiele', '#30b0c7')]


def card(title, blurb, icon, tint, kartei=False):
    ic = svg(icon, 20)
    return ('<div class="card"><span class="chip" style="color:%s;background:%s1f">%s</span>'
            '<div><div class="ct">%s</div><div class="cb">%s</div></div></div>' % (tint, tint, ic, title, blurb))


cards_lucide = ''.join(card(t, b, l, c) for t, b, l, k, c in CARDS)
cards_kartei = ''.join(card(t, b, k or l, c) for t, b, l, k, c in CARDS[:6])
side = ''.join(
    '<div class="sep">%s</div>' % label if icon == '-' else
    '<div class="si%s">%s<span>%s</span></div>' % (' on' if label == 'Lesen' else '', svg(icon, 16), label)
    for icon, label in SIDEBAR)
needs = ''.join('<span class="badge" style="%s">%s%s</span>' % (st, svg(i, 13), l) for i, l, st in NEEDS)
other = ''.join('<span class="badge muted">%s%s</span>' % (svg(i, 13), l) for i, l in OTHER)
skills = ''.join('<span class="badge plain">%s</span>' % s for s in SKILLS)
glyphs = ''.join('<div class="card g"><span class="chip glyph" style="color:%s;background:%s1f">%s</span>'
                 '<div class="ct">%s</div></div>' % (c, c, g, t) for g, t, c in GLYPHS)

HTML = f'''<!doctype html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600&family=DM+Serif+Text&display=swap" rel="stylesheet">
<style>
body{{margin:0;background:#fcfcfb;color:#10182b;font-family:Geist,system-ui,sans-serif;width:1280px}}
.wrap{{padding:32px 40px}} h1{{font-family:'DM Serif Text';font-weight:400;font-size:30px;margin:0 0 4px}}
h2{{font-family:'DM Serif Text';font-weight:400;font-size:21px;margin:30px 0 4px}}
.note{{color:#556074;font-size:13.5px;margin:0 0 14px}}
.row{{display:flex;gap:28px;align-items:flex-start}}
.sidebar{{width:250px;flex:none;background:#f7f8fb;border:1px solid #dde2ea;border-radius:12px;padding:10px}}
.sep{{font-size:11.5px;font-weight:600;color:#556074;margin:12px 8px 4px}}
.si{{display:flex;align-items:center;gap:9px;padding:5px 8px;border-radius:7px;font-size:13.5px;color:#3a4458}}
.si svg{{color:#7a8499;flex:none}} .si.on{{background:#e1ebfd;color:#1a6cf0;font-weight:500}} .si.on svg{{color:#1a6cf0}}
.grid{{display:grid;grid-template-columns:1fr 1fr;gap:12px;flex:1}}
.card{{display:flex;gap:12px;align-items:flex-start;border:1px solid #dde2ea;background:#f7f8fb;border-radius:12px;padding:14px}}
.chip{{width:34px;height:34px;border-radius:8px;display:flex;align-items:center;justify-content:center;flex:none}}
.ct{{font-weight:500;font-size:14.5px}} .cb{{color:#556074;font-size:13px;margin-top:2px}}
.badges{{display:flex;flex-wrap:wrap;gap:6px;margin:6px 0}}
.badge{{display:inline-flex;align-items:center;gap:5px;border-radius:999px;padding:2px 9px;font-size:12px;line-height:20px;font-weight:500;border:1px solid transparent}}
.badge.muted{{border:1px dashed #dde2ea;color:#556074;font-weight:400}} .badge.plain{{border-color:#dde2ea;background:#f7f8fb;font-weight:400}}
.g{{align-items:center;padding:10px 14px}} .glyph{{font-size:20px}}
.grid3{{display:grid;grid-template-columns:repeat(3,1fr);gap:12px}} .grid6{{display:grid;grid-template-columns:repeat(6,1fr);gap:10px}}
.lbl{{font-size:12px;color:#556074;margin:2px 0 6px}}
</style></head><body><div class="wrap">
<h1>Docs icons · proposal</h1>
<p class="note">Lucide (stroke 2, round caps), already in the docs site and the research pages. Chips use the app's Home tile colours.</p>
<div class="row"><div class="sidebar">{side}</div><div style="flex:1">
<h2 style="margin-top:0">1 · Feature cards on the docs home</h2>
<p class="note">Same icon and colour as the matching Home tile in the app.</p>
<div class="grid">{cards_lucide}</div></div></div>
<h2>2 · The same six with the spike's own drawings (if candidate A · Klar ships in the app)</h2>
<p class="note">Karten, Grammatik and Lesen swap to the app's drawn icons; the rest stay Lucide. They share the grid, stroke and caps.</p>
<div class="grid3">{cards_kartei}</div>
<h2>3 · Tag badges</h2>
<div class="lbl">Needs: an icon each</div><div class="badges">{needs}</div>
<div class="lbl">Device and other: icon, muted</div><div class="badges">{other}</div>
<div class="lbl">Skills and levels: text only, as now</div><div class="badges">{skills}<span class="badge plain">A1–B1</span></div>
<h2>4 · Option: Grundform glyphs instead of icons</h2>
<p class="note">The Grundform theme's category marks. Bauhaus, matches the illustrations; only covers six areas.</p>
<div class="grid6">{glyphs}</div>
</div></body></html>'''

chrome = os.environ.get('CHROME') or glob.glob(os.path.expanduser(
    '~/.hermes/tools/chromium-*/chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing'))[0]
tmp = tempfile.mkdtemp()
page = os.path.join(tmp, 'p.html')
open(page, 'w').write(HTML)
subprocess.run([chrome, '--headless=new', '--hide-scrollbars', '--force-device-scale-factor=2',
                '--window-size=1280,1415', '--virtual-time-budget=4000', f'--user-data-dir={tmp}/ud',
                f'--screenshot={OUT}', 'file://' + page], check=True, capture_output=True, timeout=90)
print(OUT)
