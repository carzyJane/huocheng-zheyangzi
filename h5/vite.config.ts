import { defineConfig } from 'vite';

// Use relative asset URLs so the zip also works when itch.io serves it from a nested path.
export default defineConfig({
  base: './',
  publicDir: 'public',
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    assetsInlineLimit: 0,
  },
});
