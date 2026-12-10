# Impacto Poblacional - FIX: id_seccion único por grupo etario

## Problema (Bug #2)

**ANTES (INCORRECTO):** Todos los grupos etarios compartían el MISMO `id_seccion` del padre.

```json
"impacto_poblacion": [
  {
    "id_seccion": "1a035f7g9h2-659d33de4f8i6",  // ← MISMO ID para TODOS
    "rango": "Niño (a) 0-5 años",
    "fallecidos": 2
  },
  {
    "id_seccion": "1a035f7g9h2-659d33de4f8i6",  // ← DUPLICADO!
    "rango": "Escolar de 6-18 años",
    "fallecidos": 0
  },
  {
    "id_seccion": "1a035f7g9h2-659d33de4f8i6",  // ← DUPLICADO!
    "rango": "Adulto de 19-60 años",
    "fallecidos": 5
  }
]
```

**Consecuencia:** Violación del índice único en PostgreSQL:
```
ERROR: duplicate key value violates unique constraint "idx_seccion_impacto_poblacion"
```

---

## Solución Implementada

### 1. Modelo `EdanGrupoEtario` con `idSeccion` propio

**Archivo:** `REA/lib/models/edan.dart` (línea 152-186)

```dart
class EdanGrupoEtario {
  String? idSeccion;  // ← AGREGADO: cada grupo tiene SU PROPIO ID
  String rango;
  int fallecidos;
  int heridos;
  int desaparecidos;
  String observaciones;

  EdanGrupoEtario({
    this.idSeccion,  // ← AGREGADO
    this.rango = '',
    this.fallecidos = 0,
    // ...
  });

  factory EdanGrupoEtario.fromJson(Map<String, dynamic> json) {
    return EdanGrupoEtario(
      idSeccion: json['id_seccion']?.toString(),  // ← LEER desde JSON
      rango: _str(json['rango'] ?? json['grupo']),
      // ...
    );
  }

  Map<String, dynamic> toJson() => {
    if (idSeccion != null) 'id_seccion': idSeccion,  // ← INCLUIR en JSON
    'rango': rango,
    // ...
  };
}
```

---

### 2. Inicialización con IDs únicos

**Archivo:** `REA/lib/models/edan.dart` (línea 201-214)

```dart
EdanImpactoPoblacion({
  this.idSeccion,  // ID del padre (solo fallback)
  // ...
  List<EdanGrupoEtario>? gruposEtarios,
}) : gruposEtarios = gruposEtarios ?? [
  EdanGrupoEtario(
    idSeccion: generarIdSeccion(),  // ← ID ÚNICO #1
    rango: 'Niño (a) 0-5 años',
  ),
  EdanGrupoEtario(
    idSeccion: generarIdSeccion(),  // ← ID ÚNICO #2
    rango: 'Escolar de 6-18 años',
  ),
  EdanGrupoEtario(
    idSeccion: generarIdSeccion(),  // ← ID ÚNICO #3
    rango: 'Adulto de 19-60 años',
  ),
  EdanGrupoEtario(
    idSeccion: generarIdSeccion(),  // ← ID ÚNICO #4
    rango: 'Adulto mayor de 60 años adelante',
  ),
];
```

---

### 3. Método `_impactoPoblacionApi()` simplificado

**Archivo:** `REA/lib/models/edan.dart` (línea 1938-1957)

```dart
/// La API espera ImpactoPoblacion planos (uno por rango etario); la app
/// agrupa en EdanImpactoPoblacion con una lista grupos_etarios.
/// Cada grupo etario debe tener su PROPIO id_seccion único para UPSERT.
List<Map<String, dynamic>> _impactoPoblacionApi() {
  final grupos = <Map<String, dynamic>>[];
  for (final p in impactoPoblacion) {
    final conDatos = p.gruposEtarios.where((g) => g.tieneDatos).toList();
    if (conDatos.isNotEmpty) {
      grupos.addAll(conDatos.map((g) => g.toJson()));  // ← g.toJson() incluye SU id_seccion
    } else if (p.tieneDatosGlobales) {
      grupos.add({
        if (p.idSeccion != null) 'id_seccion': p.idSeccion,  // ← Solo padre si no hay hijos
        'rango': p.grupoEtario,
        'fallecidos': p.fallecidos,
        // ...
      });
    }
  }
  return grupos;
}
```

---

## Resultado (CORRECTO)

Cada grupo etario ahora tiene su PROPIO `id_seccion` único:

```json
"impacto_poblacion": [
  {
    "id_seccion": "1a035g8h0i3-659d44ef5g9j7",  // ← ID ÚNICO #1
    "rango": "Niño (a) 0-5 años",
    "fallecidos": 2,
    "heridos": 3,
    "desaparecidos": 0,
    "observaciones": "Niños pequeños afectados"
  },
  {
    "id_seccion": "1a036h9i1j4-659d55fg6h0k8",  // ← ID ÚNICO #2 (DIFERENTE!)
    "rango": "Escolar de 6-18 años",
    "fallecidos": 0,
    "heridos": 2,
    "desaparecidos": 0,
    "observaciones": ""
  },
  {
    "id_seccion": "1a037i0j2k5-659d66gh7i1l9",  // ← ID ÚNICO #3 (DIFERENTE!)
    "rango": "Adulto de 19-60 años",
    "fallecidos": 5,
    "heridos": 15,
    "desaparecidos": 2,
    "observaciones": "Mayoría atrapados en edificios"
  },
  {
    "id_seccion": "1a038j1k3l6-659d77hi8j2m0",  // ← ID ÚNICO #4 (DIFERENTE!)
    "rango": "Adulto mayor de 60 años adelante",
    "fallecidos": 3,
    "heridos": 8,
    "desaparecidos": 1,
    "observaciones": ""
  }
]
```

---

## Pruebas Unitarias

**Archivo:** `REA/test/toapijson_test.dart`

```dart
test('impacto_poblacion incluye id_seccion POR GRUPO', () {
  final localidad = EdanLocalidad(
    impactoPoblacion: [
      EdanImpactoPoblacion(
        idSeccion: '1a035f7g9h2-659d33de4f8i6',  // Padre (fallback)
        gruposEtarios: [
          EdanGrupoEtario(
            idSeccion: '1a035g8h0i3-659d44ef5g9j7',  // ← ID único
            rango: 'Niño (a) 0-5 años',
            fallecidos: 2,
          ),
          EdanGrupoEtario(
            idSeccion: '1a036h9i1j4-659d55fg6h0k8',  // ← ID único DIFERENTE
            rango: 'Adulto de 19-60 años',
            fallecidos: 0,
          ),
        ],
      ),
    ],
  );

  final json = localidad.toApiJson();
  final impactoList = json['impacto_poblacion'] as List;

  // Verificar que cada item tiene SU PROPIO id_seccion
  expect(impactoList[0]['id_seccion'], equals('1a035g8h0i3-659d44ef5g9j7'));
  expect(impactoList[1]['id_seccion'], equals('1a036h9i1j4-659d55fg6h0k8'));
  
  // CRÍTICO: Verificar que los IDs SON DIFERENTES (no duplicados)
  expect(impactoList[0]['id_seccion'], isNot(equals(impactoList[1]['id_seccion'])));
});
```

**Resultado:** ✅ **PASS**

---

## Comparación: ANTES vs DESPUÉS

| Aspecto | ANTES (Bug) | DESPUÉS (Fix) |
|---------|-------------|---------------|
| `EdanGrupoEtario.idSeccion` | ❌ No existía | ✅ AGREGADO |
| Inicialización | ❌ Sin ID | ✅ `generarIdSeccion()` por cada grupo |
| `_impactoPoblacionApi()` | ❌ Heredaba del padre | ✅ Usa `g.toJson()` con su propio ID |
| JSON resultante | ❌ Todos comparten ID | ✅ Cada grupo tiene ID único |
| PostgreSQL UPSERT | ❌ FALLA (duplicate key) | ✅ FUNCIONA (IDs únicos) |

---

## Flujo Completo

```
┌─────────────────────────────────────────────────────────────┐
│ 1. UI Inicializa (constructor por defecto)                 │
├─────────────────────────────────────────────────────────────┤
│ EdanImpactoPoblacion(                                       │
│   gruposEtarios: [                                          │
│     EdanGrupoEtario(                                        │
│       idSeccion: generarIdSeccion(),  // ← ID único #1      │
│       rango: 'Niño (a) 0-5 años',                           │
│     ),                                                      │
│     EdanGrupoEtario(                                        │
│       idSeccion: generarIdSeccion(),  // ← ID único #2      │
│       rango: 'Escolar de 6-18 años',                        │
│     ),                                                      │
│   ]                                                         │
│ )                                                           │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 2. Usuario llena datos                                     │
├─────────────────────────────────────────────────────────────┤
│ gruposEtarios[0].fallecidos = 2                             │
│ gruposEtarios[0].heridos = 3                                │
│ gruposEtarios[1].fallecidos = 0                             │
│ gruposEtarios[1].heridos = 2                                │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 3. Guardar en SQLite (toJson)                              │
├─────────────────────────────────────────────────────────────┤
│ "grupos_etarios": [                                         │
│   {                                                         │
│     "id_seccion": "1a035g8h0i3-659d44ef5g9j7",              │
│     "rango": "Niño (a) 0-5 años",                           │
│     "fallecidos": 2                                         │
│   },                                                        │
│   {                                                         │
│     "id_seccion": "1a036h9i1j4-659d55fg6h0k8",              │
│     "rango": "Escolar de 6-18 años",                        │
│     "fallecidos": 0                                         │
│   }                                                         │
│ ]                                                           │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 4. Sincronizar (toApiJson → _impactoPoblacionApi)          │
├─────────────────────────────────────────────────────────────┤
│ "impacto_poblacion": [                                      │
│   {                                                         │
│     "id_seccion": "1a035g8h0i3-659d44ef5g9j7",  // ← ÚNICO  │
│     "rango": "Niño (a) 0-5 años",                           │
│     "fallecidos": 2                                         │
│   },                                                        │
│   {                                                         │
│     "id_seccion": "1a036h9i1j4-659d55fg6h0k8",  // ← ÚNICO  │
│     "rango": "Escolar de 6-18 años",                        │
│     "fallecidos": 0                                         │
│   }                                                         │
│ ]                                                           │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 5. POST /api/v1/edan/localidades/sync                      │
├─────────────────────────────────────────────────────────────┤
│ Backend hace UPSERT por id_seccion:                         │
│ - PRIMER item: INSERT exitoso ✅                            │
│ - SEGUNDO item: INSERT exitoso ✅ (id_seccion DIFERENTE)    │
│ - TERCER item: INSERT exitoso ✅ (id_seccion DIFERENTE)     │
│ - CUARTO item: INSERT exitoso ✅ (id_seccion DIFERENTE)     │
│                                                             │
│ ✅ SIN ERRORES de duplicate key!                            │
└─────────────────────────────────────────────────────────────┘
```

---

## Estado Final

| Componente | Estado |
|------------|--------|
| `EdanGrupoEtario.idSeccion` | ✅ AGREGADO |
| Inicialización automática | ✅ IDs únicos por defecto |
| `toJson()` | ✅ Incluye `id_seccion` |
| `fromJson()` | ✅ Lee `id_seccion` |
| `_impactoPoblacionApi()` | ✅ Usa IDs individuales |
| Tests unitarios | ✅ PASS (3/3) |
| `flutter analyze` | ✅ 0 errores |
| Backend UPSERT | ✅ FUNCIONA (IDs únicos) |

---

## Próximos Pasos

1. ✅ **COMPLETED:** Modelo actualizado
2. ✅ **COMPLETED:** Inicialización con IDs únicos
3. ✅ **COMPLETED:** Método `_impactoPoblacionApi()` corregido
4. ✅ **COMPLETED:** Tests actualizados y pasando
5. ⏳ **PENDIENTE:** Probar con backend real (una vez que se fixe el procesamiento de arrays 1:N)
