import { consultarPuente } from '../src/services/puente.js'
import { PUENTE_URL } from '../src/services/puente.js'

// 1) Persona completamente distinta: si igual habla de "tipo de evento", el servidor manda.
const PRUEBAS = [
  ['chef de cocina', 'Eres un chef de cocina peruano. Responde solo con recetas breves, sin preguntas.'],
  ['poeta', 'Eres un poeta. Escribe un verso corto sobre la lluvia. Nada más.'],
  ['abogado', 'Eres un abogado especialista en contratos. Explica en 2 frases qué es una cláusula de_force majeure.']
]

console.log('=== 1) ¿EL SERVIDOR SOBRESCRIBE EL PROMPT? ===')
for (const [nombre, prompt] of PRUEBAS) {
  try {
    const r = await consultarPuente({ prompt, mensajes: [{ role: 'user', content: 'Hola' }] })
    const t = String(r.mensaje || '')
    const speaksLikeReport = /tipo de evento|incidente|reporte|denuncia/i.test(t)
    console.log(`  ${nombre.padEnd(16)} → ${speaksLikeReport ? 'SOBRESCRITO ✗' : 'ok ✓'}`)
    console.log(`     "${t.slice(0, 180).replace(/\n/g, ' ⏎ ')}"`)
  } catch (e) { console.log(`  ${nombre}: ERROR ${e.message}`) }
}

console.log('\n=== 2) ¿QUÉ EXPONE EL SERVIDOR? ===')
for (const ruta of ['/', '/docs', '/openapi.json', '/salud', '/health']) {
  try {
    const res = await fetch(PUENTE_URL + ruta)
    const txt = await res.text()
    console.log(`  ${ruta} → ${res.status} ${txt.slice(0, 300).replace(/\n/g, ' ')}`)
  } catch (e) { console.log(`  ${ruta} → ERROR ${e.message}`) }
}
