#!/usr/bin/env node
/**
 * Traz do web (origin/main) as skins que o jogador pode ter e os shinies reformulados (plano 2026-12-12-skins-e-shinies-do-web, F1):
 *   - folhas Idle, Walk, Shoot e Charge (e as de s/, brilhantes) de cada skin listada em js/data/skins.js,
 *     para assets/pokemon/<dex>/<skin>/ (e s/). Attack, Hurt e Faint não entram: o Godot não as usa.
 *   - os shinies de js/data/... que mudaram: as folhas s/ que diferem das já copiadas (hoje: Abra, Kadabra e Alakazam).
 *   - data/skins.json: a lista de skins com ids, dex, paleta de ataque, `how` (desbloqueio) e a geometria de js/data/skin-sprites.js.
 *
 * Uso:  node tools/import_skins.js <caminho do checkout do web em origin/main>
 * O checkout tem de estar em origin/main: o checkout local pode estar atrás (ver o plano).
 * Sem aleatoriedade: o resultado depende só do web.
 */
const fs = require('fs');
const path = require('path');

const web = process.argv[2];
if (!web) {
  console.error('uso: node tools/import_skins.js <checkout do web>');
  process.exit(1);
}
const ROOT = path.join(__dirname, '..');
const srcMon = path.join(web, 'assets', 'pokemon');
const dstMon = path.join(ROOT, 'assets', 'pokemon');
const ANIMS = ['Idle.png', 'Walk.png', 'Shoot.png', 'Charge.png'];

/** Avalia um arquivo do web (IIFE que atribui em G) e devolve o G preenchido. Só para ler dados, nada é executado do jogo. */
function evalWeb(file, inject) {
  let src = fs.readFileSync(file, 'utf8');
  if (inject) src = src.replace(inject.from, inject.to);
  const G = {};
  new Function('G', src)(G);
  return G;
}

/** Mesma regra de js/data/skins.js (`ramp`): um hex vira cinco paradas. */
function ramp(hex) {
  const h = String(hex).replace('#', '');
  const n = parseInt(h, 16);
  if (!Number.isFinite(n) || h.length !== 6) return null;
  const r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255;
  const mix = (k, lift) => '#' + [r, g, b].map(x =>
    Math.max(0, Math.min(255, Math.round(x * k + lift))).toString(16).padStart(2, '0')).join('');
  return [mix(0.16, 0), mix(0.42, 0), '#' + h, mix(1.2, 28), mix(1.05, 96)];
}

const skinsG = evalWeb(path.join(web, 'js/data/skins.js'), {
  from: 'const BY = {};',
  to: 'globalThis.__WEB_SKINS = { LIST, SHINY_VARIANTS };\n  const BY = {};'
});
void skinsG;
const { LIST, SHINY_VARIANTS } = globalThis.__WEB_SKINS;
const SKIN_SPRITE = evalWeb(path.join(web, 'js/data/skin-sprites.js')).SKIN_SPRITE;

const skins = LIST.concat(SHINY_VARIANTS).map(sk => {
  const colors = {};
  for (const d of Object.keys(sk.colors || {})) {
    colors[d] = {};
    for (const t of Object.keys(sk.colors[d])) {
      const raw = sk.colors[d][t];
      colors[d][t] = Array.isArray(raw) ? raw.slice(0, 5) : ramp(raw);
    }
  }
  return {
    id: sk.id,
    name: sk.name,
    shiny: !!sk.shiny,
    dex: sk.dex,
    mega: sk.mega || [],
    how: sk.how || null,
    colors
  };
});

// Cópia: uma pasta por (dex, skin). Skin só-brilhante não tem a versão normal.
let copied = 0;
const missing = [];
function copyFile(src, dst) {
  if (!fs.existsSync(src)) { missing.push(path.relative(web, src)); return; }
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(src, dst);
  copied++;
}
for (const sk of skins) {
  for (const d of sk.dex) {
    const from = path.join(srcMon, String(d), sk.id);
    const to = path.join(dstMon, String(d), sk.id);
    if (!sk.shiny) {
      for (const a of ANIMS) copyFile(path.join(from, a), path.join(to, a));
    }
    for (const a of ANIMS) copyFile(path.join(from, 's', a), path.join(to, 's', a));
  }
  for (const d of sk.mega) {
    const from = path.join(srcMon, String(d), sk.id, 'mega');
    const to = path.join(dstMon, String(d), sk.id, 'mega');
    if (!sk.shiny) for (const a of ANIMS) copyFile(path.join(from, a), path.join(to, a));
    for (const a of ANIMS) copyFile(path.join(from, 's', a), path.join(to, 's', a));
  }
}

// Shinies reformulados: as folhas s/ de qualquer espécie que difira da já copiada no port.
// Só troca arquivos que já existem aqui (sem criar brilhante de espécie nova).
let reformulated = 0;
for (const d of fs.readdirSync(dstMon)) {
  if (!/^\d+$/.test(d)) continue;
  const dstS = path.join(dstMon, d, 's');
  if (!fs.existsSync(dstS)) continue;
  for (const a of ANIMS) {
    const src = path.join(srcMon, d, 's', a);
    const dst = path.join(dstS, a);
    if (!fs.existsSync(src) || !fs.existsSync(dst)) continue;
    if (!fs.readFileSync(src).equals(fs.readFileSync(dst))) {
      fs.copyFileSync(src, dst);
      reformulated++;
      console.log('reformulado: ' + d + '/s/' + a);
    }
  }
}

const out = {
  _fonte: 'origin/main do web: js/data/skins.js e js/data/skin-sprites.js. Gerado por tools/import_skins.js; não editar à mão.',
  skins,
  sprite_meta: SKIN_SPRITE
};
fs.writeFileSync(path.join(ROOT, 'data', 'skins.json'), JSON.stringify(out, null, 2) + '\n');

console.log(`skins: ${skins.length}; arquivos copiados: ${copied}; reformulados: ${reformulated}`);
if (missing.length) {
  console.log(`faltando no web (${missing.length}):`);
  for (const m of missing) console.log('  ' + m);
}
