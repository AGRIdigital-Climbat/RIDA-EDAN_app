/**
 * Esquema EDAN — Evaluación de Daños y Análisis de Necesidades (Bolivia).
 *
 * Este módulo es la única fuente de verdad de la estructura del formulario.
 * Todo lo demás (panel, impresión, extracción, fusión) se deriva de aquí.
 *
 * Correcciones respecto al HTML original de referencia:
 *  - Los bloques de tamaño fijo están declarados en ARRAYS_FIJOS para que la
 *    fusión por índice nunca pueda colapsarlos.
 *  - `educacionAfectacion` sí se renderiza (en el original era un campo muerto).
 *  - `apoyoPsicosocial` y `reposicionDoc` sí se renderizan (idem, invisibles).
 */

export const GRUPOS_EDAD = [
  'Niño(a) 0-5 años',
  'Escolar 6-18 años',
  'Adulto 19-60 años',
  'Adulto mayor 60+'
]

export const EQUIPOS_PRIMERA_RESPUESTA = ['Búsqueda', 'Salvamento/Rescate', 'Evacuación']

export const GRUPOS_PROTECCION = [
  'Niñas y Niños',
  'Adolescentes',
  'Mujeres Lactantes',
  'Mujeres Embarazadas',
  'Adultos Mayores',
  'Personas con Discapacidad',
  'Enfermedad Inhabilitante'
]

export const NECESIDADES_HUMANITARIAS = [
  'Alimentos',
  'Refugio y Vivienda',
  'Ropa de Cama',
  'Artículos de Higiene',
  'Artículos de Cocina',
  'Tanques de Agua',
  'Pastillas Potabilizadoras',
  'Filtros Vela',
  'Politubos',
  'Carro Cisterna'
]

export const TIPOS_EVENTO = [
  { key: 'inundacion', label: 'Inundación' },
  { key: 'riada', label: 'Riada' },
  { key: 'deslizamiento', label: 'Deslizamiento' },
  { key: 'helada', label: 'Helada' },
  { key: 'granizada', label: 'Granizada' },
  { key: 'sequia', label: 'Sequía' },
  { key: 'incendios', label: 'Incendios' }
]

export const SERVICIOS_BASICOS = [
  { key: 'luz', label: 'Luz eléctrica' },
  { key: 'agua', label: 'Agua Potable' },
  { key: 'alcantarillado', label: 'Alcantarillado' },
  { key: 'gas', label: 'Gas domiciliario' },
  { key: 'telecom', label: 'Telecomunicaciones' }
]

/** Arreglos cuyas filas siempre existen y nunca deben reducirse. */
export const ARRAYS_FIJOS = ['impactoPoblacion', 'primeraRespuesta', 'proteccion', 'necesidadesHumanitarias']

export const SECCIONES = [
  { n: 1, key: 'datosGenerales', titulo: 'Datos Generales' },
  { n: 2, key: 'poblacion', titulo: 'Población Afectada/Damnificada' },
  { n: 3, key: 'evento', titulo: 'Evento e Impacto en Población' },
  { n: 4, key: 'salud', titulo: 'Salud' },
  { n: 5, key: 'infraestructuras', titulo: 'Infraestructuras' },
  { n: 6, key: 'serviciosBasicos', titulo: 'Servicios Básicos' },
  { n: 7, key: 'educacion', titulo: 'Educación' },
  { n: 8, key: 'vivienda', titulo: 'Vivienda' },
  { n: 9, key: 'agropecuario', titulo: 'Agropecuario' },
  { n: 10, key: 'proteccion', titulo: 'Protección' },
  { n: 11, key: 'necesidadesHumanitarias', titulo: 'Necesidades Humanitarias' },
  { n: 12, key: 'comunidades', titulo: 'Comunidades Afectadas' }
]

const hoyISO = () => {
  const d = new Date()
  const p = (n) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`
}

/** Formulario vacío. `fechaLlenado` se prellena sola. */
export function createBlank () {
  return {
    datosGenerales: {
      departamento: '', municipio: '', localidadesAfectadas: '',
      alcalde: '', telefono: '', fechaLlenado: hoyISO(), fechaEvento: '', horaEvento: ''
    },
    poblacion: {
      totalAfectada: '', totalFamiliasAfectadas: '', totalFamiliasDamnificadas: ''
    },
    tipoEvento: {
      inundacion: false, riada: false, deslizamiento: false, helada: false,
      granizada: false, sequia: false, incendios: false, otros: ''
    },
    impactoPoblacion: GRUPOS_EDAD.map((grupo) => ({
      grupo, fallecidos: '', heridos: '', desaparecidos: '', observaciones: ''
    })),
    primeraRespuesta: EQUIPOS_PRIMERA_RESPUESTA.map((equipo) => ({
      equipo, requerimiento: '', observaciones: ''
    })),
    salud: {
      danos: [],
      necesidades: { incendio: '', inundacion: '', sequia: '', otras: '', observaciones: '' }
    },
    infraVial: [],
    infraPublica: [],
    serviciosBasicos: SERVICIOS_BASICOS.reduce((acc, { key }) => {
      acc[key] = { danoParcial: '', danoTotal: '', necesidades: '', observaciones: '' }
      return acc
    }, {}),
    educacionDanios: [],
    educacionAfectacion: [],
    vivienda: { viviendasAfectadas: '', viviendasDamnificadas: '', observaciones: '' },
    agricultura: [],
    pecuario: [],
    infraProductiva: [],
    proteccion: GRUPOS_PROTECCION.map((grupo) => ({
      grupo, mujeres: '', hombres: '', total: '', apoyoPsicosocial: '', reposicionDoc: '', observaciones: ''
    })),
    necesidadesHumanitarias: NECESIDADES_HUMANITARIAS.map((item) => ({
      item, si: false, observaciones: ''
    })),
    comunidades: [],
    responsable: { nombre: '', cargo: '', telefono: '', email: '' }
  }
}

/** Ruta por defecto de una fila nueva de un arreglo variable. */
export const PLANTILLAS_FILA = {
  'salud.danos': () => ({ establecimiento: '', localidad: '', nivel: '', dano: '' }),
  infraVial: () => ({ via: '', tramo: '', danoParcial: '', danoTotal: '', necesidades: '' }),
  infraPublica: () => ({ localidad: '', tipoEstructura: '', danoParcial: '', danoTotal: '' }),
  educacionDanios: () => ({ establecimiento: '', comunidad: '', danoParcial: '', danoTotal: '' }),
  educacionAfectacion: () => ({ establecimiento: '', comunidad: '', estudiantesAfectados: '', observacion: '' }),
  agricultura: () => ({ cultivo: '', hasAfectadas: '', hasPerdidas: '', necesidades: '' }),
  pecuario: () => ({ especie: '', animalesAfectados: '', animalesMuertos: '' }),
  infraProductiva: () => ({ tipo: '', localidad: '', dano: '' }),
  comunidades: () => ({ nombre: '' })
}

/** Obtiene el arreglo al que apunta una ruta con notación de punto, creándolo si hace falta. */
export function getArray (root, path) {
  const parts = path.split('.')
  let cur = root
  for (let i = 0; i < parts.length - 1; i++) {
    if (cur[parts[i]] === undefined || cur[parts[i]] === null) cur[parts[i]] = {}
    cur = cur[parts[i]]
  }
  const last = parts[parts.length - 1]
  if (!Array.isArray(cur[last])) cur[last] = []
  return cur[last]
}

export function getByPath (root, path) {
  return path.split('.').reduce((o, k) => (o === undefined || o === null ? o : o[k]), root)
}

export function setByPath (root, path, value) {
  const parts = path.split('.')
  let cur = root
  for (let i = 0; i < parts.length - 1; i++) {
    if (cur[parts[i]] === undefined || cur[parts[i]] === null) cur[parts[i]] = {}
    cur = cur[parts[i]]
  }
  cur[parts[parts.length - 1]] = value
}

/** ¿El valor cuenta como "dato capturado"? */
export function relleno (v) {
  if (v === '' || v === null || v === undefined) return false
  if (typeof v === 'boolean') return v
  if (typeof v === 'number') return true
  if (Array.isArray(v)) return v.length > 0
  if (typeof v === 'object') return Object.values(v).some(relleno)
  return String(v).trim().length > 0
}

/**
 * Progreso 0..1 por sección. `relleno` cuenta hojas de datos y las compara con
 * el total esperado de la sección, de modo que un campo omitido a propósito
 * (p. ej. "no hubo heridos") no puntúa igual que un campo simplemente vacío.
 */
export function seccionProgreso (seccionKey, d) {
  const porcentaje = (obj) => {
    const vals = aplanarHojas(obj)
    const llenos = vals.filter(relleno).length
    return vals.length ? llenos / vals.length : 0
  }
  switch (seccionKey) {
    case 'datosGenerales': return porcentaje(d.datosGenerales)
    case 'poblacion': return porcentaje(d.poblacion)
    case 'evento': {
      const partes = [
        relleno(d.tipoEvento) ? 1 : 0,
        porcentaje(d.impactoPoblacion),
        porcentaje(d.primeraRespuesta)
      ]
      return partes.reduce((a, b) => a + b, 0) / partes.length
    }
    case 'salud':
      if (d.salud.danos.length) return 1
      return relleno(d.salud.necesidades) ? 0.6 : 0
    case 'infraestructuras':
      return (d.infraVial.length || d.infraPublica.length || d.infraProductiva.length) ? 1 : 0
    case 'serviciosBasicos': return porcentaje(d.serviciosBasicos)
    case 'educacion': return (d.educacionDanios.length || d.educacionAfectacion.length) ? 1 : 0
    case 'vivienda': return porcentaje(d.vivienda)
    case 'agropecuario': return (d.agricultura.length || d.pecuario.length) ? 1 : 0
    case 'proteccion': return porcentaje(d.proteccion)
    case 'necesidadesHumanitarias': {
      const yes = d.necesidadesHumanitarias.filter((x) => x.si).length
      return yes / d.necesidadesHumanitarias.length
    }
    case 'comunidades': return d.comunidades.length ? 1 : 0
    default: return 0
  }
}

/** Aplana un objeto en la lista de sus valores "hoja" (ignora claves de etiqueta). */
function aplanarHojas (obj) {
  const out = []
  const ignorar = new Set(['grupo', 'equipo', 'item'])
  ;(function walk (o) {
    if (Array.isArray(o)) { o.forEach(walk); return }
    if (o && typeof o === 'object') {
      for (const k of Object.keys(o)) { if (!ignorar.has(k)) walk(o[k]) }
      return
    }
    out.push(o)
  })(obj)
  return out
}

/** Progreso de las 12 secciones, en el orden de SECCIONES. */
export function progresoGlobal (d) {
  return SECCIONES.map((s) => ({ ...s, valor: seccionProgreso(s.key, d) }))
}
