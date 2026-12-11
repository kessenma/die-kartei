'use client';

import Link from 'next/link';
import { useEffect, useMemo, useState } from 'react';
import { GROUP_LABEL, isTag, LEVELS, NEEDS_RANK, TAGS, type TagId } from '@/lib/tags';
import { TAG_ICON, TagBadges } from './tags';

export type FinderRow = { page: string; url: string; section: string; tags: TagId[] };

type Have = 'any' | 'none' | 'apple' | 'tutor';
const HAVE: { id: Have; label: string; rank: number; tag?: TagId }[] = [
  { id: 'any', label: 'Anything', rank: 9 },
  { id: 'none', label: 'No AI', rank: 0, tag: 'no-ai' },
  { id: 'apple', label: 'Apple Intelligence', rank: 1, tag: 'apple-only' },
  { id: 'tutor', label: 'A German tutor', rank: 2, tag: 'tutor' },
];

const SKILLS: TagId[] = ['lesen', 'hoeren', 'sprechen', 'schreiben', 'wortschatz', 'grammatik'];
const DEVICES: TagId[] = ['iphone', 'ipad', 'mac', 'pencil'];
const OTHER: TagId[] = ['pictures', 'own', 'leaves', 'wip'];

/** What a section needs, as a rank against "what you have". Pictures alone: only "Anything". */
function needsRank(tags: TagId[]) {
  for (const t of tags) if (NEEDS_RANK[t] !== undefined) return NEEDS_RANK[t]!;
  return tags.includes('pictures') ? 9 : 0;
}

function onDevice(tags: TagId[], d: TagId) {
  if (d === 'pencil') return tags.includes('pencil');
  const limited: TagId[] = tags.filter((t) => t === 'iphone' || t === 'ipad' || t === 'mac');
  return limited.length === 0 || limited.includes(d);
}

function atLevel(tags: TagId[], l: TagId) {
  return tags.includes(l) || tags.includes('your-level');
}

function Chip({ on, onClick, children, title, tag }: { on: boolean; onClick: () => void; children: React.ReactNode; title?: string; tag?: TagId }) {
  const Icon = tag ? TAG_ICON[tag] : undefined;
  return (
    <button
      type="button"
      title={title}
      onClick={onClick}
      aria-pressed={on}
      className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 text-xs transition-colors ${
        on ? 'border-fd-primary bg-fd-primary text-fd-primary-foreground' : 'border-fd-border bg-fd-card text-fd-foreground hover:bg-fd-accent'
      }`}
    >
      {Icon ? <Icon aria-hidden className="size-3.5 shrink-0" /> : null}
      {children}
    </button>
  );
}

export function TagFinderClient({ rows }: { rows: FinderRow[] }) {
  const [have, setHave] = useState<Have>('any');
  const [skills, setSkills] = useState<TagId[]>([]);
  const [level, setLevel] = useState<TagId | null>(null);
  const [devices, setDevices] = useState<TagId[]>([]);
  const [other, setOther] = useState<TagId[]>([]);

  // ?tag=… from a badge elsewhere on the site
  useEffect(() => {
    const tag = new URLSearchParams(window.location.search).get('tag');
    if (!tag || !isTag(tag)) return;
    const g = TAGS[tag].group;
    if (tag === 'no-ai') setHave('none');
    else if (tag === 'ai-model' || tag === 'apple-only') setHave('apple');
    else if (tag === 'tutor') setHave('tutor');
    else if (g === 'skill') setSkills([tag]);
    else if (g === 'level' && tag !== 'your-level') setLevel(tag);
    else if (g === 'device') setDevices([tag]);
    else setOther([tag]);
  }, []);

  const toggle = (list: TagId[], set: (v: TagId[]) => void, t: TagId) =>
    set(list.includes(t) ? list.filter((x) => x !== t) : [...list, t]);

  const shown = useMemo(() => {
    const max = HAVE.find((h) => h.id === have)!.rank;
    return rows.filter(
      (r) =>
        needsRank(r.tags) <= max &&
        (skills.length === 0 || skills.some((s) => r.tags.includes(s))) &&
        (!level || atLevel(r.tags, level)) &&
        devices.every((d) => onDevice(r.tags, d)) &&
        other.every((o) => r.tags.includes(o)),
    );
  }, [rows, have, skills, level, devices, other]);

  const byPage = useMemo(() => {
    const m = new Map<string, FinderRow[]>();
    for (const r of shown) m.set(r.page, [...(m.get(r.page) ?? []), r]);
    return [...m.entries()];
  }, [shown]);

  const filtered = have !== 'any' || skills.length || level || devices.length || other.length;

  return (
    <div className="not-prose my-6 flex flex-col gap-6">
      <div className="flex flex-col gap-4 rounded-xl border bg-fd-card p-4">
        <Row label="Was du hast · What you have">
          {HAVE.map((h) => (
            <Chip key={h.id} on={have === h.id} onClick={() => setHave(h.id)} tag={h.tag}>
              {h.label}
            </Chip>
          ))}
        </Row>
        <Row label={GROUP_LABEL.skill}>
          {SKILLS.map((t) => (
            <Chip key={t} on={skills.includes(t)} onClick={() => toggle(skills, setSkills, t)} title={TAGS[t].title}>
              {TAGS[t].label}
            </Chip>
          ))}
        </Row>
        <Row label={GROUP_LABEL.level}>
          {LEVELS.map((t) => (
            <Chip key={t} on={level === t} onClick={() => setLevel(level === t ? null : t)}>
              {TAGS[t].label}
            </Chip>
          ))}
        </Row>
        <Row label={GROUP_LABEL.device}>
          {DEVICES.map((t) => (
            <Chip key={t} on={devices.includes(t)} onClick={() => toggle(devices, setDevices, t)} tag={t}>
              {TAGS[t].label}
            </Chip>
          ))}
        </Row>
        <Row label={GROUP_LABEL.other}>
          {OTHER.map((t) => (
            <Chip key={t} on={other.includes(t)} onClick={() => toggle(other, setOther, t)} title={TAGS[t].title} tag={t}>
              {TAGS[t].label}
            </Chip>
          ))}
        </Row>
        <div className="flex items-center justify-between text-xs text-fd-muted-foreground">
          <span>
            {shown.length} of {rows.length} sections
          </span>
          {filtered ? (
            <button
              type="button"
              className="underline"
              onClick={() => {
                setHave('any');
                setSkills([]);
                setLevel(null);
                setDevices([]);
                setOther([]);
              }}
            >
              Clear
            </button>
          ) : null}
        </div>
      </div>

      {byPage.length === 0 && <p className="text-sm text-fd-muted-foreground">Nothing matches all of these.</p>}
      {byPage.map(([page, list]) => (
        <section key={page} className="flex flex-col gap-2">
          <h3 className="text-sm font-semibold">{page}</h3>
          <ul className="m-0 flex list-none flex-col gap-2 p-0">
            {list.map((r) => (
              <li key={r.url} className="flex flex-col gap-1 rounded-lg border px-3 py-2 sm:flex-row sm:items-center sm:justify-between sm:gap-4">
                <Link href={r.url} className="text-sm font-medium text-fd-foreground hover:underline">
                  {r.section}
                </Link>
                <TagBadges ids={r.tags} />
              </li>
            ))}
          </ul>
        </section>
      ))}
    </div>
  );
}

function Row({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="flex flex-col gap-1.5">
      <span className="text-xs font-medium text-fd-muted-foreground">{label}</span>
      <div className="flex flex-wrap gap-1.5">{children}</div>
    </div>
  );
}
