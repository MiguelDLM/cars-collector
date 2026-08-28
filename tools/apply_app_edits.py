#!/usr/bin/env python3
"""Stage 1b: fold the app's catalog corrections back into the pipeline.

The app is an editing surface for the catalog, not only a reader of it. A
maintainer holding the physical toy can see three things the scrape cannot:
that a field is wrong, that a record describes a product nobody can find, and
that two rows are the same object entered twice. All three are corrected in the
developer tools and pushed here as `tools/source/app_edits.json`.

This applies them:

    stage1_clean.json  +  source/app_edits.json  ->  stage1b_clean.json

`build_catalog.py` prefers `stage1b_clean.json` when it exists, so the whole
step is optional and re-running it is safe -- it always rebuilds from stage 1
rather than from its own previous output, which is what keeps a second run from
applying the same merge twice.

Every edit in the file carries both the value the app replaced (`was`) and the
new one (`now`). If `was` no longer matches, the record was already fixed
upstream and the correction is skipped with a warning rather than silently
overwriting a newer value with an older one.

Cars added in the app and photographs supplied with them are staged into
`source/contributed.json`, the same file `import_contribution.py` writes, so
both routes into the catalog end up in one place.

    python3 tools/apply_app_edits.py
"""
import io
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EDITS = ROOT / 'tools' / 'source' / 'app_edits.json'
PHOTO_DIR = ROOT / 'tools' / 'source' / 'app_photos'
STAGE1 = ROOT / 'tools' / 'stage1_clean.json'
STAGE1B = ROOT / 'tools' / 'stage1b_clean.json'
AUDIT = ROOT / 'tools' / 'stage1b_app_edits.json'
STAGED = ROOT / 'tools' / 'source' / 'contributed.json'
PHOTOS = ROOT / 'assets' / 'photos'

MAX_W, MAX_H, QUALITY = 640, 480, 80

# The app names fields as the Dart model does; stage 1 keeps the scrape's
# names. Two vocabularies for one thing is a bug waiting to happen, so the
# translation lives here, in one table, rather than in scattered .get() calls.
FIELDS = {
    'nameEn': 'nameEn',
    'nameEs': 'nameEs',
    'year': 'releaseYear',
    'code': 'code',
    'collectionType': 'collectionType',
    'movie': 'movieAppearance',
    'rarity': 'rarity',
    'castingName': 'castingName',
    'blindBagCode': 'blindBagCode',
}


def slugify(text):
    return re.sub(r'[^a-z0-9]+', '_', text.lower()).strip('_')[:60]


def load_edits():
    if not EDITS.exists():
        return None
    data = json.loads(EDITS.read_text())
    if data.get('format') != 'cars-collector-edits':
        raise SystemExit(f"{EDITS.name}: unexpected format "
                         f"{data.get('format')!r}")
    return data


def apply_fields(record, edit, report):
    """Applies one record's corrections, refusing to overwrite a newer value."""
    was = edit.get('was', {})
    now = edit.get('now', {})
    applied = []
    for app_key, value in now.items():
        key = FIELDS.get(app_key)
        if key is None:
            report['unknownFields'].append(
                {'id': edit['id'], 'field': app_key})
            continue
        # An absent `was` means the app could not name the shipped value, which
        # only happens for a record it did not have. Nothing to compare, so the
        # correction is trusted.
        if app_key in was and was[app_key] != value and record.get(key, '') != was[app_key]:
            report['stale'].append({
                'id': edit['id'],
                'field': app_key,
                'expected': was[app_key],
                'found': record.get(key, ''),
                'wouldSet': value,
            })
            continue
        record[key] = value
        applied.append(app_key)
    return applied


def stage_contribution(edits):
    """Files added cars and their photographs where build_catalog looks."""
    try:
        from PIL import Image
    except ImportError:
        Image = None

    staged = {'releases': {}, 'photos': {}}
    if STAGED.exists():
        raw = json.loads(STAGED.read_text())
        staged['releases'] = {r['id']: r for r in raw.get('releases', [])}
        staged['photos'] = dict(raw.get('photos', {}))

    added = 0
    for car in edits.get('added', []):
        name = (car.get('n') or '').strip()
        if not name:
            continue
        staged['releases'][car['i']] = {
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
        added += 1

    photos = 0
    missing = []
    for entry in edits.get('photos', []):
        rid = entry['releaseId']
        # The manifest records the repository path the push wrote to; only the
        # basename is meaningful once the file is on disk here.
        source = PHOTO_DIR / Path(entry['file']).name
        if not source.exists():
            missing.append(entry['file'])
            continue
        if Image is None:
            raise SystemExit('Pillow is required to convert contributed '
                             'photos: pip install pillow')
        target = f'contrib_{slugify(rid)}.webp'
        im = Image.open(io.BytesIO(source.read_bytes()))
        if im.mode in ('RGBA', 'LA', 'P'):
            im = im.convert('RGBA')
            bg = Image.new('RGB', im.size, (255, 255, 255))
            bg.paste(im, mask=im.split()[-1])
            im = bg
        else:
            im = im.convert('RGB')
        im.thumbnail((MAX_W, MAX_H), Image.LANCZOS)
        PHOTOS.mkdir(parents=True, exist_ok=True)
        im.save(PHOTOS / target, 'WEBP', quality=QUALITY, method=6)
        staged['photos'][rid] = target
        photos += 1

    if added or photos:
        STAGED.parent.mkdir(parents=True, exist_ok=True)
        STAGED.write_text(json.dumps({
            'releases': sorted(staged['releases'].values(),
                               key=lambda r: r['id']),
            'photos': dict(sorted(staged['photos'].items())),
        }, ensure_ascii=False, indent=1))
    return added, photos, missing


def main():
    edits = load_edits()
    if edits is None:
        print(f'no {EDITS.relative_to(ROOT)} -- nothing to apply')
        # Removing a stale stage1b would silently revert corrections that are
        # still wanted, so it is left alone and simply reported.
        if STAGE1B.exists():
            print(f'note: {STAGE1B.name} still exists from a previous run')
        return 0

    releases = json.loads(STAGE1.read_text())
    by_id = {r['id']: r for r in releases}
    report = {
        'source': str(EDITS.relative_to(ROOT)),
        'exportedAt': edits.get('exportedAt'),
        'appVersion': edits.get('appVersion'),
        'edited': [],
        'deleted': [],
        'merged': [],
        'stale': [],
        'unknownFields': [],
        'missing': [],
    }

    for edit in edits.get('edits', []):
        record = by_id.get(edit['id'])
        if record is None:
            report['missing'].append({'id': edit['id'], 'why': 'edit'})
            continue
        applied = apply_fields(record, edit, report)
        if applied:
            report['edited'].append({'id': edit['id'], 'fields': applied})

    drop = set()
    for entry in edits.get('deleted', []):
        if entry['id'] not in by_id:
            report['missing'].append({'id': entry['id'], 'why': 'delete'})
            continue
        drop.add(entry['id'])
        report['deleted'].append(entry)

    for merge in edits.get('merges', []):
        keeper = merge['keep']['id']
        if keeper not in by_id:
            # Dropping the losers anyway would destroy the product entirely,
            # so the whole merge is refused and reported instead.
            report['missing'].append({'id': keeper, 'why': 'merge keeper'})
            continue
        losers = [d['id'] for d in merge['drop'] if d['id'] in by_id]
        drop.update(losers)
        report['merged'].append({'keep': keeper, 'drop': losers})

    kept = [r for r in releases if r['id'] not in drop]
    STAGE1B.write_text(json.dumps(kept, ensure_ascii=False))
    AUDIT.write_text(json.dumps(report, ensure_ascii=False, indent=1))

    added, photos, missing_photos = stage_contribution(edits)
    report['missing'] += [{'file': f, 'why': 'photo'} for f in missing_photos]
    AUDIT.write_text(json.dumps(report, ensure_ascii=False, indent=1))

    print(f"from app {edits.get('appVersion')} "
          f"exported {(edits.get('exportedAt') or '')[:16]}")
    print(f"edited   {len(report['edited'])} records")
    print(f"deleted  {len(report['deleted'])}")
    print(f"merged   {sum(len(m['drop']) for m in report['merged'])} "
          f"into {len(report['merged'])}")
    print(f"added    {added} cars, {photos} photos")
    print(f"\n{len(releases)} -> {len(kept)} records "
          f"-> {STAGE1B.relative_to(ROOT)}")
    if report['stale']:
        print(f"\n{len(report['stale'])} corrections SKIPPED: the catalog no "
              "longer holds the value the app replaced.")
        for s in report['stale'][:5]:
            print(f"  {s['id']}.{s['field']}: expected {s['expected']!r}, "
                  f"found {s['found']!r}")
        print('These were probably fixed upstream already. Full list in '
              f'{AUDIT.name}.')
    if report['missing']:
        print(f"\n{len(report['missing'])} corrections referenced records or "
              f"files the pipeline does not have. See {AUDIT.name}.")
    print('\nnext: python3 tools/build_catalog.py')
    return 0


if __name__ == '__main__':
    sys.exit(main())
