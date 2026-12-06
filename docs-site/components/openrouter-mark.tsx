/**
 * OpenRouter's official horizontal lockup, from their brand kit (https://openrouter.ai/brand),
 * unmodified and self-hosted (copied from /brand/openrouter/ by `npm run brand`). Grape on
 * light backgrounds, Volt on dark, as the kit pairs them. Their rule: don't stretch, recolour
 * or remix. Use it only where a page names OpenRouter (cloud pictures).
 */
export function OpenRouterMark({ height = 20 }: { height?: number }) {
  const width = Math.round((height * 1024) / 169);
  const src = (c: 'grape' | 'volt') => `/brand/openrouter/horizontal-${c}.svg`;
  return (
    <a href="https://openrouter.ai" className="not-prose my-4 inline-block w-fit">
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src={src('grape')} alt="OpenRouter" width={width} height={height} className="block dark:hidden" />
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src={src('volt')} alt="OpenRouter" width={width} height={height} className="hidden dark:block" />
    </a>
  );
}
