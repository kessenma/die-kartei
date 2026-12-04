import Link from 'fumadocs-core/link';
import { icons } from 'lucide-react';
import type { ReactNode } from 'react';

/**
 * A Fumadocs-style card with a Lucide icon on a blue chip to the left of the title, as in the
 * app's activity rows (ICONS.md). Server-only: `icons` is the full Lucide map, so keep this out of
 * client components. In MDX: `<IconCard icon="ListChecks" title="…" href="…">text</IconCard>`
 * inside the usual `<Cards>`.
 */
export function IconCard({ icon, title, href, children }: { icon: keyof typeof icons; title: string; href: string; children?: ReactNode }) {
  const Icon = icons[icon];
  return (
    <Link
      href={href}
      data-card
      className="flex items-start gap-3 rounded-xl border bg-fd-card p-4 text-fd-card-foreground transition-colors hover:bg-fd-accent/80 @max-lg:col-span-full"
    >
      <span className="not-prose flex size-[34px] shrink-0 items-center justify-center rounded-lg bg-fd-primary/12 text-fd-primary dark:bg-fd-primary/20 [&_svg]:size-5">
        {Icon ? <Icon aria-hidden /> : null}
      </span>
      <span className="min-w-0">
        <span className="not-prose mb-1 block text-sm font-medium">{title}</span>
        <span className="block text-sm text-fd-muted-foreground">{children}</span>
      </span>
    </Link>
  );
}
