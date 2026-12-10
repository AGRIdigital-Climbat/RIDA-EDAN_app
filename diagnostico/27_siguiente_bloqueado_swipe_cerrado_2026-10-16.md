# 27 - Botón "Siguiente" bloqueado de verdad + swipe cerrado (2026-10-16)

## Síntoma vivo
Dos síntomas que se refuerzan y que hay que arreglar JUNTOS (arreglar solo uno deja al usuario encerrado):

1. **Puerta congelada**: al cargar datos en una página el botón Siguiente seguía apagado; al borrar todo seguía habilitado. Al volver a entrar a la página a veces quedaba "atascado" en el estado anterior.
2. **Puerta saltada por swipe**: con el botón apagado, deslizar la pantalla hacia la adelante igual cambiaba de página.

## Causa raíz (rastreado en `edan_form_wizard.dart`)
- `bloqueos` se calcula SOLO en `build()` del wizard (:1330 aprox.), y ese build solo corre cuando el wizard hace `setState` propio: cambio de página (`_irA`, `onPageChanged`) o `rebuild()` de page01. Las páginas 03–11 **ignoraban** el tercer argumento del builder (`builder: (c, loc, _) => ...`) y no existía ningún canal con el que avisaran "cambié datos".
- `PageView.builder` tenía `physics: const PageScrollPhysics()` fijo: el swipe nunca miraba los bloqueos. `onPageChanged` solo seteaba `_currentPage`, sin gate.

## Regla (sin cambios de lógica)
`bloqueosSiguiente` (registry:327): **solo** `grup* == true` exige ≥1 fila válida en ALGUNA de sus secciones (OR). NO se agregó precondition `imp*`: `imp*` se DERIVA de las filas (`recalcularImpDesdeListas`), así que exigirla invertiría la lógica y el bloqueo nunca se dispararía.

## Cambios
1. **Refresh ligero (Bug 1)** — `edan_form_wizard.dart`
   - `_refrescarBloqueos()`: `setState` coalescido en `addPostFrameCallback` con flag anti-recurrencia. NO llama `rebuild()`/`_construirPaginas()` (la lista de páginas la construye solo page01, por diseño) ni salta de página: solo reevalúa `bloqueos` en el `build()` de la página actual.
   - Los builders de 03–11 pasan `onCambio: _refrescarBloqueos`.
2. **`onCambio` en las páginas 03–11** — campo opcional + **override de `setState`** en cada State:
   ```dart
   @override
   void setState(VoidCallback fn) {
     super.setState(fn);
     widget.onCambio?.call();
   }
   ```
   Toda mutación de datos de esas páginas pasa por su `setState` (verificado: ninguna llama `setState` desde `build`/`initState`), así que un solo punto de notificación cubre los ~74 sitios de mutación. `onCambio?.call()` tolera páginas montadas sin callback (pruebas, usos aislados).
3. **Swipe cerrado (Bug 2)** — mismo `build()`:
   ```dart
   physics: bloqueos.isEmpty
       ? const PageScrollPhysics()
       : const NeverScrollableScrollPhysics(),
   ```
4. **Barra superior intacta**: `EdanStepIndicator.onTap → _irA` sigue con salto libre en ambos estados (decisión de diseño: salida de emergencia del usuario).

## Verificación (nuevos tests)
- `test/edan_v2/edan_siguiente_refresh_test.dart` (+36): tabla-driven de `bloqueosSiguiente` para **las 12 claves** de `paginasWizard` (grupo apagado ⇒ vacío / grupo encendido sin datos ⇒ bloqueo / con datos ⇒ vacío; 01-02-13 = cabecera sin bloqueos) + `EdanNavigationBar` (onNext null ⇒ apagado con tooltip y el toque no avanza; con callback ⇒ navega) + `EdanPage11` notifica `onCambio` al marcar (y sigue funcionando sin callback).
- `test/edan_v2/edan_wizard_gate_test.dart` (+3): integración del wizard real con `grupNecesidades=true` sin datos:
  - bloqueada ⇒ `onPressed: null` + tooltip + `NeverScrollableScrollPhysics` + el `fling` no mueve la página, mientras el indicador superior sí salta;
  - al marcar la necesidad ⇒ `onCambio` → botón habilitado, `PageScrollPhysics` restaurado y "Siguiente" avanza al paso 5;
  - la barra superior salta a la página 13 aunque haya bloqueos.
  - Nota: el test silencia una queja cosmética pre-existente de Flutter (`ListTile` dentro de `Container` con color, el card de la página), que no es de este flujo.

## Verificación global
- `flutter test`: **1075 OK, 3 skipped, 0 fallos** (+39). `flutter analyze lib test`: 0 errores/warnings.
