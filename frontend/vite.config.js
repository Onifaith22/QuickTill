import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';
import { products } from './src/products.js';

export default defineConfig({
  plugins: [
    react(),
    {
      name: 'expose-product-catalogue',
      generateBundle() {
        this.emitFile({
          type: 'asset',
          fileName: 'products.json',
          source: JSON.stringify(products),
        });
      },
    },
  ],
});
