#!/usr/bin/env node
/**
 * Lê o jogo web (só leitura) e grava o elenco em data/.
 * Uso: node tools/export_roster.js [/caminho/do/apokelypse] [--only=pokedex]
 * `--only=pokedex` grava só data/pokedex.json: os outros arquivos de data/ receberam ajustes à mão
 * (por exemplo, o moves.json tem traduções e `no_area`) e a exportação completa os apagaria.
 */
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const web = process.argv[2] && !process.argv[2].startsWith('--') ? process.argv[2] : '/home/gustavo/Work/personal/apokelypse';
const onlyPokedex = process.argv.includes('--only=pokedex');
const outDir = path.join(__dirname, '..', 'data');
const G = { MoveDefs: {} };
const context = vm.createContext({ G, console });

function load(rel) {
  const file = path.join(web, rel);
  const code = fs.readFileSync(file, 'utf8');
  vm.runInContext(code, context, { filename: file });
}

load('js/data/pokedex.js');
load('js/data/sprites-meta.js');
load('js/data/evo.js');
load('js/data/starters.js');
load('js/data/abilities.js');

const moveDir = path.join(web, 'js/data/moves');
for (const name of fs.readdirSync(moveDir).filter(n => n.endsWith('.js')).sort()) {
  load(path.join('js/data/moves', name));
}
load('js/data/moves.js');

// df e sd (defesas), bst (soma dos atributos base) e leg (lendário ou singular: só sai nas fendas).
const FIELDS = ['dex', 'name', 'types', 'hp', 'spd', 'atk', 'rarity', 'gen', 'starter', 'pa', 'sa', 'df', 'sd', 'bst', 'leg'];
const pokedex = G.DEX.map(p => {
  const row = {};
  for (const key of FIELDS) if (p[key] != null) row[key] = p[key];
  return row;
});

const evo = {};
for (const [dex, row] of Object.entries(G.EVO)) {
  const item = { root: row.root, next: row.next || [], stage: row.stage || 0, len: row.len || 1 };
  if (row.at) item.at = row.at;
  evo[dex] = item;
}

const starters = {};
for (const s of G.STARTERS) starters[s.dex] = s.start;

const sprites = {};
for (const [dex, meta] of Object.entries(G.SPRITE_META)) {
  const anim = meta && meta.a;
  if (!anim || !anim.Idle || !anim.Walk) continue;
  const book = { Idle: anim.Idle, Walk: anim.Walk };
  if (anim.Shoot) book.Shoot = anim.Shoot;
  if (anim.Charge) book.Charge = anim.Charge;
  sprites[dex] = book;
}

const abilities = {};
for (const [dex, slots] of Object.entries(G.DEX_ABIL || {})) {
  if (Array.isArray(slots) && typeof slots[0] === 'string') abilities[dex] = slots[0];
}
const abilityFile = {
  by_dex: abilities,
  pinch: { blaze: 'fire', overgrow: 'grass', torrent: 'water', swarm: 'bug' },
};

const util = fs.readFileSync(path.join(web, 'js/core/util.js'), 'utf8');
const colorMatch = util.match(/TYPE_COLOR:\s*\{([\s\S]*?)\n {2}\}/);
if (!colorMatch) {
  console.error('TYPE_COLOR não encontrado');
  process.exit(1);
}
const typeColor = vm.runInNewContext('({' + colorMatch[1] + '})');

const moves = {};
for (const type of Object.keys(G.MoveDefs)) {
  const def = G.MoveDefs[type];
  for (const raw of def.raw || []) {
    const inst = G.Moves.BY_ID[raw.id];
    if (!inst) continue;
    const row = {};
    for (const [key, value] of Object.entries(inst)) {
      if (key === 'ups' || key === 'def' || typeof value === 'function') continue;
      row[key] = value;
    }
    row.max_lvl = inst.maxLvl;
    row.ups = (inst.ups || []).map(step => Object.assign({ text: step.t }, step.m || {}));
    const evo = def.evo && def.evo[raw.id];
    if (evo) row.evo_needs = evo[1];
    const mods = def.evoMods && def.evoMods[raw.id];
    if (mods && mods.m) row.evo_mods = mods.m;
    moves[raw.id] = row;
  }
}

function write(name, data) {
  fs.writeFileSync(path.join(outDir, name), JSON.stringify(data));
}

write('pokedex.json', pokedex);
if (onlyPokedex) {
  console.log('pokedex.json:', pokedex.length, 'linhas');
  process.exit(0);
}
write('evo.json', evo);
write('starters.json', starters);
write('sprites_meta.json', sprites);
write('abilities.json', abilityFile);
write('type_color.json', typeColor);
write('moves.json', moves);

if (pokedex.length < 900) {
  console.error('Pokédex curta:', pokedex.length);
  process.exit(1);
}
if (!moves.ember) {
  console.error('falta ember');
  process.exit(1);
}
const charm = pokedex.find(p => p.dex === 4);
if (!charm || charm.hp !== 88 || charm.spd !== 105) {
  console.error('Charmander divergiu', charm);
  process.exit(1);
}
if (!evo['4'] || evo['4'].at !== 15 || !(evo['4'].next || []).includes(5)) {
  console.error('evolução do Charmander divergiu', evo['4']);
  process.exit(1);
}
const ember = moves.ember;
if (ember.kind !== 'projectile' || !ember.ups || ember.ups.length !== 4) {
  console.error('ember divergiu', ember.kind, ember.ups && ember.ups.length);
  process.exit(1);
}
console.log('pokedex', pokedex.length, 'moves', Object.keys(moves).length, 'sprites', Object.keys(sprites).length, 'evo', Object.keys(evo).length);
