import { consultarPuente } from '../src/services/puente.js'
import { createBlank, progresoGlobal } from '../src/schema/edan.js'
import { extraer } from '../src/services/extractor.js'
import { aplicarParche } from '../src/services/merge.js'
import { construirPrompt } from '../src/services/prompt.js'

const RELATO = 'Hubo una inundación muy fuerte el 12 de marzo en el municipio de Yapacaní, Santa Cruz. Se vio afectadas 350 familias y 80 familias quedaron damnificadas en la comunidad de San Pedro. Murieron 3 niños.'
const ficha = aplicarParche(createBlank(), extraer(RELATO, createBlank()))
const FULL = construirPrompt({ formData: ficha, seccionesPendientes: ['Salud', 'Servicios Básicos'] })

const MALO = `NUNCA respondas de esta forma (está PROHIBIDO):
"¡Claro! Para poder ayudarte te pido los siguientes datos: 1. Tipo de evento 2. Fecha y hora 3. Ubicación exacta"
"Necesito que me proporciones: **Resumen** | **Detalle** | **Daños**" (tablas)
"### Qué hacer en caso de sismo" (encabezados y guías)
No pidas una lista de datos. No resumas lo que te contamaron. No des recomendaciones de seguridad.`

const FORMATO = `FORMATO DE SALIDA (obligatorio, sin excepciones):
Escribí exactamente dos frases en un solo párrafo, sin saltos de línea, sin listas, sin tablas, sin negritas, sin emojis.
Orden: 1) una frase corta de empatía o reconocimiento, 2) una pregunta que termine en "?".
Ejemplo del formato: "Lamento mucho lo ocurrido en Yapacaní, es una situación difícil para las familias. ¿Cuántas viviendas quedaron destruidas?"`

const ESTRATEGIAS = {
  'E: prompt actual completo (base)': { prompt: FULL, mensajes: [{ role: 'user', content: RELATO }] },
  'F: base + ejemplo negativo': { prompt: `${FULL}\n\n${MALO}`, mensajes: [{ role: 'user', content: RELATO }] },
  'G: base + ejemplo negativo + formato': { prompt: `${FULL}\n\n${MALO}\n\n${FORMATO}`, mensajes: [{ role: 'user', content: RELATO }] },
  'H: solo formato + rol (prompt corto)': {
    prompt: `Eres "Tutor EDAN", un entrevistador que documenta daños de desastres en Bolivia (inundación, deslizamiento, helada, sequía, incendio). No sos un asistente: no pidas datos en lista, no resumas, no des consejos.
${FORMATO}`,
    mensajes: [{ role: 'user', content: RELATO }]
  }
}

function calificar (t) {
  const x = String(t || '')
  const frases = x.split(/(?<=[.!?])\s+/).filter((s) => s.trim())
  const preguntas = (x.match(/\?/g) || []).length
  const markdown = /(^|\n)\s*(#{1,6}|[-*]\s|\d+\.\s|\|)/.test(x) || /\*\*/.test(x)
  return { largo: x.length, preguntas, frases: frases.length, markdown, ok: x.length < 420 && preguntas >= 1 && !markdown && frases.length <= 3 }
}

for (const [nombre, req] of Object.entries(ESTRATEGIAS)) {
  for (let intento = 1; intento <= 2; intento++) {
    const t0 = Date.now()
    try {
      const r = await consultarPuente(req)
      const q = calificar(r.mensaje)
      console.log(`\n${q.ok ? '✓' : '✗'} ${nombre} [intento ${intento}] (${Date.now() - t0}ms)`)
      console.log(`   largo=${q.largo} preguntas=${q.preguntas} frases=${q.frases} markdown=${q.markdown}`)
      console.log(`   "${String(r.mensaje).slice(0, 260).replace(/\n/g, ' ⏎ ')}"`)
    } catch (e) { console.log(`\n✗ ${nombre} ERROR: ${e.message}`) }
  }
}
