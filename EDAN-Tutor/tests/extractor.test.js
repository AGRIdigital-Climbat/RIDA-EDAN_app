import { test } from 'node:test'
import assert from 'node:assert/strict'
import { extraer, numero, sinTilde } from '../src/services/extractor.js'
import { createBlank } from '../src/schema/edan.js'

test('numero: separadores de miles en español e inglés', () => {
  assert.equal(numero('1.200'), 1200)
  assert.equal(numero('1,200'), 1200)
  assert.equal(numero('350'), 350)
  assert.equal(numero('12.000'), 12000)
  assert.equal(numero('2.5'), 2.5)  // decimal, no millar
  assert.equal(numero(''), null)
})

test('detecta tipo de evento con y sin tildes', () => {
  const p = extraer('Hubo una:inundación muy fuerte.', createBlank())
  assert.equal(p.tipoEvento.inundacion, true)
  const q = extraer('Hubo un deslizamiento en la ladera.', createBlank())
  assert.equal(q.tipoEvento.deslizamiento, true)
  const r = extraer('Hubo sequía fuerte.', createBlank())
  assert.equal(r.tipoEvento.sequia, true)
})

test('familias afectadas y damnificadas se distinguen', () => {
  const p = extraer('Se vio afectadas 350 familias y 80 familias quedaron damnificadas.', createBlank())
  assert.equal(p.poblacion.totalFamiliasAfectadas, '350')
  assert.equal(p.poblacion.totalFamiliasDamnificadas, '80')
})

test('población afectada con millares', () => {
  const p = extraer('Unas 1.200 personas se vio afectadas.', createBlank())
  assert.equal(p.poblacion.totalAfectada, '1200')
})

test('municipio y departamento', () => {
  const p = extraer('Ocurrió en el municipio de Yapacaní, departamento de Santa Cruz.', createBlank())
  assert.equal(p.datosGenerales.departamento, 'Santa Cruz')
  assert.equal(p.datosGenerales.municipio, 'Yapacaní')
})

test('fecha en formatos sandwich y numérico', () => {
  assert.equal(extraer('Fue el 12 de marzo de 2026.', createBlank()).datosGenerales.fechaEvento, '2026-03-12')
  assert.equal(extraer('Fue el 12 de marzo.', createBlank()).datosGenerales.fechaEvento, `${new Date().getFullYear()}-03-12`)
  assert.equal(extraer('Fecha 2026-03-12.', createBlank()).datosGenerales.fechaEvento, '2026-03-12')
  assert.equal(extraer('Ocurrió el 05/07/2026.', createBlank()).datosGenerales.fechaEvento, '2026-07-05')
})

test('hora con y sin AM/PM', () => {
  assert.equal(extraer('Fue a las 3:30 de la tarde.', createBlank()).datosGenerales.horaEvento, '15:30')
  assert.equal(extraer('Fue a las 9:15 am.', createBlank()).datosGenerales.horaEvento, '09:15')
})

test('cultivos con hectáreas', () => {
  const p = extraer('Se afectaron 120 ha de maíz y 40 ha de papa.', createBlank())
  const cultivos = p.agricultura.map((a) => a.cultivo)
  assert.ok(cultivos.includes('Maíz'), `esperaba Maíz, obtuve ${JSON.stringify(cultivos)}`)
  assert.ok(cultivos.includes('Papa'), `esperaba Papa, obtuve ${JSON.stringify(cultivos)}`)
  const maiz = p.agricultura.find((a) => a.cultivo === 'Maíz')
  assert.equal(maiz.hasAfectadas, '120')
})

test('peccuario: afectados y muertos, sin duplicar por singular/plural', () => {
  const p = extraer('Murieron 15 vacas y 40 vacas quedaron afectadas.', createBlank())
  assert.equal(p.pecuario.length, 1, `esperaba 1 fila, obtuve ${JSON.stringify(p.pecuario)}`)
  assert.equal(p.pecuario[0].especie, 'Vacas')
  assert.equal(p.pecuario[0].animalesMuertos, '15')
})

test('necesidades humanitarias', () => {
  const p = extraer('Necesitan alimentos, filtros vela y politubos.', createBlank())
  const items = p.necesidadesHumanitarias.map((n) => n.item)
  assert.ok(items.includes('Alimentos'))
  assert.ok(items.includes('Filtros Vela'))
  assert.ok(items.includes('Politubos'))
})

test('vivo afectado y damnificado', () => {
  const p = extraer('Se dañaron 60 viviendas y 12 quedaron destruidas.', createBlank())
  assert.equal(p.vivienda.viviendasAfectadas, '60')
  assert.equal(p.vivienda.viviendasDamnificadas, '12')
})

test('protección por grupo vulnerable', () => {
  const p = extraer('Hay 40 niños, 25 adolescentes y 10 mujeres embarazadas.', createBlank())
  const g = p.proteccion
  assert.equal(g['Niñas y Niños'].total, '40')
  assert.equal(g.Adolescentes.total, '25')
  assert.equal(g['Mujeres Embarazadas'].total, '10')
})

test('texto vacío no produce parche', () => {
  assert.deepEqual(extraer('', createBlank()), {})
  assert.deepEqual(extraer('   ', createBlank()), {})
})

test('no inventa datos ausentes', () => {
  const p = extraer('Hola, buen día, ¿cómo estás?', createBlank())
  assert.equal(p, undefined ?? p)
  assert.ok(!p.datosGenerales || !p.datosGenerales.municipio)
  assert.ok(!p.poblacion || !p.poblacion.totalAfectada)
})

test('sinTilde normaliza para comparar', () => {
  assert.equal(sinTilde('inundación'), 'inundacion')
  assert.equal(sinTilde('Ñoño'), 'nono')
})
