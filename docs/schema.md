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
| `collection_items` | mapa `id → { n, p, b, d }`: nota, precio, comprado en, fecha |
| `custom_releases` | lista de coches que añadió el usuario |
| `photo_overrides` | mapa `id → nombre de archivo` en `<documentos>/user_photos/` |
| `release_notes` | **heredado**: mapa `id → nota`, sólo notas |
| `collector_level` | `beginner` / `enthusiast` / `pro` |
| `language` | `es` / `en` |
| `currency` | símbolo con el que se muestran los precios |

Esto significa que actualizar el catálogo no borra la colección del usuario —
ni sus coches propios, ni sus fotos, ni lo que pagó por cada uno.

### `collection_items`

Reemplaza a `release_notes`. Se sigue escribiendo `release_notes` en paralelo
con sólo las notas, para que instalar una versión anterior de la app degrade a
"las notas siguen ahí" en vez de "las notas desaparecieron". Al leer, si
`collection_items` no existe se migran las notas heredadas.

Los campos ausentes se omiten. Un precio de `0` **sí** se guarda: un coche
regalado costó cero, y eso no es lo mismo que no haber anotado el precio.

### `custom_releases`

Cada objeto tiene la forma reducida `{ i, n, y, c, t, m, r, k }` — id, nombre,
año, código, línea, película, rareza, molde. Sólo el nombre y el año son
obligatorios.

Al arrancar se convierten en objetos `Release` con `isCustom: true` y
`characterId`/`variantId` en `-1`, de modo que **nunca** se agrupan con
registros del catálogo: no hay forma fiable de saber que un "Rayo McQueen"
escrito a mano es el "Lightning McQueen" del catálogo.

Los ids llevan el prefijo `custom_`, así que no pueden chocar con uno del
catálogo, y las barras de progreso pueden distinguirlos para medir el avance
sólo contra lo que trae la app.

### `photo_overrides`

Se guarda **el nombre del archivo, nunca la ruta absoluta**: iOS reescribe la
ruta del contenedor de la app entre instalaciones y actualizaciones del
sistema, así que una ruta guardada se pudre en silencio. La ruta se resuelve
en cada arranque.

Cada guardado usa un nombre nuevo (id + marca de tiempo) porque el árbol de
widgets cachea las imágenes decodificadas por ruta: reutilizar el nombre
mostraría la foto vieja hasta reiniciar la app. La foto que se reemplaza se
borra del disco en el momento.

Una foto del usuario **siempre gana** sobre la del catálogo, porque la única
razón para poner una es que la del catálogo estaba mal o faltaba.

## Formatos de exportación

Tres archivos, porque responden a preguntas distintas. Ninguno se escribe fuera
del directorio temporal de la app: se generan y se pasan al menú de compartir,
así que la app nunca pide permiso de almacenamiento.

### `mi-coleccion-*.csv`

Una fila por lanzamiento que el coleccionista tiene o desea. Lleva BOM: lo más
probable es que se abra en Excel, y Excel lee un CSV UTF-8 sin BOM como
Latin-1, que convierte cada "año" y cada nombre acentuado en galimatías.

La columna `en_catalogo` marca los ids que el catálogo ya no trae. Una
reconstrucción puede renumerar o descartar un registro, y omitir su fila
borraría datos del coleccionista de su propia exportación sin decir nada.

### `mi-coleccion-*.json`

Todo el estado personal, para guardarlo. Cada id viaja **junto a su nombre**:
los ids son de la tubería y la tubería puede renumerarlos, así que una copia
que solo diga `mini_2022_30` deja de ser reconstruible por una persona.

Se restaura desde `Perfil → Exportar e importar → Restaurar desde una copia`.
Un `.json` devuelve todo **menos las fotografías**: nunca las llevó, sólo sus
nombres. Los `photo_overrides` que nombra y no puede aportar se descartan en
vez de instalarse apuntando a archivos inexistentes, y el diálogo dice cuántos.

Para una restauración completa, con imágenes, hay que usar el `.zip`.

### `aportacion-catalogo-*.zip`

Para devolver correcciones a la tubería. Es un zip porque tiene que llevar los
**bytes** de las fotos, no sus nombres.

| Miembro | Contenido |
|---|---|
| `manifest.json` | versión del formato, fecha, recuentos |
| `catalog_full.json` | el catálogo entero, plano y sin internar, con `details.json` mezclado |
| `custom_releases.json` | los coches añadidos en la app |
| `photo_overrides.json` | qué foto va con qué lanzamiento |
| `photos/*` | las imágenes |
| `collection.json` | la copia personal, por comodidad |

`catalog_full.json` deshace el interning y vuelve a mezclar `details.json`
porque el formato empaquetado está optimizado para arrancar rápido, no para que
un humano lo compare contra un scrape nuevo.

En `photo_overrides.json`, `replacesCatalogPhoto` es la distinción que importa
al volver: una foto que llena un hueco se acepta sin más, mientras que una que
desplaza a otra ya publicada significa que el emparejador puso el coche
equivocado en esa tarjeta, y conviene mirar si esa regla falla en otros sitios.

Lo consume `tools/import_contribution.py`, y también sirve como copia de
seguridad completa: es el único de los tres que puede devolver las fotos.

## Restaurar

**Reemplaza, no combina.** Restaurar significa "deja este dispositivo como esa
copia", y mezclar dejaría un estado que no coincide con ninguno de los dos:
registros que la copia no tiene sobrevivirían para siempre sin que nadie
recuerde de dónde salieron.

Por eso el flujo tiene tres pasos y no uno:

1. **Leer** el archivo y validarlo. Nada se escribe. Un archivo equivocado
   cuesta un toque para descartarlo, no la colección.
2. **Comparar**, en un diálogo que pone las cifras de ahora y de después una al
   lado de la otra, con las que bajan tachadas en rojo. «¿Estás seguro?» no le
   da a nadie con qué contestar; los números sí.
3. **Aplicar**, sólo tras confirmar. Primero las fotos y luego el store: un
   archivo escrito para un `photo_override` que no llega es un archivo huérfano,
   mientras que un `photo_override` cuyo archivo no se escribió es una tarjeta
   rota. Se arriesga el fallo más barato.

`replaceAll()` hace un único `_flush()` al final, así que un cierre inesperado a
medias no puede dejar la mitad del estado viejo junto a la mitad del nuevo.

Las fotos que la copia no menciona se borran del disco: ya no pertenecen a
nada, y dejarlas engordaría el almacenamiento con archivos que ninguna tarjeta
puede alcanzar.

Se rechaza, sin tocar nada: un archivo de otra app, un JSON malformado, un zip
sin `collection.json`, una extensión que no sea `.json` ni `.zip`, y una copia
con `formatVersion` mayor que el soportado — antes que adivinar qué significan
campos que esta versión no conoce.
