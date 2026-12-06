import defaultMdxComponents from 'fumadocs-ui/mdx';
import { Step, Steps } from 'fumadocs-ui/components/steps';
import { Tab, Tabs } from 'fumadocs-ui/components/tabs';
import type { MDXComponents } from 'mdx/types';
import { IconCard } from './icon-card';
import { AndroidIllustration } from './illustrations/AndroidIllustration';
import { BuildIllustration } from './illustrations/BuildIllustration';
import { FaelleIllustration } from './illustrations/FaelleIllustration';
import { HoerenIllustration } from './illustrations/HoerenIllustration';
import { LeitnerIllustration } from './illustrations/LeitnerIllustration';
import { NeedsIllustration } from './illustrations/NeedsIllustration';
import { PyramideIllustration } from './illustrations/PyramideIllustration';
import { SchreibblattIllustration } from './illustrations/SchreibblattIllustration';
import { SprechenIllustration } from './illustrations/SprechenIllustration';
import { WechselIllustration } from './illustrations/WechselIllustration';
import { KarteiIllustration } from './illustrations/KarteiIllustration';
import { RoadmapIllustration } from './illustrations/RoadmapIllustration';
import { SyncIllustration } from './illustrations/SyncIllustration';
import { Annotated, Screen, Screens } from './screens';
import { OpenRouterMark } from './openrouter-mark';
import { Shot, Shots } from './shot';
import { Tags } from './tags';
import { TagFinder } from './tag-finder';

/**
 * Components available in every MDX page without importing, including the illustrations and the
 * app screenshots (Shot/Shots: placeholder until the image exists; Screen, Screens, Annotated: older).
 * OpenRouterMark: OpenRouter's official logo, only where a page names OpenRouter.
 * Defaults include Callout, Card/Cards, code blocks (with copy button) and tables.
 */
export function getMDXComponents(components?: MDXComponents) {
  return {
    ...defaultMdxComponents,
    Step,
    Steps,
    Tab,
    Tabs,
    IconCard,
    AndroidIllustration,
    BuildIllustration,
    KarteiIllustration,
    FaelleIllustration,
    HoerenIllustration,
    LeitnerIllustration,
    NeedsIllustration,
    PyramideIllustration,
    SchreibblattIllustration,
    SprechenIllustration,
    WechselIllustration,
    RoadmapIllustration,
    SyncIllustration,
    OpenRouterMark,
    Annotated,
    Screen,
    Screens,
    Shot,
    Shots,
    Tags,
    TagFinder,
    ...components,
  } satisfies MDXComponents;
}

export const useMDXComponents = getMDXComponents;

declare global {
  type MDXProvidedComponents = ReturnType<typeof getMDXComponents>;
}
