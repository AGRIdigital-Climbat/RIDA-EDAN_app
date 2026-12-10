<script setup>
import { useEdanStore } from '../stores/edan.js'

const props = defineProps({
  n: { type: Number, required: true },
  titulo: { type: String, required: true },
  key_: { type: String, required: true }
})

const store = useEdanStore()

function progreso () {
  const s = store.progreso.find((x) => x.key === props.key_)
  return s ? s.valor : 0
}

function clase () {
  const v = progreso()
  return v >= 0.99 ? 'full' : v > 0 ? 'partial' : 'vacio'
}

function texto () {
  const v = progreso()
  if (v >= 0.99) return 'completo'
  if (v > 0) return `${Math.round(v * 100)}%`
  return 'vacío'
}
</script>

<template>
  <details class="section" :data-seccion="key_">
    <summary>
      <span>
        <span class="num">{{ String(n).padStart(2, '0') }}</span>{{ titulo }}
        <span :class="['badge', clase()]">{{ texto() }}</span>
      </span>
    </summary>
    <div class="sec-fields">
      <slot />
    </div>
  </details>
</template>
