# 🏎️ Cars collector

**English** | [🇪🇸 Versión en español](README.es.md)

Catalog and collection tracker for **Disney Pixar Cars die-cast vehicles by Mattel**. Mobile app built with Flutter alongside a static web version generated from the same catalog dataset.

| | |
|---|---|
| **App Name** | Cars collector |
| **Package ID** | `com.museovirtualnacional.carscollector` |
| **App Icon** | `tools/source/app_icon.png` → `python3 tools/build_app_icon.py` |

---

## 📱 Screenshots

| Catalog | Filters | Blind Bag Decoder |
| :---: | :---: | :---: |
| <img src="docs/screenshot_catalog.jpg" width="240" alt="Catalog" /> | <img src="docs/screenshot_filters.jpg" width="240" alt="Filters" /> | <img src="docs/screenshot_decoder.jpg" width="240" alt="Decoder" /> |

| My Collection | Profile & Statistics |
| :---: | :---: |
| <img src="docs/screenshot_collection.jpg" width="240" alt="My Collection" /> | <img src="docs/screenshot_profile.jpg" width="240" alt="Profile and stats" /> |

---

## ✨ Features

- **Extensive Catalog (~2,670+ releases)** — Covers Mainline 1:55, Color Changers, Glow Racers, and Mini Racers lines.
- **Authentic Toy Photography** — High-resolution photos of real physical die-cast toys rather than movie renders.
- **Blind Bag Decoder** — Enter the batch code stamped on the bag seam (e.g. `U45A/12`) to instantly identify which Mini Racer is inside.
- **Collection Management** — Track owned vehicles, missing items, and wishlist. Record acquisition price, store, date, and custom notes.
- **Custom Additions** — Manually add unique items, regional exclusives, prototypes, or older castings that seamlessly integrate into the grid and search.
- **Replaceable Images** — Replace catalog photos with shots from your camera, gallery, or web search, saved locally and persisted across catalog rebuilds.
- **Import & Export** — Export collections to spreadsheets or backup archives, restorable across devices or packagable as catalog contributions.

---

## 🚀 Getting Started

### Mobile App (Flutter)

```bash
flutter pub get
flutter run
```

The photographic library (**~983 WebP images**, ~25 MB in `assets/photos/`) is version-controlled in the repository, enabling immediate, offline, and reproducible builds without external downloads.

#### Build and Install Release APK

```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Web Version

- 🌐 **Live Web Demo**: [https://migueldlm.github.io/cars-collector/](https://migueldlm.github.io/cars-collector/)

#### Build Web App
```bash
flutter build web --release --base-href "/cars-collector/"
```

#### Run Local Static Catalog Server
```bash
python3 tools/serve.py     # http://localhost:8080/index.html
```

---

## 🔄 Data Pipeline & Catalog Rebuilding

The data processing pipeline is located in `tools/` and executes in stages. See [`tools/README.md`](tools/README.md) for full details.

```bash
python3 tools/clean_catalog.py
python3 tools/match_photos.py
python3 tools/fetch_photos.py
python3 tools/build_catalog.py
python3 tools/build_web.py
```

To visually audit photos that could not be verified automatically, open `tools/review_photos.html`.

### Updating Photos from Wiki

To fetch newly uploaded images from `dpcarswiki.com`:

```bash
python3 tools/fetch_wiki_index.py   # wiki index (~14 MB, one-off)
python3 tools/clean_catalog.py      # generates stage1_clean.json
python3 tools/match_photos.py       # generates stage2_photos.json
python3 tools/fetch_photos.py       # downloads and converts to WebP
python3 tools/fetch_web_photos.py   # auxiliary web search images (optional)
```

---

## 🛠️ In-App Catalog Editing & Dev Tools

Collector contributions and catalog fixes can be performed directly from the app:

1. **User Contributions**: Go to `Profile → Export & Import → Catalog Contribution` to bundle your added cars and photo overrides into a `.zip` archive.
   ```bash
   python3 tools/import_contribution.py aportacion-catalogo-YYYYMMDD-HHMM.zip
   python3 tools/build_catalog.py
   ```
2. **Developer Tools**: Tapping 7 times on the footer icon in the **Profile** tab unlocks an administrative management screen to edit records, merge duplicates, replace photos, and commit updates directly to GitHub via a Personal Access Token.

---

## 📦 Automated Release (CI/CD)

The GitHub Actions workflow (`.github/workflows/release.yml`) manages continuous delivery:
- Automatically detects changes in catalog data, photos, or Flutter source code.
- Bumps `versionCode` and `versionName` according to semantic change rules ([`tools/release_version.py`](tools/release_version.py)).
- Compiles the release APK and publishes a new GitHub Release.

### APK Signing Configuration

| Secret | Description |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded keystore (`base64 -w0 release.jks`) |
| `ANDROID_STORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Key alias |
| `ANDROID_KEY_PASSWORD` | Key password |

---

## 📚 Technical Documentation

- [`docs/schema.md`](docs/schema.md) — JSON data schemas and relational design.
- [`docs/specifications.md`](docs/specifications.md) — Photography guidelines, UX design criteria, and data flows.
- [`tools/README.md`](tools/README.md) — Documentation for processing scripts and tools.
