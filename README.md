# 🏎️ Cars collector

Catálogo y rastreador de colección para vehículos **Disney Pixar Cars die-cast
de Mattel**. App móvil (Flutter) con una versión web generada del mismo catálogo.

| | |
|---|---|
| Nombre | Cars collector |
| Paquete | `com.museovirtualnacional.carscollector` |
| Icono | `tools/source/app_icon.png` → `python3 tools/build_app_icon.py` |

## Qué hay

- **Catálogo de ~3,470 lanzamientos** — Mainline 1:55, Color Changers, Glow
  Racers y Mini Racers.
- **Fotografías del juguete real**, no renders de las películas. Las imágenes
  vienen de la wiki de die-casts, emparejadas con una regla estricta que prefiere
  dejar un registro sin foto antes que ponerle la foto equivocada.
- **Decodificador de bolsas sorpresa** — escribe el sello troquelado
  (`U45A/12`) y te dice qué Mini Racer trae adentro.
- **Mi colección** — marca lo que tienes y lo que quieres; se guarda en el
  dispositivo. Cada ejemplar admite **precio, dónde lo compraste, fecha de
  compra y una nota**.
- **Coches propios** — añade a mano lo que el catálogo no trae: exclusivas
  regionales, castings viejos, lo que sea. Viajan por la misma cuadrícula,
  búsqueda y fichas que el resto.
- **Fotos reemplazables** — si una foto del catálogo está mal o falta, ponle
  otra desde la galería, la cámara o una búsqueda en internet. Se guarda en tu
  dispositivo y sobrevive a cualquier reconstrucción del catálogo.
- **Exportar e importar** — tu colección como hoja de cálculo o como copia de
  seguridad, restaurable en otro dispositivo, y un paquete con tus aportaciones
  para devolverlas al catálogo.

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
python3 tools/clean_catalog.py      # hace falta: produce stage1_clean.json
python3 tools/match_photos.py       # hace falta: produce stage2_photos.json
python3 tools/fetch_photos.py       # descarga y convierte a WebP
python3 tools/fetch_web_photos.py   # lo que la wiki no cubre (opcional)
```

Las dos etapas del medio no son opcionales en un clon limpio: `fetch_photos.py`
lee `stage2_photos.json`, y ese archivo tampoco está versionado.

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

## La app también edita el catálogo

Los coches que añades y las fotos que reemplazas son correcciones: el
coleccionista tiene el juguete en la mano y ve lo que la tubería no puede ver.
`Perfil → Exportar e importar → Aportación al catálogo` las empaqueta, y esto las devuelve:

```bash
python3 tools/import_contribution.py aportacion-catalogo-AAAAMMDD-HHMM.zip
python3 tools/build_catalog.py
```

El importador deja lo aportado en `tools/source/contributed.json` y convierte
las fotos a WebP en `assets/photos/`. `build_catalog.py` las mezcla antes de
agrupar, así que un coche aportado llega a los tres niveles de coleccionista
como cualquier otro, y una foto aportada gana a la de la wiki y a la de
búsqueda web — es la única que alguien comparó contra el objeto real.

## Documentación

- [`docs/schema.md`](docs/schema.md) — estructura de datos y por qué cambió.
- [`docs/specifications.md`](docs/specifications.md) — reglas de fotografía y
  criterios de diseño móvil.

## Respaldo

`.backup_20260819/` conserva el catálogo original, las imágenes anteriores y los
scripts sueltos que se reemplazaron.
