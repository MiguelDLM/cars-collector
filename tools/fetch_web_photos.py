#!/usr/bin/env python3
"""Stage 3b: source photos for releases the wiki does not cover.

For the ~150 releases with no wiki die-cast photograph, this searches the open
web the way a collector would -- "<name> Mattel Disney Cars die-cast" -- and
prefers results from collector marketplaces and retail listings, which show the
physical toy rather than a movie still.

These results are NOT verified by a naming convention the way the wiki ones are,
so they land in tools/review/ and are shown by the app only once a human lists
them in verified_web_photos.txt.

Expect a low hit rate. Image search for these products returns retail listings,
and a retail listing photographs the package: an audit of 133 results found the
large majority were carded blisters, multi-packs, playsets or transporters
rather than the loose toy.
"""
import json, re, time, io, urllib.request, urllib.parse
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
# Web-sourced photos land in a staging folder, NOT in the app's asset bundle:
# they are unverified, and an unverified photo must not be shippable by
# accident. build_catalog.py copies across only the ones listed in
# verified_web_photos.txt.
OUT = ROOT / 'tools' / 'review'

BROWSER = {
    'User-Agent': 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 '
                  '(KHTML, like Gecko) Chrome/120.0 Safari/537.36'
}

# Sites that show the physical toy: collector marketplaces and retail listings.
PREFERRED = re.compile(
    r'worthpoint|picclick|ebayimg|amazon|media-amazon|mattel|walmart|target|'
    r'toywiz|entertainmentearth|bigbadtoystore|hobbydb|mercari|ecrater', re.I)
# Sites that mostly host movie stills and fan art.
AVOID = re.compile(r'fandom|wikia|pinterest|disney\.com|pixar|imdb|youtube', re.I)

MAX_W, MAX_H, QUALITY = 640, 480, 80


def slugify(text):
    return re.sub(r'[^a-z0-9]+', '_', text.lower()).strip('_')[:70]


def get_vqd(query):
    url = 'https://duckduckgo.com/?' + urllib.parse.urlencode(
        {'q': query, 'iax': 'images', 'ia': 'images'})
    html = urllib.request.urlopen(
        urllib.request.Request(url, headers=BROWSER), timeout=30
    ).read().decode('utf-8', 'ignore')
    m = re.search(r'vqd=[\'"]?([\d-]+)', html)
    return m.group(1) if m else None


def search_images(query):
    vqd = get_vqd(query)
    if not vqd:
        return []
    url = 'https://duckduckgo.com/i.js?' + urllib.parse.urlencode(
        {'l': 'us-en', 'o': 'json', 'q': query, 'vqd': vqd, 'f': ',,,', 'p': '1'})
    req = urllib.request.Request(
        url, headers={**BROWSER, 'Referer': 'https://duckduckgo.com/'})
    data = json.load(urllib.request.urlopen(req, timeout=30))
    return data.get('results', [])


def score(result):
    """Prefer marketplace listings, penalise fan-art hosts, prefer square-ish."""
    src = result.get('image', '')
    w, h = result.get('width', 0) or 1, result.get('height', 0) or 1
    s = 0
    if PREFERRED.search(src):
        s += 60
    if AVOID.search(src):
        s -= 80
    if 300 <= w <= 2400:
        s += 20
    ratio = max(w, h) / min(w, h)
    if ratio < 1.8:                      # product shots are roughly square
        s += 20
    return s


def flatten(im):
    if im.mode in ('RGBA', 'LA', 'P'):
        im = im.convert('RGBA')
        bg = Image.new('RGB', im.size, (255, 255, 255))
        bg.paste(im, mask=im.split()[-1])
        return bg
    return im.convert('RGB')


def main():
    photos = json.loads((ROOT / 'tools' / 'stage2_photos.json').read_text())
    missing = photos['missing']
    OUT.mkdir(parents=True, exist_ok=True)

    # The line has to reach both the query and the filename. Searching a plain
    # "Sheriff Mattel die-cast" for a Glow Racers gap returns the mainline car,
    # which is the wrong-line reuse this fallback exists to avoid; and without
    # the line in the filename two lines of one character overwrite each other.
    LINE_QUERY = {
        'Mini Racers': 'Mini Racers',
        'Glow Racers': 'Glow Racers glow in the dark',
        'Color Changers': 'Color Changers',
    }

    found, failed = {}, []
    for n, rec in enumerate(missing, 1):
        name = re.sub(r'\(.*?\)', '', rec['nameEn']).strip()
        line = rec.get('collectionType', '')
        query = ' '.join(filter(None, [
            name, LINE_QUERY.get(line, ''), 'Mattel Disney Pixar Cars die-cast']))
        target = f'web_{slugify(name)}_{slugify(line) or "mainline"}.webp'
        dest = OUT / target
        if dest.exists():
            found[rec['id']] = {'file': target, 'query': query,
                                'line': line, 'needsReview': True}
            continue
        try:
            results = sorted(search_images(query), key=score, reverse=True)
            saved = False
            for r in results[:5]:
                try:
                    raw = urllib.request.urlopen(
                        urllib.request.Request(r['image'], headers=BROWSER),
                        timeout=45).read()
                    im = flatten(Image.open(io.BytesIO(raw)))
                    if min(im.size) < 200:
                        continue
                    im.thumbnail((MAX_W, MAX_H), Image.LANCZOS)
                    im.save(dest, 'WEBP', quality=QUALITY, method=6)
                    found[rec['id']] = {
                        'file': target, 'query': query, 'line': line,
                        'source': r['image'], 'needsReview': True}
                    saved = True
                    break
                except Exception:
                    continue
            if not saved:
                failed.append({'id': rec['id'], 'name': name, 'query': query})
        except Exception as exc:
            failed.append({'id': rec['id'], 'name': name, 'error': str(exc)})
        if n % 20 == 0 or n == len(missing):
            print(f'  {n}/{len(missing)}  found={len(found)} failed={len(failed)}',
                  flush=True)
        time.sleep(1.2)                  # rate limit

    (ROOT / 'tools' / 'stage3b_web_photos.json').write_text(
        json.dumps({'found': found, 'failed': failed}, ensure_ascii=False))
    print(f'\nweb-sourced {len(found)} photos, {len(failed)} still without one')
    print('none of these reach the app until listed in '
          'tools/verified_web_photos.txt')
    print('review them with: python3 tools/build_review_sheet.py')


if __name__ == '__main__':
    main()
