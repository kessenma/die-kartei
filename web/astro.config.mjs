// @ts-check
import { defineConfig } from 'astro/config';
import yaml from '@rollup/plugin-yaml';

// Static site for diekartei.app. `astro build` writes plain HTML/CSS/JS to dist/,
// which nginx serves (see Dockerfile / nginx.conf).
export default defineConfig({
  site: 'https://diekartei.app',
  output: 'static',
  trailingSlash: 'ignore',
  build: { format: 'directory' },
  // The ported articles are hand-written HTML with inline-block layouts and
  // whitespace-sensitive <pre>/SVG text: keep the markup byte-for-byte.
  compressHTML: false,
  vite: { plugins: [yaml()] },
});
