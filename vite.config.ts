import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import path from 'path';
import {defineConfig, type Plugin} from 'vite';

const browserTemplateLoader: Plugin = {
  name: 'browser-template-loader',
  enforce: 'pre',
  async resolveId(source, importer, options) {
    if (!importer) return null;
    const resolved = await this.resolve(source, importer, {...options, skipSelf: true});
    if (resolved && resolved.id.replace(/\\/g, '/').endsWith('/src/utils/templateLoader.ts')) {
      return path.resolve(__dirname, 'src/utils/templateLoader.browser.ts');
    }
    return null;
  },
};

export default defineConfig(() => {
  return {
    plugins: [browserTemplateLoader, react(), tailwindcss()],
    resolve: {
      alias: {
        '@': path.resolve(__dirname, '.'),
      },
    },
    server: {
      // HMR is disabled in AI Studio via DISABLE_HMR env var.
      // Do not modify—file watching is disabled to prevent flickering during agent edits.
      hmr: process.env.DISABLE_HMR !== 'true',
      // Disable file watching when DISABLE_HMR is true to save CPU during agent edits.
      watch: process.env.DISABLE_HMR === 'true' ? null : {},
    },
  };
});
