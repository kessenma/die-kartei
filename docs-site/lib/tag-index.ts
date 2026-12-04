/**
 * Server-only: reads the MDX sources and finds each section's `<Tags of="…" />`, with the
 * heading's anchor (github-slugger, as Fumadocs makes heading ids).
 */
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import Slugger from 'github-slugger';
import { parseTags, type TagId } from './tags';

export type TaggedSection = { heading: string; anchor: string; tags: TagId[] };

const CONTENT = join(process.cwd(), 'content', 'docs');

function plain(md: string) {
  return md
    .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/[*_`]/g, '')
    .trim();
}

/** `path` is the page's file path relative to content/docs (Fumadocs `page.path`). */
export function sectionsOf(path: string): TaggedSection[] {
  let text: string;
  try {
    text = readFileSync(join(CONTENT, path), 'utf8');
  } catch {
    return [];
  }
  const slugger = new Slugger();
  const out: TaggedSection[] = [];
  let current: { heading: string; anchor: string } | undefined;
  let fence = false;
  for (const line of text.split('\n')) {
    if (/^\s*```/.test(line)) fence = !fence;
    if (fence) continue;
    const h = line.match(/^#{2,6}\s+(.+?)\s*$/);
    if (h) {
      const heading = plain(h[1]);
      current = { heading, anchor: slugger.slug(heading) };
      continue;
    }
    const t = line.match(/<Tags\s+of="([^"]*)"/);
    if (t && current) out.push({ ...current, tags: parseTags(t[1]) });
  }
  return out;
}
