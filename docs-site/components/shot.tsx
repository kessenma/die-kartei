/**
 * <Shot>: a screenshot slot that renders as a placeholder until its image exists.
 *
 * Pages are written before the screenshots are taken. Each slot names its file, says where it can
 * be captured and what it should show. Once `public/screens/<id>.jpg` exists (checked at build
 * time), the slot renders the image instead, with no edit to the page. `npm run shots` lists every
 * slot and whether its image is in yet.
 *
 *   <Shot id="karten-02-wortschatz" where="sim" alt="…" caption="…" marks={[{ title: 'Start', text: '…' }]}>
 *     What the screen should show, for whoever takes it.
 *   </Shot>
 *
 * Naming: `<page>-<NN>-<slug>`. `page` is the page's code (see CLAUDE.md), `NN` numbers the shots
 * on that page in reading order, `slug` says what's on it. Numbers are IDs: never renumber; a shot
 * added later takes the next free number.
 *
 * `was` names an older image (`public/screens/<was>.jpg`) to show until the new one exists;
 * `retake` marks it as outdated (it then shows the placeholder instead).
 *
 * Marks: numbered notes. Before the image exists they're listed beside the placeholder; after,
 * set `x`/`y` (in screen points: iPhone 402 × 874, iPad 834 × 1210, Mac: image pixels / 2) to place
 * the numbered circles.
 */
import { existsSync } from 'node:fs';
import { join } from 'node:path';
import type { ReactNode } from 'react';

export type ShotWhere = 'sim' | 'sim-ipad' | 'sim-ai' | 'mac' | 'phone-tutor' | 'ipad-pencil' | 'device';
export type ShotMark = { title?: string; text: string; x?: number; y?: number };

const WHERE_LABEL: Record<ShotWhere, string> = {
  sim: 'Simulator · iPhone',
  'sim-ipad': 'Simulator · iPad',
  'sim-ai': 'Simulator · iPhone, Apple Intelligence',
  mac: 'Mac app',
  'phone-tutor': 'Device · German tutor downloaded',
  'ipad-pencil': 'Device · iPad + Apple Pencil',
  device: 'Device · other',
};

type Frame = 'phone' | 'ipad' | 'mac';

const FRAME: Record<Frame, { w: number; h: number; box: string; radius: string }> = {
  phone: { w: 402, h: 874, box: 'max-w-[240px]', radius: 'rounded-[1.6rem] border-[5px]' },
  ipad: { w: 834, h: 1210, box: 'max-w-[340px]', radius: 'rounded-[1.2rem] border-[5px]' },
  mac: { w: 1280, h: 800, box: 'max-w-[640px]', radius: 'rounded-lg border' },
};

function frameFor(where: ShotWhere, frame?: Frame): Frame {
  if (frame) return frame;
  if (where === 'mac') return 'mac';
  if (where === 'sim-ipad' || where === 'ipad-pencil') return 'ipad';
  return 'phone';
}

function imageExists(name: string) {
  return existsSync(join(process.cwd(), 'public', 'screens', `${name}.jpg`));
}

export function Shot({
  id,
  where,
  alt,
  caption,
  marks,
  was,
  retake,
  frame,
  children,
}: {
  id: string;
  where: ShotWhere;
  alt: string;
  caption?: ReactNode;
  marks?: ShotMark[];
  was?: string;
  retake?: boolean;
  frame?: Frame;
  children?: ReactNode;
}) {
  const f = FRAME[frameFor(where, frame)];
  const src = imageExists(id) ? id : was && !retake && imageExists(was) ? was : undefined;
  const placed = src ? (marks ?? []).filter((m) => m.x !== undefined && m.y !== undefined) : [];

  const picture = src ? (
    <div className={`relative mx-auto w-full overflow-hidden border-fd-foreground/85 bg-fd-background shadow-lg ${f.box} ${f.radius}`}>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src={`/screens/${src}.jpg`} alt={alt} loading="lazy" className="m-0 block h-auto w-full" />
      {placed.map((m) => (
        <span
          key={marks!.indexOf(m)}
          aria-hidden
          className="absolute flex size-6 -translate-x-1/2 -translate-y-1/2 items-center justify-center rounded-full border-2 border-white bg-fd-primary text-xs font-semibold text-white shadow"
          style={{ left: `${(m.x! / f.w) * 100}%`, top: `${(m.y! / f.h) * 100}%` }}
        >
          {marks!.indexOf(m) + 1}
        </span>
      ))}
    </div>
  ) : (
    <div
      className={`mx-auto flex w-full flex-col gap-2 border-2 border-dashed border-fd-primary/50 bg-fd-primary/5 p-4 text-left ${f.box} ${f.radius.replace(/border(-\[\d+px\])?/, '')}`}
      style={{ aspectRatio: `${f.w} / ${f.h}` }}
    >
      <code className="self-start rounded bg-fd-background px-1.5 py-0.5 text-xs">[{id}]</code>
      <span className="text-xs font-medium text-fd-primary">{WHERE_LABEL[where]}</span>
      <div className="text-sm text-fd-muted-foreground [overflow-wrap:anywhere] [&>p]:m-0 [&_code]:text-xs">{children ?? alt}</div>
    </div>
  );

  if (marks && marks.length > 0) {
    return (
      <figure className="dk-shot-annotated not-prose my-6 flex flex-col items-center gap-6 sm:flex-row sm:items-start">
        <div className={`dk-shot-picture w-full sm:shrink-0 ${f.box === 'max-w-[240px]' ? 'sm:w-[240px]' : 'sm:w-1/2'}`}>
          {picture}
          {caption && <figcaption className="mt-2 text-center text-sm text-fd-muted-foreground">{caption}</figcaption>}
        </div>
        <ol className="m-0 flex list-none flex-col gap-3 p-0 text-sm sm:pt-4">
          {marks.map((m, i) => (
            <li key={i} className="flex gap-3">
              <span className="flex size-6 shrink-0 items-center justify-center rounded-full bg-fd-primary text-xs font-semibold text-white">
                {i + 1}
              </span>
              <span className="pt-0.5">
                {m.title && <b>{m.title}. </b>}
                {m.text}
              </span>
            </li>
          ))}
        </ol>
      </figure>
    );
  }

  return (
    <figure className="not-prose my-6">
      {picture}
      {caption && <figcaption className="mt-2 text-center text-sm text-fd-muted-foreground">{caption}</figcaption>}
    </figure>
  );
}

/**
 * Two or three shots side by side (stacked on narrow screens). An annotated shot inside a row
 * puts its notes under the picture instead of beside it.
 */
export function Shots({ children }: { children: ReactNode }) {
  return (
    <div className="not-prose my-6 grid grid-cols-1 items-start gap-6 sm:grid-cols-2 lg:grid-cols-3 [&>figure]:my-0 [&_.dk-shot-annotated]:!flex-col [&_.dk-shot-annotated]:!items-stretch [&_.dk-shot-annotated]:!gap-3 [&_.dk-shot-picture]:!w-full [&_.dk-shot-annotated_ol]:!pt-0">
      {children}
    </div>
  );
}
