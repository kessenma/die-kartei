import { AKKUSATIV, DATIV, Figure, GENITIV, GROUND, NOMINATIV } from './shared';

const STOPS = [
  { x: 92, letter: 'N', name: 'Nominativ', color: NOMINATIV },
  { x: 206, letter: 'A', name: 'Akkusativ', color: AKKUSATIV },
  { x: 320, letter: 'D', name: 'Dativ', color: DATIV },
  { x: 434, letter: 'G', name: 'Genitiv', color: GENITIV },
];
const END = 548;
const Y = 108;
const R = 32;

/** Grammatik: one path through the four cases, in the app's case colours, ending at all four together. */
export function FaelleIllustration() {
  return (
    <Figure
      id="dk-faelle"
      viewBox="0 0 640 200"
      title="A path of five circles: Nominativ, Akkusativ, Dativ, Genitiv, each in its own colour, then one circle with all four colours. A ring moves along the path from one to the next."
      css={`
        .dk-faelle-link { stroke-dasharray: 2 9; animation: dk-faelle-link 1.8s linear infinite; }
        .dk-faelle-ring { animation: dk-faelle-ring 12s ease-in-out infinite; }
        @keyframes dk-faelle-link { to { stroke-dashoffset: -22; } }
        @keyframes dk-faelle-ring {
          0%, 12% { transform: translateX(0); opacity: 1; }
          19%, 31% { transform: translateX(114px); }
          38%, 50% { transform: translateX(228px); }
          57%, 69% { transform: translateX(342px); }
          76%, 92% { transform: translateX(456px); opacity: 1; }
          97%, 100% { transform: translateX(456px); opacity: 0; }
        }
        @media (prefers-reduced-motion: reduce) { .dk-faelle-link, .dk-faelle-ring { animation: none; } }
      `}
    >
      {[...STOPS.map((s) => s.x), END].slice(0, -1).map((x) => (
        <line key={x} className="dk-faelle-link" x1={x + R + 8} y1={Y} x2={x + 114 - R - 8} y2={Y} stroke={GROUND} strokeWidth={3} strokeLinecap="round" />
      ))}
      {STOPS.map((s) => (
        <g key={s.name}>
          <circle cx={s.x} cy={Y} r={R} fill={s.color} />
          <text x={s.x} y={Y + 9} textAnchor="middle" fontSize={26} fontWeight={600} fill="#fff">
            {s.letter}
          </text>
          <text x={s.x} y={Y + 66} textAnchor="middle" fontSize={13} fill="currentColor">
            {s.name}
          </text>
        </g>
      ))}
      {/* Alle Fälle: the four colours in one circle */}
      <path d={`M${END} ${Y} L${END} ${Y - R} A${R} ${R} 0 0 1 ${END + R} ${Y} Z`} fill={AKKUSATIV} />
      <path d={`M${END} ${Y} L${END + R} ${Y} A${R} ${R} 0 0 1 ${END} ${Y + R} Z`} fill={DATIV} />
      <path d={`M${END} ${Y} L${END} ${Y + R} A${R} ${R} 0 0 1 ${END - R} ${Y} Z`} fill={GENITIV} />
      <path d={`M${END} ${Y} L${END - R} ${Y} A${R} ${R} 0 0 1 ${END} ${Y - R} Z`} fill={NOMINATIV} />
      <text x={END} y={Y + 66} textAnchor="middle" fontSize={13} fill="currentColor">
        Alle Fälle
      </text>
      <circle className="dk-faelle-ring" cx={STOPS[0].x} cy={Y} r={R + 8} fill="none" stroke="currentColor" strokeWidth={3} />
    </Figure>
  );
}
