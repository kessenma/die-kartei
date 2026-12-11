/**
 * Feature tags. Sections of feature pages carry them (`<Tags of="no-ai wortschatz a1 a2 b1" />`
 * right under the heading); page headers and the Finden page combine them. Plain data, safe to
 * import from client components.
 *
 * Rules (also in CLAUDE.md):
 * - Every tagged section has at most one of `no-ai`, `ai-model`, `apple-only`, `tutor`: the least
 *   it needs. A section that runs on a tutor or Apple Intelligence is `ai-model`; one that only
 *   Apple Intelligence can run (the keyboard, the Mac's Schreibhilfe) is `apple-only`.
 * - The badge has to say the need by itself: the page text doesn't repeat it.
 * - `pictures` when it needs a picture source (a picture model, your Mac or OpenRouter). It goes
 *   alone, or with `ai-model`/`tutor` when it needs both, never with `no-ai`.
 * - Device tags only when a section isn't on iPhone, iPad and Mac. No device tag = all three.
 * - Level: the fixed levels of built-in content (`a1 a2 b1`), or `your-level` for content made
 *   at the level you set (A1–C1). No level tag = not tied to a level (settings, tools).
 * - `leaves` only for features that send something to a service other than your own iCloud.
 */
export type TagGroup = 'needs' | 'skill' | 'level' | 'device' | 'other';

export type TagDef = { group: TagGroup; label: string; title: string };

export const TAGS = {
  // Braucht · Needs
  'no-ai': { group: 'needs', label: 'No AI', title: 'Works with no AI model, offline' },
  'ai-model': { group: 'needs', label: 'AI model', title: 'Needs an AI model: the German tutor, or Apple Intelligence to try it first' },
  'apple-only': { group: 'needs', label: 'Apple Intelligence only', title: 'Needs Apple Intelligence; the German tutor is not used here' },
  tutor: { group: 'needs', label: 'German tutor', title: 'Needs a German tutor (a one-time download)' },
  pictures: { group: 'needs', label: 'Pictures', title: 'Needs a picture model, your Mac, or your own OpenRouter account' },
  // Fertigkeit · Skill
  lesen: { group: 'skill', label: 'Lesen', title: 'Reading' },
  hoeren: { group: 'skill', label: 'Hören', title: 'Listening' },
  sprechen: { group: 'skill', label: 'Sprechen', title: 'Speaking' },
  schreiben: { group: 'skill', label: 'Schreiben', title: 'Writing' },
  wortschatz: { group: 'skill', label: 'Wortschatz', title: 'Vocabulary' },
  grammatik: { group: 'skill', label: 'Grammatik', title: 'Grammar' },
  // Niveau · Level
  a1: { group: 'level', label: 'A1', title: 'Level A1' },
  a2: { group: 'level', label: 'A2', title: 'Level A2' },
  b1: { group: 'level', label: 'B1', title: 'Level B1' },
  b2: { group: 'level', label: 'B2', title: 'Level B2' },
  c1: { group: 'level', label: 'C1', title: 'Level C1' },
  'your-level': { group: 'level', label: 'Your level', title: 'Made at the level you set, A1 to C1' },
  // Gerät · Device (only when not on all three)
  iphone: { group: 'device', label: 'iPhone', title: 'On iPhone' },
  ipad: { group: 'device', label: 'iPad', title: 'On iPad' },
  mac: { group: 'device', label: 'Mac', title: 'On the Mac' },
  pencil: { group: 'device', label: 'Apple Pencil', title: 'Made for Apple Pencil' },
  // Other
  own: { group: 'other', label: 'Your own material', title: 'Works on something you bring: a PDF, a photo, a link, a job ad' },
  leaves: { group: 'other', label: 'Leaves your device', title: 'Sends something to a service other than your own iCloud' },
  wip: { group: 'other', label: 'In progress', title: 'Not finished yet' },
} satisfies Record<string, TagDef>;

export type TagId = keyof typeof TAGS;

export const GROUP_LABEL: Record<TagGroup, string> = {
  needs: 'Braucht · Needs',
  skill: 'Fertigkeit · Skill',
  level: 'Niveau · Level',
  device: 'Gerät · Device',
  other: 'Sonst · Other',
};

export const LEVELS = ['a1', 'a2', 'b1', 'b2', 'c1'] as const;
export const NEEDS_RANK: Partial<Record<TagId, number>> = { 'no-ai': 0, 'ai-model': 1, 'apple-only': 1, tutor: 2 };

export function isTag(id: string): id is TagId {
  return Object.prototype.hasOwnProperty.call(TAGS, id);
}

export function parseTags(of: string): TagId[] {
  return of.split(/\s+/).filter(isTag);
}

/** One badge per tag, with consecutive levels folded into a range (A1–B1). */
export function badges(ids: TagId[]): { key: string; group: TagGroup; label: string; title: string }[] {
  const set = new Set(ids);
  const out: { key: string; group: TagGroup; label: string; title: string }[] = [];
  const groups: TagGroup[] = ['needs', 'skill', 'level', 'device', 'other'];
  for (const g of groups) {
    if (g === 'level') {
      const lv = LEVELS.filter((l) => set.has(l));
      // fold runs of consecutive levels
      let i = 0;
      while (i < lv.length) {
        let j = i;
        while (j + 1 < lv.length && LEVELS.indexOf(lv[j + 1]) === LEVELS.indexOf(lv[j]) + 1) j++;
        const label = i === j ? TAGS[lv[i]].label : `${TAGS[lv[i]].label}–${TAGS[lv[j]].label}`;
        out.push({ key: lv[i], group: 'level', label, title: `Level ${label}` });
        i = j + 1;
      }
      if (set.has('your-level')) out.push({ key: 'your-level', group: 'level', label: TAGS['your-level'].label, title: TAGS['your-level'].title });
      continue;
    }
    for (const [id, def] of Object.entries(TAGS) as [TagId, TagDef][]) {
      if (def.group === g && set.has(id)) out.push({ key: id, group: g, label: def.label, title: def.title });
    }
  }
  return out;
}

/**
 * Tags for a page header: everything its sections need and cover. Device tags only if every
 * section is limited to some devices; "leaves" and "In progress" stay on their sections.
 */
export function combine(sections: TagId[][]): TagId[] {
  if (!sections.length) return [];
  const all = new Set<TagId>();
  for (const s of sections) for (const t of s) all.add(t);
  const everyLimited = sections.every((s) => s.some((t) => TAGS[t].group === 'device' && t !== 'pencil'));
  return [...all].filter((t) => {
    if (t === 'leaves' || t === 'wip') return false;
    if (TAGS[t].group === 'device' && t !== 'pencil') return everyLimited;
    return true;
  });
}
