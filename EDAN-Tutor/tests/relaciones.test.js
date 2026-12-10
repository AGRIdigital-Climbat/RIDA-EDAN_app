import { test } from 'node:test'
import assert from 'node:assert/strict'
import { extraer } from '../src/services/extractor.js'
import { fusionar, agregarFila } from '../src/services/merge.js'
import { createBlank, SECCIONES } from '../src/schema/edan.js'

/**
 * Relaciones 1:n — varias filas del mismo tipo deben poder existir a la vez.
 * El formulario distingue:
 *   1:n  agricultura, pecuario, infraVial, infraPublica, salud.danos,
 *        educacionDanios, educacionAfectacion, comunidades
 *   1:1  impactoPoblacion (4 grupos), primeraRespuesta (3 equipos),
 *        proteccion (7 grupos), necesidadesHumanitarias (10 ítems)
 */

test('agricultura: varios cultivos en un solo mensaje (1:n)', () => {
  const p = extraer('Se afectaron 120 ha de maíz, 40 ha de papa y 15 ha de soya.', createBlank())
  assert.equal(p.agricultura.length, 3)
  assert.deepEqual(p.agricultura.map((a) => a.cultivo), ['Maíz', 'Papa', 'Soya'])
  assert.deepEqual(p.agricultura.map((a) => a.hasAfectadas), ['120', '40', '15'])
})

test('pecuario: varias especies en un solo mensaje (1:n)', () => {
  const p = extraer('Murieron 15 vacas y 30 ovejas, y quedaron afectadas 12 cabras.', createBlank())
  const especies = p.pecuario.map((x) => x.especie)
  assert.ok(especies.length >= 2, `esperaba 2+ especies, obtuve ${JSON.stringify(especies)}`)
  assert.ok(especies.includes('Vacas'))
  assert.ok(especies.includes('Ovejas'))
})

test('infraestructura vial: varios puentes (1:n)', () => {
  const p = extraer('El puente viejo quedó cortado 2 km y el puente nuevo 1 km de daño total.', createBlank())
  assert.ok(p.infraVial.length >= 2, `esperaba 2+ vías, obtuve ${JSON.stringify(p.infraVial)}`)
})

test('la persona puede agregar filas a mano sin límite fijo', () => {
  let d = createBlank()
  for (let i = 0; i < 5; i++) d = agregarFila(d, 'agricultura', () => ({ cultivo: `cultivo${i}`, hasAfectadas: '', hasPerdidas: '', necesidades: '' }))
  assert.equal(d.agricultura.length, 5)
})

test('las filas a mano sobreviven a una actualización posterior de la IA', () => {
  let d = createBlank()
  d = agregarFila(d, 'agricultura', () => ({ cultivo: 'Trigo', hasAfectadas: '30', hasPerdidas: '', necesidades: '' }))
  d = agregarFila(d, 'agricultura', () => ({ cultivo: 'Avena', hasAfectadas: '10', hasPerdidas: '', necesidades: '' }))
  // La IA responde con un solo cultivo detectado en su mensaje.
  fusionar(d, { agricultura: [{ cultivo: 'Maíz', hasAfectadas: '120', hasPerdidas: '' }] })
  assert.equal(d.agricultura.length, 3, 'no debe perder Trigo ni Avena')
  // Se conserva el orden de captura y la fila nueva se añade al final.
  assert.deepEqual(d.agricultura.map((a) => a.cultivo), ['Trigo', 'Avena', 'Maíz'])
  assert.equal(d.agricultura[2].hasAfectadas, '120')
})

test('una fila con la misma clave se ACTUALIZA en vez de duplicarse', () => {
  let d = createBlank()
  d = agregarFila(d, 'agricultura', () => ({ cultivo: 'Maíz', hasAfectadas: '120', hasPerdidas: '', necesidades: '' }))
  fusionar(d, { agricultura: [{ cultivo: 'Maíz', hasAfectadas: '150' }] })
  assert.equal(d.agricultura.length, 1, 'no debe duplicar Maíz')
  assert.equal(d.agricultura[0].hasAfectadas, '150')
  assert.equal(d.agricultura[0].hasPerdidas, '', 'no debe perder los otros campos')
})

test('los bloques 1:1 conservan exactamente todas sus filas', () => {
  const d = createBlank()
  const largos = {
    impactoPoblacion: 4, primeraRespuesta: 3, proteccion: 7, necesidadesHumanitarias: 10
  }
  fusionar(d, { impactoPoblacion: [{ grupo: 'Niño(a) 0-5 años', fallecidos: '2' }] })
  fusionar(d, { proteccion: [{ grupo: 'Niñas y Niños', total: '40' }] })
  fusionar(d, { necesidadesHumanitarias: [{ item: 'Alimentos', si: true }] })
  fusionar(d, { primeraRespuesta: [{ equipo: 'Búsqueda', requerimiento: 'Sí' }] })
  for (const [campo, largo] of Object.entries(largos)) {
    assert.equal(d[campo].length, largo, `${campo} debe tener ${largo} filas, tiene ${d[campo].length}`)
  }
})

test('el contenido de un bloque 1:1 se fusiona por etiqueta, no por posición', () => {
  const d = createBlank()
  fusionar(d, { proteccion: { 'Mujeres Embarazadas': { total: '10' } } })
  assert.equal(d.proteccion.find((x) => x.grupo === 'Mujeres Embarazadas').total, '10')
  assert.equal(d.proteccion.length, 7)
})

test('las 12 secciones del esquema son únicas y están completas', () => {
  assert.equal(SECCIONES.length, 12)
  const claves = SECCIONES.map((s) => s.key)
  assert.equal(new Set(claves).size, 12, 'no puede haber claves repetidas')
  assert.deepEqual(SECCIONES.map((s) => s.n), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
})
