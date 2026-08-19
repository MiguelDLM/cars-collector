# 🏎️ Cars Die-Cast Collector

Catálogo y rastreador de colección para vehículos **Disney Pixar Cars die-cast
de Mattel**. App móvil (Flutter) con una versión web generada del mismo catálogo.

## Qué hay

- **Catálogo de ~3,470 lanzamientos** — Mainline 1:55, Color Changers, Glow
  Racers y Mini Racers.
- **Fotografías del juguete real**, no renders de las películas. Las imágenes
  vienen de la wiki de die-casts, emparejadas con una regla estricta que prefiere
  dejar un registro sin foto antes que ponerle la foto equivocada.
- **Decodificador de bolsas sorpresa** — escribe el sello troquelado
  (`U45A/12`) y te dice qué Mini Racer trae adentro.
- **Mi colección** — marca lo que tienes y lo que quieres; se guarda en el
  dispositivo.

## Correr la app móvil

```bash
flutter pub get
flutter run
```

### Primero: traer las fotos

Las ~990 fotografías de los die-cast **no están versionadas** (26 MB de
fotografía de producto de terceros, reproducible desde la tubería). La app
compila y corre sin ellas — las tarjetas muestran un marcador de "sin foto" —
pero para verlas:

```bash
python3 tools/fetch_wiki_index.py   # índice de la wiki (~14 MB, una vez)
python3 tools/fetch_photos.py       # descarga y convierte a WebP
python3 tools/fetch_web_photos.py   # lo que la wiki no cubre (opcional)
```

Tarda unos 20 minutos por el límite de velocidad con la wiki. Es reanudable:
si vuelves a correrlo, salta lo que ya está descargado.

## Correr la web

```bash
python3 tools/serve.py     # http://localhost:8080/index.html
```

## Reconstruir el catálogo

La tubería de datos vive en `tools/` y corre por etapas. Ver
[`tools/README.md`](tools/README.md).

```bash
python3 tools/clean_catalog.py
python3 tools/match_photos.py
python3 tools/fetch_photos.py
python3 tools/build_catalog.py
python3 tools/build_web.py
```

Después de reconstruir, abre `tools/review_photos.html` para revisar
visualmente las fotos que no se verificaron automáticamente.

## Documentación

- [`docs/schema.md`](docs/schema.md) — estructura de datos y por qué cambió.
- [`docs/specifications.md`](docs/specifications.md) — reglas de fotografía y
  criterios de diseño móvil.

## Respaldo

`.backup_20260819/` conserva el catálogo original, las imágenes anteriores y los
scripts sueltos que se reemplazaron.
