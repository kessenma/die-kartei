import { AKKUSATIV, DATIV, Figure, GROUND, Ground } from './shared';

/** Präpositionen: the two-way test. Moving somewhere (Wohin?) takes Akkusativ; being there (Wo?) takes Dativ. */
export function WechselIllustration() {
  return (
    <Figure
      id="dk-wechsel"
      title="Two boxes. On the left a ball rolls into the box: Wohin? Akkusativ, in den Karton. On the right a ball lies in the box: Wo? Dativ, im Karton."
      css={`
        .dk-wechsel-roll { animation: dk-wechsel-roll 6s cubic-bezier(0.45, 0, 0.3, 1) infinite; }
        .dk-wechsel-way { stroke-dasharray: 2 10; animation: dk-wechsel-way 1.8s linear infinite; }
        .dk-wechsel-rest { transform-box: fill-box; transform-origin: center; animation: dk-wechsel-rest 4s ease-in-out infinite; }
        .dk-wechsel-akk { fill: ${AKKUSATIV}; }
        .dk-wechsel-dat { fill: ${DATIV}; }
        .dark .dk-wechsel-akk { fill: #F79542; }
        .dark .dk-wechsel-dat { fill: #36C3D2; }
        @keyframes dk-wechsel-roll {
          0% { transform: translate(0, 0); opacity: 0; }
          6%, 12% { transform: translate(0, 0); opacity: 1; }
          40% { transform: translate(92px, 6px); }
          58%, 86% { transform: translate(128px, 103px); opacity: 1; }
          94%, 100% { transform: translate(128px, 103px); opacity: 0; }
        }
        @keyframes dk-wechsel-way { to { stroke-dashoffset: -24; } }
        @keyframes dk-wechsel-rest { 0%, 100% { transform: scale(1); } 50% { transform: scale(1.08); } }
        @media (prefers-reduced-motion: reduce) { .dk-wechsel-roll, .dk-wechsel-way, .dk-wechsel-rest { animation: none; } }
      `}
    >
      {/* Wohin? The ball is on its way into the box */}
      <text x={64} y={46} fontSize={22} fontWeight={600} fill="currentColor">
        Wohin?
      </text>
      <text x={64} y={68} fontSize={14} fill="currentColor">
        <tspan className="dk-wechsel-akk" fontWeight={600}>
          Akkusativ
        </tspan>{' '}
        · in den Karton
      </text>
      <path className="dk-wechsel-way" d="M110 112 C 160 112, 208 122, 212 186" fill="none" stroke={AKKUSATIV} strokeWidth={3.5} strokeLinecap="round" />
      <path d="M170 164 V232 H258 V164" fill="none" stroke={GROUND} strokeWidth={5} strokeLinecap="round" strokeLinejoin="round" />
      <circle className="dk-wechsel-roll" cx={86} cy={112} r={15} fill={AKKUSATIV} />

      {/* Wo? The ball is in the box */}
      <text x={372} y={46} fontSize={22} fontWeight={600} fill="currentColor">
        Wo?
      </text>
      <text x={372} y={68} fontSize={14} fill="currentColor">
        <tspan className="dk-wechsel-dat" fontWeight={600}>
          Dativ
        </tspan>{' '}
        · im Karton
      </text>
      <path d="M478 164 V232 H566 V164" fill="none" stroke={GROUND} strokeWidth={5} strokeLinecap="round" strokeLinejoin="round" />
      <circle className="dk-wechsel-rest" cx={522} cy={215} r={15} fill={DATIV} />
      <Ground />
    </Figure>
  );
}
