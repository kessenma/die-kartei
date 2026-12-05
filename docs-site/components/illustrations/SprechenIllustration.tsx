import { CREAM, DAS, DER, DIE, Figure, GROUND, Ground, INK } from './shared';
import { Written, writingCss } from './handwriting';

/** Sprechen: you say it, and the tutor fixes the one word that was off. */
export function SprechenIllustration() {
  return (
    <Figure
      id="dk-sprechen"
      title="Two chat bubbles. The tutor asks: Was möchten Sie? The learner answers: Ich möchte ein Kaffee. The word ein is struck through in red and einen is written above it in green."
      css={`
        .dk-sprechen-strike { transform-box: fill-box; transform-origin: left center; animation: dk-sprechen-strike 9s ease-out infinite; }
        @keyframes dk-sprechen-strike { 0%, 20% { transform: scaleX(0); opacity: 1; } 27%, 92% { transform: scaleX(1); opacity: 1; } 96%, 100% { transform: scaleX(1); opacity: 0; } }
        @media (prefers-reduced-motion: reduce) { .dk-sprechen-strike { animation: none; } }
        ${writingCss('dk-sprechen-w', 'einen', 9, 32, 56)}
      `}
    >
      {/* The tutor */}
      <path d="M84 30 H284 a20 20 0 0 1 20 20 V66 a20 20 0 0 1 -20 20 H64 V50 a20 20 0 0 1 20 -20 Z" fill={DER} />
      <text x={184} y={65} textAnchor="middle" fontSize={18} fill="#fff">
        Was möchten Sie?
      </text>
      {/* You */}
      <path d="M312 138 H556 a20 20 0 0 1 20 20 V194 H312 a20 20 0 0 1 -20 -20 V158 a20 20 0 0 1 20 -20 Z" fill={CREAM} stroke={GROUND} strokeWidth={2} />
      <text x={316} y={173} fontSize={18} fill={INK} textLength={92} lengthAdjust="spacingAndGlyphs">
        Ich möchte
      </text>
      <text x={416} y={173} fontSize={18} fill={INK} textLength={27} lengthAdjust="spacingAndGlyphs">
        ein
      </text>
      <text x={451} y={173} fontSize={18} fill={INK} textLength={64} lengthAdjust="spacingAndGlyphs">
        Kaffee.
      </text>
      <line className="dk-sprechen-strike" x1={412} y1={167} x2={447} y2={167} stroke={DIE} strokeWidth={3} strokeLinecap="round" />
      <Written id="dk-sprechen-w" word="einen" x={394} y={124} scale={1} color={DAS} width={2.6} />
      <Ground />
    </Figure>
  );
}
