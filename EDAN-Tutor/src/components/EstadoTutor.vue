<script setup>
/**
 * Pie de diagnostico. A simple vista dice:
 *  - que version esta cargada (para descartar cache vieja),
 *  - a que direccion esta hablando la app,
 *  - y si el guardian responde de verdad.
 * Un guardian caido se ve en 2 segundos, en vez de un cursor girando eterno.
 */
import { ref, onMounted, onUnmounted } from 'vue'
import { PUENTE_URL } from '../services/puente.js'

const build = typeof __BUILD_ID__ !== 'undefined' ? __BUILD_ID__ : 'sin-id'
const estado = ref('probando')
let temporizador = null

async function comprobar () {
  try {
    const ctrl = new AbortController()
    const t = setTimeout(() => ctrl.abort(), 4000)
    const r = await fetch(`${PUENTE_URL.replace(/\/chat$/, '')}/healthz`, {
      signal: ctrl.signal, cache: 'no-store'
    })
    clearTimeout(t)
    estado.value = r.ok ? 'ok' : 'error'
  } catch {
    estado.value = 'caido'
  }
}

onMounted(() => { comprobar(); temporizador = setInterval(comprobar, 15000) })
onUnmounted(() => clearInterval(temporizador))
</script>

<template>
  <footer class="estado" :class="estado">
    <span class="punto" />
    <span class="txt">
      build <b>{{ build }}</b> ·
      {{ estado === 'ok' ? 'guardián conectado' : estado === 'error' ? 'guardián con error' : estado === 'caido' ? 'SIN CONEXIÓN al guardián' : 'comprobando…' }}
      · {{ PUENTE_URL }}
    </span>
  </footer>
</template>
