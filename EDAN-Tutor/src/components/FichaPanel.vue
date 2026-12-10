<script setup>
import { useEdanStore } from '../stores/edan.js'
import Campo from './Campo.vue'
import SeccionFicha from './SeccionFicha.vue'
import {
  TIPOS_EVENTO, SERVICIOS_BASICOS
} from '../schema/edan.js'

const store = useEdanStore()

function alternarEvento (key) {
  store.fijar(`tipoEvento.${key}`, !store.formData.tipoEvento[key])
}

function agregar (ruta) {
  store.agregar(ruta)
}

function quitar (ruta, i) {
  store.quitar(ruta, i)
}

/** Abre la sección del rail y la trae a la vista. */
function irASeccion (key) {
  const cuerpo = document.querySelector('.ficha-body')
  const seccion = cuerpo?.querySelector(`details[data-seccion="${key}"]`)
  if (!seccion) return
  seccion.open = true
  seccion.scrollIntoView({ behavior: 'smooth', block: 'start' })
}
</script>

<template>
  <section id="fichaCol">
    <div class="ficha-head">
      <div class="ficha-title">
        <h2>Ficha EDAN en construcción</h2>
        <span class="pct">{{ store.porcentajeGlobal }}%</span>
      </div>
      <div class="rail" role="group" aria-label="Progreso por sección">
        <button
          v-for="s in store.progreso" :key="s.key" class="dot"
          :class="{ partial: s.valor > 0 && s.valor < 0.99, full: s.valor >= 0.99 }"
          :title="`${s.n}. ${s.titulo} — ${Math.round(s.valor * 100)}%`"
          :aria-label="`Ir a ${s.titulo}`"
          @click="irASeccion(s.key)"
        >{{ s.n }}</button>
      </div>
    </div>

    <div class="ficha-body">
      <!-- 01 -->
      <SeccionFicha :n="1" key_="datosGenerales" titulo="Datos Generales">
        <div class="row2">
          <Campo label="Departamento" path="datosGenerales.departamento" />
          <Campo label="Municipio" path="datosGenerales.municipio" />
        </div>
        <div class="row2">
          <Campo label="N° localidades afectadas" path="datosGenerales.localidadesAfectadas" />
          <Campo label="Alcalde(sa)" path="datosGenerales.alcalde" />
        </div>
        <div class="row2">
          <Campo label="Teléfono" path="datosGenerales.telefono" />
          <Campo label="Fecha de llenado" path="datosGenerales.fechaLlenado" />
        </div>
        <div class="row2">
          <Campo label="Fecha del evento" path="datosGenerales.fechaEvento" />
          <Campo label="Hora del evento" path="datosGenerales.horaEvento" />
        </div>
      </SeccionFicha>

      <!-- 02 -->
      <SeccionFicha :n="2" key_="poblacion" titulo="Población Afectada y Damnificada">
        <Campo label="Total población afectada" path="poblacion.totalAfectada" type="number" />
        <Campo label="Total familias afectadas" path="poblacion.totalFamiliasAfectadas" type="number" />
        <Campo label="Total familias damnificadas" path="poblacion.totalFamiliasDamnificadas" type="number" />
      </SeccionFicha>

      <!-- 03 -->
      <SeccionFicha :n="3" key_="evento" titulo="Evento e Impacto en la Población">
        <div class="grid-tipos">
          <label v-for="t in TIPOS_EVENTO" :key="t.key" class="chkrow">
            <input
              type="checkbox" :checked="store.formData.tipoEvento[t.key]"
              @change="alternarEvento(t.key)"
            > {{ t.label }}
          </label>
        </div>
        <Campo label="Otro evento (especificar)" path="tipoEvento.otros" />

        <div class="subtitulo">Impacto en población</div>
        <div v-for="(f, i) in store.formData.impactoPoblacion" :key="i" class="subcard">
          <span class="titulo-fila">{{ f.grupo }}</span>
          <div class="row3">
            <Campo label="Fallecidos" :path="`impactoPoblacion.${i}.fallecidos`" type="number" />
            <Campo label="Heridos" :path="`impactoPoblacion.${i}.heridos`" type="number" />
            <Campo label="Desaparecidos" :path="`impactoPoblacion.${i}.desaparecidos`" type="number" />
          </div>
          <Campo label="Observaciones" :path="`impactoPoblacion.${i}.observaciones`" multilinea />
        </div>

        <div class="subtitulo">Necesidades de primera respuesta</div>
        <div v-for="(f, i) in store.formData.primeraRespuesta" :key="i" class="subcard">
          <span class="titulo-fila">{{ f.equipo }}</span>
          <Campo label="Requerimiento" :path="`primeraRespuesta.${i}.requerimiento`" hint="Sí / No" />
          <Campo label="Observaciones" :path="`primeraRespuesta.${i}.observaciones`" multilinea />
        </div>
      </SeccionFicha>

      <!-- 04 -->
      <SeccionFicha :n="4" key_="salud" titulo="Salud">
        <div class="subtitulo">Establecimientos dañados</div>
        <p v-if="!store.formData.salud.danos.length" class="vacio-nota">Sin datos</p>
        <div v-for="(f, i) in store.formData.salud.danos" :key="i" class="subcard">
          <button class="rmrow" @click="quitar('salud.danos', i)" aria-label="Quitar fila">✕</button>
          <Campo label="Establecimiento" :path="`salud.danos.${i}.establecimiento`" />
          <Campo label="Localidad" :path="`salud.danos.${i}.localidad`" />
          <div class="row2">
            <Campo label="Nivel de atención" :path="`salud.danos.${i}.nivel`" />
            <Campo label="Daño" :path="`salud.danos.${i}.dano`" hint="parcial / total" />
          </div>
        </div>
        <button class="addrow" @click="agregar('salud.danos')">+ añadir establecimiento</button>

        <div class="subtitulo">Necesidades en salud</div>
        <div class="row3">
          <Campo label="Incendio" path="salud.necesidades.incendio" />
          <Campo label="Inundación" path="salud.necesidades.inundacion" />
          <Campo label="Sequía" path="salud.necesidades.sequia" />
        </div>
        <Campo label="Otras necesidades / medicación" path="salud.necesidades.otras" multilinea />
        <Campo label="Observaciones" path="salud.necesidades.observaciones" multilinea />
      </SeccionFicha>

      <!-- 05 -->
      <SeccionFicha :n="5" key_="infraestructuras" titulo="Infraestructuras">
        <div class="subtitulo">Vial / puentes</div>
        <p v-if="!store.formData.infraVial.length" class="vacio-nota">Sin datos</p>
        <div v-for="(f, i) in store.formData.infraVial" :key="i" class="subcard">
          <button class="rmrow" @click="quitar('infraVial', i)" aria-label="Quitar fila">✕</button>
          <Campo label="Vía / Puente" :path="`infraVial.${i}.via`" />
          <Campo label="Tramo" :path="`infraVial.${i}.tramo`" />
          <div class="row2">
            <Campo label="Daño parcial (km)" :path="`infraVial.${i}.danoParcial`" />
            <Campo label="Daño total (km)" :path="`infraVial.${i}.danoTotal`" />
          </div>
          <Campo label="Necesidades inmediatas" :path="`infraVial.${i}.necesidades`" multilinea />
        </div>
        <button class="addrow" @click="agregar('infraVial')">+ añadir vía / puente</button>

        <div class="subtitulo">Infraestructura pública</div>
        <p v-if="!store.formData.infraPublica.length" class="vacio-nota">Sin datos</p>
        <div v-for="(f, i) in store.formData.infraPublica" :key="i" class="subcard">
          <button class="rmrow" @click="quitar('infraPublica', i)" aria-label="Quitar fila">✕</button>
          <Campo label="Localidad" :path="`infraPublica.${i}.localidad`" />
          <Campo label="Tipo de estructura" :path="`infraPublica.${i}.tipoEstructura`" />
          <div class="row2">
            <Campo label="Daño parcial" :path="`infraPublica.${i}.danoParcial`" />
            <Campo label="Daño total" :path="`infraPublica.${i}.danoTotal`" />
          </div>
        </div>
        <button class="addrow" @click="agregar('infraPublica')">+ añadir estructura</button>
      </SeccionFicha>

      <!-- 06 -->
      <SeccionFicha :n="6" key_="serviciosBasicos" titulo="Servicios Básicos">
        <div v-for="s in SERVICIOS_BASICOS" :key="s.key" class="subcard">
          <span class="titulo-fila">{{ s.label }}</span>
          <div class="row2">
            <Campo label="Daño parcial" :path="`serviciosBasicos.${s.key}.danoParcial`" />
            <Campo label="Daño total" :path="`serviciosBasicos.${s.key}.danoTotal`" />
          </div>
          <Campo label="Necesidades inmediatas" :path="`serviciosBasicos.${s.key}.necesidades`" multilinea />
        </div>
      </SeccionFicha>

      <!-- 07 -->
      <SeccionFicha :n="7" key_="educacion" titulo="Educación">
        <div class="subtitulo">Unidades educativas dañadas</div>
        <p v-if="!store.formData.educacionDanios.length" class="vacio-nota">Sin datos</p>
        <div v-for="(f, i) in store.formData.educacionDanios" :key="i" class="subcard">
          <button class="rmrow" @click="quitar('educacionDanios', i)" aria-label="Quitar fila">✕</button>
          <Campo label="Establecimiento" :path="`educacionDanios.${i}.establecimiento`" />
          <Campo label="Comunidad" :path="`educacionDanios.${i}.comunidad`" />
          <div class="row2">
            <Campo label="Daño parcial" :path="`educacionDanios.${i}.danoParcial`" />
            <Campo label="Daño total" :path="`educacionDanios.${i}.danoTotal`" />
          </div>
        </div>
        <button class="addrow" @click="agregar('educacionDanios')">+ añadir unidad educativa</button>

        <div class="subtitulo">Unidades educativas con afectación</div>
        <p v-if="!store.formData.educacionAfectacion.length" class="vacio-nota">Sin datos</p>
        <div v-for="(f, i) in store.formData.educacionAfectacion" :key="i" class="subcard">
          <button class="rmrow" @click="quitar('educacionAfectacion', i)" aria-label="Quitar fila">✕</button>
          <Campo label="Establecimiento" :path="`educacionAfectacion.${i}.establecimiento`" />
          <Campo label="Comunidad" :path="`educacionAfectacion.${i}.comunidad`" />
          <div class="row2">
            <Campo label="Estudiantes" :path="`educacionAfectacion.${i}.estudiantesAfectados`" type="number" />
            <Campo label="Observación" :path="`educacionAfectacion.${i}.observacion`" />
          </div>
        </div>
        <button class="addrow" @click="agregar('educacionAfectacion')">+ añadir unidad afectada</button>
      </SeccionFicha>

      <!-- 08 -->
      <SeccionFicha :n="8" key_="vivienda" titulo="Vivienda">
        <div class="row2">
          <Campo label="Viviendas afectadas" path="vivienda.viviendasAfectadas" type="number" />
          <Campo label="Viviendas damnificadas" path="vivienda.viviendasDamnificadas" type="number" />
        </div>
        <Campo label="Observaciones" path="vivienda.observaciones" multilinea />
      </SeccionFicha>

      <!-- 09 -->
      <SeccionFicha :n="9" key_="agropecuario" titulo="Impacto Agropecuario">
        <div class="subtitulo">Agricultura</div>
        <p v-if="!store.formData.agricultura.length" class="vacio-nota">Sin datos</p>
        <div v-for="(f, i) in store.formData.agricultura" :key="i" class="subcard">
          <button class="rmrow" @click="quitar('agricultura', i)" aria-label="Quitar fila">✕</button>
          <Campo label="Cultivo" :path="`agricultura.${i}.cultivo`" />
          <div class="row2">
            <Campo label="Has. afectadas" :path="`agricultura.${i}.hasAfectadas`" />
            <Campo label="Has. perdidas" :path="`agricultura.${i}.hasPerdidas`" />
          </div>
          <Campo label="Necesidades inmediatas" :path="`agricultura.${i}.necesidades`" multilinea />
        </div>
        <button class="addrow" @click="agregar('agricultura')">+ añadir cultivo</button>

        <div class="subtitulo">Pecuario</div>
        <p v-if="!store.formData.pecuario.length" class="vacio-nota">Sin datos</p>
        <div v-for="(f, i) in store.formData.pecuario" :key="i" class="subcard">
          <button class="rmrow" @click="quitar('pecuario', i)" aria-label="Quitar fila">✕</button>
          <Campo label="Especie" :path="`pecuario.${i}.especie`" />
          <div class="row2">
            <Campo label="Animales afectados" :path="`pecuario.${i}.animalesAfectados`" />
            <Campo label="Animales muertos" :path="`pecuario.${i}.animalesMuertos`" />
          </div>
        </div>
        <button class="addrow" @click="agregar('pecuario')">+ añadir especie</button>
      </SeccionFicha>

      <!-- 10 -->
      <SeccionFicha :n="10" key_="proteccion" titulo="Protección">
        <div v-for="(f, i) in store.formData.proteccion" :key="i" class="subcard">
          <span class="titulo-fila">{{ f.grupo }}</span>
          <div class="row3">
            <Campo label="Mujeres" :path="`proteccion.${i}.mujeres`" type="number" />
            <Campo label="Hombres" :path="`proteccion.${i}.hombres`" type="number" />
            <Campo label="Total" :path="`proteccion.${i}.total`" type="number" />
          </div>
          <div class="row2">
            <Campo label="Apoyo psicosocial" :path="`proteccion.${i}.apoyoPsicosocial`" />
            <Campo label="Reposición documentos" :path="`proteccion.${i}.reposicionDoc`" />
          </div>
          <Campo label="Observaciones" :path="`proteccion.${i}.observaciones`" multilinea />
        </div>
      </SeccionFicha>

      <!-- 11 -->
      <SeccionFicha :n="11" key_="necesidadesHumanitarias" titulo="Necesidades Humanitarias">
        <div v-for="(f, i) in store.formData.necesidadesHumanitarias" :key="i" class="subcard">
          <label class="chkrow">
            <input
              type="checkbox" :checked="f.si"
              @change="store.fijar(`necesidadesHumanitarias.${i}.si`, $event.target.checked)"
            > {{ f.item }}
          </label>
          <div style="margin-top:6px">
            <Campo label="Observaciones" :path="`necesidadesHumanitarias.${i}.observaciones`" multilinea />
          </div>
        </div>
      </SeccionFicha>

      <!-- 12 -->
      <SeccionFicha :n="12" key_="comunidades" titulo="Comunidades / Localidades / Barrios Afectados">
        <p v-if="!store.formData.comunidades.length" class="vacio-nota">Sin datos</p>
        <div v-for="(f, i) in store.formData.comunidades" :key="i" class="subcard inline-fila">
          <Campo :label="`${i + 1}.`" :path="`comunidades.${i}.nombre`" />
          <button class="rmrow" @click="quitar('comunidades', i)" aria-label="Quitar comunidad">✕</button>
        </div>
        <button class="addrow" @click="agregar('comunidades')">+ añadir comunidad</button>
      </SeccionFicha>
    </div>

    <div class="ficha-foot">
      <button class="btn" @click="store.alternarVoz()">
        {{ store.vozActivada ? '🔊 Voz: activada' : '🔇 Voz: desactivada' }}
      </button>
      <button class="btn primary" style="flex:1" @click="store.exportar()">
        ⭳ Exportar / Imprimir
      </button>
    </div>
  </section>
</template>
