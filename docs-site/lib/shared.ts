import { createGetUrl } from 'fumadocs-core/source';

export const appName = 'Die Kartei Docs';
// Where the site lives (Coolify on the PocketDev Hetzner box).
export const siteUrl = 'https://docs.diekartei.app';
export const appUrl = 'https://github.com/kessenma/die-kartei';
// The website (Astro, web/ in this repo) and the trained tutor models.
export const websiteUrl = 'https://diekartei.app';
export const huggingFaceUrl = 'https://huggingface.co/kessenma/models#repos';

export const docsRoute = '/';
export const docsImageRoute = '/og/pages';

export const gitConfig = {
  user: 'kessenma',
  repo: 'die-kartei',
  branch: 'main',
  // MDX lives here relative to the repo root (used for "Edit on GitHub" links)
  contentDir: 'docs-site/content/docs',
};

const getImageUrl = createGetUrl(docsImageRoute);

export function getPageImageUrl(page: { slugs: string[]; locale?: string }) {
  const segments = [...page.slugs, 'image.png'];

  return { segments, url: getImageUrl(segments, page.locale) };
}

/** URL of the raw-markdown copy of a page (served by app/llms.mdx). */
export function getMarkdownUrl(pageUrl: string) {
  const path = pageUrl === '/' ? '/index' : pageUrl.replace(/\/$/, '');
  return `/llms.mdx${path}.md`;
}
