#!/usr/bin/env python3
"""Fold an in-app contribution bundle back into the pipeline.

The app is not only a reader of the catalog, it is an editing surface for it.
A collector holding the physical toy can see two things the pipeline cannot:
that a car is missing entirely, and that a photograph shows the wrong car.
Both corrections are made in the app -- "add car" and "change photo" -- and
`Perfil -> Exportar -> Aportación al catálogo` packs them into a zip.

This reads that zip and stages its contents for `build_catalog.py`:

    tools/source/contributed.json   the added cars and the photo overrides
    assets/photos/contrib_*.webp    the supplied photographs, converted

Photos arrive already vetted in the only way that counts -- somebody compared
them against the object -- so unlike `fetch_web_photos.py` output they do not
need a second review pass. What they do need is the same treatment every other
photo gets: converted to WebP at 640x480 so one contributed picture is not
fifty times the weight of its neighbours.

Re-running is safe. The staged file is rewritten wholesale from the union of
the bundle and what was already staged, keyed by release id, so importing a
newer bundle updates rather than duplicates.

    python3 tools/import_contribution.py aportacion-catalogo-20260819-2114.zip
"""
import json, re, sys, zipfile, io
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
STAGED = ROOT / 'tools' / 'source' / 'contributed.json'
PHOTOS = ROOT / 'assets' / 'photos'

MAX_W, MAX_H, QUALITY = 640, 480, 80


def slugify(text):
    return re.sub(r'[^a-z0-9]+', '_', text.lower()).strip('_')[:60]


def flatten(im):
    """Drop alpha onto white, the way the rest of the pipeline stores photos."""
    if im.mode in ('RGBA', 'LA', 'P'):
        im = im.convert('RGBA')
        bg = Image.new('RGB', im.size, (255, 255, 255))
        bg.paste(im, mask=im.split()[-1])
        return bg
    return im.convert('RGB')


def to_stage1(car):
    """Convert an in-app custom car to the record shape stage 1 emits.

    The app stores the minimum a collector will type; the pipeline expects the
    full scrape shape. Missing fields become empty strings rather than absent
    keys, because `build_catalog.py` reads them positionally with `.get(k, '')`
    and an absent key and an empty one must not behave differently.
    """
    name = (car.get('n') or '').strip()
    return {
        'id': car['i'],
        'nameEn': name,
        'nameEs': name,
        'releaseDate': '',
        'releaseYear': int(car.get('y') or 0),
        'code': car.get('c', ''),
        'packagingCode': '',
        'stampCode': '',
        'seriesNumber': '',
        'blindBagCode': '',
        'movieAppearance': car.get('m', ''),
        'collectionType': car.get('t', '') or 'Mainline 1:55',
        'rarity': car.get('r', '') or 'Standard',
        'castingId': '',
        'castingName': car.get('k', ''),
        'descriptionEn': '',
        'descriptionEs': '',
        'contributed': True,
    }


def load_staged():
    if not STAGED.exists():
        return {'releases': {}, 'photos': {}}
    raw = json.loads(STAGED.read_text())
    # Stored as lists for readability; keyed here for merging.
    return {
        'releases': {r['id']: r for r in raw.get('releases', [])},
        'photos': dict(raw.get('photos', {})),
    }


def main(argv):
    if len(argv) != 2:
        print(__doc__.strip().splitlines()[-1].strip())
        return 2
    bundle = Path(argv[1])
    if not bundle.exists():
        print(f'no such file: {bundle}')
        return 1

    staged = load_staged()
    PHOTOS.mkdir(parents=True, exist_ok=True)

    added_cars = updated_cars = 0
    saved_photos = gap_fills = corrections = skipped = 0

    with zipfile.ZipFile(bundle) as z:
        names = set(z.namelist())
        if 'manifest.json' not in names:
            print(f'{bundle.name} is not a contribution bundle '
                  '(no manifest.json)')
            return 1
        manifest = json.loads(z.read('manifest.json'))
        if manifest.get('format') != 'cars-collector-contribution':
            print(f"unexpected format: {manifest.get('format')!r}")
            return 1
        print(f"bundle from app {manifest.get('appVersion')} "
              f"exported {manifest.get('exportedAt', '')[:16]}")

        for car in json.loads(z.read('custom_releases.json')):
            record = to_stage1(car)
            if not record['nameEn']:
                skipped += 1
                continue
            if record['id'] in staged['releases']:
                updated_cars += 1
            else:
                added_cars += 1
            staged['releases'][record['id']] = record

        for entry in json.loads(z.read('photo_overrides.json')):
            member = entry['file']
            if member not in names:
                skipped += 1
                continue
            rid = entry['releaseId']
            # Name by release id, not by car name: two lines of one character
            # would otherwise overwrite each other, which is the exact bug the
            # line-aware naming in match_photos.py exists to prevent.
            target = f'contrib_{slugify(rid)}.webp'
            try:
                im = flatten(Image.open(io.BytesIO(z.read(member))))
            except Exception as exc:
                print(f'  ! unreadable image for {rid}: {exc}')
                skipped += 1
                continue
            im.thumbnail((MAX_W, MAX_H), Image.LANCZOS)
            im.save(PHOTOS / target, 'WEBP', quality=QUALITY, method=6)
            staged['photos'][rid] = target
            saved_photos += 1
            if entry.get('replacesCatalogPhoto'):
                corrections += 1
                print(f"  ~ {entry.get('name', rid)} replaces "
                      f"{entry.get('catalogPhoto')}")
            else:
                gap_fills += 1

    STAGED.parent.mkdir(parents=True, exist_ok=True)
    STAGED.write_text(json.dumps({
        'releases': sorted(staged['releases'].values(), key=lambda r: r['id']),
        'photos': dict(sorted(staged['photos'].items())),
    }, ensure_ascii=False, indent=1))

    print(f'\ncars     +{added_cars} new, {updated_cars} updated')
    print(f'photos   {saved_photos} saved '
          f'({gap_fills} filling gaps, {corrections} correcting a shipped photo)')
    if skipped:
        print(f'skipped  {skipped}')
    print(f'\nstaged in {STAGED.relative_to(ROOT)}')
    if corrections:
        print('\nEach correction means the matcher put the wrong car on that '
              'card.\nWorth checking whether the rule that produced it '
              'misfires elsewhere.')
    print('\nnext: python3 tools/build_catalog.py && python3 tools/build_web.py')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
