/**
 * Apple's official "Download on the App Store" badge, unmodified and self-hosted (copied
 * from /brand/app-store/ into public/brand/ by `npm run brand`). Black in light mode, the
 * white alternative in dark mode. Apple's rules (min 40 px tall, clear space of a quarter of
 * the height, never recoloured or animated, the trademark credit line):
 * https://developer.apple.com/app-store/marketing/guidelines/
 */
export const appStoreUrl = 'https://apps.apple.com/us/app/die-kartei/id6770390331';

export function AppStoreBadge({ height = 40 }: { height?: number }) {
  const width = Math.round(((height * 119.66407) / 40) * 100) / 100;
  const src = (c: 'black' | 'white') => `/brand/app-store/download-on-the-app-store-${c}.svg`;
  return (
    <a href={appStoreUrl} className="inline-block w-fit shrink-0" style={{ marginBlock: height / 4 }}>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src={src('black')} alt="Download on the App Store" width={width} height={height} className="block dark:hidden" />
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src={src('white')} alt="Download on the App Store" width={width} height={height} className="hidden dark:block" />
    </a>
  );
}

/** Sidebar footer: the badge plus Apple's credit line (required wherever the badge is used). */
export function SidebarAppStore() {
  return (
    <div className="mt-2 flex flex-col items-start">
      <AppStoreBadge />
      <p className="m-0 text-[0.65rem] leading-snug text-fd-muted-foreground">
        Apple and the Apple logo are trademarks of Apple Inc. App Store is a service mark of Apple Inc.
      </p>
    </div>
  );
}
