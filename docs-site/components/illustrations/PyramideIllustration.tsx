import { DAS, DER, Figure, GOLD, GROUND, Ground } from './shared';

const APEX = { x: 300, y: 26 };
const BASE = 230;
const HALF = 196;
const STEP = 34;
const half = (y: number) => (HALF * (y - APEX.y)) / (BASE - APEX.y);
const layer = (k: number) => {
  const yb = BASE - k * STEP;
  const yt = yb - STEP + 5;
  return `${APEX.x - half(yb)},${yb} ${APEX.x + half(yb)},${yb} ${APEX.x + half(yt)},${yt} ${APEX.x - half(yt)},${yt}`;
};

/** Fortschritt: the Lernpyramide. Six layers; the lower ones are built, one is going up, the rest is still a plan. */
export function PyramideIllustration() {
  return (
    <Figure
      id="dk-pyramide"
      title="A pyramid of six layers, from Fundament at the bottom to Spitze at the top. The two lowest layers are solid, the third is being built, and the top three are dashed outlines."
      css={`
        .dk-pyramide-build { transform-box: fill-box; transform-origin: center bottom; animation: dk-pyramide-build 7s ease-in-out infinite; }
        .dk-pyramide-plan { stroke-dasharray: 5 7; animation: dk-pyramide-plan 2.4s linear infinite; }
        @keyframes dk-pyramide-build { 0%, 8% { transform: scaleY(0.12); } 60%, 90% { transform: scaleY(1); } 100% { transform: scaleY(0.12); } }
        @keyframes dk-pyramide-plan { to { stroke-dashoffset: -24; } }
        @media (prefers-reduced-motion: reduce) { .dk-pyramide-build, .dk-pyramide-plan { animation: none; } }
      `}
    >
      <polygon points={layer(0)} fill={DER} />
      <polygon points={layer(1)} fill={DAS} />
      <polygon className="dk-pyramide-plan" points={layer(2)} fill="none" stroke={GROUND} strokeWidth={2} strokeLinejoin="round" />
      {/* The layer going up */}
      <polygon className="dk-pyramide-build" points={layer(2)} fill={GOLD} />
      {[3, 4, 5].map((k) => (
        <polygon key={k} className="dk-pyramide-plan" points={layer(k)} fill="none" stroke={GROUND} strokeWidth={2} strokeLinejoin="round" />
      ))}
      <line x1={APEX.x + half(BASE - 14) + 10} y1={BASE - 14} x2={528} y2={BASE - 14} stroke={GROUND} strokeWidth={1.5} opacity={0.6} />
      <text x={536} y={BASE - 9} fontSize={14} fill="currentColor">
        Fundament
      </text>
      <line x1={APEX.x + half(BASE - 5 * STEP - 14) + 10} y1={BASE - 5 * STEP - 14} x2={528} y2={BASE - 5 * STEP - 14} stroke={GROUND} strokeWidth={1.5} opacity={0.6} />
      <text x={536} y={BASE - 5 * STEP - 9} fontSize={14} fill="currentColor">
        Spitze
      </text>
      <Ground y={BASE + 4} />
    </Figure>
  );
}
