#!/usr/bin/env node
/**
 * Copia as folhas das formas mega do web (plano 2026-12-08-megaevolucao, M2): Idle, Walk, Shoot e Charge de
 * `assets/pokemon/<dex>/mega/` (e `mega/s/` quando as medidas batem), as pedras (`assets/items/<slug>.png`) e o símbolo Mega.
 * Gera data/mega_sprites.json: `sheets` (quadros por animação), `vs` (escala visual), `hv` (flutua) e `shiny` (tem folha brilhante).
 * Uso: node tools/copy_mega_sprites.js [caminho do web]
 */
const fs = require('fs');
const path = require('path');

const web = process.argv[2] || '/home/gustavo/Work/personal/apokelypse';
const root = path.join(__dirname, '..');
const mega = require(path.join(root, 'data', 'mega.json'));
global.G = {};
require(path.join(web, 'js', 'data', 'mega-sprites.js'));
const ms = global.G.MEGA_SPRITE;
const anims = ['Idle', 'Walk', 'Shoot', 'Charge'];
const size = f => { const b = fs.readFileSync(f); return b.readUInt32BE(16) + 'x' + b.readUInt32BE(20); };
const out = { _doc: 'Folhas das formas mega (tools/copy_mega_sprites.js). sheets: quadros por animação; vs: escala visual; hv: flutua; shiny: tem folha brilhante em mega/s.', sheets: {}, vs: {}, hv: [], shiny: [] };
for (const row of mega.species) {
  const dex = String(row.dex);
  const meta = ms[dex];
  const src = path.join(web, 'assets', 'pokemon', dex, 'mega');
  if (!meta || !fs.existsSync(path.join(src, 'Idle.png'))) { console.log('sem folha mega', dex); continue; }
  const dst = path.join(root, 'assets', 'pokemon', dex, 'mega');
  fs.mkdirSync(dst, { recursive: true });
  out.sheets[dex] = {};
  for (const a of anims) {
    if (!meta.a[a] || !fs.existsSync(path.join(src, a + '.png'))) { console.log('falta', dex, a); continue; }
    fs.copyFileSync(path.join(src, a + '.png'), path.join(dst, a + '.png'));
    out.sheets[dex][a] = meta.a[a];
  }
  if (meta.vs) out.vs[dex] = meta.vs;
  if (meta.hv) out.hv.push(row.dex);
  const sdir = path.join(src, 's');
  const ok = anims.every(a => !out.sheets[dex][a] || (fs.existsSync(path.join(sdir, a + '.png')) && size(path.join(sdir, a + '.png')) === size(path.join(src, a + '.png'))));
  if (ok && meta.sh) {
    fs.mkdirSync(path.join(dst, 's'), { recursive: true });
    for (const a of anims) if (out.sheets[dex][a]) fs.copyFileSync(path.join(sdir, a + '.png'), path.join(dst, 's', a + '.png'));
    out.shiny.push(row.dex);
  }
  const slug = row.stone;
  if (slug) {
    const from = path.join(web, 'assets', 'items', slug + '.png');
    if (fs.existsSync(from)) {
      fs.mkdirSync(path.join(root, 'assets', 'items', 'mega'), { recursive: true });
      fs.copyFileSync(from, path.join(root, 'assets', 'items', 'mega', slug + '.png'));
    } else console.log('sem ícone da pedra', slug);
  }
}
fs.mkdirSync(path.join(root, 'assets', 'ui'), { recursive: true });
fs.copyFileSync(path.join(web, 'assets', 'ui', 'mega-symbol.png'), path.join(root, 'assets', 'ui', 'mega-symbol.png'));
fs.writeFileSync(path.join(root, 'data', 'mega_sprites.json'), JSON.stringify(out));
console.log('espécies', Object.keys(out.sheets).length, 'brilhantes', out.shiny.length, 'voam', out.hv.length);
