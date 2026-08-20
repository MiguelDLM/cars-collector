#!/usr/bin/env python3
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
import json, re, collections
from pathlib import Path

from derive_tiers import derive

ROOT = Path(__file__).resolve().parent.parent
# The pre-rebuild scrape, kept in-repo so the pipeline is reproducible from a
# fresh clone. Never edited by hand; it is the input, not a working file.
RAW = ROOT / 'tools' / 'source' / 'cars_database_raw.json'

# A genuine Mattel item code. Two families are in use: the current
# letters-then-digits form (DXV29, HHD30, GCB96-JA11) and the older
# single-letter form (V2803, L4152, Y0515).
REAL_CODE = re.compile(r'^[A-Z]{1,4}\d{2,5}([-/][A-Z0-9]+)?$')
# Codes the scrapers emitted when they failed to find a real one.
JUNK_CODE = re.compile(r'^(MAT|M|N/?A|TBD|UNKNOWN|)$', re.I)
# Codes a scraper invented by gluing a prefix to the character name
# ("HMD-MCQUEEN", "CKD-FLO"). A real Mattel item code never spells out who the
# car is, so these are always fabrications standing in for a missing SKU.
FABRICATED_CODE = re.compile(r'^[A-Z]{2,4}-[A-Z]{3,}(-[A-Z]{2,})*$')


def code_quality(code):
    code = (code or '').strip().upper()
    if REAL_CODE.match(code):
        return 2                      # real Mattel code
    if JUNK_CODE.match(code) or FABRICATED_CODE.match(code):
        return 0                      # scraper failure or invention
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


# Parenthetical labels that name the product line rather than the toy. The line
# is already part of the duplicate key, so leaving these in makes "Lightning
# McQueen (Mainline 1:55)" look different from "Lightning McQueen (Classic
# Rust-eze #95)" when they are the same item under one code.
LINE_LABEL = re.compile(
    r'\(\s*(mainline\s*1:55|mini\s*racers?|color\s*changers?|glow\s*racers?|'
    r'1:55(\s*die-?cast)?|die-?cast)\s*\)', re.I)

NAME_STOP = {'the', 'of', 'with', 'and', 'a', 'an', 'de', 'la', 'el', 'con', 'y'}


def name_tokens(name):
    name = LINE_LABEL.sub(' ', name)
    return {t for t in re.findall(r'[a-z0-9]+', name.lower())
            if t not in NAME_STOP}


def same_product(a, b):
    """True when one name says everything the other does, and possibly more.

    Two records under one Mattel code are usually the same toy recorded twice by
    different scrapers. They are NOT the same when the code belongs to a set:
    Uncle Topolino's Band ships banjo, tuba, drum and accordion figures under
    Y0515, and those token sets do not nest.
    """
    ta, tb = name_tokens(a['nameEn']), name_tokens(b['nameEn'])
    return ta <= tb or tb <= ta


def drop_fabricated_duplicates(records, characters):
    """Drop invented-code records that shadow a real one.

    The "_auto" scrapers emitted a record per character per line with a made-up
    code ("HMD-MCQUEEN"), duplicating the genuine release that carries the real
    SKU ("HMD75-GLW"). Where no real sibling exists the record is the only
    evidence of that release, so it is kept and only its code is cleared.
    """
    by_slot = collections.defaultdict(list)
    for r in records:
        by_slot[(characters[r['id']], r['releaseYear'],
                 r['collectionType'])].append(r)

    kept, dropped = [], []
    for r in records:
        code = (r.get('code') or '').strip().upper()
        if not FABRICATED_CODE.match(code):
            kept.append(r)
            continue
        siblings = by_slot[(characters[r['id']], r['releaseYear'],
                            r['collectionType'])]
        shadowed = any(
            o is not r
            and REAL_CODE.match((o.get('code') or '').strip().upper())
            and same_product(r, o)
            for o in siblings)
        (dropped if shadowed else kept).append(r)
    return kept, dropped


# Sub-line names that only ever appear on records the "_auto" scrapers emitted.
# Mattel has no 1:55 "Lights & Sounds" die-cast line: the four records carrying
# a code spell it "HDX25-LGT".."HDX28-LGT" with stamps "LGT01".."LGT04", a
# perfect sequence that no real assortment produces, and the die-cast wiki has
# no page, no image and no hit for any of those codes.
INVENTED_SUBLINE = re.compile(
    r'lights?\s*(&|and)?\s*sounds?|luces y sonido', re.I)


def drop_invented_records(records):
    """Drop records a scraper generated rather than observed.

    The "_auto" scripts emitted a cartesian product of character x sub-line and
    invented the details to fill it: "(Color Changers Shift)", "(Glow Racers
    Neon)" and "(Lights & Sounds LED)" for the same character, all dated 2023,
    all without a Mattel code. A record with that provenance and no real code
    is not evidence that the product exists.
    """
    kept, dropped = [], []
    for r in records:
        generated = r['id'].endswith('_auto')
        no_code = code_quality(r.get('code', '')) < 2
        # The Lights & Sounds records go regardless of what their code looks
        # like: the four that carry one are HDX25-LGT..HDX28-LGT with stamps
        # LGT01..LGT04, and the wiki returns nothing for any of them.
        invented_line = bool(INVENTED_SUBLINE.search(r['nameEn']))
        if (generated and no_code) or invented_line:
            dropped.append(r)
        else:
            kept.append(r)
    return kept, dropped


# One product line, written three ways in a single name: "Rayo McQueen Neón
# (Glow Racers Brilla en Oscuridad)" stacks the English line name, the Spanish
# translation and the marketing word for the same thing, which reads as three
# separate lines. The collection field already says which line a release is in,
# so the name only needs to carry what makes this release different from its
# siblings.
LINE_NOISE = re.compile(
    r'\b('
    r'glow\s*racers?|glow[\s-]*in[\s-]*the[\s-]*dark|'
    r'brilla\s+en\s+(la\s+)?oscuridad|ne[oó]n|'
    r'color\s*changers?|cambia\s+de\s+color|'
    r'mini\s*racers?|mainline|1:55|die-?cast'
    r')\b', re.I)


def tidy_line_name(name):
    """Remove the product-line words the collection field already carries."""
    def clean_group(match):
        inner = LINE_NOISE.sub(' ', match.group(1))
        inner = re.sub(r'\s{2,}', ' ', inner).strip(' -,/')
        return f' ({inner})' if inner else ''

    out = re.sub(r'\s*\(([^()]*)\)', clean_group, name)
    # A line word left dangling outside the brackets, e.g. "Flo Neón Brilla...".
    out = LINE_NOISE.sub(' ', out)
    out = re.sub(r'\s{2,}', ' ', out).strip(' -,')
    return out or name


def tidy_names(records):
    """Apply tidy_line_name to both languages, keeping names non-empty."""
    changed = 0
    for r in records:
        for field in ('nameEn', 'nameEs'):
            original = r.get(field) or ''
            tidied = tidy_line_name(original)
            if tidied and tidied != original:
                r[field] = tidied
                changed += 1
    return changed


def merge_by_product_code(records):
    """Collapse records sharing character, year, line and a real Mattel code."""
    characters, _, _ = derive(records)

    buckets = collections.defaultdict(list)
    loose = []
    for r in records:
        code = (r.get('code') or '').strip().upper()
        if REAL_CODE.match(code):
            buckets[(characters[r['id']], r['releaseYear'],
                     r['collectionType'], code)].append(r)
        else:
            loose.append(r)

    kept, dropped = list(loose), []
    for group in buckets.values():
        if len(group) == 1:
            kept.extend(group)
            continue
        # Partition into clusters of mutually-compatible names so a set's
        # separate figures survive as separate records.
        clusters = []
        for r in group:
            for c in clusters:
                if all(same_product(r, other) for other in c):
                    c.append(r)
                    break
            else:
                clusters.append([r])
        for c in clusters:
            # Keep the most specific name; it carries the deco the other omits.
            c.sort(key=lambda r: (len(name_tokens(r['nameEn'])), richness(r)),
                   reverse=True)
            kept.append(c[0])
            dropped.extend(c[1:])
    return kept, dropped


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

    # Second pass: the same product recorded twice by different scrapers, which
    # the name-based pass above cannot see because the names differ
    # ("Cave Lightning McQueen" vs "Lightning McQueen (Cave Lightning
    # McQueen)"). A shared Mattel code with the same character, year and line is
    # what identifies them.
    kept, same_code = merge_by_product_code(kept)
    print(f'  records dropped sharing a Mattel code: {len(same_code)}')

    # Third pass: invented codes shadowing the genuine release.
    characters, _, _ = derive(kept)
    kept, fabricated = drop_fabricated_duplicates(kept, characters)
    print(f'  records dropped with invented codes   : {len(fabricated)}')

    # Fourth pass: records a scraper generated rather than observed.
    kept, invented = drop_invented_records(kept)
    print(f'  records dropped as scraper inventions : {len(invented)}')
    print(f'kept after all passes: {len(kept)}')

    still_junk = [r for r in kept if code_quality(r['code']) == 0]
    print(f'kept records still lacking a real Mattel code: {len(still_junk)}'
          '  (code blanked, record retained)')
    for r in still_junk:
        r['code'] = ''

    # The same inventions reached the packaging and stamp fields
    # ("CKD-CRUZ-PKG"). Showing a made-up SKU on a detail sheet is worse than
    # showing none, so clear those too. castingId is left alone: values like
    # CAST-MCQUEEN-C3 are this project's own mold identifiers, not Mattel codes.
    blanked = 0
    for r in kept:
        for field in ('packagingCode', 'stampCode'):
            value = (r.get(field) or '').strip().upper()
            if value and (FABRICATED_CODE.match(value)
                          or JUNK_CODE.match(value)):
                r[field] = ''
                blanked += 1
    print(f'invented packaging/stamp codes cleared: {blanked}')

    renamed = tidy_names(kept)
    print(f'names with the line spelled out redundantly tidied: {renamed}')

    out = ROOT / 'tools' / 'stage1_clean.json'
    out.write_text(json.dumps(kept, ensure_ascii=False))
    audit = ROOT / 'tools' / 'stage1_dropped.json'
    audit.write_text(json.dumps(
        {'dupes': dropped, 'future': future, 'same_code': same_code,
         'fabricated': fabricated, 'invented': invented},
        ensure_ascii=False))
    print(f'wrote {out.relative_to(ROOT)} and {audit.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
