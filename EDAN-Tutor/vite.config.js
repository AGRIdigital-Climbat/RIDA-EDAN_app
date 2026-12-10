import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

// ID unico por build: es lo que permite saber, desde la pantalla del celu,
// que version esta cargada sin adivinar.
const BUILD_ID = new Date().toISOString().replace(/[-:T]/g, '').slice(4, 14)

export default defineConfig({
  plugins: [vue()],
  base: './',
  define: { __BUILD_ID__: JSON.stringify(BUILD_ID) },
  server: { host: true, port: 5173 },
  build: { outDir: 'dist', assetsDir: 'assets', target: 'es2020' }
})
