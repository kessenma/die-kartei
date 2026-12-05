import { CREAM, DER, Figure, GOLD, GROUND, Ground, INK } from './shared';
import { Written, writingCss } from './handwriting';

const ARCS = [54, 76, 98];

/** Hören: you hear it once, with nothing to read, and write down what you heard. */
export function HoerenIllustration() {
  return (
    <Figure
      id="dk-hoeren"
      viewBox="0 30 640 222"
      title="A round speaker sends out three sound waves; on a ruled pad beside it, the words das Haus are then written by hand."
      css={`
        .dk-hoeren-arc { animation: dk-hoeren-arc 9s ease-out infinite; opacity: 0.25; }
        @keyframes dk-hoeren-arc { 0%, 2% { opacity: 0.15; } 8% { opacity: 1; } 22%, 100% { opacity: 0.25; } }
        @media (prefers-reduced-motion: reduce) { .dk-hoeren-arc { animation: none; opacity: 0.7; } }
        ${writingCss('dk-hoeren-w', 'das Haus', 9, 32, 74)}
      `}
    >
      {/* The speaker */}
      <circle cx={130} cy={132} r={36} fill={GOLD} />
      <circle cx={130} cy={132} r={12} fill={INK} />
      {ARCS.map((r, i) => (
        <path
          key={r}
          className="dk-hoeren-arc"
          style={{ animationDelay: `${i * 0.45}s` }}
          d={`M${(130 + 0.766 * r).toFixed(1)} ${(132 - 0.643 * r).toFixed(1)} A ${r} ${r} 0 0 1 ${(130 + 0.766 * r).toFixed(1)} ${(132 + 0.643 * r).toFixed(1)}`}
          fill="none"
          stroke={DER}
          strokeWidth={5}
          strokeLinecap="round"
        />
      ))}
      {/* The pad you write on */}
      <rect x={316} y={66} width={264} height={130} rx={8} fill={CREAM} stroke={GROUND} strokeWidth={2} />
      <line x1={336} y1={142} x2={560} y2={142} stroke={GROUND} strokeWidth={1.5} opacity={0.45} />
      <line x1={336} y1={174} x2={560} y2={174} stroke={GROUND} strokeWidth={1.5} opacity={0.45} />
      <Written id="dk-hoeren-w" word="das Haus" x={350} y={132} scale={1.3} color="#3b3b3b" width={2.6} />
      <Ground />
    </Figure>
  );
}
