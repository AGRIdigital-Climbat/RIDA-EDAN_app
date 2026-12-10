/**
 * Extractor determinista de datos EDAN a partir de texto en español.
 *
 * Existe porque la API /puente devuelve prosa, no JSON: si el llenado del
 * formulario dependiera del modelo, con los modelos que enrutan (20B-30B) el
 * formulario se llenaría de forma intermitente o inventada. Aquí cada campo se
 * deduce por reglas, así que el mismo texto siempre produce el mismo resultado
 * y nunca se inventa un dato que la persona no dijo.
 *
 * En vez de exigir un orden fijo de palabras (frágil: "350 familias se vio
 * afectadas", "se dañaron 60 viviendas", "afectadas 350 familias" son las tres
 * formas en que alguien cuenta lo mismo), se busca la CIFRA MÁS CERCANA a un
 * par de palabras clave: un sustantivo ("familias") y un calificador
 * ("afectada"/"damnificada"). Así el orden deja de importar.
 *
 * `extraer(texto, formData)` devuelve un PARCHE con solo lo detectado.
 */

import { TIPOS_EVENTO, GRUPOS_EDAD, NECESIDADES_HUMANITARIAS } from '../schema/edan.js'

/* ---------- utilidades de texto ---------- */

const MAPA_TILDES = { á: 'a', é: 'e', í: 'i', ó: 'o', ú: 'u', ü: 'u', Á: 'a', É: 'e', Í: 'i', Ó: 'o', Ú: 'u', Ü: 'u', Ñ: 'n', ñ: 'n' }

export function sinTilde (s) {
  return String(s ?? '').replace(/[áéíóúüÁÉÍÓÚÜÑñ]/g, (c) => MAPA_TILDES[c] ?? c)
}

const capitalizar = (s) => s.charAt(0).toUpperCase() + s.slice(1).toLowerCase()

/** "san pedro" → "San Pedro": los conectores también se capitalizan en topónimos. */
const CONECTORES = new Set(['san', 'santa', 'villa', 'puerto', 'nuevo', 'nueva', 'el', 'la', 'los', 'las', 'de', 'del', 'las', 'rio', 'río'])
function capitalizarLugar (s) {
  return String(s)
    .split(/\s+/)
    .map((p, i) => (i > 0 && !CONECTORES.has(sinTilde(p).toLowerCase())
      ? p.toLowerCase()
      : p.charAt(0).toUpperCase() + p.slice(1).toLowerCase()))
    .join(' ')
}

/**
 * `sinTilde` reemplaza carácter por carácter, así que conserva la longitud y los
 * índices calculados sobre el texto normalizado son válidos sobre el original.
 * Se usa para extraer nombres propios ("Yapacaní", "Maíz") sin perder tildes,
 * porque la comparación se hace sin ellas pero el dato guardado debe llevarles.
 */
function literal (original, ini, fin) {
  return original.slice(ini, fin)
}

/** "1.200" / "1,200" / "1200" → 1200 */
export function numero (txt) {
  if (txt === undefined || txt === null) return null
  let s = String(txt).trim()
  if (!s) return null
  const negativo = /^-/.test(s)
  s = s.replace(/[^\d.,]/g, '')
  if (!s) return null
  const sep = Math.max(s.lastIndexOf(','), s.lastIndexOf('.'))
  if (sep > -1) {
    // "1.200" y "1,200" son millares; "2.5" se interpreta como decimal -> 2.5
    if (s.length - sep - 1 === 3 && s.length > 4) {
      s = s.slice(0, sep).replace(/[.,]/g, '') + s.slice(sep + 1)
    } else {
      const entero = s.slice(0, sep).replace(/[.,]/g, '')
      const decimal = s.slice(sep + 1)
      s = decimal.length <= 2 && entero ? `${entero}.${decimal}` : s.replace(/[.,]/g, '')
    }
  } else {
    s = s.replace(/[.,]/g, '')
  }
  if (s === '' || s === '.') return null
  const n = Number(s)
  if (!Number.isFinite(n)) return null
  return negativo ? -n : n
}

/** Todas las cifras del texto con su posición. */
function cifras (t) {
  const out = []
  const rx = /(\d{1,3}(?:[.,]\d{3})+|\d+)/g
  let m
  while ((m = rx.exec(t)) !== null) {
    const n = numero(m[1])
    if (n !== null) out.push({ n, ini: m.index, fin: m.index + m[1].length })
  }
  return out
}

/** Posiciones de aparición de cualquier palabra de una lista (prefijo, no exacta). */
function posicionesPalabras (t, palabras) {
  const out = []
  for (const palabra of palabras) {
    const w = sinTilde(palabra)
    if (!w) continue
    const rx = new RegExp(`(?<![a-z0-9])${w.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}[a-z0-9]*`, 'gi')
    let k
    while ((k = rx.exec(t)) !== null) out.push({ ini: k.index, fin: k.index + k[0].length })
  }
  return out
}

const coincide = (t, palabras) => posicionesPalabras(t, palabras).length > 0

/**
 * Cifra más cercana a un conjunto de palabras clave, exigiendo que estén TODAS
 * presentes cerca (así "afectadas" no se confunde con "damnificadas").
 *
 * El último grupo de palabras es el que DISCRIMINA: la puntuación se calcula
 * contra él. Sin esto, en "350 familias afectadas y 80 familias damnificadas"
 * la palabra "familias" (cercana al 350) haría que ambas consultas devolvieran
 * 350, porque el sustantivo es el mismo en las dos frases.
 */
function cifraConContexto (t, grupos, ventana = 55) {
  const nums = cifras(t)
  if (!nums.length) return null
  const posPorGrupo = grupos.map((g) => posicionesPalabras(t, g))
  if (posPorGrupo.some((p) => !p.length)) return null
  const distancia = (num, kws) => {
    let d = Infinity
    for (const kw of kws) {
      const x = num.ini >= kw.fin ? num.ini - kw.fin : kw.ini >= num.fin ? kw.ini - num.fin : 0
      if (x < d) d = x
    }
    return d
  }

  const discriminante = posPorGrupo[posPorGrupo.length - 1]
  let mejor = null
  for (const num of nums) {
    const dist = posPorGrupo.map((p) => distancia(num, p))
    if (dist.some((d) => d > ventana)) continue
    const score = distancia(num, discriminante)
    if (!mejor || score < mejor.score) mejor = { valor: num.n, score }
  }
  return mejor ? String(mejor.valor) : null
}

/* ---------- vocabulario ---------- */

const FAMILIAS = ['familia', 'familias', 'hogares', 'hogar']
const AFECTADA = ['afectada', 'afectado', 'afectadas', 'afectados', 'afecta', 'tocado', 'tocada', 'alcanzada', 'alcanzado', 'dan', 'danada', 'danado', 'danadas', 'danados', 'perdid', 'perdi', 'toco']
const DAMNIFICADA = ['damnificada', 'damnificado', 'damnificadas', 'damnificados', 'destruida', 'destruido', 'destruidas', 'destruidos', 'perdida', 'perdidas', 'inhabitable', 'arrasada', 'arrasado', 'sin techo']
// Solo sustantivos: incluir aquí los adjetivos hacía que "350 familias afectadas"
// contara también como población afectada, duplicando el dato.
const PERSONA = ['persona', 'personas', 'gente', 'habitantes', 'vecinos', 'almas']
const VIVIENDA = ['vivienda', 'viviendas', 'casa', 'casas', 'hogar', 'hogares', 'edificio', 'edificios']

/* ---------- eventos ---------- */

const ALIAS_EVENTO = {
  inundacion: ['inundacion', 'inundado', 'inundaciones', 'crecida', 'crecidas', 'llovida', 'lluvia fuerte', 'lluvias fuertes', 'aguada'],
  riada: ['riada', 'riadas', 'arrastre', 'arrastrado', 'arrastrados'],
  deslizamiento: ['deslizamiento', 'deslizamientos', 'deslave', 'deslaves', 'derrumbe', 'derrumbes', 'tierra abajo'],
  helada: ['helada', 'heladas', 'escarcha', 'congelamiento', 'congelado'],
  granizada: ['granizada', 'granizo', 'pedrisco', 'granizar'],
  sequia: ['sequia', 'sequias', 'falta de agua', 'estiaje', 'resecada', 'resecado'],
  incendios: ['incendio', 'incendios', 'fuego', 'quema', 'arder', 'ardio', 'quemo', 'quemado', 'fogonazo']
}

function detectarEventos (t) {
  const parche = {}
  for (const { key, label } of TIPOS_EVENTO) {
    const alias = ALIAS_EVENTO[key] || [key]
    if (coincide(t, alias) || coincide(t, [label])) parche[key] = true
  }
  return parche
}

/* ---------- población y vivienda ---------- */

function detectarPoblacion (t) {
  const parche = {}
  const pares = [
    ['totalFamiliasAfectadas', [FAMILIAS, AFECTADA]],
    ['totalFamiliasDamnificadas', [FAMILIAS, DAMNIFICADA]],
    ['totalAfectada', [PERSONA, AFECTADA]]
  ]
  for (const [campo, grupos] of pares) {
    const v = cifraConContexto(t, grupos, 50)
    if (v !== null) parche[campo] = v
  }
  return parche
}

function detectarVivienda (t) {
  const parche = {}
  const a = cifraConContexto(t, [VIVIENDA, AFECTADA], 50)
  if (a !== null) parche.viviendasAfectadas = a
  const d = cifraConContexto(t, [VIVIENDA, DAMNIFICADA], 50)
  if (d !== null) parche.viviendasDamnificadas = d
  return parche
}

/* ---------- impacto en personas ---------- */

function detectarImpactoPoblacion (t) {
  const salida = []
  const reglas = [
    { idx: 0, campo: 'fallecidos', g: [['nino', 'nina', 'infante', 'menor', 'crianza'], ['murio', 'murieron', 'fallecio', 'fallecieron', 'muerto', 'muerta', 'fallecido']] },
    { idx: 1, campo: 'heridos', g: [['escolar', 'estudiante', 'escolares', 'estudiantes'], ['herido', 'herida', 'heridos', 'heridas', 'lesionado']] },
    { idx: 2, campo: 'heridos', g: [['adulto', 'persona', 'personas', 'hombre', 'mujer'], ['herido', 'herida', 'heridos', 'heridas', 'lesionado', 'lesionada']] },
    { idx: 3, campo: 'heridos', g: [['anciano', 'anciana', 'abuelo', 'abuela', 'mayor'], ['herido', 'herida', 'heridos', 'heridas', 'lesionado']] }
  ]
  for (const r of reglas) {
    const v = cifraConContexto(t, r.g, 50)
    if (v !== null) salida.push({ index: r.idx, campo: r.campo, valor: v })
  }
  const desp = cifraConContexto(t, [['desaparecido', 'desaparecida', 'desaparecidos', 'desaparecidas', 'perdido', 'perdida'], []], 60)
  if (desp !== null) salida.push({ index: null, campo: 'desaparecidos', valor: desp })
  return salida
}

/* ---------- fechas ---------- */

const MESES = {
  enero: 1, febrero: 2, marzo: 3, abril: 4, mayo: 5, junio: 6, julio: 7,
  agosto: 8, septiembre: 9, setiembre: 9, octubre: 10, noviembre: 11, diciembre: 12
}

function detectarFechas (t) {
  const parche = {}
  let m = t.match(/\b(\d{4})-(\d{1,2})-(\d{1,2})\b/)
  if (m) parche.fechaEvento = `${m[1]}-${String(m[2]).padStart(2, '0')}-${String(m[3]).padStart(2, '0')}`

  if (!parche.fechaEvento) {
    m = t.match(/\b(\d{1,2})\s*(?:de\s*)?(enero|febrero|marzo|abril|mayo|junio|julio|agosto|septiembre|setiembre|octubre|noviembre|diciembre)\b(?:\s*(?:de|del)?\s*(\d{4}))?/i)
    if (m) {
      const mes = String(MESES[sinTilde(m[2]).toLowerCase()]).padStart(2, '0')
      const dia = String(m[1]).padStart(2, '0')
      parche.fechaEvento = `${m[3] || new Date().getFullYear()}-${mes}-${dia}`
    }
  }

  if (!parche.fechaEvento) {
    m = t.match(/\b(\d{1,2})[\/](\d{1,2})[\/](\d{2,4})\b/)
    if (m) {
      const anio = m[3].length === 2 ? `20${m[3]}` : m[3]
      parche.fechaEvento = `${anio}-${String(m[2]).padStart(2, '0')}-${String(m[1]).padStart(2, '0')}`
    }
  }

  const hora = detectarHora(t)
  if (hora.hr) parche.horaEvento = hora.hr
  return parche
}

function detectarHora (t) {
  let m = t.match(/\ba\s+las\s+(\d{1,2})(?::(\d{2}))?\s*(?:horas|hs)?\s*(am|pm|a\.?m\.?|de\s+la\s+(?:tarde|noche|mañana|manana))?/i)
  if (!m) m = t.match(/\b(\d{1,2}):(\d{2})\s*(am|pm|a\.?m\.?)?\b/i)
  if (!m) return {}
  let h = parseInt(m[1], 10)
  const suf = sinTilde(String(m[3] || '').toLowerCase())
  if (/(pm|de la tarde|de la noche)/.test(suf) && h < 12) h += 12
  if (/(am|de la manana|de la mañana)/.test(suf) && h === 12) h = 0
  if (h > 23) return {}
  return { hr: `${String(h).padStart(2, '0')}:${m[2] || '00'}`, min: m[2] }
}

/* ---------- ubicación y contacto ---------- */

const ALIAS_DEP = {
  'la paz': 'La Paz', potosi: 'Potosí', potosí: 'Potosí', 'santa cruz': 'Santa Cruz',
  cochabamba: 'Cochabamba', chuquisaca: 'Chuquisaca', oruro: 'Oruro', pando: 'Pando',
  beni: 'Beni', tarija: 'Tarija'
}

const PARADA = '(?=\\s*(?:,|;|\\.|\\bque\\b|\\by\\b|\\ben\\b|\\bcon\\b|$|hubo|tuvo|se\\b|est[áa]n|tiene|estaban|quedaron))'

function detectarUbicacion (t, original) {
  const parche = {}
  for (const [alias, canonico] of Object.entries(ALIAS_DEP)) {
    if (new RegExp(`(?<![a-z0-9])${alias}(?![a-z0-9])`, 'i').test(t)) { parche.departamento = canonico; break }
  }
  const patrones = [
    new RegExp(`municipio\\s+de\\s+([A-Za-zÁÉÍÓÚÑ][\\w.-]*(?:\\s+(?:de|del|la|el|las|los|Villa|Pueblo|Nuevo|Santa|San|Mont(?:e|añ)o|[A-ZÁÉÍÓÚÑ][\\w.-]*)){0,3})\\s*${PARADA}`, 'i'),
    new RegExp(`(?:ciudad|localidad|pueblo|comunidad)\\s+de\\s+([A-Za-zÁÉÍÓÚÑ][\\w.-]*(?:\\s+(?:de|del|la|el|las|los|Villa|Pueblo|Nuevo|Santa|San|Mont(?:e|añ)o|[A-ZÁÉÍÓÚÑ][\\w.-]*)){0,3})\\s*${PARADA}`, 'i'),
    new RegExp(`municipio\\s+([A-Za-zÁÉÍÓÚÑ][\\w.-]*)\\s*${PARADA}`, 'i')
  ]
  for (const re of patrones) {
    const m = t.match(re)
    if (!m) continue
    const nombre = m[1].trim().replace(/\s+/g, ' ')
    if (nombre.length < 3) continue
    if (Object.values(ALIAS_DEP).some((d) => d.toLowerCase() === nombre.toLowerCase())) continue
    const ini = m.index + m[0].indexOf(nombre)
    parche.municipio = capitalizar(literal(original, ini, ini + nombre.length))
    break
  }
  const tel = t.match(/(?:tel[ée]fono|celular|whatsapp|contacto|n[uú]mero)\s*(?:es|:)?\s*(\+?\d[\d\s-]{6,15}\d)/i)
  if (tel) {
    const digitos = tel[1].replace(/\D/g, '')
    if (digitos.length >= 7 && digitos.length <= 15) parche.telefono = digitos
  }
  return parche
}

/* ---------- comunidades ---------- */

const TIPOS_LUGAR = ['comunidad', 'localidad', 'localidades', 'barrio', 'barrios', 'pueblo', 'pueblos', 'colonia', 'sector', 'aldea', 'municipio']
const NO_LUGAR = new Set(['que', 'una', 'uno', 'un', 'la', 'el', 'los', 'las', 'de', 'del', 'se', 'hubo', 'tuvo', 'donde', 'cuanto', 'cuantos'])

function detectarComunidades (t, original, excluir = []) {
  const nombres = []
  const excluidos = new Set(excluir.map((x) => sinTilde(String(x || '')).toLowerCase()))
  const agregado = (bruto, ini) => {
    const n = String(bruto || '').trim().replace(/\s+/g, ' ')
    if (n.length < 4 || n.length > 45) return
    if (NO_LUGAR.has(sinTilde(n).toLowerCase())) return
    if (/^\d/.test(n)) return
    // El municipio no es una comunidad afectada: "municipio de Yapacaní" no
    // debe aparecer dos veces en la ficha.
    if (excluidos.has(sinTilde(n).toLowerCase())) return
    if (excluidos.has(sinTilde(n).split(' ').pop().toLowerCase())) return
    const conTilde = ini !== undefined ? literal(original, ini, ini + String(bruto).length).trim().replace(/\s+/g, ' ') : n
    const cap = capitalizarLugar(conTilde || n)
    if (!nombres.some((x) => x.toLowerCase() === cap.toLowerCase())) nombres.push(cap)
  }
  for (const tipo of TIPOS_LUGAR) {
    const rx = new RegExp(`${tipo}\\s+(?:de\\s+|del\\s+)?([A-Za-zÁÉÍÓÚÑ][\\w.-]*(?:\\s+(?:de|del|la|el|las|los|y|Villa|Pueblo|Nuevo|Nueva|Santa|San|San Pedro|San Juan|[A-ZÁÉÍÓÚÑ][\\w.-]*)){0,3})\\s*${PARADA}`, 'gi')
    let m
    while ((m = rx.exec(t)) !== null) {
      agregado(m[1], m.index + m[0].indexOf(m[1]))
      if (nombres.length >= 15) break
    }
    if (nombres.length >= 15) break
  }
  // Localidades sueltas tras "comunidades:" o listas con "y"
  const lista = t.match(/comunidades?\s*(?:de|:)\s*([A-Za-zÁÉÍÓÚÑÑáéíóúñ,\s]{6,120})/i)
  if (lista) {
    for (const parte of lista[1].split(/,|\sy\s/)) {
      const off = lista[1].indexOf(parte)
      agregado(parte, lista.index + lista[0].length - lista[1].length + off)
    }
  }
  return nombres.slice(0, 15)
}

/* ---------- necesidades humanitarias ---------- */

const ALIAS_NECESIDAD = {
  Alimentos: ['alimento', 'alimentos', 'comida', 'viandas', 'racion', 'raciones', 'mercado'],
  'Refugio y Vivienda': ['refugio', 'alojamiento', 'alojamientos', 'carpa', 'carpas', 'abrigo', 'techo', 'techos'],
  'Ropa de Cama': ['ropa de cama', 'camas', 'colchon', 'colchones', 'frazada', 'frazadas', 'manta', 'mantas', 'sabana', 'sabanas'],
  'Artículos de Higiene': ['higiene', 'jabon', 'cepillo', 'cepillos', 'toalla', 'toallas', 'desinfectante', 'lavamanos', 'papel higienico'],
  'Artículos de Cocina': ['articulos de cocina', 'cocina', 'utensilios', 'olla', 'ollas', 'vajilla', 'cocina', 'hornilla'],
  'Tanques de Agua': ['tanque de agua', 'tanques de agua', 'tanque', 'tanques', 'almacenamiento de agua'],
  'Pastillas Potabilizadoras': ['pastilla', 'pastillas', 'potabilizadora', 'potabilizadoras', 'cloro', 'purificar el agua'],
  'Filtros Vela': ['filtro vela', 'filtros', 'filtro', 'vela', 'candela', 'velas'],
  Politubos: ['politubo', 'politubos', 'manguera', 'mangueras'],
  'Carro Cisterna': ['cisterna', 'cisternas', 'camion cisterna', 'camion cisterna']
}

function detectarNecesidades (t) {
  const cambios = {}
  for (const item of Object.keys(ALIAS_NECESIDAD)) {
    if (coincide(t, ALIAS_NECESIDAD[item])) cambios[item] = true
  }
  return cambios
}

/* ---------- filas de infraestructura ---------- */

function detectarInfraVial (t) {
  const filas = []
  const vias = ['puente', 'puentes', 'via', 'vias', 'carretera', 'carreteras', 'camino', 'caminos', 'calle', 'callej', 'carretera']
  const danos = ['danad', 'dan', 'cortad', 'cort', 'afectad', 'destruid', 'inutil', 'perd', 'arrasad', 'arrancad', 'socav']
  const rx = new RegExp(`(?<![a-z0-9])(${vias.join('|')})[a-z0-9]*`, 'gi')
  let m
  while ((m = rx.exec(t)) !== null) {
    const ventana = t.slice(m.index, m.index + 140)
    const kwsDano = posicionesPalabras(ventana, danos)
    if (!kwsDano.length) continue
    const km = cifras(ventana).find((c) => Math.abs(c.ini - kwsDano[0].ini) < 80)
    if (!km) continue
    const nombre = nombreDeVia(ventana, m[0])
    if (filas.some((f) => f.via && nombre && f.via.toLowerCase() === nombre.toLowerCase())) continue
    filas.push({ via: nombre, tramo: '', danoParcial: '', danoTotal: String(km.n), necesidades: '' })
    if (filas.length >= 10) break
  }
  return filas
}

/**
 * Nombre propio del puente. Acepta tanto el nombre que sigue ("puente San Pedro")
 * como el que lo precede ("río Yapacaní"), pasando por conectores en minúscula
 * que cortaban la extracción ("puente sobre el río Yapacaní").
 */
function nombreDeVia (ventana, sustantivo) {
  const idx = ventana.toLowerCase().indexOf(sustantivo.toLowerCase())
  const patron = /(?:^|\\s)(?:de\\s+|del\\s+|sobre\\s+|en\\s+el\\s+|en\\s+la\\s+)?((?:el\\s+|la\\s+)?(?:río|río|quebrada|rio)\\s+[A-ZÁÉÍÓÚÑ][\\w.-]+)/

  const despues = ventana.slice(idx + sustantivo.length, idx + sustantivo.length + 45)
  const m = despues.match(/^\s+(?:de\s+|del\s+|sobre\s+|en\s+el\s+|en\s+la\s+)?([A-ZÁÉÍÓÚÑ][\w.-]*(?:\s+[A-ZÁÉÍÓÚÑ][\w.-]*)?)/)
  if (m) return capitalizarLugar(m[1].trim())

  const p2 = despues.match(patron)
  if (p2) return capitalizarLugar(p2[1].trim())

  const antes = ventana.slice(Math.max(0, idx - 45), idx)
  const m2 = antes.match(/([A-ZÁÉÍÓÚÑ][\w.-]*(?:\s+[A-ZÁÉÍÓÚÑ][\w.-]*)?)\s*$/)
  if (m2) return capitalizarLugar(m2[1].trim())
  return ''
}

/* ---------- agropecuario ---------- */

const CULTIVOS = ['maiz', 'maicillo', 'papa', 'trigo', 'arroz', 'soja', 'soya', 'girasol', 'canola', 'cebolla', 'tomate', 'mani', 'guiso', 'haba', 'arveja', 'quinua', 'avena', 'cebada', 'pasto', 'pastos', 'algodon', 'cafe', 'cacao', 'vinedo', 'vid', 'cana', 'banano', 'naranja', 'mango', 'durazno', 'pacay', 'tornabia', 'amaranto']

function detectarAgricultura (t, original) {
  const filas = []
  const rx = /(?<![a-z0-9])(\d{1,3}(?:[.,]\d{3})*|\d+)\s*(?:ha|h[eé]ctareas?|hectares|hectárea|hectáreas)(?![a-z0-9])/gi
  let m
  while ((m = rx.exec(t)) !== null) {
    const ventana = t.slice(m.index, m.index + 120)
    const cult = CULTIVOS.find((c) => coincide(ventana, [c]))
    if (!cult) continue
    const kCult = posicionesPalabras(ventana, [cult])[0]
    const cultTilde = kCult ? literal(original, m.index + kCult.ini, m.index + kCult.fin) : cult
    const has = numero(m[1])
    if (has === null) continue
    const perdidos = posicionesPalabras(ventana, ['perd', 'destruid', 'arrasad', 'arrancad', 'no quedo', 'no quedo nada'])
      .filter((k) => k.ini < m.index + 90).length > 0
    filas.push({
      cultivo: capitalizar(cultTilde),
      hasAfectadas: String(has),
      hasPerdidas: perdidos ? String(has) : '',
      necesidades: ''
    })
    if (filas.length >= 10) break
  }
  return filas
}

/**
 * Se detectan por tallo una sola vez: iterar sobre la lista de especies con
 * singular y_plural por separado generaba la misma fila dos veces ("Vaca" y
 * "Vacas"). Además se conserva la palabra tal como la dijo la persona.
 */
const TALLOS_PECUARIO = ['vaca', 'ganado', 'bovino', 'borrego', 'oveja', 'cabra', 'cerdo', 'pollo', 'gallo', 'gallina', 'ave', 'alpaca', 'llama', 'caballo', 'cuy', 'conejo', 'pato', 'codorniz', 'toro', 'vaca lechera']

function detectarPecuario (t) {
  const filas = []
  const vistos = new Set()
  const alternativa = (tallo) => (tallo === 'ave' ? 'aves' : `${tallo}e?s?`)
  const rx = new RegExp(`(?<![a-z0-9])(${TALLOS_PECUARIO.map(alternativa).join('|')})(?![a-z0-9])`, 'gi')
  let m
  while ((m = rx.exec(t)) !== null) {
    const palabra = m[1]
    const tallo = TALLOS_PECUARIO.find((c) => palabra.toLowerCase().startsWith(c.slice(0, 3)))
    if (!tallo || vistos.has(tallo)) continue
    vistos.add(tallo)

    const ventana = t.slice(Math.max(0, m.index - 50), m.index + 60)
    const iniVentana = Math.max(0, m.index - 50)
    const cantidades = cifras(ventana)
      .map((c) => ({ n: c.n, dist: Math.abs(c.ini - (m.index - iniVentana)) }))
      .filter((c) => c.dist <= 45)
      .sort((a, b) => a.dist - b.dist)
    if (!cantidades.length) continue
    const cantidad = String(cantidades[0].n)

    const muertos = coincide(ventana, ['murio', 'murieron', 'muerto', 'muerta', 'muerte', 'falleci', 'fallecieron', 'perdieron', 'no sobrevivieron'])
    const afectados = coincide(ventana, ['afectad', 'herid', 'enfermo', 'danad', 'desplazad', 'evacuad', 'perd', 'rasc'])

    filas.push({
      especie: capitalizar(palabra),
      animalesAfectados: muertos ? '' : (afectados || !muertos ? cantidad : ''),
      animalesMuertos: muertos ? cantidad : ''
    })
    if (filas.length >= 10) break
  }
  return filas
}

/* ---------- educación y salud ---------- */

function detectarDaniosPorSustantivo (t, original, sustantivos, plantilla, limite = 10) {
  const filas = []
  for (const sust of sustantivos) {
    const rx = new RegExp(`(?<![a-z0-9])${sust}[a-z0-9]*`, 'gi')
    let m
    while ((m = rx.exec(t)) !== null) {
      const ventana = t.slice(m.index, m.index + 150)
      if (!coincide(ventana, ['afect', 'dan', 'sufri', 'perdi', 'destruid', 'inutil', 'cortad', 'dañad'])) continue
      const base = m.index
      const nombre = nombrePropioEn(ventana, m[0], original, base)
      if (!nombre) continue
      if (filas.some((f) => f.establecimiento.toLowerCase() === nombre.toLowerCase())) continue
      filas.push({ ...plantilla, establecimiento: nombre })
      if (filas.length >= limite) return filas
    }
  }
  return filas
}

const SUST_EDUCACION = ['escuela', 'escuelas', 'colegio', 'colegios', 'unidad educativa', 'unidades educativas', 'escuelita', 'preescolar', 'instituto']
const SUST_SALUD = ['hospital', 'hospitales', 'centro de salud', 'centros de salud', 'posta', 'postas', 'clinica', 'puesto de salud', 'sanatorio']

function nombrePropioEn (ventana, sustantivo, original, base) {
  const idx = ventana.toLowerCase().indexOf(sustantivo.toLowerCase())
  const despues = ventana.slice(idx + sustantivo.length, idx + sustantivo.length + 45)
  const m = despues.match(/^\s*(?:de\s+|del\s+|la\s+|el\s+|los\s+|las\s+)?([A-ZÁÉÍÓÚÑ][\w.-]*(?:\s+(?:de|del|de\s+la|de\s+el|[A-ZÁÉÍÓÚÑ][\w.-]*)){0,3})/)
  if (m) {
    const n = m[1].trim().replace(/\s+/g, ' ')
    if (n.length >= 3 && !NO_LUGAR.has(sinTilde(n.split(' ')[0]).toLowerCase())) {
      const ini = base + idx + sustantivo.length + despues.indexOf(m[0])
      return capitalizar(literal(original, ini, ini + m[0].length))
    }
  }
  return ''
}

/* ---------- protección ---------- */

const GRUPOS_VULNERABLES = [
  { grupo: 'Niñas y Niños', palabras: ['nino', 'nina', 'ninos', 'ninas', 'infante', 'infantes', 'menor', 'menores', 'crianza'] },
  { grupo: 'Adolescentes', palabras: ['adolescente', 'adolescentes', 'adolescente'] },
  { grupo: 'Mujeres Lactantes', palabras: ['lactante', 'lactantes', 'amamantando', 'lactancia'] },
  { grupo: 'Mujeres Embarazadas', palabras: ['embarazada', 'embarazadas', 'gestante', 'gestantes'] },
  { grupo: 'Adultos Mayores', palabras: ['anciano', 'anciana', 'ancianos', 'ancianas', 'abuelo', 'abuela', 'mayor', 'mayores'] },
  { grupo: 'Personas con Discapacidad', palabras: ['discapacidad', 'discapacitado', 'discapacitada', 'discapacitados'] }
]

const MUERTES = ['murio', 'murieron', 'muerto', 'muerta', 'fallecio', 'fallecieron', 'fallecido', 'fallecida', 'murieron', 'sin vida', 'cuestion de la vida']

function detectarProteccion (t) {
  const salida = []
  for (const g of GRUPOS_VULNERABLES) {
    // Se descarta la cifra si cerca hay una palabra de muerte: "murieron 3 niños"
    // es impacto en población, no 3 niños sobrevivientes en protección.
    const v = cifraConContexto(t, [g.palabras], 30)
    if (v === null) continue
    const cercanas = cifras(t).filter((c) => c.n === Number(v))
    const esMuerte = cercanas.some((c) => {
      const ctx = t.slice(Math.max(0, c.ini - 25), c.ini + 40)
      return coincide(ctx, MUERTES)
    })
    if (!esMuerte) salida.push({ grupo: g.grupo, total: v })
  }
  return salida
}

/* ---------- servicios básicos ---------- */

/**
 * Frases que indican que un servicio quedó interrumpido. Sin esto la sección 6
 * quedaba vacía aunque la persona contara "quedó sin agua" o "se cortó la luz".
 */
const CAIDA_SERVICIO = {
  agua: { falla: ['sin agua', 'se corto el agua', 'se fue el agua', 'no hay agua', 'sin agua potable', 'perdieron el agua'], total: 'Total' },
  luz: { falla: ['sin luz', 'sin energia', 'sin electricidad', 'se corto la luz', 'se fue la luz', 'no hay luz', 'apago'], total: 'Total' },
  gas: { falla: ['sin gas', 'se corto el gas', 'fuga de gas', 'no hay gas'], total: 'Total' },
  telecom: { falla: ['sin telefono', 'sin internet', 'sin senal', 'sin cobertura', 'no hay senal', 'se corto el internet'], total: 'Total' },
  alcantarillado: { falla: ['sin alcantarillado', 'alcantarillado dañ', 'alcantarillo roto', 'cloaca rota', 'sin cloaca'], total: 'Parcial' }
}

function detectarServicios (t) {
  const cambios = {}
  for (const [key, def] of Object.entries(CAIDA_SERVICIO)) {
    if (coincide(t, def.falla)) {
      cambios[key] = { danoTotal: def.total, necesidades: '', observaciones: 'Reportado sin servicio' }
    }
  }
  return Object.keys(cambios).length ? { serviciosBasicos: cambios } : {}
}

/* ---------- API principal ---------- */

export function extraer (texto, actual = null) {
  if (!texto || !String(texto).trim()) return {}
  const original = String(texto)
  const t = sinTilde(original)
  const parche = {}

  const ubic = detectarUbicacion(t, original)
  const fechas = detectarFechas(t)
  const datos = { ...ubic, ...fechas }
  if (Object.keys(datos).length) parche.datosGenerales = datos

  const eventos = detectarEventos(t)
  if (Object.keys(eventos).length) parche.tipoEvento = eventos

  const poblacion = detectarPoblacion(t)
  if (Object.keys(poblacion).length) parche.poblacion = poblacion

  const vivienda = detectarVivienda(t)
  if (Object.keys(vivienda).length) parche.vivienda = vivienda

  const impacto = detectarImpactoPoblacion(t)
  if (impacto.length) {
    const porFila = {}
    let idxDesaparecidos = (actual?.impactoPoblacion || []).findIndex((f) => !f.desaparecidos)
    if (idxDesaparecidos < 0) idxDesaparecidos = 0
    for (const hit of impacto) {
      const idx = hit.index === null ? idxDesaparecidos : hit.index
      const grupo = GRUPOS_EDAD[idx]
      if (!grupo) continue
      porFila[grupo] = { ...(porFila[grupo] || {}), [hit.campo]: hit.valor }
    }
    if (Object.keys(porFila).length) parche.impactoPoblacion = porFila
  }

  const prot = detectarProteccion(t)
  if (prot.length) {
    parche.proteccion = prot.reduce((acc, p) => { acc[p.grupo] = { total: p.total }; return acc }, {})
  }

  const vial = detectarInfraVial(t)
  if (vial.length) parche.infraVial = vial

  const agri = detectarAgricultura(t, original)
  if (agri.length) parche.agricultura = agri

  const pec = detectarPecuario(t)
  if (pec.length) parche.pecuario = pec

  const edu = detectarDaniosPorSustantivo(t, original, SUST_EDUCACION, { establecimiento: '', comunidad: '', danoParcial: '', danoTotal: '' })
  if (edu.length) parche.educacionDanios = edu

  const salud = detectarDaniosPorSustantivo(t, original, SUST_SALUD, { establecimiento: '', localidad: '', nivel: '', dano: '' })
  if (salud.length) parche.salud = { danos: salud }

  const coms = detectarComunidades(t, original, [datos.municipio].filter(Boolean))
  if (coms.length) parche.comunidades = coms.map((nombre) => ({ nombre }))

  const servicios = detectarServicios(t)
  if (servicios.serviciosBasicos) parche.serviciosBasicos = servicios.serviciosBasicos

  const nec = detectarNecesidades(t)
  if (Object.keys(nec).length) {
    parche.necesidadesHumanitarias = Object.entries(nec).map(([item, si]) => ({ item, si }))
  }

  return parche
}

/** ¿El texto contiene algo que valga la pena seguir preguntando? */
export function tieneDatoReconocible (texto) {
  return Object.keys(extraer(texto, null)).length > 0
}
