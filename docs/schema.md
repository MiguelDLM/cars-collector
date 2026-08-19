# Esquema de datos

> **Versión de esquema**: 2
> **Actualizado**: agosto 2026

## Por qué cambió

El esquema anterior era una lista plana de 4,157 objetos con 23 campos cada uno.
Tres problemas lo hacían pesado y frágil:

1. **Guardaba estado del usuario dentro de un asset de solo lectura.**
   `isCollected`, `isWishlisted`, `condition` y `notes` ocupaban 9.3% del archivo
   y tenían **exactamente un valor distinto cada uno** — porque un archivo
   empaquetado en la app nunca puede contener los datos del usuario.
2. **Repetía cadenas largas millones de veces.** `movieAppearance` tenía 13
   valores distintos en 4,157 registros; `collectionType`, 4; `rarity`, 3.
3. **Cargaba todo de golpe.** La cuadrícula solo necesita nombre, año, código y
   foto, pero el arranque parseaba también las descripciones largas.

## Archivos

| Archivo | Cuándo se carga | Contenido |
|---|---|---|
| `assets/data/catalog.json` | al arrancar | lo que necesitan la cuadrícula y la búsqueda |
| `assets/data/details.json` | al abrir una ficha | descripciones, códigos de empaque y sello |
| `assets/photos/*.webp` | por demanda | fotografías del juguete físico |

## `catalog.json`

```jsonc
{
  "schemaVersion": 2,
  "lookups": {
    "collectionType": ["Mainline 1:55", "Mini Racers", ...],
    "movie":          ["Cars (2006)", ...],
    "rarity":         ["Standard", "Chase", "Exclusive"],
    "casting":        ["Mattel 1:55 Fiat 500 Mold", ...],
    "character":      ["Lightning McQueen", "Mater", ...],
    "photo":          ["luigi.webp", ...]
  },
  "releases": [
    {
      "i": "mini_2022_30",     // id
      "n": "Luigi (Casa della Tires V-Batch)",  // nombre EN
      "s": "Luigi (Lote V12A/30)",              // nombre ES (ausente si es igual)
      "y": 2022,               // año
      "c": "HHD30",            // código Mattel (ausente si no se verificó)
      "t": 1,                  // índice en lookups.collectionType
      "m": 0,                  // índice en lookups.movie
      "r": 0,                  // índice en lookups.rarity
      "k": 42,                 // índice en lookups.casting
      "p": 317,                // índice en lookups.photo; -1 = sin foto
      "b": "V12A/30",          // código de bolsa sorpresa
      "ch": 214,               // índice en lookups.character (nivel Principiante)
      "vr": 877                // id de grupo de variante (nivel Entusiasta)
    }
  ]
}
```

Los campos nulos se omiten, así que un registro sin código de bolsa simplemente
no trae la llave `b`.

## `details.json`

Mapa `id → { de, ds, sn, rd, pk, st, ci }`: descripción EN/ES, número de serie,
fecha de lanzamiento, código de empaque, código de sello y id de molde.

## Estado del usuario

Vive en el dispositivo (`SharedPreferences`), **nunca** en el catálogo:

| Llave | Contenido |
|---|---|
| `owned_ids` | ids marcados como "la tengo" |
| `wishlist_ids` | ids deseados |
| `release_notes` | notas por id |
| `collector_level` | `beginner` / `enthusiast` / `pro` |
| `language` | `es` / `en` |

Esto significa que actualizar el catálogo no borra la colección del usuario.
