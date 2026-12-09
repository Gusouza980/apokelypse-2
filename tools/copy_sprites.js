#!/usr/bin/env node
/**
 * Copia Idle, Walk e, se existirem, Shoot e Charge. Também as folhas brilhantes (`s/`, plano 2026-12-08-shinies, S1):
 * só entra a espécie com `s/Idle.png` e `s/Walk.png`; a lista fica em data/shiny_species.json.
 * Só entra quem tem Idle e Walk. Não copia a pasta 9999.
 */
const fs = require('fs');
const path = require('path');

const web = process.argv[2] || '/home/gustavo/Work/personal/apokelypse';
const pokedex = require(path.join(__dirname, '..', 'data', 'pokedex.json'));
const srcRoot = path.join(web, 'assets', 'pokemon');
const dstRoot = path.join(__dirname, '..', 'assets', 'pokemon');
const sheets = ['Idle.png', 'Walk.png', 'Shoot.png', 'Charge.png'];
const shinySpecies = [];
/** Largura e altura do PNG (IHDR): a folha brilhante só serve se tiver o mesmo tamanho da normal (os quadros vêm de sprites_meta.json). */
function pngSize(file) {
  const b = fs.readFileSync(file);
  return b.readUInt32BE(16) + 'x' + b.readUInt32BE(20);
}

let copied = 0;
for (const mon of pokedex) {
  const dex = String(mon.dex);
  if (dex === '9999') continue;
  const src = path.join(srcRoot, dex);
  if (!fs.existsSync(path.join(src, 'Idle.png')) || !fs.existsSync(path.join(src, 'Walk.png'))) continue;
  const dst = path.join(dstRoot, dex);
  fs.mkdirSync(dst, { recursive: true });
  let wrote = false;
  for (const name of sheets) {
    const from = path.join(src, name);
    if (!fs.existsSync(from)) continue;
    const to = path.join(dst, name);
    if (fs.existsSync(to) && fs.statSync(to).size === fs.statSync(from).size) continue;
    fs.copyFileSync(from, to);
    wrote = true;
  }
  const shinySrc = path.join(src, 's');
  let shinyOk = fs.existsSync(path.join(shinySrc, 'Idle.png')) && fs.existsSync(path.join(shinySrc, 'Walk.png'));
  for (const name of sheets) {
    const a = path.join(src, name);
    const b = path.join(shinySrc, name);
    if (shinyOk && fs.existsSync(a) !== fs.existsSync(b)) shinyOk = false;
    else if (shinyOk && fs.existsSync(a) && pngSize(a) !== pngSize(b)) shinyOk = false;
  }
  if (shinyOk) {
    const shinyDst = path.join(dst, 's');
    fs.mkdirSync(shinyDst, { recursive: true });
    for (const name of sheets) {
      const from = path.join(shinySrc, name);
      if (!fs.existsSync(from)) continue;
      const to = path.join(shinyDst, name);
      if (fs.existsSync(to) && fs.statSync(to).size === fs.statSync(from).size) continue;
      fs.copyFileSync(from, to);
    }
    shinySpecies.push(mon.dex);
  }
  if (wrote || !fs.existsSync(path.join(dst, 'Idle.png'))) copied += 1;
  else if (fs.existsSync(path.join(dst, 'Idle.png'))) copied += 0;
}
const folders = fs.readdirSync(dstRoot).filter(name => fs.existsSync(path.join(dstRoot, name, 'Idle.png')) && fs.existsSync(path.join(dstRoot, name, 'Walk.png')));
fs.writeFileSync(path.join(__dirname, '..', 'data', 'shiny_species.json'), JSON.stringify(shinySpecies));
console.log('espécies com folha brilhante', shinySpecies.length);
console.log('pastas com Idle e Walk', folders.length);
if (!fs.existsSync(path.join(dstRoot, '1', 'Idle.png')) || !fs.existsSync(path.join(dstRoot, '4', 'Idle.png'))) {
  console.error('faltou Bulbasaur ou Charmander');
  process.exit(1);
}
