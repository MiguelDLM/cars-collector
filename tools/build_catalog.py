#!/usr/bin/env python3
"""Stage 4: emit the optimised catalog the app ships.

Three changes drive the size reduction:

  * User state leaves the asset. `isCollected`, `isWishlisted`, `condition`
    and `notes` took 9.3% of the old file and had exactly ONE distinct value
    each -- they are per-user data that belongs in the device database, not in
    a read-only bundled asset.
  * Repeated strings are interned. `movieAppearance` had 13 distinct values
    across 4,157 records, `collectionType` 4, `rarity` 3, `castingName` 1,097.
    These become lookup tables addressed by integer.
  * The catalog splits by access pattern. The grid and search need only a few
    fields per release, so those ship in `catalog.json`; the long descriptions
    and packaging codes that only the detail sheet reads ship separately in
    `details.json` and are fetched on demand.
"""
import json, collections, shutil
from pathlib import Path

from derive_tiers import derive

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / 'assets' / 'data'

# Dropped: per-user state (belongs in the device DB) and derivable/dead fields.
USER_STATE = {'isCollected', 'isWishlisted', 'condition', 'notes'}


class Pool:
    """Interns repeated strings into an index-addressed table."""

    def __init__(self):
        self.items, self.index = [], {}

    def id(self, value):
        value = (value or '').strip()
        if not value:
            return -1
        if value not in self.index:
            self.index[value] = len(self.items)
            self.items.append(value)
        return self.index[value]


def main():
    # Stage 1b applies the corrections pushed from the app's developer tools
    # and writes its own file rather than editing stage 1's, so a second run
    # cannot apply the same merge twice. Prefer it when it exists.
    stage1 = ROOT / 'tools' / 'stage1b_clean.json'
    if not stage1.exists():
        stage1 = ROOT / 'tools' / 'stage1_clean.json'
    print(f'reading {stage1.name}')
    releases = json.loads(stage1.read_text())

    # Corrections made in the app and brought back by import_contribution.py:
    # cars the scrape never had, and photographs somebody verified against the
    # physical toy. Both are merged before any grouping happens, so a
    # contributed car reaches the collector levels like every other record.
    contributed = {'releases': [], 'photos': {}}
    contributed_path = ROOT / 'tools' / 'source' / 'contributed.json'
    if contributed_path.exists():
        contributed = json.loads(contributed_path.read_text())
        known = {r['id'] for r in releases}
        releases += [r for r in contributed['releases'] if r['id'] not in known]
    photos = json.loads((ROOT / 'tools' / 'stage2_photos.json').read_text())
    files = json.loads((ROOT / 'tools' / 'stage3_photo_files.json').read_text())
    web_path = ROOT / 'tools' / 'stage3b_web_photos.json'
    web = json.loads(web_path.read_text()) if web_path.exists() else {'found': {}}

    name_to_file = files['mapping']
    assigned = photos['assigned']

    # Web-sourced photos are opt-in. Image search for these products returns
    # retail listings, and a retail listing photographs the package -- an audit
    # of all 133 found mostly carded blisters, multi-packs and playsets rather
    # than the loose toy. Showing a release with no photo is better than showing
    # it with the wrong one, so only filenames a human approved in
    # verified_web_photos.txt are used.
    approved = set()
    allowlist = ROOT / 'tools' / 'verified_web_photos.txt'
    if allowlist.exists():
        approved = {line.strip() for line in allowlist.read_text().splitlines()
                    if line.strip() and not line.startswith('#')}
    web_files = {rid: info['file'] for rid, info in web['found'].items()
                 if info['file'] in approved}
    skipped_web = len(web['found']) - len(web_files)

    # Approved photos are copied out of the staging folder into the bundle.
    staging = ROOT / 'tools' / 'review'
    photos_dir = ROOT / 'assets' / 'photos'
    for filename in set(web_files.values()):
        source = staging / filename
        if source.exists():
            photos_dir.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, photos_dir / filename)

    # Grouping keys for the three collector levels. See derive_tiers.py.
    characters, variants, character_names = derive(releases)
    char_index = {name: i for i, name in enumerate(character_names)}
    variant_index = {}
    for key in variants.values():
        variant_index.setdefault(key, len(variant_index))

    movies, collections_, rarities, castings, photo_pool = (
        Pool(), Pool(), Pool(), Pool(), Pool())

    index_rows, detail_rows = [], {}
    with_photo = 0
    for r in releases:
        rid = r['id']
        photo_name = assigned.get(rid, {}).get('name')
        photo_file = name_to_file.get(photo_name) if photo_name else None
        if photo_file is None:
            photo_file = web_files.get(rid)
        # A contributed photo outranks both. The wiki match is a name
        # comparison and the web fallback is a search heuristic; a contributed
        # one is a person who held the toy and looked at it.
        photo_file = contributed['photos'].get(rid, photo_file)
        if photo_file:
            with_photo += 1

        casting = r.get('castingName', '')
        index_rows.append({
            'i': rid,
            'n': r['nameEn'],
            's': r['nameEs'] if r['nameEs'] != r['nameEn'] else None,
            'y': r['releaseYear'],
            'c': r.get('code') or None,
            't': collections_.id(r['collectionType']),
            'm': movies.id(r['movieAppearance']),
            'r': rarities.id(r['rarity']),
            'p': photo_pool.id(photo_file) if photo_file else -1,
            'k': castings.id(casting),
            'b': r.get('blindBagCode') or None,
            'ch': char_index[characters[rid]],
            'vr': variant_index[variants[rid]],
        })
        detail_rows[rid] = {
            'de': r.get('descriptionEn') or None,
            'ds': r.get('descriptionEs') or None,
            'sn': r.get('seriesNumber') or None,
            'rd': r.get('releaseDate') or None,
            'pk': r.get('packagingCode') or None,
            'st': r.get('stampCode') or None,
            'ci': r.get('castingId') or None,
        }

    # Strip nulls so they cost nothing on the wire.
    index_rows = [{k: v for k, v in row.items() if v is not None} for row in index_rows]
    detail_rows = {k: {kk: vv for kk, vv in v.items() if vv is not None}
                   for k, v in detail_rows.items()}

    catalog = {
        'schemaVersion': 2,
        'lookups': {
            'collectionType': collections_.items,
            'movie': movies.items,
            'rarity': rarities.items,
            'casting': castings.items,
            'photo': photo_pool.items,
            'character': character_names,
        },
        'releases': index_rows,
    }

    DATA.mkdir(parents=True, exist_ok=True)
    cat_path = DATA / 'catalog.json'
    det_path = DATA / 'details.json'
    cat_path.write_text(json.dumps(catalog, ensure_ascii=False, separators=(',', ':')))
    det_path.write_text(json.dumps(detail_rows, ensure_ascii=False, separators=(',', ':')))

    old = (ROOT / 'tools' / 'source' / 'cars_database_raw.json').stat().st_size
    new_i, new_d = cat_path.stat().st_size, det_path.stat().st_size
    from_web = sum(1 for r in releases if r['id'] in web_files
                   and not name_to_file.get(assigned.get(r['id'], {}).get('name')))
    print(f'releases            : {len(index_rows)}  (was 4157)')
    print(f'  nivel Pro          : {len(index_rows)} tarjetas')
    print(f'  nivel Entusiasta   : {len(variant_index)} tarjetas')
    print(f'  nivel Principiante : {len(character_names)} tarjetas')
    print(f'with a toy photo    : {with_photo}  ({with_photo/len(index_rows)*100:.1f}%)')
    print(f'  from the die-cast wiki (verified) : {with_photo - from_web}')
    print(f'  from web search (approved by hand): {from_web}')
    print(f'  web photos held back for review   : {skipped_web}'
          '  (see tools/verified_web_photos.txt)')
    print(f'distinct photos     : {len(photo_pool.items)}  (was 121 shared images)')
    print()
    print(f'old cars_database.json : {old/1024:8.1f} KB')
    print(f'new catalog.json       : {new_i/1024:8.1f} KB   <- loaded at startup')
    print(f'new details.json       : {new_d/1024:8.1f} KB   <- loaded on demand')
    print(f'startup payload cut    : {(1-new_i/old)*100:.1f}%')


if __name__ == '__main__':
    main()
