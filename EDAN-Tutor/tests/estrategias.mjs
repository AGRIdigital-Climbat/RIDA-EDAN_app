/**
 * Compara estrategias de prompt contra la API en vivo.
 * Uso: node tests/estrategias.mjs
 */
import { consultarPuente } from '../src/services/puente.js'

const RELATO = 'Hubo una inundación muy fuerte el 12 de marzo en el municipio de Yapacaní, Santa Cruz. Se vio afectadas 350 familias y 80 familias quedaron damnificadas en la comunidad de San Pedro. Murieron 3 niños.'

const BASE = `Eres "Tutor EDAN", un entrevistador amable que documenta daños de un evento adverso en Bolivia para un formulario oficial. Estás en una entrevista, no sos un asistente.
Reglas: máximo 3 frases cortas. Sin markdown, sin listas, sin tablas, sin encabezados. No des consejos, no ofrezcas contactos de emergencia. No inventes cifras. Validá con empatía y hacé UNA sola pregunta sobre lo que falta. Respondé en español.`

const ESTRATEGIAS = {
  'A: reglas solamente': {
    prompt: BASE,
    mensajes: [{ role: 'user', content: RELATO }]
  },

  'B: reglas + 1 ejemplo': {
    prompt: `${BASE}

Ejemplo del tono exacto que quiero:
Usuario: "Hubo una inundación en Yapacaní, se afectada 350 familias."
Tutor: "Lamento mucho lo de Yapacaní, es una situación muy difícil. ¿Cuántas de esas familias quedaron directamente damnificadas, con su vivienda dañada?"`,
    mensajes: [{ role: 'user', content: RELATO }]
  },

  'C: reglas + ejemplo + prefill de assistant': {
    prompt: `${BASE}

Ejemplo del tono exacto que quiero:
Usuario: "Hubo una inundación en Yapacaní, se afectada 350 familias."
Tutor: "Lamento mucho lo de Yapacaní, es una situación muy difícil. ¿Cuántas de esas familias quedaron directamente damnificadas, con su vivienda dañada?"`,
    mensajes: [
      { role: 'user', content: RELATO },
      { role: 'assistant', content: 'Lamento mucho lo ocurrido en Yapacaní' }
    ]
  },

  'D: prefill con instrucción de cierre': {
    prompt: `${BASE}

Terminá SIEMPRE tu respuesta con una sola pregunta.`,
    mensajes: [
      { role: 'user', content: RELATO },
      { role: 'assistant', content: 'Lamento mucho lo ocurrido en Yapacaní, es una situación muy difícil para esas familias.' }
    ]
  }
}

function calificar (t) {
  const x = String(t || '')
  const frases = x.split(/(?<=[.!?])\s+/).filter((s) => s.trim())
  return {
    largo: x.length,
    preguntas: (x.match(/[?]/g) || []).length,
    markdown: /(^|\n)\s*(#{1,6}|[-*]\s|\d+\.\s|\|)/.test(x) || /\*\*/.test(x),
    frases: frases.length,
    ok: x.length < 420 && (x.match(/[?]/g) || []).length >= 1 && !/(#{1,6}|\|)/.test(x) && frases.length <= 3
  }
}

for (const [nombre, req] of Object.entries(ESTRATEGIAS)) {
  const t0 = Date.now()
  try {
    const r = await consultarPuente(req)
    const q = calificar(r.mensaje)
    console.log(`\n${q.ok ? '✓' : '✗'} ${nombre}  (${Date.now() - t0}ms, modelo ${r.meta?.modelo})`)
    console.log(`   largo=${q.largo} preguntas=${q.preguntas} frases=${q.frases} markdown=${q.markdown}`)
    console.log(`   "${String(r.mensaje).slice(0, 300).replace(/\n/g, ' ⏎ ')}"`)
  } catch (e) {
    console.log(`\n✗ ${nombre}  ERROR: ${e.message}`)
  }
}
