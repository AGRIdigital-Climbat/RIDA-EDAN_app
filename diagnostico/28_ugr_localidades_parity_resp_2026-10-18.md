# 28 - Localidades/FAB UGR en paridad con RESP (2026-10-18)

## Objetivo (alcance pedido)
Pantalla rol 6 **UGR**: que el menú *Localidades* (a) liste **online** las
localidades del municipio, (b) trate como **locales/SQLite** los EDAN que el
propio UGR crea — igual que **RESP** —, y (c) que el **FAB** abra el **mismo
wizard** que RESP. La adaptación de las **APIs nuevas de EDAN padre**
(consolidar/deshacer/pendientes uuid-first y el desempacado de `localidades[]`
documento) queda **fuera de esta etapa** (fase 2).

## Diagnóstico previo (read-only, contra OpenAPI vivo 1.4.0 + probes)
- UGR **ya** persistía/listaba sus EDAN desde SQLite con el **mismo store** que
  RESP: `_cargarLocalidadesLocales` → `EdanStoreV2.listarFormularios(usuarioId)`
  (`ugr_localidades_tab.dart`). Y el FAB/edit ya abrían el
  **mismo** `EdanFormWizard(storeV2: EdanStoreV2.instance)`
  (`edan_ia_elegir_creacion.dart:209` ≡ `resp_screen.dart:609`). El form viejo
  `UgrEdanFormScreen` **no tenía llamadores** (código muerto).
- Divergencias reales con RESP:
  1. **Entry del FAB**: UGR abría un diálogo `pedirModoCreacionEdan` (Wizard **o**
     Asistente IA); RESP abre el wizard **directo**. La opción IA apunta al túnel
     `*.trycloudflare.com` **caído** (DNS no resuelve) → entrada rota.
  2. **Badges del merge**: RESP aplica además `aplicarGruposServidorAlModelo`;
     UGR solo `aplicarFlagsDesdeSeccionesActivas`.
  3. **Dedup del híbrido**: UGR dedupeaba solo por `idServer`; un EDAN propio ya
     sincronizado podía duplicarse si el `idServer` local aún no se retro-traía.

## Cambios
1. **`ugr_screen.dart`** — FAB *Localidades* (case 0) pasa a
   `onPressed: _abrirWizardDirecto`; nuevo método espejo de
   `resp_screen._abrirWizardDirecto`:
   ```dart
   Future<void> _abrirWizardDirecto() async {
     final creado = await Navigator.of(context).push<bool>(
       ugrRoute(EdanFormWizard(storeV2: EdanStoreV2.instance),
           palette: Palettes.rea));
     if (creado != true || !mounted) return;
     _localidadesTabKey.currentState?.refresh();
     _edanTabKey.currentState?.refresh();
   }
   ```
   Imports: se **quita** `resp/edan/edan_ia_elegir_creacion.dart` y se **agregan**
   `ugr/ugr_route.dart` + `resp/edan/edan_form_wizard.dart`. El FAB "Consolidar"
   queda igual. La IA (`edan_ia_elegir_creacion.dart`, `EdanIaAsistenteScreen`)
   **se deja tal cual** (queda sin referencias en UGR; no se borra).
2. **`ugr_localidades_tab.dart`**
   - **Paridad de badges**: `_resincronizarBadges` ahora, por ítem, hace
     `aplicarFlagsDesdeSeccionesActivas(...)` **+**
     `EdanStoreV2.instance.aplicarGruposServidorAlModelo(loc)` (método seguro:
     guarda uuid y solo OR-ean `grup*`).
   - **Dedup robusto** extraído a `UgrLocalidadesTab.sinDuplicadas(servidor, locales)`
     (static, seam público para test): filtra por `id_edan_localidad` **y** por
     uuid (`uuid_edan_localidad ?? id_local`); un pendiente propio (`idServer`
     null, uuid nuevo) se conserva.
3. **Eliminado** `ugr/ugr_edan_form_screen.dart` (código muerto, 0 referencias).

## Regla que NO cambia
El wizard es **agnóstico de rol** (`EdanFormWizard({edanAEditar, storeV2})`). Al
abrirlo igual que RESP, lo que el UGR crea **queda como borrador en SQLite**
(`store.guardarTodo`, `estadoLocalidad = borrador`, `cola_sincronizacion`),
**sin envío automático**; consolidar/enviar a UGR es un paso aparte (fase 2).
`_inicializarLocalidad` toma municipio/provincia/departamento/autor del token,
así el EDAN propio se atribuye al municipio del UGR y aparece en su lista.

## Verificación
- **Nuevo** `test/ugr/ugr_localidades_dedup_test.dart` (+6, unit, sin BD):
  sincronizado por idServer → fuera; pendiente propio (uuid nuevo) → dentro;
  dedup por uuid cuando el server solo trae `id_local`; dedup por idServer aunque
  difiera el uuid; ítem sin identidad se conserva; mezcla → queda solo lo nuevo.
- `flutter analyze lib test`: **0 errores / 0 warnings** (solo `info` preexistentes
  en tests). `ugr_screen.dart` y el test nuevo: 0 issues.
- `flutter test`: **1103 OK, 0 fallos (3 skipped)**. Limpieza: borrados
  `test/edan_v2/temp_gate_db_probe_test.dart` y `temp_bug_envio_test.dart`.

## Pendiente (fase 2 — APIs EDAN padre, no hecho aquí)
- Migrar `consolidar` a la rama **canónica** `localidades:[uuid_edan_localidad]`
  (+ `uuid_edan` cliente para idempotencia offline). La rama **legacy** que usa
  la app hoy **funciona** (dual-shape verificado), solo está deprecated.
- Desempacar `localidades[]` **documento** `{cabecera,…}` en `Edan.fromJson` y
  re-identificar copia local por `uuid_edan`/`id_edan` (los GET ya no traen
  `id_local`): afecta solo a **preview de un EDAN sin copia local**.
- `/usuarios` sin slash (307→funciona vía redirect) — endurecer a `/usuarios/`;
  y `consolidarAuto` manda body pero el endpoint pide **query** (hoy sin llamadores).
