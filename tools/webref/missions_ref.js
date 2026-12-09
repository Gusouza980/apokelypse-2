// Uso: node tools/webref/missions_ref.js (precisa do jogo web em /home/gustavo/Work/personal/apokelypse).
// Vetores de referência: o sorteio de missões do jogo web, copiado de js/systems/progress.js
// (rng, make, pickSet) com os modelos de js/data/missions.js e os tipos de js/core/util.js.
const fs = require('fs');
const root = '/home/gustavo/Work/personal/apokelypse/js/';
const G = { U: { TYPE_NAME: {} } };
const utilSrc = fs.readFileSync(root + 'core/util.js', 'utf8');
const tn = utilSrc.match(/TYPE_NAME: \{([\s\S]*?)\}/)[1];
for (const m of tn.matchAll(/(\w+): '/g)) G.U.TYPE_NAME[m[1]] = m[1];
global.G = G;
eval(fs.readFileSync(root + 'data/missions.js', 'utf8'));
const progSrc = fs.readFileSync(root + 'systems/progress.js', 'utf8');
const TYPES = Object.keys(G.U.TYPE_NAME);
const body = progSrc.slice(progSrc.indexOf('function rng('), progSrc.indexOf('/** Crea las misiones'));
eval(body.replace('function rng(', 'global.rng = function rng(').replace('function make(', 'global.make = function make(').replace('function pickSet(', 'global.pickSet = function pickSet('));
const out = [];
const seeds = [['d20261129', '1732900000123'], ['d20261130', '1732900000123'], ['d20270101', '42'], ['d20261201', '1764000000000'], ['d20261215', '7'], ['d20261129', '0']];
for (const [d, key] of seeds) {
  const r = rng(d + key);
  const firsts = [r(), r(), r()];
  const daily = pickSet(G.MissionDefs.daily, 3, rng(d + key)).map(m => [m.id, m.goal, m.param]);
  out.push({ seed: d + key, firsts, daily });
}
for (const [w, key] of [['w2026-48', '1732900000123'], ['w2027-01', '42'], ['w2026-50', '0']]) {
  out.push({ seed: w + key, weekly: pickSet(G.MissionDefs.weekly, 2, rng(w + key)).map(m => [m.id, m.goal, m.param]) });
}
console.log(JSON.stringify(out));
