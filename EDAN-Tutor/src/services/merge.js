import { ARRAYS_FIJOS, createBlank, getArray } from '../schema/edan.js'

const esObjeto = (v) => v !== null && typeof v === 'object' && !Array.isArray(v)

/**
 * Campo que identifica una fila en los arreglos de relación 1:n.
 *
 * Fusionar por índice (como hace un deepMerge ingenuo) tiene un fallo grave: si
 * la persona agregó "Trigo" a mano y la IA responde con "Maíz" para el índice 0,
 * la fila de Trigo se sobrescribe. Fusionando por clave natural, la fila de la
 * IA se AÑADE y la de la persona se conserva.
 */
const CLAVE_FILA = {
  agricultura: 'cultivo',
  pecuario: 'especie',
  comunidades: 'nombre',
  infraVial: 'via',
  infraPublica: 'tipoEstructura',
  'salud.danos': 'establecimiento',
  educacionDanios: 'establecimiento',
  educacionAfectacion: 'establecimiento',
  infraProductiva: 'tipo'
}

/** Etiqueta que identifica la fila dentro de un bloque de tamaño fijo. */
const ETIQUETA_FILA = { impactoPoblacion: 'grupo', primeraRespuesta: 'equipo', proteccion: 'grupo', necesidadesHumanitarias: 'item' }

/**
 * Fusiona actualizaciones parciales sobre el formulario.
 *
 * Reglas:
 *   - Escalares: se reemplazan.
 *   - Objetos: fusión profunda.
 *   - Arreglos 1:1 (impactoPoblacion, proteccion...): si el parche llega como
 *     objeto indexado por etiqueta, se fusiona por etiqueta. Si llega como
 *     arreglo, se fusiona por índice respetando el número de filas del esquema.
 *   - Arreglos 1:n: se fusiona por clave natural, añadiendo las filas nuevas al
 *     final, de modo que nunca se pierde lo que la persona escribió a mano.
 */
export function fusionar (destino, parche) {
  if (!esObjeto(parche)) return destino
  for (const clave of Object.keys(parche)) {
    const valor = parche[clave]
    if (valor === null || valor === undefined) continue

    if (Array.isArray(valor)) {
      destino[clave] = fusionarArreglo(clave, destino[clave], valor)
    } else if (esObjeto(valor)) {
      // Un parche indexado por etiqueta sobre un arreglo 1:1.
      if (Array.isArray(destino[clave]) && ETIQUETA_FILA[clave]) {
        destino[clave] = fusionarPorEtiqueta(clave, destino[clave], valor)
      } else {
        if (!esObjeto(destino[clave])) destino[clave] = {}
        fusionar(destino[clave], valor)
      }
    } else {
      destino[clave] = normalizarValor(valor)
    }
  }
  return destino
}

/** Fusiona filas de un bloque 1:1 sea cual sea su posición. */
function fusionarPorEtiqueta (clave, actual, porEtiqueta) {
  const campo = ETIQUETA_FILA[clave]
  const salida = actual.map((fila) => {
    const et = fila[campo]
    const parche = Object.prototype.hasOwnProperty.call(porEtiqueta, et) ? porEtiqueta[et] : null
    return parche ? fusionar({ ...fila }, parche) : fila
  })
  // Etiquetas nuevas que no estaban en el esquema: se añaden al final.
  for (const [et, campos] of Object.entries(porEtiqueta)) {
    if (!actual.some((f) => f[campo] === et)) {
      salida.push({ [campo]: et, ...campos })
    }
  }
  return salida
}

/** Fusiona un arreglo 1:n por clave natural, o por índice si las filas no tienen clave. */
function fusionarArreglo (clave, actual = [], entrada = []) {
  const campoClave = CLAVE_FILA[clave]
  if (!campoClave) {
    // Sin clave conocida: fusión por índice respetando el largo del esquema.
    const largo = Math.max(actual.length, entrada.length)
    const salida = []
    for (let i = 0; i < largo; i++) {
      const previo = actual[i]
      const nuevo = entrada[i]
      if (nuevo === undefined) { salida.push(previo); continue }
      if (previo === undefined) { salida.push(nuevo); continue }
      salida.push(esObjeto(previo) && esObjeto(nuevo) ? fusionar({ ...previo }, nuevo) : nuevo)
    }
    return salida
  }

  const salida = actual.map((f) => ({ ...f }))
  const norm = (s) => String(s ?? '').trim().toLowerCase()

  for (const fila of entrada) {
    const claveFila = norm(fila[campoClave])
    if (!claveFila) {
      // Fila sin identificar: se añade al final sin tocar las demás.
      salida.push({ ...fila })
      continue
    }
    const i = salida.findIndex((f) => norm(f[campoClave]) === claveFila)
    if (i >= 0) fusionar(salida[i], fila)
    else salida.push({ ...fila })
  }
  return salida
}

/** Aplica un parche conservando la identidad de `formData` (para reactividad). */
export function aplicarParche (formData, parche) {
  const copia = structuredClone(formData)
  fusionar(copia, parche)
  return copia
}

/** Los recuentos siempre entran como texto: el formulario no distingue "0" de "vacío". */
function normalizarValor (v) {
  if (typeof v === 'number') return Number.isFinite(v) ? String(v) : ''
  if (typeof v === 'boolean') return v
  return v
}

/**
 * Resume qué cambió un parche, para poder mostrárselo a la persona y para que la
 * interfaz no modifique campos que la persona ya había corregido a mano.
 */
export function rutasCambiadas (antes, despues, prefijo = '') {
  const cambios = []
  for (const clave of Object.keys(despues)) {
    const ruta = prefijo ? `${prefijo}.${clave}` : clave
    const a = antes?.[clave]
    const b = despues[clave]
    if (esObjeto(b) && esObjeto(a)) {
      cambios.push(...rutasCambiadas(a, b, ruta))
    } else if (JSON.stringify(a) !== JSON.stringify(b)) {
      cambios.push(ruta)
    }
  }
  return cambios
}

/** Añade una fila a un arreglo variable del formulario, creando el arreglo si hace falta. */
export function agregarFila (formData, ruta, plantilla) {
  const copia = structuredClone(formData)
  const arr = getArray(copia, ruta)
  arr.push(plantilla())
  return copia
}

export function quitarFila (formData, ruta, indice) {
  const copia = structuredClone(formData)
  const arr = getArray(copia, ruta)
  if (indice >= 0 && indice < arr.length) arr.splice(indice, 1)
  return copia
}

export { createBlank, ARRAYS_FIJOS }
