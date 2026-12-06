import { ArrowUpRight, Boxes } from 'lucide-react';
import { huggingFaceUrl, websiteUrl } from '@/lib/shared';

/**
 * Top of the sidebar (and the phone menu): the way out to the website, and the tutor models on
 * Hugging Face. Bordered like the GitHub button so they read as leaving the docs.
 */
export function SiteLinks() {
  const row =
    'flex items-center gap-2 rounded-lg border bg-fd-secondary/50 px-2.5 py-1.5 text-sm text-fd-muted-foreground transition-colors hover:bg-fd-accent hover:text-fd-accent-foreground';
  return (
    <div className="flex flex-col gap-1.5">
      <a href={websiteUrl} className={row}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src="/icon.png" alt="" width={18} height={18} className="rounded-[5px]" />
        <span className="me-auto font-medium text-fd-foreground">diekartei.app</span>
        <ArrowUpRight aria-hidden className="size-3.5" />
      </a>
      <a href={huggingFaceUrl} className={row}>
        <Boxes aria-hidden className="size-[18px] text-fd-primary" />
        <span className="me-auto">Models on Hugging Face</span>
        <ArrowUpRight aria-hidden className="size-3.5" />
      </a>
    </div>
  );
}
