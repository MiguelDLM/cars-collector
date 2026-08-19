#!/usr/bin/env python3
"""Build a visual review page for photos that were NOT auto-verified.

Two groups land here:
  * ambiguous wiki matches -- the filename contained extra identity tokens, so
    assigning it automatically risked the wrong-character bug the old catalog
    had; and
  * web-sourced photos, which have no naming convention backing them at all.

Open the generated page, and anything that looks wrong can be rejected before
it ever reaches the app.
"""
import json, html
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def main():
    photos = json.loads((ROOT / 'tools' / 'stage2_photos.json').read_text())
    web_path = ROOT / 'tools' / 'stage3b_web_photos.json'
    web = json.loads(web_path.read_text()) if web_path.exists() else {'found': {}}
    releases = {r['id']: r
                for r in json.loads((ROOT / 'tools' / 'stage1_clean.json').read_text())}

    cards = []
    for rid, info in web['found'].items():
        rec = releases.get(rid)
        if not rec:
            continue
        cards.append((
            rec['nameEn'], rec['collectionType'],
            f"../assets/photos/{info['file']}",
            info.get('source', ''), 'web'))

    for rid, cands in photos['review'].items():
        rec = releases.get(rid)
        if not rec:
            continue
        cards.append((
            rec['nameEn'], rec['collectionType'],
            cands[0]['url'], cands[0]['name'], 'wiki-ambiguous'))

    body = '\n'.join(
        f'''<figure class="{kind}">
  <img loading="lazy" src="{html.escape(src)}" alt="">
  <figcaption>
    <b>{html.escape(name)}</b>
    <span>{html.escape(coll)}</span>
    <small>{html.escape(str(note))[:90]}</small>
  </figcaption>
</figure>''' for name, coll, src, note, kind in cards)

    page = f'''<!DOCTYPE html><html lang="es"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Revisión de fotos</title><style>
body{{background:#16171B;color:#fff;font:15px system-ui,sans-serif;margin:0;padding:20px}}
h1{{font-size:20px}} p{{color:#aaa;font-size:13px;max-width:70ch;line-height:1.5}}
.grid{{display:grid;gap:14px;grid-template-columns:repeat(auto-fill,minmax(190px,1fr));margin-top:20px}}
figure{{margin:0;background:#2A2D35;border-radius:14px;overflow:hidden;border-top:3px solid #FFC107}}
figure.web{{border-top-color:#AB47BC}}
img{{width:100%;height:150px;object-fit:contain;background:rgba(255,255,255,.04)}}
figcaption{{padding:9px 11px 12px;font-size:12px}}
figcaption b{{display:block;line-height:1.25}}
figcaption span{{color:#888;font-size:11px}}
figcaption small{{display:block;color:#666;font-size:10px;margin-top:4px;word-break:break-all}}
.key{{display:flex;gap:18px;font-size:12px;margin-top:14px;color:#aaa}}
.key i{{display:inline-block;width:11px;height:11px;border-radius:3px;margin-right:5px}}
</style></head><body>
<h1>Fotos por revisar &middot; {len(cards)}</h1>
<p>Estas son las únicas fotos que <b>no</b> se verificaron automáticamente. Las demás
({len(photos['assigned'])} lanzamientos) coinciden exactamente con el nombre del archivo
en la wiki de die-casts, así que no requieren revisión.</p>
<div class="key">
  <span><i style="background:#FFC107"></i>Wiki, coincidencia ambigua</span>
  <span><i style="background:#AB47BC"></i>Búsqueda web, sin verificar</span>
</div>
<div class="grid">{body}</div>
</body></html>'''

    out = ROOT / 'tools' / 'review_photos.html'
    out.write_text(page, encoding='utf-8')
    print(f'wrote {out.relative_to(ROOT)} with {len(cards)} photos to review')


if __name__ == '__main__':
    main()
