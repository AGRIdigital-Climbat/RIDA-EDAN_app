import { defineStore } from 'pinia'
import { markRaw } from 'vue'
import {
  createBlank, progresoGlobal, PLANTILLAS_FILA, getByPath, setByPath
} from '../schema/edan.js'
import { fusionar, aplicarParche, agregarFila, quitarFila } from '../services/merge.js'
import { extraer } from '../services/extractor.js'
import { consultarPuente, ErrorPuente } from '../services/puente.js'
import { construirPrompt, seccionesIncompletas } from '../services/prompt.js'

const CLAVE_ALMACEN = 'edan-tutor:v1'
const BIENVIDA = 'Hola, soy el Tutor EDAN. Vamos a llenar juntos el formulario de daños de tu comunidad. Mientras conversamos, yo voy anotando lo que me cuentes. Contame con tus palabras: ¿qué pasó y a qué hora?'

/** Carga el estado guardado, o devuelve null si no hay o está corrupto. */
function cargar () {
  try {
    const crudo = localStorage.getItem(CLAVE_ALMACEN)
    if (!crudo) return null
    const estado = JSON.parse(crudo)
    if (!estado || typeof estado !== 'object' || !estado.formData) return null
    // Se rellenan los bloques fijos por si el esquema cambió desde que se guardó.
    const base = createBlank()
    fusionar(base, { ...estado.formData })
    return { formData: base, mensajes: estado.mensajes || [], meta: estado.meta || {} }
  } catch {
    return null
  }
}

export const useEdanStore = defineStore('edan', {
  state: () => ({
    formData: createBlank(),
    mensajes: [],
    escribiendo: false,
    controlador: null,
    esperaLarga: false,
    temporizadorEspera: null,
    vozActivada: true,
    errorConexion: null,
    ultimaActualizacion: [],
    aviso: null
  }),

  getters: {
    progreso: (s) => progresoGlobal(s.formData),
    porcentajeGlobal () {
      const p = this.progreso
      return Math.round((p.reduce((a, s) => a + s.valor, 0) / p.length) * 100)
    },
    mensajesConversacion: (s) => s.mensajes.filter((m) => m.role !== 'sys'),
    ultimoProveedor: (s) => {
      const conMeta = [...s.mensajes].reverse().find((m) => m.meta)
      return conMeta?.meta || null
    }
  },

  actions: {
    /* ---------- ciclo de vida ---------- */

    iniciar () {
      const guardado = cargar()
      if (guardado) {
        this.formData = guardado.formData
        this.mensajes = guardado.mensajes
        if (!this.mensajes.length) this.mensajes = [{ role: 'tutor', content: BIENVIDA }]
        this.aviso = { tipo: 'info', texto: 'Se recuperó la ficha de tu sesión anterior.' }
      } else {
        this.mensajes = [{ role: 'tutor', content: BIENVIDA }]
      }
    },

    persistir () {
      try {
        localStorage.setItem(CLAVE_ALMACEN, JSON.stringify({
          formData: this.formData,
          mensajes: this.mensajes.filter((m) => m.role !== 'sys'),
          guardadoEn: new Date().toISOString()
        }))
      } catch (e) {
        this.aviso = { tipo: 'error', texto: 'No se pudo guardar la ficha en este dispositivo.' }
        console.error(e)
      }
    },

    reiniciar () {
      this.formData = createBlank()
      this.mensajes = [{ role: 'tutor', content: BIENVIDA }]
      this.errorConexion = null
      this.ultimaActualizacion = []
      localStorage.removeItem(CLAVE_ALMACEN)
    },

    /* ---------- edición manual del panel ---------- */

    fijar (ruta, valor) {
      const copia = structuredClone(this.formData)
      setByPath(copia, ruta, valor)
      this.formData = copia
      this.persistir()
    },

    agregar (ruta) {
      const plantilla = PLANTILLAS_FILA[ruta]
      if (!plantilla) return
      this.formData = agregarFila(this.formData, ruta, plantilla)
      this.persistir()
    },

    quitar (ruta, indice) {
      this.formData = quitarFila(this.formData, ruta, indice)
      this.persistir()
    },

    /* ---------- conversación ---------- */

    async enviar (textoUsuario) {
      const texto = String(textoUsuario || '').trim()
      if (!texto || this.escribiendo) return

      this.mensajes.push({ role: 'user', content: texto })
      this.escribiendo = true
      this.errorConexion = null
      this.ultimaActualizacion = []
      this.esperaLarga = false

      // 1) Extracción determinista: el formulario se llena sin depender de la IA.
      const parche = extraer(texto, this.formData)
      if (Object.keys(parche).length) this.aplicarExtraeccion(parche)

      // Se guarda YA, antes de esperar a la red: si la persona cierra la app o
      // se queda sin señal, lo que ya se registró no se pierde.
      this.persistir()

      // 2) La IA aporta únicamente la conversación.
      // markRaw imprescindible: un AbortController dentro del estado reactivo
      // se convierte en proxy y sus metodos nativos rompen al abortar.
      const control = markRaw(new AbortController())
      this.controlador = control
      this.temporizadorEspera = setTimeout(() => { this.esperaLarga = true }, 12000)
      try {
        const prompt = construirPrompt({
          formData: this.formData,
          seccionesPendientes: seccionesIncompletas(this.progreso)
        })
        const historial = this.mensajes
          .filter((m) => m.role !== 'sys')
          .slice(-8)
          .map((m) => ({ role: m.role === 'tutor' ? 'assistant' : 'user', content: m.content }))

        const r = await consultarPuente({ prompt, historial, signal: control.signal })

        // Si el modelo sí devolvió estructura, se aprovecha.
        if (r.modoRespuesta === 'json' && Object.keys(r.actualizaciones).length) {
          this.aplicarExtraeccion(r.actualizaciones)
        }
        if (r.mensaje) {
          this.mensajes.push({ role: 'tutor', content: r.mensaje, meta: r.meta })
          if (this.vozActivada) this.hablar(r.mensaje)
        } else {
          this.mensajes.push({ role: 'tutor', content: this.preguntaDeRespaldo(texto) })
        }
        this.persistir()
      } catch (err) {
        // Cancelar a mano no es un error: no ensuciar la conversación.
        if (control.signal.aborted && err?.codigo === 'cancelado') {
          this.mensajes.push({ role: 'tutor', content: this.preguntaDeRespaldo(texto), meta: { cancelado: true } })
        } else {
          this.errorConexion = err instanceof ErrorPuente ? err.message : 'Error inesperado del tutor.'
          // La ficha NO se pierde: lo extraído ya está aplicado.
          this.mensajes.push({
            role: 'tutor',
            content: `Anoté lo que me contaste, pero no pude conectar con el tutor para seguir conversando. ${this.preguntaDeRespaldo(texto)}`
          })
        }
        this.persistir()
      } finally {
        clearTimeout(this.temporizadorEspera)
        this.temporizadorEspera = null
        this.esperaLarga = false
        this.escribiendo = false
        this.controlador = null
      }
    },

    /** Corta la espera del tutor: la persona nunca debería quedar trapped. */
    cancelar () {
      if (!this.controlador) return
      this.controlador.abort()
    },

    aplicarExtraeccion (parche) {
      const antes = structuredClone(this.formData)
      this.formData = aplicarParche(this.formData, parche)
      this.ultimaActualizacion = cambiosLegibles(antes, this.formData)
    },

    /* ---------- voz ---------- */

    hablar (texto) {
      if (!this.vozActivada || !('speechSynthesis' in window)) return
      window.speechSynthesis.cancel()
      const u = new SpeechSynthesisUtterance(texto)
      u.lang = 'es-BO'
      u.rate = 1
      window.speechSynthesis.speak(u)
    },

    alternarVoz () {
      this.vozActivada = !this.vozActivada
      if (!this.vozActivada) window.speechSynthesis?.cancel()
    },

    /* ---------- exportación ---------- */

    /**
     * El contenido imprimible se renderiza en ZonaImpresion.vue y se muestra
     * con @media print, así que exportar = imprimir (o "Guardar como PDF" desde
     * el diálogo del navegador).
     */
    exportar () {
      this.persistir()
      window.print()
    },

    /* ---------- respaldo sin IA ---------- */
    /**
     * Si el puente no responde, la app sigue siendo útil: pregunta por la
     * sección más vacía usando reglas, sin inventar nada.
     */
    preguntaDeRespaldo () {
      const pendientes = seccionesIncompletas(this.progreso)
      const banco = {
        'Datos Generales': '¿En qué departamento y municipio ocurrió esto?',
        'Población Afectada/Damnificada': '¿Cuántas familias quedaron afectadas y cuántas damnificadas?',
        'Evento e Impacto en Población': '¿Hubo personas fallecidas, heridas o desaparecidas?',
        Salud: '¿Se dañó algún centro de salud o posta de la comunidad?',
        Infraestructuras: '¿Qué caminos, puentes o estructuras quedaron cortados?',
        'Servicios Básicos': '¿Se cortaron el agua, la luz o el teléfono?',
        Educación: '¿Alguna escuela se vio afectada?',
        Vivienda: '¿Cuántas viviendas quedaron dañadas o destruidas?',
        Agropecuario: '¿Se afectaron cultivos o animales?',
        Protección: '¿Cuántos niños, mujeres, adolescentes o adultos mayores se ven afectados?',
        'Necesidades Humanitarias': '¿Qué necesitan las familias ahora: alimentos, agua, refugio?',
        'Comunidades Afectadas': '¿Qué comunidades o barrios se vio afectado?'
      }
      return banco[pendientes[0]] || '¿Puede agregar algo más o cerramos el reporte?'
    }
  }
})

/** Rutas que cambiaron, convertidas en texto legible para el aviso de la interfaz. */
function cambiosLegibles (antes, despues, prefijo = '') {
  const out = []
  for (const k of Object.keys(despues)) {
    const ruta = prefijo ? `${prefijo}.${k}` : k
    const a = antes?.[k]
    const b = despues[k]
    if (b && typeof b === 'object' && !Array.isArray(b) && a && typeof a === 'object') {
      out.push(...cambiosLegibles(a, b, ruta))
    } else if (JSON.stringify(a) !== JSON.stringify(b)) {
      const etiqueta = ruta.split('.').slice(-1)[0]
      const valor = Array.isArray(b) ? `${b.length} fila(s)` : b
      out.push(`${etiqueta}${valor === true ? '' : `: ${valor}`}`)
    }
  }
  return out
}
