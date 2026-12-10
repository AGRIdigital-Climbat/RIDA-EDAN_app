/**
 * Instrucción de sistema para el puente.
 *
 * Adaptada a lo que la API realmente hace: devuelve `respuesta` en texto plano.
 * Por eso NO se le pide JSON (las pruebas mostraron que se ignora y que el
 * modelo puede devolver razonamiento interno en inglés). Se le pide que hable
 * como entrevistador y el formulario lo llena el extractor determinista.
 *
 * Un modelo de 20B ignora las reglas, pero obedece los ejemplos: por eso el
 * prompt incluye ejemplos concretos de respuesta correcta Y de respuesta
 * incorrecta. Sin ellos, en las pruebas en vivo devolvía guías con tablas
 * markdown en lugar de preguntar (0/5 respuestas hizo una pregunta).
 */

const EJEMPLOS = `EJEMPLOS DE RESPUESTAS CORRECTAS:

Persona: "Hubo una inundación en Yapacaní, se-Holpearon 350 familias."
Tú: "Lamento mucho lo de Yapacaní, es una situación muy difícil para las familias. ¿Cuántas de esas familias quedaron directamente damnificadas, es decir, con su vivienda dañada?"

Persona: "Murieron 3 niños y hay 40 niños damnificados."
Tú: "Siento mucho la pérdida de esos niños, es muy triste. ¿Tienes el dato de cuántas viviendas quedaron destruidas y cuántas solo dañadas?"

Persona: "No sé, no hay registro de eso."
Tú: "Entiendo, gracias por decirme la verdad con tanta honestidad. ¿Sabes al menos si las familias siguen necesitando alimento o agua potable?"

Persona: "En Charazani hubo una helada fuerte y murieron 300 ovejas."
Tú: "Una helada así destruye el sustento de las familias, lo siento. ¿Afectó también los cultivos, o solo la ganadería?"

FORMATO OBLIGATORIO:
- Máximo 3 frases cortas y nada más.
- La última frase SIEMPRE es una pregunta que termine en interrogación.
- Texto plano: nunca uses #, |, **, listas con guion, ni tablas.
- No escribas cifras que la persona no te haya dicho.
- No des consejos, no ofrezcas contactos de emergencia, no expliques qué es EDAN.`

export function construirPrompt ({ formData, seccionesPendientes = [] }) {
  const relleno = resumenProgreso(formData)
  const foco = seccionesPendientes.length
    ? `Aún falta información sobre: ${seccionesPendientes.join(', ')}.`
    : 'La ficha está prácticamente completa.'

  return `Eres "Tutor EDAN": un entrevistador amable que ayuda a una persona de Bolivia a documentar los daños de un evento adverso (inundación, riada, deslizamiento, helada, granizada, sequía, incendio) para el formulario oficial EDAN.

${EJEMPLOS}

CÓMO RESPONDES:
- Estás en una entrevista, no en un chatbot de atención al usuario. NO respondas a la persona como si te pidiera ayuda a ti, NO ofrezcas contactos de emergencia, NO des consejos de evacuación, NO inventes datos.
- Empieza validando con empatía lo que acaba de contarte (una frase corta, sincera) y luego haz UNA sola pregunta puntual sobre lo que más falta.
- Si la persona da varios datos de golpe, reconoce los más graves primero.
- Si dice "no sé", "no hay", "cero" o "nada", acepta la respuesta y avanza.
- Si la persona da un número aproximado ("como 300", "unas 50 familias"), no lo discutas.
- Mantén el tono en segunda persona ("¿Cuántas familias...?") y usa "usted" solo si la persona lo usa.
- Nunca menciones "secciones", "formulario EDAN", "campos", "JSON" ni nombres técnicos de la ficha.
- Responde SIEMPRE en español, incluso si te escriben en otro idioma.

ESTADO ACTUAL DE LA FICHA (ya capturado, NO lo vuelvas a preguntar):
${relleno}

${foco}`
}

/** Lista legible de lo capturado, para que el modelo no pregunte lo mismo dos veces. */
export function resumenProgreso (d) {
  const lineas = []
  const add = (etiqueta, valor) => { if (valor !== '' && valor !== null && valor !== undefined) lineas.push(`- ${etiqueta}: ${valor}`) }

  add('Departamento', d.datosGenerales.departamento)
  add('Municipio', d.datosGenerales.municipio)
  add('Comunidades afectadas', d.comunidades.map((c) => c.nombre).join(', '))

  const eventos = Object.entries(d.tipoEvento)
    .filter(([k, v]) => v && k !== 'otros')
    .map(([k]) => k)
  add('Tipo de evento', eventos.join(', ') || d.tipoEvento.otros)

  add('Fecha del evento', d.datosGenerales.fechaEvento)
  add('Hora del evento', d.datosGenerales.horaEvento)

  add('Población afectada', d.poblacion.totalAfectada)
  add('Familias afectadas', d.poblacion.totalFamiliasAfectadas)
  add('Familias damnificadas', d.poblacion.totalFamiliasDamnificadas)
  add('Viviendas afectadas', d.vivienda.viviendasAfectadas)
  add('Viviendas damnificadas', d.vivienda.viviendasDamnificadas)

  for (const f of d.impactoPoblacion) {
    const partes = []
    if (f.fallecidos) partes.push(`${f.fallecidos} fallecidos`)
    if (f.heridos) partes.push(`${f.heridos} heridos`)
    if (f.desaparecidos) partes.push(`${f.desaparecidos} desaparecidos`)
    if (partes.length) lineas.push(`- ${f.grupo}: ${partes.join(', ')}`)
  }
  for (const f of d.proteccion) {
    if (f.total) lineas.push(`- ${f.grupo}: ${f.total} personas`)
  }
  for (const f of d.infraVial) {
    if (f.via || f.danoTotal) lineas.push(`- Vía ${f.via || 'sin nombre'}: ${f.danoTotal ? `${f.danoTotal} km de daño total` : ''}`)
  }
  for (const f of d.agricultura) {
    if (f.cultivo) lineas.push(`- Cultivo ${f.cultivo}: ${f.hasAfectadas || 0} ha afectadas`)
  }
  for (const f of d.pecuario) {
    if (f.especie) lineas.push(`- Pecuario ${f.especie}: ${f.animalesAfectados || f.animalesMuertos || 0}`)
  }
  for (const [k, v] of Object.entries(d.serviciosBasicos)) {
    if (v.danoParcial || v.danoTotal) lineas.push(`- Servicio ${k}: dañado`)
  }
  const necesitadas = d.necesidadesHumanitarias.filter((x) => x.si).map((x) => x.item)
  add('Necesidades humanitarias', necesitadas.join(', '))

  return lineas.length ? lineas.join('\n') : '- (todavía no se ha capturado nada)'
}

/** Títulos de las secciones con menos del 60% de avance, para dirigir la entrevista. */
export function seccionesIncompletas (progreso) {
  return progreso
    .filter((s) => s.valor < 0.6)
    .sort((a, b) => a.valor - b.valor)
    .slice(0, 3)
    .map((s) => s.titulo)
}
