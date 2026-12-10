<script setup>
import { ref, nextTick, watch } from 'vue'
import { useEdanStore } from '../stores/edan.js'

const store = useEdanStore()
const texto = ref('')
const log = ref(null)
const reconocimiento = ref(null)
const escuchando = ref(false)
const vozDisponible = ref(true)

async function desplazar () {
  await nextTick()
  if (log.value) log.value.scrollTop = log.value.scrollHeight
}

watch(() => store.mensajes.length, desplazar)
watch(() => store.escribiendo, desplazar)
configurarVoz()

function configurarVoz () {
  if (!('speechSynthesis' in window)) store.vozActivada = false
  const SR = window.SpeechRecognition || window.webkitSpeechRecognition
  if (!SR) { vozDisponible.value = false; return }
  const r = new SR()
  r.lang = 'es-BO'
  r.continuous = false
  r.interimResults = false
  r.onresult = (e) => {
    texto.value = e.results[0][0].transcript
    enviar()
  }
  r.onend = () => { escuchando.value = false }
  r.onerror = (e) => {
    escuchando.value = false
    if (e?.error === 'not-allowed') store.errorConexion = 'El navegador no permitió usar el micrófono.'
    if (e?.error === 'network') store.errorConexion = 'El reconocimiento de voz necesita internet.'
  }
  reconocimiento.value = r
}

function alternarMic () {
  if (!reconocimiento.value) return
  if (escuchando.value) { reconocimiento.value.stop(); escuchando.value = false; return }
  window.speechSynthesis?.cancel()
  try {
    reconocimiento.value.start()
    escuchando.value = true
  } catch (err) {
    store.errorConexion = 'No se pudo activar el micrófono en este navegador.'
  }
}

function alTeclear (e) {
  if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); enviar() }
}

function enviar () {
  const t = texto.value.trim()
  if (!t || store.escribiendo) return
  texto.value = ''
  store.enviar(t)
}

/** El textarea crece con el contenido, hasta el máximo que fija el CSS. */
function autoAlto (e) {
  e.target.style.height = 'auto'
  e.target.style.height = `${Math.min(e.target.scrollHeight, 96)}px`
}
</script>

<template>
  <section id="chatCol">
    <div class="chatlog" ref="log" aria-live="polite">
      <template v-for="(m, i) in store.mensajes" :key="i">
        <div v-if="m.role === 'sys'" class="msg sys">{{ m.content }}</div>
        <div v-else :class="['msg', m.role === 'user' ? 'user' : 'tutor']">{{ m.content }}</div>
      </template>

      <div v-if="store.ultimaActualizacion.length" class="capturado">
        Anotado en la ficha: {{ store.ultimaActualizacion.join(' · ') }}
      </div>

      <div v-if="store.escribiendo" class="typing-row">
        <div class="typing dots">El tutor está escribiendo</div>
        <!-- Si el tutor se cuelga, la persona nunca queda esperando sin salida. -->
        <button class="cancelar" @click="store.cancelar()">Cancelar</button>
      </div>

      <p v-if="store.esperaLarga && store.escribiendo" class="espera">
        El modelo está pensando… esto puede tardar hasta un minuto.
      </p>

      <p v-if="store.ultimoProveedor" class="proveedor">
        {{ store.ultimoProveedor.proveedor }} · {{ store.ultimoProveedor.modelo }}
      </p>
    </div>

    <div class="inputbar">
      <button
        class="mic" :class="{ listening: escuchando }" @click="alternarMic"
        :title="vozDisponible ? 'Hablar' : 'Este navegador no reconoce voz'"
        :aria-label="escuchando ? 'Detener dictado' : 'Dictar por voz'"
      >🎙️</button>
      <textarea
        v-model="texto" rows="1" enterkeyhint="send" @keydown="alTeclear" @input="autoAlto"
        placeholder="Escribe o usa el micrófono…" aria-label="Mensaje para el tutor"
        :disabled="store.escribiendo"
      />
      <button class="send" @click="enviar" :disabled="!texto.trim() || store.escribiendo" aria-label="Enviar">➤</button>
    </div>
  </section>
</template>
