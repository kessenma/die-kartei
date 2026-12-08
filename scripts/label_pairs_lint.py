#!/usr/bin/env python3
"""List raw "Deutsch · English" label literals that don't go through the label-language helper.

The label language (Settings ▸ Appearance ▸ Beschriftungen · Labels; docs/NAVIGATION.md) only
switches labels written through `BiText`, `Button(bi:)`, `String.bi`, `BilingualLabel.text` and
friends. A literal pair written straight into `Text("Zuletzt · Recent")` stays in both languages
whatever the setting says. This script finds those.

Pairs left on purpose (learning content, names, German-only pairs, seeds, print output) are
listed in docs/navigation/label_allowlist.txt as `path|literal` lines.

    python3 scripts/label_pairs_lint.py            # new raw pairs → exit 1
    python3 scripts/label_pairs_lint.py --all      # every raw pair, allowlisted ones marked
    python3 scripts/label_pairs_lint.py --write-allowlist   # accept today's list (review the diff!)

Not wired into any hook or CI; run it after adding UI text.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = os.path.join(ROOT, 'german-ai-flashcards')
ALLOW = os.path.join(ROOT, 'docs', 'navigation', 'label_allowlist.txt')

# "Deutsch · English": a capitalised German half, the separator, a capitalised English half.
PAIR = re.compile(r'"([A-ZÄÖÜ][^"·]{1,40} · [A-Z][^"]{1,40})"')
# Already inside the helper (the literal is its argument, or a ternary branch inside it).
WRAPPED = re.compile(r'(BilingualLabel\.(text|choose)|String\.bi|BiText|BiSectionHeader|biNavigationTitle)'
                     r'\((both: |de: )?$|(bi|both|de|en):\s*$')
HELPER_ON_LINE = re.compile(r'BiText\(|BilingualLabel\.(text|choose)\(|String\.bi\(')


def raw_pairs():
    found = []
    for root, _, files in os.walk(APP):
        for name in sorted(files):
            if not name.endswith('.swift'):
                continue
            path = os.path.join(root, name)
            rel = os.path.relpath(path, APP)
            if rel.startswith('Features/Navigation/LabelLanguage'):
                continue
            with open(path, encoding='utf-8') as fh:
                for number, line in enumerate(fh, 1):
                    stripped = line.lstrip()
                    if stripped.startswith(('//', '#Preview')):
                        continue
                    for m in PAIR.finditer(line):
                        before = line[:m.start()]
                        if before.endswith('\\'):          # an escaped quote inside a longer string
                            continue
                        if '//' in before and before.split('//')[0].count('"') % 2 == 0:
                            continue                       # in a trailing comment
                        if WRAPPED.search(before):
                            continue
                        # `BiText(cond ? "A · B" : "C · D")`: both branches sit inside the helper.
                        helpers = list(HELPER_ON_LINE.finditer(before))
                        if helpers:
                            tail = before[helpers[-1].end() - 1:]
                            if tail.count('(') > tail.count(')'):
                                continue
                        found.append((rel, number, m.group(1)))
    return found


def load_allowlist():
    allowed = set()
    if os.path.exists(ALLOW):
        with open(ALLOW, encoding='utf-8') as fh:
            for line in fh:
                line = line.rstrip('\n')
                if not line or line.startswith('#'):
                    continue
                allowed.add(line)
    return allowed


def main():
    args = set(sys.argv[1:])
    pairs = raw_pairs()
    allowed = load_allowlist()
    if '--write-allowlist' in args:
        keys = sorted({f'{rel}|{literal}' for rel, _, literal in pairs})
        header = [l for l in open(ALLOW, encoding='utf-8').read().split('\n') if l.startswith('#')] \
            if os.path.exists(ALLOW) else []
        with open(ALLOW, 'w', encoding='utf-8') as fh:
            fh.write('\n'.join(header + keys) + '\n')
        print(f'wrote {len(keys)} entries to {os.path.relpath(ALLOW, ROOT)}')
        return 0
    new = [(rel, n, lit) for rel, n, lit in pairs if f'{rel}|{lit}' not in allowed]
    if '--all' in args:
        for rel, n, lit in pairs:
            mark = ' ' if f'{rel}|{lit}' in allowed else '+'
            print(f'{mark} {rel}:{n}: "{lit}"')
    else:
        for rel, n, lit in new:
            print(f'{rel}:{n}: "{lit}"')
    print(f'{len(pairs)} raw pairs, {len(pairs) - len(new)} allowlisted, {len(new)} new', file=sys.stderr)
    return 1 if new else 0


if __name__ == '__main__':
    sys.exit(main())
