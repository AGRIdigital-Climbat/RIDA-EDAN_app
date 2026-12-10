# 26 - Botón "retomar foto" overlay (2026-10-16)

## Problema
Sacar una foto de nuevo obligaba a borrar la que había (borrar + volver a sacar) porque la miniatura abría el visor de imagen y no ofrecía retomar. En edición de una fila con foto ya subida, reemplazarla queda limpio por `_retirarFotosAnterioresDuena` (1 activa por fila).

## Cambio
- `EdanFotoMiniatura` (edan_boton_sacar_foto.dart) acepta `onRetomar`. Si se pasa, dibuja un overlay circular abajo a la derecha (icono `refresh`): tocarlo = retomar (misma acción que "Re-tomar foto" del menú del sheet), tocar la imagen = visor. El overlay NO propaga `onTap`.
- Cableado: `edan_page06` (`_foto`), `edan_page08` (`_editarVivienda`), `edan_item_card` (`onCambiarFoto`), `edan_vivienda_sheet` (`_onSacarFoto`).
- `edan_resumen_page` queda **solo lectura** (decisión: el resumen no retoma fotos).

## Verificación
- Nuevo `test/edan_v2/edan_foto_miniatura_retomar_test.dart`: 3 tests (overlay solo con `onRetomar`; sin `onRetomar` no se dibuja y `onTap` abre visor; tocar overlay no propaga).
- `flutter test`: 1036 OK, 3 skipped. `flutter analyze lib test`: 0 errores/warnings (se limpiaron los warnings pre-existentes tocando archivos: imports muertos, `dead_code` de `_migrarFotoPendienteV22`, checks de tipo innecesarios).
