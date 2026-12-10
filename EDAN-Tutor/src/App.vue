<script setup>
import { ref, onMounted } from 'vue'
import { useEdanStore } from './stores/edan.js'
import TopBar from './components/TopBar.vue'
import ChatPanel from './components/ChatPanel.vue'
import FichaPanel from './components/FichaPanel.vue'
import ZonaImpresion from './components/ZonaImpresion.vue'
import EstadoTutor from './components/EstadoTutor.vue'

const store = useEdanStore()
const vista = ref('chat')

onMounted(() => store.iniciar())
</script>

<template>
  <div class="app">
    <TopBar />

    <div class="mobiletabs" role="tablist">
      <button
        role="tab" :aria-selected="vista === 'chat'"
        :class="{ active: vista === 'chat' }"
        @click="vista = 'chat'"
      >Conversación</button>
      <button
        role="tab" :aria-selected="vista === 'ficha'"
        :class="{ active: vista === 'ficha' }"
        @click="vista = 'ficha'"
      >Ficha EDAN ({{ store.porcentajeGlobal }}%)</button>
    </div>

    <div class="main">
      <ChatPanel :class="{ hide: vista !== 'chat' }" />
      <FichaPanel :class="{ show: vista === 'ficha' }" />
    </div>

    <ZonaImpresion />
    <EstadoTutor />
  </div>
</template>
