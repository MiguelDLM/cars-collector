# Tubería de datos

Reemplaza los ~44 scripts sueltos que antes vivían en la raíz y en `scripts/`
(archivados en `.backup_20260819/old_scripts/`). Aquellos se ejecutaban en
cualquier orden, se pisaban entre sí y fue así como el catálogo terminó con
registros duplicados, códigos inventados y fotos del personaje equivocado.

Las etapas corren en orden y cada una escribe un archivo intermedio auditable.

```bash
python3 tools/fetch_wiki_index.py   # 0  índice de la wiki     -> wiki_image_index.json
python3 tools/clean_catalog.py      # 1  dedup + limpieza      -> stage1_clean.json
python3 tools/match_photos.py       # 2  emparejar con la wiki -> stage2_photos.json
python3 tools/fetch_photos.py       # 3  descargar y a WebP    -> assets/photos/
python3 tools/fetch_web_photos.py   # 3b lo que la wiki no tiene
python3 tools/build_catalog.py      # 4  catálogo optimizado   -> assets/data/
python3 tools/build_web.py          # 5  página web            -> index.html
python3 tools/build_review_sheet.py # 6  hoja de revisión visual
python3 tools/prune_photos.py       # 7  borra fotos que ya nadie usa
```

La etapa 0 sólo hace falta después de clonar el repo, o cuando quieras recoger
fotos nuevas subidas a la wiki: su salida son 14 MB y no está versionada.

## Qué hace cada etapa

**0 · `fetch_wiki_index.py`** — Descarga el listado de las ~36,500 imágenes de
`dpcarswiki.com`. Es el insumo de la etapa 2.

**1 · `clean_catalog.py`** — Lee `tools/source/cars_database_raw.json` (el scrape
original, versionado para que la tubería sea reproducible desde un clon limpio)
y colapsa cada grupo
`(nombre, año, colección)` a un solo registro, quedándose con el que trae un
código Mattel real en vez de uno inventado (`HMD78-GLW` gana sobre `HMD-FLO`).
Luego hace dos pasadas más que la comparación por nombre no puede ver: fusiona
registros que comparten personaje, año, línea y **código de Mattel** (739), y
descarta los de código inventado que ensombrecen a uno real (10). Deja rastro de
todo lo descartado en `stage1_dropped.json`, separado por motivo.

**2 · `match_photos.py`** — Empareja cada lanzamiento con una fotografía del
juguete en `dpcarswiki.com`. **Estricto a propósito**: solo asigna cuando los
tokens de identidad coinciden exactamente **y la línea también** — un Mini Racer
no puede usar la foto del 1:55. Lo ambiguo va a la cola de revisión.

**3 · `fetch_photos.py`** — Descarga y convierte a WebP de 640×480. Es amable
con la wiki (0.15 s entre peticiones) y reanudable: si el archivo ya existe, lo
salta.

**3b · `fetch_web_photos.py`** — Busca en la web lo que la wiki no cubre, pero
descarga a `tools/review/`, **fuera del bundle de la app**. Espera baja tasa de
acierto: la búsqueda devuelve listados de tienda, que fotografían el empaque.
Nada de aquí se muestra hasta que alguien lo apruebe en
`tools/verified_web_photos.txt`.

**4a · `derive_tiers.py`** — Calcula las llaves de agrupación de los tres
niveles (personaje y variante). Es librería de la etapa 4; ejecutarlo suelto
imprime cuántas tarjetas da cada nivel.

**4 · `build_catalog.py`** — Emite `catalog.json` (arranque) y `details.json`
(bajo demanda), internando las cadenas repetidas.

**7 · `prune_photos.py`** — Borra los `.webp` que el catálogo ya no referencia.
Cambiar las reglas de emparejamiento deja atrás la selección anterior; al hacer
las fotos conscientes de la línea quedaron 148 huérfanas (4.8 MB).

**6 · `build_review_sheet.py`** — Genera `tools/review_photos.html`: ábrelo en
el navegador para aprobar o rechazar visualmente lo no verificado.

## Las fotos no están versionadas

`assets/photos/` (26 MB) se excluye del repo a propósito. Las etapas 0, 3 y 3b
lo repueblan. Ambas descargas son reanudables: saltan lo que ya existe en disco.

## Para servir la web localmente

```bash
python3 tools/serve.py   # http://localhost:8080/index.html
```
