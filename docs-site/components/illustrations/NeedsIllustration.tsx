import { source } from '@/lib/source';
import { sectionsOf } from '@/lib/tag-index';
import type { TagId } from '@/lib/tags';
import { DER } from './shared';

// The badge colours (components/tags.tsx), in the order the squares are laid out.
const GROUPS: { tag: TagId; label: string; color: string; ring?: boolean }[] = [
  { tag: 'no-ai', label: 'No AI', color: '#2e9e5b' },
  { tag: 'apple-ai', label: 'Apple Intelligence or tutor', color: DER },
  { tag: 'apple-only', label: 'Apple Intelligence only', color: DER, ring: true },
  { tag: 'tutor', label: 'German tutor', color: '#d9a21b' },
  { tag: 'pictures', label: 'Pictures', color: '#d64545' },
];
const COLS = 28;
const SIZE = 14;
const PITCH = 18;

/**
 * Das Modell: one square per tagged feature section of these docs, coloured by what the section
 * needs. Counted from the pages' own <Tags> at build time, so it can't drift from them.
 */
export function NeedsIllustration() {
  const counts = new Map<TagId, number>();
  for (const page of source.getPages()) {
    for (const s of sectionsOf(page.path)) {
      // A section has one needs tag; "pictures" counts only when it stands alone.
      const g = GROUPS.find((x) => x.tag !== 'pictures' && s.tags.includes(x.tag)) ?? GROUPS.find((x) => s.tags.includes(x.tag));
      if (g) counts.set(g.tag, (counts.get(g.tag) ?? 0) + 1);
    }
  }
  const squares = GROUPS.flatMap((g) => Array.from({ length: counts.get(g.tag) ?? 0 }, () => g));
  const rows = Math.ceil(squares.length / COLS);
  return (
    <figure className="not-prose my-8">
      <svg viewBox={`0 0 ${COLS * PITCH - 4} ${rows * PITCH - 4}`} role="img" aria-labelledby="dk-needs-title" className="mx-auto block h-auto w-full max-w-xl">
        <title id="dk-needs-title">{`${squares.length} squares, one for each feature section in these docs: ${GROUPS.map((g) => `${counts.get(g.tag) ?? 0} ${g.label}`).join(', ')}`}</title>
        <style>{`
          .dk-needs-sq { transform-box: fill-box; transform-origin: center; animation: dk-needs-in 0.45s ease-out both; }
          @keyframes dk-needs-in { from { opacity: 0; transform: scale(0.3); } }
          @media (prefers-reduced-motion: reduce) { .dk-needs-sq { animation: none; } }
        `}</style>
        {squares.map((g, i) => (
          <rect
            key={i}
            className="dk-needs-sq"
            style={{ animationDelay: `${i * 14}ms` }}
            x={(i % COLS) * PITCH + (g.ring ? 1.5 : 0)}
            y={Math.floor(i / COLS) * PITCH + (g.ring ? 1.5 : 0)}
            width={SIZE - (g.ring ? 3 : 0)}
            height={SIZE - (g.ring ? 3 : 0)}
            rx={2.5}
            fill={g.ring ? 'none' : g.color}
            stroke={g.ring ? g.color : undefined}
            strokeWidth={g.ring ? 3 : undefined}
          />
        ))}
      </svg>
      <ul className="mx-auto mt-3 flex max-w-xl list-none flex-wrap justify-center gap-x-4 gap-y-1 p-0 text-xs text-fd-muted-foreground">
        {GROUPS.map((g) => (
          <li key={g.tag} className="flex items-center gap-1.5">
            <span aria-hidden className="inline-block size-2.5 rounded-[3px]" style={g.ring ? { boxShadow: `inset 0 0 0 2px ${g.color}` } : { background: g.color }} />
            <span className="font-medium text-fd-foreground">{counts.get(g.tag) ?? 0}</span> {g.label}
          </li>
        ))}
      </ul>
    </figure>
  );
}
