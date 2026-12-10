<script setup>
import { useEdanStore } from '../stores/edan.js'
import { TIPOS_EVENTO, SERVICIOS_BASICOS } from '../schema/edan.js'

const store = useEdanStore()
const d = () => store.formData

const o = (v) => (v === '' || v === null || v === undefined ? '—' : v)
const siNo = (v) => (v ? 'X' : '')
</script>

<template>
  <div id="zona-impresion">
    <div class="ptitle">EVALUACIÓN DE DAÑOS Y ANÁLISIS DE NECESIDADES (EDAN)</div>
    <div class="psub">
      Estado Plurinacional de Bolivia
      <template v-if="d().datosGenerales.departamento || d().datosGenerales.municipio">
        — {{ [d().datosGenerales.municipio, d().datosGenerales.departamento].filter(Boolean).join(', ') }}
      </template>
    </div>

    <div class="psec">1. DATOS GENERALES</div>
    <table class="pt">
      <tr><th>Departamento</th><td>{{ o(d().datosGenerales.departamento) }}</td><th>Municipio</th><td>{{ o(d().datosGenerales.municipio) }}</td></tr>
      <tr><th>N° localidades afectadas</th><td>{{ o(d().datosGenerales.localidadesAfectadas) }}</td><th>Alcalde(sa)</th><td>{{ o(d().datosGenerales.alcalde) }}</td></tr>
      <tr><th>Teléfono</th><td>{{ o(d().datosGenerales.telefono) }}</td><th>Fecha llenado</th><td>{{ o(d().datosGenerales.fechaLlenado) }}</td></tr>
      <tr><th>Fecha del evento</th><td>{{ o(d().datosGenerales.fechaEvento) }}</td><th>Hora del evento</th><td>{{ o(d().datosGenerales.horaEvento) }}</td></tr>
    </table>

    <div class="psec">2. POBLACIÓN AFECTADA Y DAMNIFICADA</div>
    <table class="pt">
      <tr><th>Total población afectada</th><td>{{ o(d().poblacion.totalAfectada) }}</td><th>Total familias afectadas</th><td>{{ o(d().poblacion.totalFamiliasAfectadas) }}</td><th>Total familias damnificadas</th><td>{{ o(d().poblacion.totalFamiliasDamnificadas) }}</td></tr>
    </table>

    <div class="psec">3. INFORMACIÓN DEL MUNICIPIO AFECTADO</div>
    <table class="pt">
      <tr><th v-for="t in TIPOS_EVENTO" :key="t.key">{{ t.label }}</th><th>Otros</th></tr>
      <tr>
        <td v-for="t in TIPOS_EVENTO" :key="t.key">{{ siNo(d().tipoEvento[t.key]) }}</td>
        <td>{{ o(d().tipoEvento.otros) }}</td>
      </tr>
    </table>
    <table class="pt">
      <tr><th>Grupo etario</th><th>Fallecidos</th><th>Heridos</th><th>Desaparecidos</th><th>Observaciones</th></tr>
      <tr v-for="f in d().impactoPoblacion" :key="f.grupo">
        <td>{{ f.grupo }}</td><td>{{ o(f.fallecidos) }}</td><td>{{ o(f.heridos) }}</td>
        <td>{{ o(f.desaparecidos) }}</td><td>{{ o(f.observaciones) }}</td>
      </tr>
    </table>
    <table class="pt">
      <tr><th>Equipo de primera respuesta</th><th>Requerimiento</th><th>Observaciones</th></tr>
      <tr v-for="f in d().primeraRespuesta" :key="f.equipo">
        <td>{{ f.equipo }}</td><td>{{ o(f.requerimiento) }}</td><td>{{ o(f.observaciones) }}</td>
      </tr>
    </table>

    <div class="psec">4. SALUD</div>
    <table class="pt">
      <tr><th>Establecimiento</th><th>Localidad</th><th>Nivel</th><th>Daño</th></tr>
      <tr v-for="(f, i) in d().salud.danos" :key="i">
        <td>{{ o(f.establecimiento) }}</td><td>{{ o(f.localidad) }}</td>
        <td>{{ o(f.nivel) }}</td><td>{{ o(f.dano) }}</td>
      </tr>
      <tr v-if="!d().salud.danos.length"><td colspan="4">Sin datos</td></tr>
    </table>
    <table class="pt">
      <tr><th>Incendio</th><td>{{ o(d().salud.necesidades.incendio) }}</td><th>Inundación</th><td>{{ o(d().salud.necesidades.inundacion) }}</td><th>Sequía</th><td>{{ o(d().salud.necesidades.sequia) }}</td></tr>
      <tr><th>Otras necesidades</th><td colspan="5">{{ o(d().salud.necesidades.otras) }}</td></tr>
      <tr><th>Observaciones</th><td colspan="5">{{ o(d().salud.necesidades.observaciones) }}</td></tr>
    </table>

    <div class="psec">5. IMPACTO EN INFRAESTRUCTURAS</div>
    <table class="pt">
      <tr><th>Vía/Puente</th><th>Tramo</th><th>Daño parcial (km)</th><th>Daño total (km)</th><th>Necesidades</th></tr>
      <tr v-for="(f, i) in d().infraVial" :key="i">
        <td>{{ o(f.via) }}</td><td>{{ o(f.tramo) }}</td><td>{{ o(f.danoParcial) }}</td>
        <td>{{ o(f.danoTotal) }}</td><td>{{ o(f.necesidades) }}</td>
      </tr>
      <tr v-if="!d().infraVial.length"><td colspan="5">Sin datos</td></tr>
    </table>
    <table class="pt">
      <tr><th>Localidad</th><th>Tipo de estructura</th><th>Daño parcial</th><th>Daño total</th></tr>
      <tr v-for="(f, i) in d().infraPublica" :key="i">
        <td>{{ o(f.localidad) }}</td><td>{{ o(f.tipoEstructura) }}</td>
        <td>{{ o(f.danoParcial) }}</td><td>{{ o(f.danoTotal) }}</td>
      </tr>
      <tr v-if="!d().infraPublica.length"><td colspan="4">Sin datos</td></tr>
    </table>

    <div class="psec">6. IMPACTO EN SERVICIOS BÁSICOS</div>
    <table class="pt">
      <tr><th>Servicio</th><th>Daño parcial</th><th>Daño total</th><th>Necesidades inmediatas</th></tr>
      <tr v-for="s in SERVICIOS_BASICOS" :key="s.key">
        <td>{{ s.label }}</td>
        <td>{{ o(d().serviciosBasicos[s.key].danoParcial) }}</td>
        <td>{{ o(d().serviciosBasicos[s.key].danoTotal) }}</td>
        <td>{{ o(d().serviciosBasicos[s.key].necesidades) }}</td>
      </tr>
    </table>

    <div class="psec">7. IMPACTO EN EDUCACIÓN</div>
    <table class="pt">
      <tr><th>Establecimiento</th><th>Comunidad</th><th>Daño parcial</th><th>Daño total</th></tr>
      <tr v-for="(f, i) in d().educacionDanios" :key="i">
        <td>{{ o(f.establecimiento) }}</td><td>{{ o(f.comunidad) }}</td>
        <td>{{ o(f.danoParcial) }}</td><td>{{ o(f.danoTotal) }}</td>
      </tr>
      <tr v-if="!d().educacionDanios.length"><td colspan="4">Sin datos</td></tr>
    </table>
    <table class="pt">
      <tr><th>Unidad afectada</th><th>Comunidad</th><th>Estudiantes</th><th>Observación</th></tr>
      <tr v-for="(f, i) in d().educacionAfectacion" :key="i">
        <td>{{ o(f.establecimiento) }}</td><td>{{ o(f.comunidad) }}</td>
        <td>{{ o(f.estudiantesAfectados) }}</td><td>{{ o(f.observacion) }}</td>
      </tr>
      <tr v-if="!d().educacionAfectacion.length"><td colspan="4">Sin datos</td></tr>
    </table>

    <div class="psec">8. IMPACTO EN VIVIENDA</div>
    <table class="pt">
      <tr><th>Viviendas afectadas</th><td>{{ o(d().vivienda.viviendasAfectadas) }}</td><th>Viviendas damnificadas</th><td>{{ o(d().vivienda.viviendasDamnificadas) }}</td></tr>
      <tr><th>Observaciones</th><td colspan="3">{{ o(d().vivienda.observaciones) }}</td></tr>
    </table>

    <div class="psec">9. IMPACTO AGROPECUARIO</div>
    <table class="pt">
      <tr><th>Cultivo</th><th>Has. afectadas</th><th>Has. perdidas</th><th>Necesidades</th></tr>
      <tr v-for="(f, i) in d().agricultura" :key="i">
        <td>{{ o(f.cultivo) }}</td><td>{{ o(f.hasAfectadas) }}</td>
        <td>{{ o(f.hasPerdidas) }}</td><td>{{ o(f.necesidades) }}</td>
      </tr>
      <tr v-if="!d().agricultura.length"><td colspan="4">Sin datos</td></tr>
    </table>
    <table class="pt">
      <tr><th>Especie</th><th>Animales afectados</th><th>Animales muertos</th></tr>
      <tr v-for="(f, i) in d().pecuario" :key="i">
        <td>{{ o(f.especie) }}</td><td>{{ o(f.animalesAfectados) }}</td><td>{{ o(f.animalesMuertos) }}</td>
      </tr>
      <tr v-if="!d().pecuario.length"><td colspan="3">Sin datos</td></tr>
    </table>

    <div class="psec">10. IMPACTO EN PROTECCIÓN</div>
    <table class="pt">
      <tr><th>Grupo</th><th>Mujeres</th><th>Hombres</th><th>Total</th><th>Apoyo psicosocial</th><th>Reposición documentos</th><th>Observaciones</th></tr>
      <tr v-for="f in d().proteccion" :key="f.grupo">
        <td>{{ f.grupo }}</td><td>{{ o(f.mujeres) }}</td><td>{{ o(f.hombres) }}</td>
        <td>{{ o(f.total) }}</td><td>{{ o(f.apoyoPsicosocial) }}</td>
        <td>{{ o(f.reposicionDoc) }}</td><td>{{ o(f.observaciones) }}</td>
      </tr>
    </table>

    <div class="psec">11. NECESIDADES HUMANITARIAS</div>
    <table class="pt">
      <tr><th>Ítem</th><th>Necesario</th><th>Observaciones</th></tr>
      <tr v-for="f in d().necesidadesHumanitarias" :key="f.item">
        <td>{{ f.item }}</td><td>{{ siNo(f.si) }}</td><td>{{ o(f.observaciones) }}</td>
      </tr>
    </table>

    <div class="psec">12. COMUNIDADES / LOCALIDADES / BARRIOS AFECTADOS</div>
    <table class="pt">
      <tr v-if="!d().comunidades.length"><td>Sin datos</td></tr>
      <tr v-for="(f, i) in d().comunidades" :key="i"><td>{{ i + 1 }}. {{ o(f.nombre) }}</td></tr>
    </table>

    <p class="pnota">
      Documento generado con Tutor EDAN el {{ new Date().toLocaleString('es-BO') }}.
      Los campos marcados con “—” no fueron reportados.
    </p>
  </div>
</template>
