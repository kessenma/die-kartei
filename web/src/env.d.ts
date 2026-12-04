// YAML data files are imported through @rollup/plugin-yaml (see astro.config.mjs).
declare module '*.yml' {
  const data: any;
  export default data;
}
