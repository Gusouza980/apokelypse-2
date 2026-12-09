#!/usr/bin/env node
/**
 * Marca em data/moves.json os golpes que NÃO ganham o fator de área do jogador (plano fator-de-area).
 * No web, a marca `area` sai de `tagsOf` (js/data/moves.js): vem do kind e é tirada quando o desenho
 * do golpe está em NO_AREA_SHAPES (js/entities/vfx.js, "projéteis pequenos"). O port não tem esses
 * desenhos, então a regra é calculada aqui, rodando o código do web, e gravada como `"no_area": true`.
 * Só mexe nesse campo; o resto do moves.json (já traduzido) fica igual.
 * Uso: node tools/export_area.js [/caminho/do/apokelypse]
 */
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const web = process.argv[2] || '/home/gustavo/Work/personal/apokelypse';
const file = path.join(__dirname, '..', 'data', 'moves.json');

// vfx.js lê constantes de outros módulos ao carregar; um proxy que aceita qualquer acesso basta, porque
// só `attackShape`/`skipsArea` são usados e eles dependem apenas das tabelas do próprio arquivo.
const any = new Proxy(function () {}, { get: (t, k) => (k === Symbol.toPrimitive ? () => 0 : any), apply: () => any });
const G = { MoveDefs: {}, Sprites: new Proxy({ PX: 2 }, { get: (t, k) => (k in t ? t[k] : any) }) };
const context = vm.createContext({ G, console, window: {}, document: any });

function load(rel) {
  const p = path.join(web, rel);
  vm.runInContext(fs.readFileSync(p, 'utf8'), context, { filename: p });
}

load('js/entities/vfx.js');
const moveDir = path.join(web, 'js/data/moves');
for (const name of fs.readdirSync(moveDir).filter(n => n.endsWith('.js')).sort()) {
  load(path.join('js/data/moves', name));
}
load('js/data/moves.js');
if (!G.VFX || !G.VFX.skipsArea || !G.Moves || !G.Moves.hasTag) {
  console.error('VFX.skipsArea ou Moves.hasTag não carregou');
  process.exit(1);
}

const moves = JSON.parse(fs.readFileSync(file, 'utf8'));
let off = 0;
let on = 0;
for (const [id, row] of Object.entries(moves)) {
  delete row.no_area;
  if (row.kind === 'buff') continue;
  const inst = G.Moves.BY_ID[id];
  if (!inst) {
    console.error('golpe sem par no web:', id);
    process.exit(1);
  }
  if (G.Moves.hasTag(inst, 'area')) on++;
  else {
    row.no_area = true;
    off++;
  }
}
// Conferências fixas (plano fator-de-area, seção 2).
const expect = { ember: true, discharge: true, 'quick-attack': true, thunderbolt: true, bite: false, psybeam: false, 'thunder-wave': false, 'fire-spin': false };
for (const [id, no] of Object.entries(expect)) {
  if (!!moves[id].no_area !== no) {
    console.error('divergiu:', id, 'no_area esperado', no);
    process.exit(1);
  }
}
fs.writeFileSync(file, JSON.stringify(moves));
console.log('com área', on, 'sem área', off);
