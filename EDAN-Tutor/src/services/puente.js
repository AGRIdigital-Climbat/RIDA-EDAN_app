/**
 * Cliente del endpoint de conversación.
 *
 * Apunta al GUARDIÁN local (servicio-llm/servidor.py), no a la API del puente:
 *   - la clave de NVIDIA nunca llega al navegador, vive en el guardián
 *   - `localhost` funciona porque Termux comparte la pila de red con Android
 *   - con el guardián en el celu la app funciona SIN INTERNET
 *
 * Para cambiar de destino: VITE_PUENTE_URL en el .env, o editar el fallback.
 *
 * Contrato verificado con pruebas reales (2026-09-26):
 *   POST → 200 {"respuesta":"<texto>","tokens":N,"modo":"external",
 *                "proveedor":"...","modelo":"..."}
 *   Sin `sistema` ni `mensajes` → 400 {"detail":"..."}
 *
 * Dos limitaciones de los modelos:
 *  1. `respuesta` llega como TEXTO plano, no como JSON. Los Nemotron razonan
 *     mucho: sin `enable_thinking: false` quemaban 800 tokens y volcaban su
 *     razonamiento en inglés dentro del texto. El guardián ya lo desactiva.
 *  2. Aunque se lo pida, un modelo de este tamaño no mantiene un JSON de
 *     actualización de forma confiable, y cambia de modelo entre llamadas.
 *
 * Por eso el formulario NO depende de este servicio: la extracción de datos es
 * determinista (ver extractor.js) y la IA solo aporta la conversación. Si el
 * guardián está caído, la ficha se sigue llenando igual.
 */

export const PUENTE_URL = import.meta.env?.VITE_PUENTE_URL || 'http://localhost:8077/chat'

const TIEMPO_LIMITE_MS = 60000

export class ErrorPuente extends Error {
  constructor (mensaje, { codigo = null, detalle = null } = {}) {
    super(mensaje)
    this.name = 'ErrorPuente'
    this.codigo = codigo
    this.detalle = detalle
  }
}

/** Quita prefijos de razonamiento que algunos modelos emiten antes de la respuesta. */
function limpiarRazonamiento (texto) {
  let t = String(texto ?? '').trim()
  const marcadores = [
    /<think>([\s\S]*?)(<\/think>|$)/i,
    /^(?:here'?s|here is)\s+(?:a\s+)?thinking process\s*:?/i,
    /^análisis\s+del\s+pensamiento\s*:?/i,
    /^razonamiento\s*:?/i
  ]
  for (const re of marcadores) {
    const m = t.match(re)
    if (m) t = t.slice(m.index + m[0].length).trim()
  }
  return t
}

/** Primer bloque {...} balanceado del texto, ignorando llaves dentro de comillas. */
function extraerJson (texto) {
  const s = String(texto ?? '')
  let inicio = s.indexOf('{')
  if (inicio === -1) return null
  let nivel = 0
  let enComillas = false
  let comilla = ''
  let esc = false
  for (let i = inicio; i < s.length; i++) {
    const c = s[i]
    if (esc) { esc = false; continue }
    if (c === '\\') { esc = true; continue }
    if (enComillas) {
      if (c === comilla) enComillas = false
      continue
    }
    if (c === '"' || c === "'") { enComillas = true; comilla = c; continue }
    if (c === '{') nivel++
    else if (c === '}') {
      nivel--
      if (nivel === 0) return s.slice(inicio, i + 1)
    }
  }
  return null
}

/**
 * Normaliza la respuesta heterogénea del puente.
 *
 * Devuelve { mensaje, actualizaciones, listo, meta, modoRespuesta }.
 * `modoRespuesta` vale 'json' si el modelo sí devolvió estructura, 'texto' si vino
 * prosa, o 'vacio' si no hay nada aprovechable.
 */
export function normalizarRespuesta (crudo) {
  const cuerpo = textoDeRespuesta(crudo)
  const texto = limpiarRazonamiento(cuerpo)
  const meta = crudo && typeof crudo === 'object'
    ? { tokens: crudo.tokens, modo: crudo.modo, proveedor: crudo.proveedor, modelo: crudo.modelo }
    : {}

  const candidato = extraerJson(texto)
  if (candidato) {
    try {
      const obj = JSON.parse(candidato)
      const actualizaciones = esObjeto(obj.actualizaciones) ? obj.actualizaciones : {}
      const mensaje = limpiarRazonamiento(obj.mensaje ?? obj.respuesta ?? '')
      if (mensaje || Object.keys(actualizaciones).length) {
        return { mensaje, actualizaciones, listo: obj.listo === true, meta, modoRespuesta: 'json' }
      }
    } catch { /* JSON truncado: se cae al modo texto */ }
  }
  return { mensaje: texto, actualizaciones: {}, listo: false, meta, modoRespuesta: texto ? 'texto' : 'vacio' }
}

/**
 * La API no siempre devuelve `respuesta` como texto: en pruebas en vivo llegó
 * como objeto, y sin esto la interfaz mostraba "[object Object]". Se busca un
 * valor de texto en las claves habituales.
 */
function textoDeRespuesta (crudo) {
  if (crudo === null || crudo === undefined) return ''
  if (typeof crudo === 'string') return crudo
  if (typeof crudo !== 'object') return String(crudo)
  for (const clave of ['respuesta', 'mensaje', 'message', 'text', 'content', 'output', 'answer', 'reply']) {
    const v = crudo[clave]
    if (typeof v === 'string' && v.trim()) return v
  }
  // Último recurso: el primer valor de texto que haya en la respuesta.
  for (const v of Object.values(crudo)) {
    if (typeof v === 'string' && v.trim()) return v
  }
  return ''
}

const esObjeto = (v) => v !== null && typeof v === 'object' && !Array.isArray(v)

/**
 * Llama al puente. `historial` es un arreglo de { role: 'user'|'assistant', content }.
 */
export async function consultarPuente ({ prompt, historial, signal: externo = null, timeout = TIEMPO_LIMITE_MS }) {
  const ctrl = new AbortController()
  const temporizador = setTimeout(() => ctrl.abort('timeout'), timeout)
  if (externo) externo.addEventListener('abort', () => ctrl.abort(), { once: true })

  try {
    const res = await fetch(PUENTE_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', accept: '*/*' },
      body: JSON.stringify({
        // OJO: el campo se llama `sistema`, NO `prompt`. El servidor tiene su
        // propio system prompt por defecto ("registrar tu evento") y lo ignora
        // por completo: en pruebas, pedirle rol de chef/poeta/abogado devolvió
        // siempre esa plantilla. Sólo `sistema` llega al modelo.
        sistema: prompt,
        mensajes: Array.isArray(historial) && historial.length
          ? historial
          : [{ role: 'user', content: 'Quiero reportar un evento.' }],
        temperatura: 0.7,
        // Una respuesta de interviewer son 2-3 frases; con 512 el modelo se
        // extendía de más.
        max_tokens: 300
        // Cuando el servidor implemente estos campos, agregarlos aquí:
        //   stop: ['\n\n'],        // corta tablas y guías markdown
        //   proveedor_id: 1,       // fija proveedor (hoy se sortea al azar)
        //   incluir_razonamiento: false
      }),
      signal: ctrl.signal
    })

    if (!res.ok) {
      let detalle = null
      try { detalle = (await res.json())?.detail } catch { /* cuerpo no-JSON */ }
      throw new ErrorPuente(detalle || `El puente respondió ${res.status}`, {
        codigo: res.status,
        detalle
      })
    }

    const data = await res.json()
    return normalizarRespuesta(data)
  } catch (err) {
    if (err instanceof ErrorPuente) throw err
    if (err?.name === 'AbortError' || ctrl.signal.aborted) {
      // Distinguir timeout de cancelación manual: si la persona tocó "Cancelar"
      // no hay que mostrarle un error, simplemente sigue con la pregunta.
      if (externo?.aborted) {
        throw new ErrorPuente('CANCELADO', { codigo: 'cancelado' })
      }
      throw new ErrorPuente('El tutor tardó demasiado en responder. Intenta otra vez.', { codigo: 'timeout' })
    }
    throw new ErrorPuente('No se pudo conectar con el tutor. Revisa tu conexión a internet.', { codigo: 'red' })
  } finally {
    clearTimeout(temporizador)
  }
}
