#!/usrr/bin/env python3
"""Stage 1: de-duplicate and clean the raw scraped catalog.

The raw database accumulated records from ~30 ad-hoc scrape scripts run
repeatedly, which produced two kinds of garbage:

  * exact re-inserts (ids differing only by a doubled underscore), and
  * fabricated "_auto" records whose Mattel codes were invented
    (e.g. "HMD-FLO") and which duplicate a real record that has the
    genuine code ("HMD78-GLW").

This stage keeps the best record per (name, year, collectionType) group and
drops the rest. Nothing is invented here; only redundancy is removed.
"""
import json, re, sys, collections
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# The pre-rebuild scrape, kept in-repo so the pipeline is reproducible from a
# fresh clone. Never edited by hand; it is the input, not a working file.
RAW = ROOT / 'tools' / 'source' / 'cars_database_raw.json'

# A genuine Mattel item/packaging code: 5 alphanumerics, optionally suffixed.
REAL_CODE = re.compile(r'^[A-Z]{2,4}\d{2,3}([-/][A-Z0-9]+)?$')
# Codes the scrapers emitted when they failed to find a real one.
JUNK_CODE = re.compile(r'^(MAT|M|N/?A|TBD|UNKNOWN|)$', re.I)


def code_quality(code):
    code = (code or '').strip().upper()
    if REAL_CODE.match(code):
        return 2                      # real Mattel code
    if JUNK_CODE.match(code):
        return 0                      # scraper failure
    return 1                          # something, but not Mattel-shaped


def richness(rec):
    """How much real information the record carries."""
    return sum(1 for k, v in rec.items()
               if isinstance(v, str) and v.strip() and not JUNK_CODE.match(v.strip()))


def score(rec):
    """Higher is better. Prefers real codes and penalises fabricated records."""
    fabricated = rec['id'].endswith('_auto') or '__' in rec['id']
    return (
        code_quality(rec['code']),
        0 if fabricated else 1,
        richness(rec),
        -len(rec['id']),
    )


def main():
    db = json.loads(RAW.read_text())
    print(f'raw records: {len(db)}')

    groups = collections.defaultdict(list)
    for r in db:
        key = (r['nameEn'].strip().lower(), r['releaseYear'], r['collectionType'])
        groups[key].append(r)

    kept, dropped = [], []
    for key, recs in groups.items():
        recs.sort(key=score, reverse=True)
        kept.append(recs[0])
        dropped.extend(recs[1:])

    # Records dated beyond the next model year are scraper artefacts.
    horizon = 2026
    future = [r for r in kept if r['releaseYear'] > horizon]
    kept = [r for r in kept if r['releaseYear'] <= horizon]

    print(f'  duplicate groups collapsed : {sum(1 for v in groups.values() if len(v) > 1)}')
    print(f'  records dropped as dupes   : {len(dropped)}')
    print(f'  records dropped as > {horizon}   : {len(future)}')
    print(f'kept: {len(kept)}')

    still_junk = [r for r in kept if code_quality(r['code']) == 0]
    print(f'kept records still lacking a real Mattel code: {len(still_junk)}'
          '  (code blanked, record retained)')
    for r in still_junk:
        r['code'] = ''

    out = ROOT / 'tools' / 'stage1_clean.json'
    out.write_text(json.dumps(kept, ensure_ascii=False))
    audit = ROOT / 'tools' / 'stage1_dropped.json'
    audit.write_text(json.dumps({'dupes': dropped, 'future': future}, ensure_ascii=False))
    print(f'wrote {out.relative_to(ROOT)} and {audit.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
