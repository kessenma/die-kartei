#!/usr/bin/env node
// Checks the <Tags of="…" /> badges and prints how many sections carry each tag.
//
//   npm run tags            # problems + counts
//   npm run tags -- --list  # every section and its tags
//
// Rules (lib/tags.ts): ids must exist; one needs tag (no-ai | ai-model | apple-only | tutor) and/or pictures;
// every ## section of a feature page (features/**, start.mdx) has a <Tags> line.
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

const root = new URL('..', import.meta.url).pathname;
const contentDir = join(root, 'content/docs');
const src = readFileSync(join(root, 'lib/tags.ts'), 'utf8');
const block = src.slice(src.indexOf('export const TAGS'), src.indexOf('} satisfies'));
const ids = [...block.matchAll(/^\s+'?([a-z0-9-]+)'?: \{ group: '(\w+)'/gm)].map((m) => [m[1], m[2]]);
const group = Object.fromEntries(ids);
const NEEDS = ['no-ai', 'ai-model', 'apple-only', 'tutor'];

function walk(dir) {
  return readdirSync(dir).flatMap((name) => {
    const p = join(dir, name);
    return statSync(p).isDirectory() ? walk(p) : p.endsWith('.mdx') ? [p] : [];
  });
}

const problems = [];
const rows = [];
for (const file of walk(contentDir)) {
  const rel = relative(contentDir, file);
  // Overview pages that only point to their sub-pages carry no tags of their own.
  const OVERVIEWS = ['features/schreiben/index.mdx'];
  const featurePage = (rel.startsWith('features/') || rel === 'start.mdx') && !OVERVIEWS.includes(rel);
  const lines = readFileSync(file, 'utf8').split('\n');
  let heading = null, tagged = true, fence = false;
  const close = () => { if (featurePage && heading && !tagged) problems.push(`${rel}: "${heading}" has no <Tags>`); };
  for (const line of lines) {
    if (/^\s*```/.test(line)) fence = !fence;
    if (fence) continue;
    const h2 = line.match(/^##\s+(.+)/);
    if (h2) { close(); heading = h2[1].trim(); tagged = false; continue; }
    const t = line.match(/<Tags\s+of="([^"]*)"/);
    if (!t) continue;
    tagged = true;
    const list = t[1].split(/\s+/).filter(Boolean);
    for (const id of list) if (!group[id]) problems.push(`${rel}: "${heading}": unknown tag ${id}`);
    const needs = list.filter((id) => NEEDS.includes(id));
    const pics = list.includes('pictures');
    if (needs.length > 1 || (needs.length === 0 && !pics))
      problems.push(`${rel}: "${heading}": needs one of ${NEEDS.join(', ')} or pictures (has ${needs.join(', ') || 'none'})`);
    if (pics && needs.includes('no-ai')) problems.push(`${rel}: "${heading}": no-ai with pictures (drop no-ai)`);
    rows.push({ page: rel, heading, tags: list });
  }
  close();
}

if (process.argv.includes('--list')) {
  for (const r of rows) console.log(`${r.page.padEnd(42)} ${r.heading.slice(0, 44).padEnd(45)} ${r.tags.join(' ')}`);
} else {
  const count = {};
  for (const r of rows) for (const t of r.tags) count[t] = (count[t] ?? 0) + 1;
  console.log(`${rows.length} tagged sections`);
  for (const [id, g] of ids) console.log(`  ${g.padEnd(7)} ${id.padEnd(12)} ${count[id] ?? 0}`);
}
if (problems.length) {
  console.error('\n' + problems.join('\n'));
  process.exit(1);
}
