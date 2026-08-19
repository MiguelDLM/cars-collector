#!/usr/bin/env python3
"""Stage 0: snapshot the die-cast wiki's image listing.

Writes `tools/wiki_image_index.json`, the input `match_photos.py` searches for
toy photographs. It is a ~14 MB listing of every file on the wiki, so it is not
kept in version control -- run this once after cloning, and again whenever you
want to pick up newly uploaded photos.
"""
import json, urllib.request, urllib.parse, time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
API = 'https://dpcarswiki.com/api.php'
UA = {'User-Agent': 'DisneyCarsDiecastCollector/1.0 (personal collection catalog)'}


def query(**params):
    """One API page, retried with backoff.

    The crawl is ~75 sequential requests and the wiki intermittently answers a
    500. Without this, one blip at image 25,000 threw away the whole run and
    wrote nothing -- which is exactly what a fresh clone hits.
    """
    params.setdefault('format', 'json')
    params.setdefault('action', 'query')
    url = API + '?' + urllib.parse.urlencode(params)
    for attempt in range(6):
        try:
            req = urllib.request.Request(url, headers=UA)
            return json.load(urllib.request.urlopen(req, timeout=60))
        except Exception as exc:
            if attempt == 5:
                raise
            wait = 2 ** attempt
            print(f'  retry in {wait}s ({exc})', flush=True)
            time.sleep(wait)


def main():
    images, cont = [], {}
    while True:
        data = query(list='allimages', ailimit=500,
                     aiprop='url|size|dimensions', **cont)
        images.extend(data['query']['allimages'])
        if 'continue' not in data:
            break
        cont = {'aicontinue': data['continue']['aicontinue']}
        if len(images) % 5000 < 500:
            print(f'  ...{len(images)}', flush=True)
        time.sleep(0.1)

    out = ROOT / 'tools' / 'wiki_image_index.json'
    out.write_text(json.dumps(images, ensure_ascii=False))
    print(f'wrote {out.relative_to(ROOT)} with {len(images)} images '
          f'({out.stat().st_size / 1e6:.1f} MB)')


if __name__ == '__main__':
    main()
