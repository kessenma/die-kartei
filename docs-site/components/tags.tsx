import Link from 'next/link';
import { badges, parseTags, type TagGroup, type TagId } from '@/lib/tags';

/**
 * Tag badges. In MDX, right under a heading: `<Tags of="no-ai wortschatz a1 a2 b1" />`
 * (ids in lib/tags.ts). Each badge links to the Finden page filtered by that tag.
 */
const GROUP_STYLE: Record<TagGroup, string> = {
  needs: 'border-transparent font-medium',
  skill: 'border-fd-border bg-fd-card text-fd-foreground',
  level: 'border-fd-border bg-fd-card text-fd-foreground',
  device: 'border-fd-border text-fd-muted-foreground',
  other: 'border-dashed border-fd-border text-fd-muted-foreground',
};

// Needs use the app's palette: das green, der blue, plural gold, die red.
const NEEDS_STYLE: Record<string, string> = {
  'no-ai': 'bg-[#2e9e5b]/12 text-[#1f7a43] dark:bg-[#3fbf72]/15 dark:text-[#6fd99a]',
  'apple-ai': 'bg-fd-primary/12 text-[#1652b8] dark:bg-fd-primary/20 dark:text-[#8ab4ff]',
  tutor: 'bg-[#d9a21b]/15 text-[#8a6100] dark:bg-[#e8b53a]/15 dark:text-[#f0c867]',
  pictures: 'bg-[#d64545]/10 text-[#a62b2b] dark:bg-[#ef6b6b]/15 dark:text-[#f59a9a]',
};

export function TagBadges({ ids, className = '' }: { ids: TagId[]; className?: string }) {
  const list = badges(ids);
  if (!list.length) return null;
  return (
    <div className={`not-prose flex flex-wrap items-center gap-1.5 ${className}`}>
      {list.map((b) => (
        <Link
          key={b.key}
          href={`/finden/?tag=${b.key}`}
          title={b.title}
          className={`inline-flex items-center rounded-full border px-2 py-0.5 text-xs leading-5 no-underline transition-opacity hover:opacity-80 ${GROUP_STYLE[b.group]} ${b.group === 'needs' ? NEEDS_STYLE[b.key] : ''}`}
        >
          {b.label}
        </Link>
      ))}
    </div>
  );
}

/** MDX: badges for the section above. */
export function Tags({ of }: { of: string }) {
  return <TagBadges ids={parseTags(of)} className="-mt-3 mb-5" />;
}
