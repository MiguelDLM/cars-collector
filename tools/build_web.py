#!/usr/bin/env python3
"""Stage 5: regenerate the web page from the same catalog and design language.

The old index.html was a desktop layout squeezed onto a phone: filters in a
permanent row, a top navigation bar, and the entire 4,157-record catalog parsed
and re-filtered on every keystroke. This emits a mobile-first page that reads
the same optimised catalog the app does.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

HTML = """<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#16171B">
<title>Cars Die-Cast Collector</title>
<style>
:root{
  --red:#D32F2F; --gold:#FFC107;
  --bg:#16171B; --raised:#212329; --card:#2A2D35;
  --text:#fff; --muted:rgba(255,255,255,.55); --faint:rgba(255,255,255,.08);
  --nav-h:64px;
}
*{box-sizing:border-box;margin:0;padding:0;-webkit-tap-highlight-color:transparent}
body{
  font:400 15px/1.4 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;
  background:var(--bg);color:var(--text);
  padding-bottom:calc(var(--nav-h) + env(safe-area-inset-bottom));
  overscroll-behavior-y:none;
}
header{
  position:sticky;top:0;z-index:20;background:var(--bg);
  padding:calc(env(safe-area-inset-top) + 10px) 12px 8px;
}
.searchrow{display:flex;gap:8px}
.searchrow input{
  flex:1;min-width:0;background:var(--raised);border:none;border-radius:14px;
  padding:14px 16px;color:var(--text);font-size:16px; /* 16px stops iOS zoom-on-focus */
}
.searchrow input:focus{outline:2px solid var(--red)}
.iconbtn{
  width:50px;height:50px;flex:0 0 50px;border:none;border-radius:14px;
  background:var(--raised);color:var(--text);font-size:19px;cursor:pointer;
}
.iconbtn.on{background:var(--red)}
.count{padding:6px 4px 0;font-size:12px;font-weight:600;color:var(--muted)}
main{padding:8px 12px 24px}
.grid{display:grid;gap:10px;grid-template-columns:repeat(auto-fill,minmax(150px,1fr))}
.card{
  background:var(--card);border-radius:16px;overflow:hidden;
  display:flex;flex-direction:column;cursor:pointer;
}
.shot{
  position:relative;aspect-ratio:1/.82;background:rgba(255,255,255,.03);
  display:flex;align-items:center;justify-content:center;
}
.shot img{width:100%;height:100%;object-fit:contain}
.nophoto{color:rgba(255,255,255,.18);font-size:26px}
.own{
  position:absolute;top:6px;right:6px;width:30px;height:30px;border-radius:50%;
  border:1.5px solid rgba(255,255,255,.38);background:rgba(0,0,0,.55);
  color:#fff;font-size:15px;line-height:1;cursor:pointer;
  display:flex;align-items:center;justify-content:center;
}
.own.yes{background:#2E7D32;border-color:#66BB6A}
.rarity{
  position:absolute;top:6px;left:6px;padding:3px 7px;border-radius:6px;
  font-size:9px;font-weight:800;letter-spacing:.4px;color:#000;
}
.meta{padding:8px 10px 10px;border-top:2.5px solid var(--red)}
.name{font-size:12.5px;font-weight:700;line-height:1.2;
  display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.sub{margin-top:4px;font-size:11px;color:var(--muted);
  white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.sub b{color:inherit}
nav{
  position:fixed;left:0;right:0;bottom:0;z-index:30;height:var(--nav-h);
  padding-bottom:env(safe-area-inset-bottom);
  background:var(--raised);display:flex;border-top:1px solid var(--faint);
}
nav button{
  flex:1;background:none;border:none;color:var(--muted);
  font-size:10.5px;font-weight:600;cursor:pointer;
  display:flex;flex-direction:column;align-items:center;justify-content:center;gap:3px;
}
nav button span{font-size:19px;line-height:1}
nav button.on{color:var(--red)}
.sheet{
  position:fixed;inset:0;z-index:40;background:rgba(0,0,0,.6);
  display:none;align-items:flex-end;
}
.sheet.open{display:flex}
.sheetbody{
  width:100%;max-height:88vh;overflow-y:auto;background:var(--raised);
  border-radius:22px 22px 0 0;padding:8px 20px calc(28px + env(safe-area-inset-bottom));
  animation:up .22s ease;
}
@keyframes up{from{transform:translateY(28px)}to{transform:none}}
.handle{width:36px;height:4px;border-radius:2px;background:rgba(255,255,255,.25);margin:6px auto 14px}
.sheet h2{font-size:20px;font-weight:800;margin-bottom:10px}
.label{font-size:11px;font-weight:800;letter-spacing:.9px;color:var(--muted);
  text-transform:uppercase;margin:18px 0 10px}
.chips{display:flex;flex-wrap:wrap;gap:8px}
.chip{
  padding:9px 13px;border-radius:20px;background:var(--card);border:none;
  color:var(--text);font-size:13px;font-weight:600;cursor:pointer;
}
.chip.on{background:var(--red)}
.primary{
  width:100%;margin-top:24px;padding:15px;border:none;border-radius:14px;
  background:var(--red);color:#fff;font-size:15px;font-weight:700;cursor:pointer;
}
.hero{width:100%;height:190px;object-fit:contain;background:rgba(255,255,255,.04);
  border-radius:18px;margin-bottom:16px}
.tags{display:flex;flex-wrap:wrap;gap:8px;margin:10px 0 18px}
.tag{padding:5px 10px;border-radius:8px;font-size:11.5px;font-weight:700;
  border:1px solid rgba(255,255,255,.3);background:rgba(255,255,255,.08)}
.spec{display:flex;padding:9px 0;border-bottom:1px solid var(--faint);font-size:13.5px}
.spec dt{width:112px;flex:0 0 112px;color:var(--muted);font-size:12.5px}
.spec dd{font-weight:600}
.actions{display:flex;gap:10px;margin-bottom:6px}
.actions button{
  flex:1;padding:15px;border:none;border-radius:12px;background:var(--card);
  color:#fff;font-size:14px;font-weight:700;cursor:pointer;
}
.actions button.yes{background:#2E7D32}
.actions .heart{flex:0 0 58px}
.actions .heart.yes{background:var(--red)}
.empty{text-align:center;padding:56px 24px;color:var(--muted)}
.empty div{font-size:46px;opacity:.3;margin-bottom:10px}
.warn{margin-top:12px;padding:9px 12px;border-radius:10px;font-size:11.5px;
  background:rgba(255,193,7,.12);color:var(--gold)}
.bar{height:9px;border-radius:6px;background:rgba(255,255,255,.08);overflow:hidden;margin:6px 0}
.bar i{display:block;height:100%;background:var(--gold)}
.statcard{background:var(--card);border-radius:16px;padding:18px;margin-bottom:12px}
.big{font-size:42px;font-weight:900;line-height:1}
</style>
</head>
<body>

<header id="head">
  <div class="searchrow">
    <input id="q" type="search" placeholder="Buscar personaje, código, año…" autocomplete="off">
    <button class="iconbtn" id="filterbtn" aria-label="Filtros">☰</button>
  </div>
  <div class="count" id="count"></div>
</header>

<main id="main"><div class="grid" id="grid"></div></main>

<nav>
  <button data-tab="catalog" class="on"><span>▦</span>Catálogo</button>
  <button data-tab="decoder"><span>⌘</span>Decoder</button>
  <button data-tab="mine"><span>★</span>Mi colección</button>
  <button data-tab="stats"><span>◔</span>Progreso</button>
</nav>

<div class="sheet" id="sheet"><div class="sheetbody" id="sheetbody"></div></div>

<script>
const S = {
  releases: [], lookups: null, details: null,
  owned: new Set(JSON.parse(localStorage.getItem('owned') || '[]')),
  wish:  new Set(JSON.parse(localStorage.getItem('wish')  || '[]')),
  tab: 'catalog', q: '', type: null, year: null, shown: 120,
};

const L = (t,i)=> (i==null||i<0||!S.lookups[t]||i>=S.lookups[t].length) ? '' : S.lookups[t][i];
const COLORS = {'Mini Racers':'#42A5F5','Color Changers':'#26A69A','Glow Racers':'#9CCC65'};
const accent = t => COLORS[t] || '#D32F2F';
const rarityColor = r => r==='Chase' ? '#FFC107' : r==='Exclusive' ? '#AB47BC' : null;
const esc = s => String(s??'').replace(/[&<>"']/g, c =>
  ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));

async function boot(){
  const cat = await (await fetch('assets/data/catalog.json')).json();
  S.lookups = cat.lookups;
  S.releases = cat.releases.map(r => {
    const name = r.n, nameEs = r.s || r.n;
    const type = L('collectionType', r.t);
    return {
      id:r.i, name, nameEs, year:r.y, code:r.c||'', type,
      movie:L('movie',r.m), rarity:L('rarity',r.r),
      casting:L('casting',r.k), blind:r.b||'',
      photo:(r.p!=null && r.p>=0) ? S.lookups.photo[r.p] : null,
      // Precomputed once; searching re-lowercased strings per keystroke was
      // the main source of input lag in the old page.
      key:[name,nameEs,r.c,r.b,L('casting',r.k),type,L('movie',r.m),r.y].join(' ').toLowerCase(),
    };
  });
  render();
}

function filtered(){
  const toks = S.q.toLowerCase().trim().split(/\\s+/).filter(Boolean);
  return S.releases.filter(r => {
    if (S.tab === 'mine' && !S.owned.has(r.id)) return false;
    if (S.type && r.type !== S.type) return false;
    if (S.year && r.year !== S.year) return false;
    return toks.every(t => r.key.includes(t));
  });
}

function card(r){
  const rc = rarityColor(r.rarity);
  const owned = S.owned.has(r.id);
  return `<div class="card" data-id="${r.id}">
    <div class="shot">
      ${r.photo ? `<img loading="lazy" decoding="async" src="assets/photos/${esc(r.photo)}" alt="${esc(r.name)}">`
                : `<div class="nophoto">▦</div>`}
      ${rc ? `<div class="rarity" style="background:${rc}">${esc(r.rarity.toUpperCase())}</div>`:''}
      <button class="own ${owned?'yes':''}" data-own="${r.id}">${owned?'✓':'+'}</button>
    </div>
    <div class="meta" style="border-top-color:${accent(r.type)}">
      <div class="name">${esc(r.nameEs)}</div>
      <div class="sub"><b style="color:${accent(r.type)}">${r.year}</b> ${esc(r.code)}</div>
    </div>
  </div>`;
}

function render(){
  const head = document.getElementById('head');
  const main = document.getElementById('main');
  head.style.display = (S.tab==='catalog'||S.tab==='mine') ? '' : 'none';

  if (S.tab === 'stats')   return renderStats(main);
  if (S.tab === 'decoder') return renderDecoder(main);

  const list = filtered();
  document.getElementById('count').textContent = `${list.length} de ${S.releases.length}`;
  const slice = list.slice(0, S.shown);
  main.innerHTML = list.length === 0
    ? `<div class="empty"><div>▦</div><b>Sin resultados</b><br>Prueba con otro nombre o quita algún filtro.</div>`
    : `<div class="grid">${slice.map(card).join('')}</div>` +
      (list.length > S.shown
        ? `<button class="primary" id="more">Ver más (${list.length - S.shown})</button>` : '');
}

function renderStats(main){
  const total = S.releases.length, owned = S.owned.size;
  const by = {}, ownBy = {};
  for (const r of S.releases){
    by[r.type] = (by[r.type]||0)+1;
    if (S.owned.has(r.id)) ownBy[r.type] = (ownBy[r.type]||0)+1;
  }
  main.innerHTML = `
    <div class="statcard" style="background:linear-gradient(135deg,#D32F2F,#7B1414);text-align:center">
      <div class="big">${owned}</div>
      <div style="font-size:13px;opacity:.85">de ${total} lanzamientos</div>
      <div class="bar"><i style="width:${total?owned/total*100:0}%"></i></div>
      <b style="font-size:13px">${total?(owned/total*100).toFixed(1):0}%</b>
    </div>
    <div class="statcard">
      <div class="label" style="margin-top:0">Por colección</div>
      ${Object.entries(by).map(([t,n]) => `
        <div style="margin-bottom:14px">
          <div style="display:flex;justify-content:space-between;font-size:13px;font-weight:600">
            <span>${esc(t)}</span><span style="color:var(--muted)">${ownBy[t]||0} / ${n}</span>
          </div>
          <div class="bar"><i style="width:${(ownBy[t]||0)/n*100}%;background:${accent(t)}"></i></div>
        </div>`).join('')}
    </div>`;
}

function renderDecoder(main){
  main.innerHTML = `
    <div class="statcard" style="background:linear-gradient(135deg,#E65100,#BF360C)">
      <b style="font-size:17px">¿Qué viene en la bolsa?</b>
      <p style="font-size:12.5px;opacity:.9;margin-top:4px;line-height:1.4">
        Escribe el código troquelado en la orilla de la bolsa, por ejemplo U45A/12.</p>
    </div>
    <input id="dq" placeholder="U45A/12" autocomplete="off"
      style="width:100%;background:var(--raised);border:none;border-radius:14px;padding:16px;
             color:#fff;font-size:22px;font-weight:800;letter-spacing:2.5px;text-align:center">
    <div id="dres" style="margin-top:14px"></div>`;
  const input = document.getElementById('dq');
  input.oninput = () => {
    const raw = input.value.trim().toUpperCase().replace(/[\\s_-]/g,'');
    const out = document.getElementById('dres');
    if (!raw){ out.innerHTML=''; return; }
    const hits = S.releases.filter(r =>
      r.blind && r.blind.toUpperCase().replace(/[\\s_-]/g,'').includes(raw));
    out.innerHTML = hits.length
      ? `<div class="grid">${hits.slice(0,30).map(card).join('')}</div>`
      : `<div class="empty"><div>?</div><b>Código no encontrado</b><br>Revisa el sello e inténtalo de nuevo.</div>`;
  };
}

function openSheet(html){
  document.getElementById('sheetbody').innerHTML = `<div class="handle"></div>${html}`;
  document.getElementById('sheet').classList.add('open');
}
function closeSheet(){ document.getElementById('sheet').classList.remove('open'); }

async function openDetail(id){
  const r = S.releases.find(x => x.id === id);
  if (!r) return;
  if (!S.details) S.details = await (await fetch('assets/data/details.json')).json();
  const d = S.details[id] || {};
  const owned = S.owned.has(id), wish = S.wish.has(id);
  const rows = [
    ['Código', r.code], ['Empaque', d.pk], ['Sello', d.st],
    ['Bolsa sorpresa', r.blind], ['Serie', d.sn], ['Lanzamiento', d.rd],
    ['Película', r.movie], ['Molde', r.casting],
  ].filter(([,v]) => v);
  openSheet(`
    ${r.photo ? `<img class="hero" src="assets/photos/${esc(r.photo)}" alt="${esc(r.name)}">` : ''}
    <h2>${esc(r.nameEs)}</h2>
    <div class="tags">
      <span class="tag" style="border-color:${accent(r.type)}">${esc(r.type)}</span>
      <span class="tag">${r.year}</span>
      ${r.rarity && r.rarity!=='Standard' ? `<span class="tag">${esc(r.rarity)}</span>`:''}
    </div>
    <div class="actions">
      <button class="${owned?'yes':''}" data-own="${id}">${owned?'✓ La tengo':'+ Marcar como mía'}</button>
      <button class="heart ${wish?'yes':''}" data-wish="${id}">${wish?'♥':'♡'}</button>
    </div>
    ${d.ds ? `<p style="margin:16px 0;font-size:14px;line-height:1.5;color:rgba(255,255,255,.75)">${esc(d.ds)}</p>`:''}
    <dl>${rows.map(([k,v]) => `<div class="spec"><dt>${k}</dt><dd>${esc(v)}</dd></div>`).join('')}</dl>
  `);
}

function persist(){
  localStorage.setItem('owned', JSON.stringify([...S.owned]));
  localStorage.setItem('wish',  JSON.stringify([...S.wish]));
}

document.addEventListener('click', e => {
  const own = e.target.closest('[data-own]');
  if (own){
    e.stopPropagation();
    const id = own.dataset.own;
    S.owned.has(id) ? S.owned.delete(id) : S.owned.add(id);
    persist();
    if (document.getElementById('sheet').classList.contains('open')) openDetail(id);
    render();
    return;
  }
  const wish = e.target.closest('[data-wish]');
  if (wish){
    const id = wish.dataset.wish;
    S.wish.has(id) ? S.wish.delete(id) : S.wish.add(id);
    persist(); openDetail(id); return;
  }
  const c = e.target.closest('.card');
  if (c){ openDetail(c.dataset.id); return; }
  if (e.target.id === 'more'){ S.shown += 120; render(); return; }
  if (e.target.id === 'sheet') closeSheet();
});

let t;
document.getElementById('q').addEventListener('input', e => {
  clearTimeout(t);
  t = setTimeout(() => { S.q = e.target.value; S.shown = 120; render(); }, 180);
});

document.querySelectorAll('nav button').forEach(b => b.onclick = () => {
  document.querySelectorAll('nav button').forEach(x => x.classList.remove('on'));
  b.classList.add('on');
  S.tab = b.dataset.tab; S.shown = 120; render();
});

document.getElementById('filterbtn').onclick = () => {
  const types = [...new Set(S.releases.map(r => r.type))].sort();
  const years = [...new Set(S.releases.map(r => r.year))].sort((a,b)=>b-a);
  openSheet(`
    <h2>Filtros</h2>
    <div class="label">Colección</div>
    <div class="chips">
      <button class="chip ${!S.type?'on':''}" data-type="">Todas</button>
      ${types.map(t=>`<button class="chip ${S.type===t?'on':''}" data-type="${esc(t)}">${esc(t)}</button>`).join('')}
    </div>
    <div class="label">Año</div>
    <div class="chips">
      <button class="chip ${!S.year?'on':''}" data-year="">Todos</button>
      ${years.map(y=>`<button class="chip ${S.year===y?'on':''}" data-year="${y}">${y}</button>`).join('')}
    </div>
    <button class="primary" id="apply">Ver resultados</button>`);
  const body = document.getElementById('sheetbody');
  body.querySelectorAll('[data-type]').forEach(b => b.onclick = () => {
    S.type = b.dataset.type || null; S.shown = 120; closeSheet(); render();
    document.getElementById('filterbtn').classList.toggle('on', !!(S.type||S.year));
  });
  body.querySelectorAll('[data-year]').forEach(b => b.onclick = () => {
    S.year = b.dataset.year ? +b.dataset.year : null; S.shown = 120; closeSheet(); render();
    document.getElementById('filterbtn').classList.toggle('on', !!(S.type||S.year));
  });
  document.getElementById('apply').onclick = closeSheet;
};

boot();
</script>
</body>
</html>
"""


def main():
    # NOTE: never write to web/index.html -- in a Flutter project that file is
    # the app's HTML host template, and overwriting it makes `flutter build web`
    # ship this page instead of the app. The standalone page lives at the root.
    out = ROOT / 'index.html'
    out.write_text(HTML, encoding='utf-8')
    print(f'wrote {out.name} ({len(HTML)/1024:.1f} KB)')
    print('serve it with: python3 tools/serve.py')


if __name__ == '__main__':
    main()
