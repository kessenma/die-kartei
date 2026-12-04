#!/usr/bin/env node
// Copies the shared brand files (this folder) into a site's public/ folder.
// Run by each site's `predev` / `prebuild` npm script:
//   node ../brand/sync.mjs web
//   node ../brand/sync.mjs docs-site
// The copies are build output: they're gitignored in the sites, so edit the files here.
// In Docker the build stage copies brand/ to /brand, next to the site's /site folder,
// so the same relative path works there.
import { copyFileSync, mkdirSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const brand = dirname(fileURLToPath(import.meta.url));
const site = process.argv[2];

// [source in brand/, destination in the site's public/]. A source ending in "/"
// copies every file in that folder.
const targets = {
  web: [
    ['app-icon.png', 'icon.png'],
    ['app-icon.png', 'assets/img/article/kartei-icon.png'],
    ['app-store/', 'brand/app-store/'],
    ['model-logos/', 'assets/img/article/'],
  ],
  'docs-site': [
    ['app-icon.png', 'icon.png'],
    ['app-store/', 'brand/app-store/'],
    ['openrouter/', 'brand/openrouter/'],
  ],
};

if (!targets[site]) {
  console.error(`usage: node brand/sync.mjs <${Object.keys(targets).join('|')}>`);
  process.exit(1);
}

const pub = join(process.cwd(), 'public');
let n = 0;
for (const [src, dest] of targets[site]) {
  const files = src.endsWith('/')
    ? readdirSync(join(brand, src)).filter((f) => !f.startsWith('.')).map((f) => [src + f, dest + f])
    : [[src, dest]];
  for (const [from, to] of files) {
    mkdirSync(dirname(join(pub, to)), { recursive: true });
    copyFileSync(join(brand, from), join(pub, to));
    n++;
  }
}
console.log(`brand: copied ${n} files into ${site}/public/`);
