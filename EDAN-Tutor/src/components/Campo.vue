<script setup>
/** Campo del panel de ficha. Escribe por ruta en el store, sin mutar el estado. */
import { computed } from 'vue'
import { useEdanStore } from '../stores/edan.js'

const props = defineProps({
  label: { type: String, required: true },
  path: { type: String, required: true },
  type: { type: String, default: 'text' },
  multilinea: { type: Boolean, default: false },
  hint: { type: String, default: '' }
})

const store = useEdanStore()

const valor = computed({
  get: () => {
    const v = pathDe(props.path)
    return v === null || v === undefined ? '' : v
  },
  set: (v) => store.fijar(props.path, v)
})

function pathDe (ruta) {
  return ruta.split('.').reduce((o, k) => (o === undefined || o === null ? o : o[k]), store.formData)
}
</script>

<template>
  <div class="field">
    <label :for="path">{{ label }}</label>
    <textarea
      v-if="multilinea" :id="path" v-model="valor" rows="2"
    />
    <input
      v-else :id="path" v-model="valor" :type="type"
      :inputmode="type === 'number' ? 'numeric' : 'text'"
    />
    <span v-if="hint" class="hint">{{ hint }}</span>
  </div>
</template>
