# Desarrollo

## Depurar en Android desde VS Code

1. Conecta el teléfono por USB con **depuración USB** activada
   (Ajustes → Opciones de desarrollador → Depuración por USB).
2. La primera vez el teléfono muestra un diálogo *"¿Permitir depuración USB?"*.
   Acéptalo — hasta entonces `adb devices` reporta `unauthorized` y Flutter no
   ve el dispositivo.
3. Verifica que aparece:
   ```bash
   flutter devices
   ```
4. En VS Code pulsa **F5** y elige **Android (debug + hot reload)**.

### Configuraciones disponibles

| Configuración | Para qué |
|---|---|
| `Android (debug + hot reload)` | desarrollo diario |
| `Android (profile)` | medir rendimiento del scroll — debug es demasiado lento para juzgar frames |
| `Android (release)` | probar el build final |
| `Chrome (web)` | iterar rápido sin el teléfono |
| `Tests` | invariantes del catálogo + smoke tests |

### Hot reload

`dart.flutterHotReloadOnSave` está en `always`, así que **guardar recarga**.
Desde la terminal, con `flutter run` activo:

| Tecla | Acción |
|---|---|
| `r` | hot reload — conserva el estado |
| `R` | hot restart — reinicia el estado |
| `o` | alterna Android/iOS |
| `q` | salir |

**Hot reload no aplica** cambios en `main()`, en estado global inicializado una
sola vez, ni en `initState` de widgets ya montados. Para eso usa `R`.

Como el catálogo se carga una vez en `AppState.init()`, si editas la tubería de
datos y regeneras `catalog.json` necesitas **hot restart (`R`)**, no reload: los
assets se releen al arrancar.

## Desde la terminal

```bash
flutter run -d R5CX33LMKED      # o simplemente: flutter run
```

Si lo lanzas en segundo plano (sin terminal interactiva donde teclear `r`),
usa `--pid-file` y mándale señales:

```bash
flutter run -d R5CX33LMKED --pid-file=/tmp/flutter_run.pid &

kill -USR1 $(cat /tmp/flutter_run.pid)   # hot reload
kill -USR2 $(cat /tmp/flutter_run.pid)   # hot restart
```

## Fotos

`assets/photos/` **sí** está versionado (982 archivos, 25 MB) desde que el
repositorio pasó a privado, así que un clon ya trae todas las imágenes. Corre
`tools/fetch_wiki_index.py` y `tools/fetch_photos.py` solo para recoger fotos
nuevas de la wiki.

La prueba `every referenced photo file exists on disk` se salta sola si la
carpeta está vacía, lo que sigue cubriendo un checkout parcial.

## Modo desarrollador

Siete toques sobre el icono al pie de **Perfil** lo activan. Queda guardado, así
que solo hace falta una vez por instalación; salir de él borra el token de
GitHub pero conserva las correcciones.

### Claves que guarda

| Clave (`SharedPreferences`) | Qué es |
|---|---|
| `dev_mode_unlocked` | Si el menú está desbloqueado |
| `dev_github_target` | Dueño, repo, rama y ruta del archivo |
| `dev_crop_on_import` | Si se abre el recortador al elegir una foto |
| `dev_dismissed_duplicates` | Grupos ya juzgados como productos distintos |
| `catalog_overlay` | Las correcciones: ediciones, borrados y fusiones |

El token **no** está en esta lista: vive en el almacén seguro del sistema
(`flutter_secure_storage`), porque `SharedPreferences` es justamente el archivo
que recorre la exportación de respaldo. En un dispositivo sin almacén seguro la
app lo dice y acepta el token solo para una subida.

### Probar la subida sin subir nada

`test/github_push_test.dart` monta un GitHub falso con `MockClient` y comprueba
la secuencia completa: dos blobs, un árbol con `base_tree`, un commit, y un
movimiento de rama **sin `force`**. También comprueba que el token no aparece
nunca en una URL ni en un cuerpo de petición.

```bash
flutter test test/github_push_test.dart
```

## El release automático

Vive en `.github/workflows/release.yml` y son dos trabajos:

**`plan`** — compara contra el último tag y decide `app`, `data` o `none`.
Nada más. Está separado para que la decisión se vea en el resumen del run antes
de que nada se compile.

**`release`** — reconstruye el catálogo, sube la versión, compila, hace commit,
pone el tag y publica.

```
clean_catalog.py → apply_app_edits.py → build_catalog.py → build_web.py
    → release_version.py bump --write
    → flutter analyze && flutter test && flutter build apk
    → commit "[skip ci]" + tag + gh release create
```

### Por qué el repo lleva `stage2_photos.json` y `stage3_photo_files.json`

`build_catalog.py` no arranca sin ellos, y reproducirlos exige el índice de 14 MB
de la wiki más un rastreo de 20 minutos. Ningún run de CI debería hacer eso para
reconstruir un catálogo cuyas fotos ya están en el repositorio. Son 535 KB que
compran `git clone && python3 tools/build_catalog.py`.

**Cuando cambies el scrape original o las reglas de emparejamiento, regenéralos
a mano** — CI no lo hará por ti:

```bash
python3 tools/fetch_wiki_index.py
python3 tools/clean_catalog.py
python3 tools/match_photos.py     # reescribe stage2_photos.json
python3 tools/fetch_photos.py     # reescribe stage3_photo_files.json
```

### `app_edits.json` no se borra tras aplicarlo

Es una declaración acumulativa —«estas son las correcciones»— y volver a
aplicarla en cada build es idempotente: `apply_app_edits.py` siempre parte de
`stage1_clean.json`, nunca de su propia salida. Si el registro se arregla aguas
arriba, la comprobación `was` salta la corrección con un aviso.

Cada subida desde la app **reemplaza el archivo entero**, así que el estado en
el repositorio es siempre el overlay del dispositivo, no una acumulación de
subidas.

### Bucles

El commit del bot lleva `[skip ci]`, y además un push hecho con `GITHUB_TOKEN`
no dispara workflows. Dos redes para la misma caída.

### Probarlo sin publicar

Todo el trabajo de datos corre en local sin GitHub:

```bash
python3 -m unittest discover -s tools -p 'test_*.py'
python3 tools/release_version.py classify --changes <(git diff --name-only HEAD~1)
python3 tools/release_version.py bump --kind data      # imprime, no escribe
```

## Notas del proyecto

- `applicationId`: `com.migueldlm.disney_cars_diecast_collector`
- La ventana de arranque usa `#16171B` (el color de `AppTheme.surface`) en modo
  claro y oscuro, para que no destelle blanco antes del primer frame.
- La app está fijada a orientación vertical (`main.dart`).
