#!/usr/bin/env python3
"""Stage 3: download the matched toy photographs and encode them for mobile.

Encodes to WebP at a width suited to phone screens. The old asset folder held
38 MB for only 262 genuinely distinct images (145 KB average, many of them
multi-megapixel originals shown in a 160 px grid cell); this produces far more
images for less space.
"""
import json, re, sys, time, urllib.request, io, hashlib
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'photos'
UA = {'User-Agent': 'DisneyCarsDiecastCollector/1.0 (personal collection catalog)'}

MAX_W, MAX_H = 640, 480          # detail view on a phone, 2x a 320pt card
QUALITY = 80


def slug(name):
    s = re.sub(r'\.(png|jpe?g|webp|gif)$', '', name, flags=re.I)
    s = re.sub(r'[^A-Za-z0-9]+', '_', s).strip('_').lower()
    return re.sub(r'_(die_?cast|diecast)(_main|_stock_image|_stockshot)?$', '', s)[:70]


def fetch(url, tries=3):
    for attempt in range(tries):
        try:
            req = urllib.request.Request(url, headers=UA)
            return urllib.request.urlopen(req, timeout=90).read()
        except Exception as exc:
            if attempt == tries - 1:
                raise
            time.sleep(2 * (attempt + 1))


def flatten(im):
    """Wiki PNGs are transparent; composite onto white so WebP looks right."""
    if im.mode in ('RGBA', 'LA', 'P'):
        im = im.convert('RGBA')
        bg = Image.new('RGB', im.size, (255, 255, 255))
        bg.paste(im, mask=im.split()[-1])
        return bg
    return im.convert('RGB')


def main():
    data = json.loads((ROOT / 'tools' / 'stage2_photos.json').read_text())
    wanted = {}
    for rid, a in data['assigned'].items():
        wanted.setdefault(a['name'], a['url'])
    OUT.mkdir(parents=True, exist_ok=True)

    mapping, failed = {}, []
    total = len(wanted)
    for n, (name, url) in enumerate(sorted(wanted.items()), 1):
        target = f'{slug(name)}.webp'
        dest = OUT / target
        if dest.exists():
            mapping[name] = target
            continue
        try:
            raw = fetch(url)
            im = flatten(Image.open(io.BytesIO(raw)))
            im.thumbnail((MAX_W, MAX_H), Image.LANCZOS)
            im.save(dest, 'WEBP', quality=QUALITY, method=6)
            mapping[name] = target
        except Exception as exc:
            failed.append({'name': name, 'url': url, 'error': str(exc)})
        if n % 50 == 0 or n == total:
            done = len(mapping)
            mb = sum(f.stat().st_size for f in OUT.glob('*.webp')) / 1e6
            print(f'  {n}/{total}  ok={done} failed={len(failed)}  {mb:.1f} MB', flush=True)
        time.sleep(0.15)          # be polite to the wiki

    (ROOT / 'tools' / 'stage3_photo_files.json').write_text(
        json.dumps({'mapping': mapping, 'failed': failed}, ensure_ascii=False))
    mb = sum(f.stat().st_size for f in OUT.glob('*.webp')) / 1e6
    print(f'\ndownloaded {len(mapping)} photos, {len(failed)} failed, {mb:.1f} MB total')
    if failed:
        print('first failures:', [f["name"] for f in failed[:5]])


if __name__ == '__main__':
    main()
