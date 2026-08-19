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

`assets/photos/` está fuera del control de versiones. Después de clonar corre
`tools/fetch_wiki_index.py` y `tools/fetch_photos.py` para poblarlo. Mientras
tanto la app funciona; las tarjetas muestran el marcador de "sin foto", y la
prueba `every referenced photo file exists on disk` se salta sola.

## Notas del proyecto

- `applicationId`: `com.migueldlm.disney_cars_diecast_collector`
- La ventana de arranque usa `#16171B` (el color de `AppTheme.surface`) en modo
  claro y oscuro, para que no destelle blanco antes del primer frame.
- La app está fijada a orientación vertical (`main.dart`).
