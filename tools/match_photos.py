#!/usr/bin/env python3
"""Stage 2: match each release to a real die-cast TOY photograph.

Source of truth is dpcarswiki.com, which hosts ~2,900 photographs of the actual
Mattel castings, named by character + variant + factory. The previous catalog
used CGI movie renders instead, which is what made every card look like a
cartoon rather than the toy.

Matching rule (deliberately strict): a photo is auto-assigned only when the
filename's identity tokens EQUAL the release's name tokens. Any extra
meaningful token means the file depicts a different product -- "Brand New Mater
... plastic tow body" is not "Tow Mater" -- so it is routed to the review queue
instead of being assigned. Naive substring matching is exactly what produced
the wrong-character images in the old catalog.
"""
import json, re, collections
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Words describing the photograph rather than the product identity.
QUALIFIER = {
    'die', 'cast', 'diecast', 'dies', 'casts', 'main', 'stockshot', 'stock',
    'image', 'loose', 'v2', 'v3', 'v4', 'photo', 'front', 'back', 'side',
    'angle', 'closeup', 'close', 'up', 'china', 'thailand', 'vietnam',
    'indonesia', 'malaysia', 'mexico', 'usa', 'import', 'variant',
    'expression', 'version', 'ver', 'alt', 'alternate',
    'the', 'of', 'with', 'and', 'a', 'an',
}

# Files that are not a plain single-toy photograph: never auto-assign these.
DISQUALIFY = re.compile(
    r'prototype|\bbox\b|packaging|carded|blister|\bset\b|multi.?pack|\d+.?pack|'
    r'gift|case|carrier|render|lenticular|poster|logo|banner|advert|catalog|'
    r'checklist|scale|comparison|size|lineup|collection\b', re.I)

IS_DIECAST = re.compile(r'die[\s_-]?cast|diecast', re.I)

# Shorthand collectors use that the wiki spells out in full.
ALIAS_EXPAND = {'mcqueen': 'lightning', 'hornet': 'hudson', 'king': 'strip'}

# The catalog spells characters out ("Red the Fire Truck"); the wiki files them
# under the bare character name ("Red_diecast_main.png"). Reducing to the bare
# name is tried only after the fuller forms fail, so a genuine variant is never
# collapsed into the plain character by mistake.
CHARACTER_ALIAS = {
    'tow mater': 'Mater',
    'sally carrera': 'Sally',
    'red the fire truck': 'Red',
    'ivy the monster truck': 'Ivy',
    'stanley off-road': 'Stanley',
    'fabulous hudson hornet': 'Fabulous Hudson Hornet',
    'strip weathers aka \"the king\"': 'Strip Weathers',
}

# Descriptor tails that qualify a character rather than name a distinct toy.
DESCRIPTOR_TAIL = re.compile(
    r'\s+(the\s+(fire\s+truck|monster\s+truck|tow\s+truck|truck|car)'
    r'|carrera|off-?road)$', re.I)


def tokens(s):
    s = re.sub(r'\.(png|jpe?g|webp|gif|svg)$', '', s, flags=re.I)
    s = re.sub(r'[_\-()&/,.\'\"]+', ' ', s).lower()
    return re.findall(r'[a-z0-9]+', s)


def identity(s):
    t = {x for x in tokens(s)
         if x not in QUALIFIER and not x.isdigit() and len(x) > 1}
    for short, implied in ALIAS_EXPAND.items():
        if short in t:
            t.add(implied)
    return frozenset(t)


def photo_rank(img):
    """Lower is better: prefer clean official stock shots, then big images."""
    n = img['name'].lower()
    if re.search(r'\bmain\b', n):
        tier = 0
    elif 'stock' in n:
        tier = 1
    elif re.search(r'china|thailand|vietnam|indonesia|malaysia', n):
        tier = 3
    else:
        tier = 2
    return (tier, -(img.get('width') or 0))


def build_index():
    index_path = ROOT / 'tools' / 'wiki_image_index.json'
    if not index_path.exists():
        raise SystemExit(
            'missing tools/wiki_image_index.json -- run '
            '`python3 tools/fetch_wiki_index.py` first (it is too large to '
            'keep in version control)')
    imgs = json.loads(index_path.read_text())
    pool = [i for i in imgs
            if IS_DIECAST.search(i['name']) and not DISQUALIFY.search(i['name'])]
    idx = collections.defaultdict(list)
    for i in pool:
        idx[identity(i['name'])].append(i)
    for k in idx:
        idx[k].sort(key=photo_rank)
    return idx, pool


def release_keys(rec):
    """Identity keys to try, most specific first.

    Order matters: the fullest form is tried first so that a real variant
    ("Race Team Sarge with Headset") never falls through to the bare character
    ("Sarge"). Only when no fuller form matches do the reduced forms apply.
    """
    name = rec['nameEn']
    no_paren = re.sub(r'\(.*?\)', '', name).strip()

    candidates = [name, no_paren]
    # Bare-character fallbacks, least specific last.
    alias = CHARACTER_ALIAS.get(no_paren.lower())
    if alias:
        candidates.append(alias)
    trimmed = DESCRIPTOR_TAIL.sub('', no_paren).strip()
    if trimmed and trimmed != no_paren:
        candidates.append(trimmed)

    keys, seen = [], set()
    for candidate in candidates:
        k = identity(candidate)
        if k and k not in seen:
            seen.add(k)
            keys.append(k)
    return keys


def main():
    idx, pool = build_index()
    db = json.loads((ROOT / 'tools' / 'stage1_clean.json').read_text())
    print(f'single-toy photo pool: {len(pool)}   distinct identities: {len(idx)}')

    assigned, review, missing = {}, {}, []
    for r in db:
        hit = None
        for k in release_keys(r):
            if k in idx:
                hit = idx[k][0]
                break
        if hit:
            assigned[r['id']] = {'name': hit['name'], 'url': hit['url'],
                                 'w': hit.get('width'), 'h': hit.get('height')}
            continue
        keys = release_keys(r)
        cands = []
        if keys:
            rk = keys[0]
            cands = [imgs[0] for k, imgs in idx.items() if rk < k]
            cands.sort(key=photo_rank)
        if cands:
            review[r['id']] = [{'name': c['name'], 'url': c['url']} for c in cands[:4]]
        else:
            missing.append({'id': r['id'], 'nameEn': r['nameEn'],
                            'collectionType': r['collectionType']})

    n = len(db)
    print(f'auto-assigned (exact identity): {len(assigned):5d}  {len(assigned)/n*100:5.1f}%')
    print(f'review queue (ambiguous)      : {len(review):5d}  {len(review)/n*100:5.1f}%')
    print(f'no wiki photo (need web search): {len(missing):5d}  {len(missing)/n*100:5.1f}%')
    print(f'distinct photographs required : {len({a["name"] for a in assigned.values()})}')

    (ROOT / 'tools' / 'stage2_photos.json').write_text(json.dumps(
        {'assigned': assigned, 'review': review, 'missing': missing},
        ensure_ascii=False))
    print('wrote tools/stage2_photos.json')


if __name__ == '__main__':
    main()
