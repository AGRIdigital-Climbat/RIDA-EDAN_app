<script setup>
import { useEdanStore } from '../stores/edan.js'

const store = useEdanStore()

function reiniciar () {
  if (confirm('¿Reiniciar la conversación y borrar la ficha actual?\n\nSe perderán todos los datos capturados en este dispositivo.')) {
    store.reiniciar()
  }
}
</script>

<template>
  <header class="topbar">
    <div class="brand">
      <div class="mark" aria-hidden="true">ED</div>
      <div>
        <h1>Tutor EDAN</h1>
        <p>Entrevista guiada · Evaluación de Daños y Análisis de Necesidades</p>
      </div>
    </div>
    <div class="topbar-actions">
      <button class="btn" @click="reiniciar" title="Empezar de nuevo">↺ <span>Reiniciar</span></button>
      <button class="btn primary" @click="store.exportar()" title="Exportar o imprimir">
        ⭳ <span>Exportar</span>
      </button>
    </div>
  </header>

  <div v-if="store.errorConexion" class="aviso error">
    <span>{{ store.errorConexion }}</span>
    <button @click="store.errorConexion = null" aria-label="Descartar aviso">×</button>
  </div>
  <div v-else-if="store.aviso" class="aviso info">
    <span>{{ store.aviso.texto }}</span>
    <button @click="store.aviso = null" aria-label="Descartar aviso">×</button>
  </div>
</template>
