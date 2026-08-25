# Tubería de datos

Reemplaza los ~44 scripts sueltos que antes vivían en la raíz y en `scripts/`
(archivados en `.backup_20260819/old_scripts/`). Aquellos se ejecutaban en
cualquier orden, se pisaban entre sí y fue así como el catálogo terminó con
registros duplicados, códigos inventados y fotos del personaje equivocado.

Las etapas corren en orden y cada una escribe un archivo intermedio auditable.

```bash
python3 tools/fetch_wiki_index.py   # 0  índice de la wiki     -> wiki_image_index.json
python3 tools/clean_catalog.py      # 1  dedup + limpieza      -> stage1_clean.json
python3 tools/apply_app_edits.py    # 1b correcciones de la app -> stage1b_clean.json
python3 tools/match_photos.py       # 2  emparejar con la wiki -> stage2_photos.json
python3 tools/fetch_photos.py       # 3  descargar y a WebP    -> assets/photos/
python3 tools/fetch_web_photos.py   # 3b lo que la wiki no tiene
python3 tools/build_catalog.py      # 4  catálogo optimizado   -> assets/data/
python3 tools/build_web.py          # 5  página web            -> index.html
python3 tools/build_review_sheet.py # 6  hoja de revisión visual
python3 tools/prune_photos.py       # 7  borra fotos que ya nadie usa
```

Fuera de la secuencia, cuando cambia el arte de la app:

```bash
python3 tools/build_app_icon.py     # iconos de launcher + marca in-app
```

Fuera de la secuencia, cuando llega una aportación desde la app:

```bash
python3 tools/import_contribution.py <aportacion.zip>   # -> source/contributed.json
```

La etapa 1b es opcional: si no hay `source/app_edits.json` no hace nada, y
`build_catalog.py` vuelve a leer `stage1_clean.json`.

La etapa 0 sólo hace falta cuando quieras recoger fotos nuevas subidas a la
wiki: su salida son 14 MB y no está versionada.

**En CI** (`.github/workflows/release.yml`) sólo corren las etapas 1, 1b, 4 y 5.
Las 0, 2 y 3 no: sus salidas útiles —`stage2_photos.json` y
`stage3_photo_files.json`, 535 KB entre las dos— **sí** están versionadas, junto
con `assets/photos/`, así que un clon reconstruye el catálogo sin bajar el índice
de la wiki ni recrawlear 982 fotos. Si cambias el scrape original o las reglas de
emparejamiento, regenéralas a mano: CI no lo hace.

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

**1b · `apply_app_edits.py`** — Aplica las correcciones que llegaron desde las
herramientas de desarrollo de la app (`source/app_edits.json`, subido por la
propia app a este repositorio): campos corregidos, registros eliminados y
fusiones. Escribe **un archivo nuevo**, `stage1b_clean.json`, en vez de editar
el de la etapa 1 — así una segunda ejecución no aplica dos veces la misma
fusión, porque siempre parte de la etapa 1 y nunca de su propia salida.

Cada edición trae el valor que reemplazó (`was`) además del nuevo. Si ya no
coincide con lo que hay en el catálogo, el registro se arregló aguas arriba: la
corrección se **salta con un aviso** en lugar de pisar un valor más nuevo con
uno más viejo. Todo lo aplicado, saltado y no encontrado queda en
`stage1b_app_edits.json`.

Los coches añadidos a mano y sus fotos van a `source/contributed.json`, el mismo
archivo que escribe `import_contribution.py`, para que las dos rutas de entrada
al catálogo terminen en un solo sitio.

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

**`import_contribution.py`** — Lee el zip que produce `Perfil → Exportar e
importar → Aportación al catálogo` y lo deja donde la etapa 4 lo encuentra: los coches en
`tools/source/contributed.json`, las fotos convertidas a WebP en
`assets/photos/contrib_*.webp`. Es idempotente: reimportar un paquete más nuevo
actualiza por id en vez de duplicar.

Las fotos que llegan por aquí **no** pasan por la cola de revisión que sí
necesitan las de `fetch_web_photos.py`. La revisión existe porque el script
adivina; aquí alguien comparó la foto con el juguete, que es la única
verificación que cuenta. Por eso ganan también a las de la wiki.

Una aportación que *reemplaza* una foto ya publicada es una señal aparte: el
emparejador puso el coche equivocado en esa tarjeta. El importador las cuenta y
las lista, porque la regla que la produjo puede estar fallando en otros sitios.

**`build_app_icon.py`** — Genera todos los iconos desde
`tools/source/app_icon.png`. El máster es opaco y sus esquinas son **negras**,
no transparentes, así que un launcher dibujaría un cuadrado negro enmarcando el
badge; una máscara con el mismo radio de esquina que ya trae el arte (18%) lo
resuelve.

El icono adaptativo de Android 8+ se parte en fondo rojo plano y primer plano
con el badge al 68% del lienzo. Los iconos adaptativos se recortan con la forma
que quiera el launcher — círculo, squircle, gota — y sólo el 66% central está
garantizado, así que un badge a sangre perdería su marco plateado en la mayoría
de los teléfonos. El color de fondo se **muestrea** del propio badge, para que
reexportar el arte en otro tono no deje un fondo que ya no le pega.

La marca que se ve dentro de la app sale de aquí también, a 256 px: el máster
son 2,2 MB y no es razonable meterlos en el bundle para dibujar 56 dp en el pie
del perfil.

## Las fotos no están versionadas

`assets/photos/` (26 MB) se excluye del repo a propósito. Las etapas 0, 3 y 3b
lo repueblan. Ambas descargas son reanudables: saltan lo que ya existe en disco.

## Para servir la web localmente

```bash
python3 tools/serve.py   # http://localhost:8080/index.html
```
