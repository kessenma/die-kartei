import { source } from '@/lib/source';
import { sectionsOf } from '@/lib/tag-index';
import { TagFinderClient, type FinderRow } from './tag-finder-client';

/** MDX: the Finden page. Every tagged section of every page, filterable. */
export function TagFinder() {
  const rows: FinderRow[] = [];
  for (const page of source.getPages()) {
    for (const s of sectionsOf(page.path)) {
      rows.push({
        page: page.data.title ?? page.url,
        url: `${page.url.endsWith('/') ? page.url : `${page.url}/`}#${s.anchor}`,
        section: s.heading,
        tags: s.tags,
      });
    }
  }
  return <TagFinderClient rows={rows} />;
}
