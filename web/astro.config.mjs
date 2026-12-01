import { defineConfig } from 'astro/config';
import sitemap from '@astrojs/sitemap';
import tailwindcss from '@tailwindcss/vite';

const buildDate = new Date().toISOString().slice(0, 10);

// https://astro.build/config
export default defineConfig({
  site: 'https://jmanuelrosa.github.io',
  base: '/triage/',
  trailingSlash: 'ignore',
  // Astro 7's default ('jsx') strips the spaces around inline <code> in the copy.
  compressHTML: true,
  integrations: [sitemap()],
  vite: {
    plugins: [tailwindcss()],
    define: {
      __BUILD_DATE__: JSON.stringify(buildDate),
    },
  },
});
