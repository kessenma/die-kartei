#!/usr/bin/env python3
"""Render the docs icon plan (ICONS.md) as one PNG: sidebar, home cards, tag badges.

Usage: python3 docs-site/design/icons-preview.py [out.png]
Needs network for Lucide's icon-nodes.json (unpkg) and the Google fonts, and the Hermes-bundled
Chromium for the screenshot (or set CHROME=/path/to/chrome).
"""
import glob, json, os, subprocess, sys, tempfile, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'icons-preview.png')
NODES = json.load(urllib.request.urlopen('https://unpkg.com/lucide-static@1.79.0/icon-nodes.json'))


def svg(name, size=18):
    inner = ''.join(
        '<%s %s/>' % (tag, ' '.join('%s="%s"' % (k, v) for k, v in attrs.items()))
        for tag, attrs in NODES[name])
    return ('<svg width="%d" height="%d" viewBox="0 0 24 24" fill="none" stroke="currentColor" '
            'stroke-width="2" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % (size, size, inner))


CARDS = [
    ('Karten · Flashcards', 'The Goethe word lists, your own decks, pictures.', 'gallery-vertical-end'),
    ('Grammatik · Grammar', 'The four cases, prepositions, articles and verbs.', 'list-checks'),
    ('Lesen · Reading', 'Stories at your level, papers and links, photos of text.', 'book-open'),
    ('Sprechen · Speaking', "Conversation practice, Stammtisch, phrases, Coach's Notes.", 'messages-square'),
    ('Schreiben & Zeichnen', 'Journal and essays, the Schreibblatt, drawing your words.', 'square-pen'),
    ('Tastatur · Keyboard', "Write German in any app, and the Mac's Schreibhilfe.", 'keyboard'),
    ('Hören · Listening', 'Numbers, dictation, and the gist of a story.', 'headphones'),
    ('Spiele · Games', 'Galgenmännchen and Card Matching.', 'gamepad-2'),
    ('Beruf · Job prep', 'Job ads, the words they share, interview practice.', 'briefcase'),
    ('Deutschkurs · Your class', 'Courses, handouts, and homework worksheets.', 'graduation-cap'),
    ('Fortschritt · Progress', 'Level, daily goal, the pyramid, your streak.', 'pyramid'),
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
ACTIVE = 'Lesen'

NEEDS = [
    ('brain-off', 'No AI', 'background:rgba(46,158,91,.12);color:#1f7a43'),
    ('sparkles', 'Apple Intelligence', 'background:rgba(26,108,240,.12);color:#1652b8'),
    ('brain', 'German tutor', 'background:rgba(217,162,27,.15);color:#8a6100'),
    ('image', 'Pictures', 'background:rgba(214,69,69,.10);color:#a62b2b'),
]
OTHER = [('tablet', 'iPad'), ('laptop', 'Mac'), ('pencil', 'Apple Pencil'),
         ('file-up', 'Your own material'), ('cloud-upload', 'Leaves your device'), ('construction', 'In progress')]
SKILLS = ['Lesen', 'Hören', 'Sprechen', 'Schreiben', 'Wortschatz', 'Grammatik']
NOAI_OPTIONS = ['brain-off', 'cpu-ai', 'bot-off', 'bot-check', 'bot-minus']

cards = ''.join('<div class="card"><span class="chip">%s</span><div><div class="ct">%s</div>'
                '<div class="cb">%s</div></div></div>' % (svg(i, 20), t, b) for t, b, i in CARDS)
side = ''.join(
    '<div class="sep">%s</div>' % label if icon == '-' else
    '<div class="si%s">%s<span>%s</span></div>' % (' on' if label == ACTIVE else '', svg(icon, 16), label)
    for icon, label in SIDEBAR)
needs = ''.join('<span class="badge" style="%s">%s%s</span>' % (st, svg(i, 13), l) for i, l, st in NEEDS)
other = ''.join('<span class="badge muted">%s%s</span>' % (svg(i, 13), l) for i, l in OTHER)
skills = ''.join('<span class="badge plain">%s</span>' % s for s in SKILLS)
noai = ''.join('<div class="opt"><span class="badge" style="background:rgba(46,158,91,.12);color:#1f7a43">%s'
               'No AI</span><code>%s</code></div>' % (svg(i, 13), i) for i in NOAI_OPTIONS)

HTML = f'''<!doctype html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600&family=Geist+Mono&family=DM+Serif+Text&display=swap" rel="stylesheet">
<style>
body{{margin:0;background:#fcfcfb;color:#10182b;font-family:Geist,system-ui,sans-serif;width:1280px}}
.wrap{{padding:32px 40px}} h1{{font-family:'DM Serif Text';font-weight:400;font-size:30px;margin:0 0 4px}}
h2{{font-family:'DM Serif Text';font-weight:400;font-size:21px;margin:28px 0 4px}}
.note{{color:#556074;font-size:13.5px;margin:0 0 14px}}
.row{{display:flex;gap:28px;align-items:flex-start}}
.sidebar{{width:250px;flex:none;background:#f7f8fb;border:1px solid #dde2ea;border-radius:12px;padding:10px}}
.sep{{font-size:11.5px;font-weight:600;color:#556074;margin:12px 8px 4px}}
.si{{display:flex;align-items:center;gap:9px;padding:5px 8px;border-radius:7px;font-size:13.5px;color:#3a4458}}
.si svg{{color:#7a8499;flex:none}}
.si.on{{flex-direction:row-reverse;justify-content:flex-start;background:#e1ebfd;color:#1a6cf0;font-weight:500}}
.si.on svg{{color:#1a6cf0}}
.grid{{display:grid;grid-template-columns:1fr 1fr;gap:12px;flex:1}}
.card{{display:flex;gap:12px;align-items:flex-start;border:1px solid #dde2ea;background:#f7f8fb;border-radius:12px;padding:14px}}
.chip{{width:34px;height:34px;border-radius:8px;display:flex;align-items:center;justify-content:center;flex:none;color:#1a6cf0;background:#e1ebfd}}
.ct{{font-weight:500;font-size:14.5px}} .cb{{color:#556074;font-size:13px;margin-top:2px}}
.badges{{display:flex;flex-wrap:wrap;gap:6px;margin:6px 0 10px}}
.badge{{display:inline-flex;align-items:center;gap:5px;border-radius:999px;padding:2px 9px;font-size:12px;line-height:20px;font-weight:500;border:1px solid transparent}}
.badge.muted{{border:1px dashed #dde2ea;color:#556074;font-weight:400}} .badge.plain{{border-color:#dde2ea;background:#f7f8fb;font-weight:400}}
.lbl{{font-size:12px;color:#556074;margin:2px 0 0}}
.opts{{display:flex;gap:22px}} .opt{{display:flex;flex-direction:column;align-items:center;gap:6px}}
code{{font-family:'Geist Mono';font-size:11.5px;color:#556074}}
</style></head><body><div class="wrap">
<h1>Docs icons</h1>
<p class="note">Lucide, stroke 2, theme blue. Active sidebar entry flips: label first, icon on the right.</p>
<div class="row"><div class="sidebar">{side}</div><div style="flex:1">
<h2 style="margin-top:0">Home page cards</h2>
<p class="note">Same icon as the sidebar entry, on a blue chip.</p>
<div class="grid">{cards}</div>
<h2>Tag badges</h2>
<div class="lbl">Needs</div><div class="badges">{needs}</div>
<div class="lbl">Device and other</div><div class="badges">{other}</div>
<div class="lbl">Skills and levels: text only</div><div class="badges">{skills}<span class="badge plain">A1–B1</span></div>
<h2>"No AI" options</h2>
<p class="note">brain-off pairs with brain (German tutor). Sparkles stays Apple Intelligence.</p>
<div class="opts">{noai}</div>
</div></div>
</div></body></html>'''

chrome = os.environ.get('CHROME') or glob.glob(os.path.expanduser(
    '~/.hermes/tools/chromium-*/chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing'))[0]
tmp = tempfile.mkdtemp()
page = os.path.join(tmp, 'p.html')
open(page, 'w').write(HTML)
subprocess.run([chrome, '--headless=new', '--hide-scrollbars', '--force-device-scale-factor=2',
                '--window-size=1280,1060', '--virtual-time-budget=4000', f'--user-data-dir={tmp}/ud',
                f'--screenshot={OUT}', 'file://' + page], check=True, capture_output=True, timeout=90)
print(OUT)
