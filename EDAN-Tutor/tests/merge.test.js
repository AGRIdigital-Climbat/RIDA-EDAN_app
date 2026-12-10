import { test } from 'node:test'
import assert from 'node:assert/strict'
import { fusionar, aplicarParche, agregarFila, quitarFila, rutasCambiadas } from '../src/services/merge.js'
import { createBlank } from '../src/schema/edan.js'

test('fusiona escalares y objetos anidados', () => {
  const d = createBlank()
  fusionar(d, { datosGenerales: { municipio: 'Yapacaní' } })
  assert.equal(d.datosGenerales.municipio, 'Yapacaní')
  assert.equal(d.datosGenerales.departamento, '', 'no debe tocar lo demás')
})

test('no colapsa bloques de tamaño fijo con arrays más cortos', () => {
  const d = createBlank()
  const antes = d.proteccion.length
  fusionar(d, { proteccion: [{ grupo: 'Niñas y Niños', total: '40' }] })
  assert.equal(d.proteccion.length, antes, 'proteccion debe conservar sus 7 grupos')
  assert.equal(d.proteccion[0].total, '40')
  assert.equal(d.proteccion[1].grupo, 'Adolescentes')
})

test('una actualización parcial NO borra filas agregadas a mano', () => {
  const d = createBlank()
  d.agricultura = [
    { cultivo: 'Maíz', hasAfectadas: '120', hasPerdidas: '', necesidades: '' },
    { cultivo: 'Papa', hasAfectadas: '40', hasPerdidas: '', necesidades: '' }
  ]
  fusionar(d, { agricultura: [{ cultivo: 'Maíz', hasAfectadas: '150' }] })
  assert.equal(d.agricultura.length, 2, 'la fila de Papa debe sobrevivir')
  assert.equal(d.agricultura[0].hasAfectadas, '150')
})

test('agregar y quitar filas de listas variables', () => {
  let d = createBlank()
  d = agregarFila(d, 'comunidades', () => ({ nombre: '' }))
  assert.equal(d.comunidades.length, 1)
  d = quitarFila(d, 'comunidades', 0)
  assert.equal(d.comunidades.length, 0)
})

test('quitar con índice inválido no rompe nada', () => {
  const d = createBlank()
  d.comunidades = [{ nombre: 'A' }]
  const r = quitarFila(d, 'comunidades', 9)
  assert.equal(r.comunidades.length, 1)
})

test('aplicarParche no muta el original', () => {
  const d = createBlank()
  const copia = aplicarParche(d, { poblacion: { totalAfectada: '500' } })
  assert.equal(d.poblacion.totalAfectada, '')
  assert.equal(copia.poblacion.totalAfectada, '500')
})

test('los números se normalizan a texto', () => {
  const d = createBlank()
  fusionar(d, { poblacion: { totalAfectada: 350 } })
  assert.equal(d.poblacion.totalAfectada, '350')
})

test('rutasCambiadas detecta lo que se toco', () => {
  const a = createBlank()
  const b = structuredClone(a)
  b.poblacion.totalAfectada = '900'
  b.tipoEvento.inundacion = true
  const rutas = rutasCambiadas(a, b)
  assert.ok(rutas.includes('poblacion.totalAfectada'))
  assert.ok(rutas.includes('tipoEvento.inundacion'))
})

test('null y undefined no pisan valores existentes', () => {
  const d = createBlank()
  d.datosGenerales.municipio = 'Rurrenabaque'
  fusionar(d, { datosGenerales: { municipio: null } })
  assert.equal(d.datosGenerales.municipio, 'Rurrenabaque')
})
