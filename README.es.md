# 🏎️ Cars collector

[🇬🇧 English version](README.md) | **Español**

Catálogo y rastreador de colección para vehículos **Disney Pixar Cars die-cast de Mattel**. Aplicación móvil desarrollada en Flutter con una versión web generada a partir del mismo catálogo.

| | |
|---|---|
| **Nombre** | Cars collector |
| **Paquete** | `com.museovirtualnacional.carscollector` |
| **Icono** | `tools/source/app_icon.png` → `python3 tools/build_app_icon.py` |

---

## 📱 Capturas de pantalla

| Catálogo | Filtros | Decodificador |
| :---: | :---: | :---: |
| <img src="docs/screenshot_catalog.jpg" width="240" alt="Catálogo" /> | <img src="docs/screenshot_filters.jpg" width="240" alt="Filtros" /> | <img src="docs/screenshot_decoder.jpg" width="240" alt="Decodificador" /> |

| Mi colección | Perfil y estadísticas |
| :---: | :---: |
| <img src="docs/screenshot_collection.jpg" width="240" alt="Mi colección" /> | <img src="docs/screenshot_profile.jpg" width="240" alt="Perfil y estadísticas" /> |

---

## ✨ Características principales

- **Catálogo de ~2,670+ lanzamientos** — Mainline 1:55, Color Changers, Glow Racers y Mini Racers.
- **Fotografías del juguete real**, no renders de las películas. Las imágenes provienen de la wiki de die-casts emparejadas con reglas estrictas que priorizan la precisión.
- **Decodificador de bolsas sorpresa (Blind Bags)** — escribe el código estampado en el sellado de la bolsa (ej. `U45A/12`) y descubre al instante qué Mini Racer contiene.
- **Mi colección** — gestiona lo que tienes, lo que buscas (wishlist) y lo que te falta. Guarda precio, tienda de compra, fecha y notas personalizadas.
- **Coches propios** — añade manualmente vehículos que no estén en el catálogo: exclusivas regionales, prototipos o castings antiguos, integrados en la misma cuadrícula y buscador.
- **Fotos reemplazables** — cambia cualquier fotografía desde tu galería, cámara o búsqueda online; se conservan en tu dispositivo tras reconstruir el catálogo.
- **Exportar e importar** — exporta tu colección a hoja de cálculo o realiza copias de seguridad para restaurar en otro dispositivo o contribuir al catálogo.

---

## 🚀 Ejecución y desarrollo

### App móvil (Flutter)

```bash
flutter pub get
flutter run
```

Las fotografías (**~983 imágenes WebP**, ~25 MB en `assets/photos/`) están versionadas en el repositorio, permitiendo una compilación completa y reproducible sin necesidad de descargas previas.

#### Compilar e instalar APK (Release)

```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Versión Web

- 🌐 **Catálogo y App Web Online**: [https://migueldlm.github.io/cars-collector/](https://migueldlm.github.io/cars-collector/)

#### Compilar la App Web
```bash
flutter build web --release --base-href "/cars-collector/"
```

#### Servidor local para catálogo estático
```bash
python3 tools/serve.py     # http://localhost:8080/index.html
```

---

## 🔄 Tubería de datos y reconstrucción del catálogo

Las herramientas de datos residen en `tools/` y se ejecutan por fases. Consulta [`tools/README.md`](tools/README.md).

```bash
python3 tools/clean_catalog.py
python3 tools/match_photos.py
python3 tools/fetch_photos.py
python3 tools/build_catalog.py
python3 tools/build_web.py
```

Para revisar manualmente fotos no verificadas de forma automática, abre `tools/review_photos.html`.

### Traer fotos nuevas de la wiki

Para obtener nuevas imágenes subidas a `dpcarswiki.com`:

```bash
python3 tools/fetch_wiki_index.py   # índice de la wiki (~14 MB, una sola vez)
python3 tools/clean_catalog.py      # genera stage1_clean.json
python3 tools/match_photos.py       # genera stage2_photos.json
python3 tools/fetch_photos.py       # descarga y convierte a WebP
python3 tools/fetch_web_photos.py   # fotos complementarias de la web (opcional)
```

---

## 🛠️ Edición del catálogo desde la app

Los usuarios y desarrolladores pueden aportar mejoras directamente desde la interfaz:

1. **Aportación de usuario**: en `Perfil → Exportar e importar → Aportación al catálogo`, exporta los cambios en un `.zip`.
   ```bash
   python3 tools/import_contribution.py aportacion-catalogo-AAAAMMDD-HHMM.zip
   python3 tools/build_catalog.py
   ```
2. **Herramientas de desarrollador**: realizando 7 toques sobre el icono inferior en la pestaña **Perfil**, se desbloquea un panel avanzado para editar datos, fusionar registros duplicados, sustituir fotos y enviar commits directamente a GitHub con un Personal Access Token.

---

## 📦 Publicación automática (CI/CD)

El flujo `.github/workflows/release.yml` automatiza la integración continua:
- Detecta cambios en la base de datos, fotos o código.
- Incrementa `versionCode` o `versionName` según el tipo de cambio ([`tools/release_version.py`](tools/release_version.py)).
- Compila el APK de release y publica una versión en GitHub Releases.

### Firma de la APK

| Secreto | Descripción |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Keystore en base64 (`base64 -w0 release.jks`) |
| `ANDROID_STORE_PASSWORD` | Contraseña del almacén de claves |
| `ANDROID_KEY_ALIAS` | Alias de la clave |
| `ANDROID_KEY_PASSWORD` | Contraseña de la clave |

---

## 📚 Documentación técnica

- [`docs/schema.md`](docs/schema.md) — Estructura de datos JSON y modelo relacional.
- [`docs/specifications.md`](docs/specifications.md) — Criterios de diseño móvil, reglas de fotografía y flujos de usuario.
- [`tools/README.md`](tools/README.md) — Documentación de scripts y herramientas de procesamiento.
