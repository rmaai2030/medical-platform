import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// Relative paths, so the built page works from whatever folder or link it is served at.
export default defineConfig({
  base: './',
  plugins: [react()],
  build: { outDir: 'dist', assetsInlineLimit: 0, chunkSizeWarningLimit: 900 },
});
