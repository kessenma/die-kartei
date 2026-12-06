import { ALUMINIUM, CREAM, DAS, DER, DIE, Figure, GOLD, GROUND, Ground, INK } from './shared';
import { Written, writingCss, type WrittenWord } from './handwriting';

const ROWS: { article: string; noun: string; word: WrittenWord; color: string; y: number }[] = [
  { article: 'das', noun: 'Haus', word: 'das Haus', color: DAS, y: 86 },
  { article: 'die', noun: 'Lampe', word: 'die Lampe', color: DIE, y: 138 },
  { article: 'der', noun: 'Tisch', word: 'der Tisch', color: DER, y: 190 },
];
const PENCIL = '#3b3b3b';

/** Schreibblatt: the word is printed once, and you write it out beside it, row after row. */
export function SchreibblattIllustration() {
  return (
    <Figure
      id="dk-blatt"
      title="A ruled sheet with three German words printed on the left. Each one is written out by hand beside it, one row after the other."
      css={ROWS.map((r, i) => writingCss(`dk-blatt-w${i}`, r.word, 12, 4 + i * 29, 28 + i * 29)).join('')}
    >
      <rect x={140} y={28} width={360} height={196} rx={8} fill={CREAM} stroke={GROUND} strokeWidth={2} />
      <line x1={292} y1={44} x2={292} y2={208} stroke={GROUND} strokeWidth={1.5} opacity={0.45} />
      {ROWS.map((r, i) => (
        <g key={r.word}>
          <line x1={160} y1={r.y + 8} x2={480} y2={r.y + 8} stroke={GROUND} strokeWidth={1.5} opacity={0.45} />
          <text x={166} y={r.y} fontSize={18} fill={INK}>
            <tspan fill={r.color} fontWeight={600}>
              {r.article}
            </tspan>{' '}
            {r.noun}
          </text>
          <Written id={`dk-blatt-w${i}`} word={r.word} x={310} y={r.y} scale={0.95} color={PENCIL} />
        </g>
      ))}
      {/* The pencil, resting beside the sheet */}
      <g transform="translate(560 148) rotate(24)">
        <rect x={-7} y={-78} width={14} height={14} rx={3} fill={DIE} />
        <rect x={-7} y={-66} width={14} height={6} fill={ALUMINIUM} />
        <rect x={-7} y={-60} width={14} height={104} fill={GOLD} />
        <path d="M-7 44 H7 L0 66 Z" fill={CREAM} stroke={GROUND} strokeWidth={1} />
        <path d="M-2.4 58.5 H2.4 L0 66 Z" fill={INK} />
      </g>
      <Ground />
    </Figure>
  );
}
