// Gera data/hovers.json a partir de js/data/sprites-meta.js do jogo web (campo hv=1).
// Uso: node tools/export_hovers.js /caminho/do/apokelypse
const path = require('path');
const web = process.argv[2] || '/home/gustavo/Work/personal/apokelypse';
global.window = global;
global.G = {};
require(path.join(web, 'js/data/sprites-meta.js'));
const out = [];
for (const k in G.SPRITE_META) if (G.SPRITE_META[k] && G.SPRITE_META[k].hv) out.push(+k);
out.sort((a, b) => a - b);
require('fs').writeFileSync(path.join(__dirname, '../data/hovers.json'), JSON.stringify({
  _fonte: 'js/data/sprites-meta.js do jogo web: dex com hv=1 (flutua no sprite; passa por cima de muro, árvore e água). Gerado por tools/export_hovers.js',
  dex: out,
}) + '\n');
console.log(out.length + ' dex');
