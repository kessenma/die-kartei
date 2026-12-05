import { ALUMINIUM, CREAM, DER, DIE, Figure, GROUND, Ground, INK } from './shared';

const BOXES = [96, 208, 320, 432, 544];

/** Karten: the Leitner boxes. Right answers move a card up a box; a wrong one sends it back to box 1. */
export function LeitnerIllustration() {
  return (
    <Figure
      id="dk-leitner"
      viewBox="0 52 640 200"
      title="Five numbered boxes in a row. A card hops from box 1 to box 2 to box 3, then a wrong answer turns it red and sends it back to box 1."
      css={`
        .dk-leitner-card { animation: dk-leitner-hop 11s ease-in-out infinite; }
        .dk-leitner-edge { animation: dk-leitner-edge 11s linear infinite; }
        @keyframes dk-leitner-hop {
          0%, 8% { transform: translate(0, 0); }
          14% { transform: translate(56px, -66px); }
          20%, 34% { transform: translate(112px, 0); }
          40% { transform: translate(168px, -66px); }
          46%, 61% { transform: translate(224px, 0); }
          63% { transform: translate(218px, 0); }
          65% { transform: translate(230px, 0); }
          67%, 70% { transform: translate(224px, 0); }
          79% { transform: translate(112px, -80px); }
          88%, 100% { transform: translate(0, 0); }
        }
        @keyframes dk-leitner-edge { 0%, 61% { stroke: ${DER}; } 63%, 90% { stroke: ${DIE}; } 95%, 100% { stroke: ${DER}; } }
        @media (prefers-reduced-motion: reduce) { .dk-leitner-card, .dk-leitner-edge { animation: none; } }
      `}
    >
      {/* The way up, one box at a time */}
      {BOXES.slice(0, -1).map((x, i) => (
        <path key={x} d={`M${x} 136 Q ${x + 56} 74 ${BOXES[i + 1]} 136`} fill="none" stroke={GROUND} strokeWidth={2.5} strokeLinecap="round" strokeDasharray="2 9" opacity={0.6} />
      ))}
      {/* The card, standing in box 1 (drawn first so the box fronts cover its foot) */}
      <g className="dk-leitner-card">
        <rect className="dk-leitner-edge" x={72} y={144} width={48} height={40} rx={5} fill={CREAM} stroke={DER} strokeWidth={4} />
        <rect x={82} y={156} width={28} height={5} rx={2.5} fill={INK} />
      </g>
      {BOXES.map((x, i) => (
        <g key={x}>
          <rect x={x - 38} y={176} width={76} height={58} rx={8} fill={ALUMINIUM} stroke={GROUND} strokeWidth={3} />
          <text x={x} y={214} textAnchor="middle" fontSize={22} fontWeight={600} fill={INK}>
            {i + 1}
          </text>
        </g>
      ))}
      <Ground />
    </Figure>
  );
}
