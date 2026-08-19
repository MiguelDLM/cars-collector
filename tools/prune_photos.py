#!/usr/bin/env python3
"""Delete photo files the catalog no longer references.

Re-running the pipeline with different matching rules leaves the previous
selection behind -- renaming the web-sourced files to carry their product line,
for instance, orphaned every file from the old naming. Those orphans are
invisible to the app but they bloat the asset folder and make it hard to tell
which photo a release actually uses.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PHOTOS = ROOT / 'assets' / 'photos'


def main():
    catalog = json.loads((ROOT / 'assets' / 'data' / 'catalog.json').read_text())
    referenced = set(catalog['lookups'].get('photo', []))

    orphans = [f for f in PHOTOS.glob('*.webp') if f.name not in referenced]
    freed = sum(f.stat().st_size for f in orphans)

    for f in orphans:
        f.unlink()

    remaining = list(PHOTOS.glob('*.webp'))
    print(f'referenced by the catalog : {len(referenced)}')
    print(f'orphans deleted           : {len(orphans)}  ({freed / 1e6:.1f} MB)')
    print(f'files remaining           : {len(remaining)}'
          f'  ({sum(f.stat().st_size for f in remaining) / 1e6:.1f} MB)')

    missing = sorted(referenced - {f.name for f in remaining})
    if missing:
        print(f'WARNING: {len(missing)} referenced photos are not on disk; '
              'run tools/fetch_photos.py')
        for name in missing[:5]:
            print(f'   {name}')


if __name__ == '__main__':
    main()
