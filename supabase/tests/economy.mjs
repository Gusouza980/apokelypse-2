import {readFileSync} from "node:fs";
import assert from "node:assert/strict";
import { apply } from "../functions/economy/engine.js";
import { daily } from "../functions/economy/shop.js";
import rules from "../functions/economy/rules.js";
import { chest } from "../functions/economy/random.js";

const now = Date.UTC(2026,11,13,15);
const starter = {state:{coins:5000,partner:4,owned:{4:{}},tickets:{t1:10,t10:1}},cards:{},meta:{},now};
const execute = (source,events,changes={},session="test",rng=()=>0.5) =>
  apply({changes,events},structuredClone(source),session,rng);
const next = (res,seconds=0) => ({state:res.doc,cards:{},meta:res.metadata,now:now+1000*seconds});
const purchase = {kind:"buy",key:"mint"};
const upgrade = {kind:"upgrade",group:"poke",id:"hp",dex:4};
const draw = {kind:"pull",count:10,gen:1};
const start = {kind:"start",site:"viridian_forest",mode:"normal",dex:4};
const tick = seconds => ({kind:"tick",seconds,kills:2*seconds,bosses:0});
const win = {...tick(720),kind:"finish",won:true,level:10,pickup:0,extra:1,earned:504,caught:[]};
const region = {kanto:{sites:{viridian_forest:{wins:1,best:1,at:now,gift:true}},badges:{}}};
const changes = {regions:region,coins:6104,tickets:{t1:11,t10:1},pdiff:{4:1},tms:{"bug-buzz":1}};
assert.throws(()=>execute(starter,[],{coins:9000}),/mismatch/);
assert.throws(()=>execute(starter,[],{tcg:{}}),/protected/);
assert.throws(()=>execute(starter,[],{tickets:{t1:99}}),/mismatch/);
assert.throws(()=>execute(starter,[],{owned:{4:{},7:{}}}),/capture/);
assert.throws(()=>execute(starter,[{kind:"drop",id:"t10"}]),/drop/);
assert.throws(()=>execute(starter,[{...upgrade,id:"no"}]),/upgrade/);
assert.throws(()=>execute(starter,[purchase,purchase,purchase,purchase]),/balance/);
const bought = execute(starter,[purchase,upgrade],{coins:3430,pupg:{4:{hp:1}},bag:{mint:1}});
const minted = execute(next(bought),[{kind:"mint",dex:4,nature:"hardy",at:now}]);
assert.deepEqual(minted.doc.bag,{});
assert.throws(()=>execute(next(minted),[{kind:"mint",dex:4,nature:"hardy",at:now}]),/stock/);
const tm = daily(bought.doc,"20261213").find(id=>rules.learn[4].includes(rules.moves.indexOf(id)));
const order = {kind:"buy",key:"tm:"+tm};
const learned = execute(next(bought),[order,{kind:"teach",dex:4,id:tm}]);
assert.deepEqual(learned.doc.ptm[4],[tm]);
assert.throws(()=>execute(next(learned),[order]),/rotation/);
const pulled = execute(starter,[draw]);
assert.deepEqual(pulled.doc.tickets,{t1:0,t10:1});
assert.equal(pulled.result.draws.length,10);
assert.equal(pulled.result.draws[0].fresh,true);
assert.equal(pulled.doc.coins,5000+9*23);
const second = execute(next(pulled),[draw]);
assert.equal(second.doc.tickets.t10,0);
assert.throws(()=>execute(next(second),[draw]),/tickets/);
assert.throws(()=>execute(starter,[{...draw,count:-1}]),/banner/);
const rare = execute(starter,[draw],{},"test",()=>0);
assert(rare.result.draws.some(d=>d.shiny));
for(const d of rare.result.draws) assert(d.iv.length===6 && d.iv.every(n=>n>=0&&n<=31));
const achievement = {kind:"achievement",id:"own1"};
const ach = execute(starter,[achievement],{ach:{own1:now},coins:5100});
assert.throws(()=>execute(next(ach),[achievement],{ach:{own1:now}}),/achievement/);
const claimed = {kind:"mission",weekly:false,id:"kill"};
const missions = {day:"d20261213",daily:[{id:"kill",goal:300,prog:300,claimed:true}]};
const mission = execute(starter,[claimed],{missions});
assert.equal(mission.doc.tickets.t1,12);
assert.throws(()=>execute(next(mission),[claimed],{missions}),/already_claimed/);
const begun = execute(starter,[start]);
assert.throws(()=>execute(starter,[{...start,site:"pewter_gym"}]),/locked/);
assert.throws(()=>execute(next(begun,10),[win],changes),/invalid_run/);
assert.throws(()=>execute(next(begun,720),[win],changes),/unverified_win/);
assert.throws(()=>execute(next(begun,30),[tick(30)],{},"other"),/missing_run/);
let run = begun;
for(let i=30;i<720;i+=30) run=execute(next(run,i),[tick(i)]);
const finished = execute(next(run,720),[win],changes);
assert.equal(finished.details.victory,begun.metadata.run.id);
assert.equal(finished.issuance.length,2);
assert.equal(finished.issuance[0],finished.issuance[1]);
assert.equal(finished.result.chest.new_cards,1);
assert.equal(finished.doc.coins,6104+finished.result.chest.total_bonus_coins);
assert.throws(()=>execute(next(finished,720),[win],changes),/missing_run/);
assert.throws(()=>execute(next(run,720),[{...win,earned:9999}],changes),/payout/);
// Jogo pausado e aberto por horas (dono, 2026-12-28: recusada após 6 h com 7:45 de jogo). A pausa não invalida a run,
// mas também não vira tempo de jogo.
const HOURS = 10*3600;
let paused = begun;
for(let i=30;i<=360;i+=30) paused=execute(next(paused,i),[tick(i)]);
assert.equal(execute(next(paused,HOURS),[tick(720)]).metadata.run.gap,true);
for(let i=390;i<720;i+=30) paused=execute(next(paused,HOURS+i),[tick(i)]);
assert.ok(execute(next(paused,HOURS+720),[win],changes).result.chest);
const loss = execute(next(begun,61),[{...tick(61),kind:"finish",won:false,caught:[],level:5,extra:1,pickup:0,earned:42}]);
assert.equal(loss.issuance.length,0);
assert.equal(loss.doc.tickets.t1,11);
for(const mode of Object.keys(rules.modes)){
  for(const v of [0,0.2,0.99]){
    const test=chest(mode,{},()=>v);
    assert(test.items.some(i=>i.kind==="card"&&i.id));
    assert(test.items.some(i=>i.kind==="coins"&&i.amount));
  }
}
// Itens-chave dos mapas secretos (plano 2026-12-22-kanto-mapas-secretos.md, seção 5.4).
const keyed = structuredClone(starter);
keyed.state.regions = {kanto:{sites:{vermilion_gym:{wins:1,best:1,at:now},celadon_gym:{wins:1,best:1,at:now}},badges:{}}};
const found = {kind:"key",id:"plant_card"}, card = {key_items:{plant_card:{at:now}}};
const plant = {...start,site:"power_plant"};
const wip = rules.sites.power_plant.wip;
delete rules.sites.power_plant.wip;
assert.throws(()=>execute(keyed,[plant]),/locked/);
assert.throws(()=>execute(keyed,[],card),/mismatch/);
assert.throws(()=>execute(keyed,[found],card),/missing_run/);
const hideout = execute(keyed,[{...start,site:"rocket_hideout"}]);
assert.throws(()=>execute(next(hideout,60),[found],card),/key_item/);
assert.throws(()=>execute(next(hideout,200),[found],card,"other"),/missing_run/);
assert.throws(()=>execute(next(hideout,200),[{...found,id:"no"}],card),/key_item/);
assert.throws(()=>execute(next(begun,200),[found],card),/key_item/);
const got = execute(next(hideout,200),[found],card);
assert.deepEqual(got.doc.key_items,card.key_items);
assert.deepEqual(execute(next(got,210),[found],card).doc.key_items,card.key_items);
assert.throws(()=>execute(next(got,210),[],{key_items:{}}),/mismatch/);
assert.equal(execute(next(got,220),[plant]).metadata.run.site,"power_plant");
rules.sites.power_plant.wip = true;
assert.throws(()=>execute(next(got,220),[plant]),/locked/);
if (!wip) delete rules.sites.power_plant.wip;
// Dentes de Ouro (S2): exigem Fuchsia vencido e abrem a Zona Safari.
const teeth = {kind:"key",id:"gold_teeth"}, bite = {key_items:{gold_teeth:{at:now}}}, safari = {...start,site:"safari_zone"};
const forest = execute(keyed,[{...start,site:"viridian_forest"}]);
assert.throws(()=>execute(next(forest,60),[teeth],bite),/key_item/);
const fuchsia = structuredClone(keyed);
fuchsia.state.regions.kanto.sites.fuchsia_gym = {wins:1,best:1,at:now};
assert.throws(()=>execute(fuchsia,[safari]),/locked/);
const mata = execute(fuchsia,[{...start,site:"viridian_forest"}]);
const dug = execute(next(mata,60),[teeth],bite);
assert.equal(execute(next(dug,120),[safari]).metadata.run.site,"safari_zone");
// Carta das Marés (S3): achada em Cerulean, abre as Ilhas Espuma.
const chart = {kind:"key",id:"tide_chart"}, wave = {key_items:{tide_chart:{at:now}}}, foam = {...start,site:"seafoam_islands"};
assert.throws(()=>execute(next(execute(keyed,[{...start,site:"viridian_forest"}]),200),[chart],wave),/key_item/);
const misty = structuredClone(keyed);
misty.state.regions.kanto.sites.cerulean_gym = {wins:1,best:1,at:now};
misty.state.regions.kanto.sites.pewter_gym = {wins:1,best:1,at:now};
assert.throws(()=>execute(misty,[foam]),/locked/);
const pool = execute(misty,[{...start,site:"cerulean_gym"}]);
assert.throws(()=>execute(next(pool,60),[chart],wave),/key_item/);
const mapped = execute(next(pool,160),[chart],wave);
assert.equal(execute(next(mapped,220),[foam]).metadata.run.site,"seafoam_islands");
// Três selos (S4): cada um no seu evento; a Estrada Vitória exige os três e o ginásio de Viridian.
const road = {...start,site:"victory_road"};
let climb = structuredClone(keyed);
for (const id of Object.keys(rules.sites).filter((s)=>!["power_plant","safari_zone","seafoam_islands","victory_road"].includes(s))) climb.state.regions.kanto.sites[id] = {wins:1,best:1,at:now};
assert.throws(()=>execute(next(execute(climb,[{...start,site:"mt_moon"}]),200),[{kind:"key",id:"seal_hive"}],{key_items:{seal_hive:{at:now}}}),/key_item/);
assert.throws(()=>execute(climb,[road]),/locked/);
let secs = 0;
for (const [id,site] of [["seal_hive","viridian_forest"],["seal_moon","mt_moon"],["seal_ghost","pokemon_tower"]]) {
	if (secs) assert.throws(()=>execute(next(climb,secs),[road]),/locked/);
	const run = execute(secs ? next(climb,secs) : climb,[{...start,site}]);
	climb = execute(next(run,secs+160),[{kind:"key",id}],{key_items:{...climb.state?.key_items,...climb.doc?.key_items,[id]:{at:now}}});
	secs += 260;
}
assert.equal(execute(next(climb,secs),[road]).metadata.run.site,"victory_road");
// Penas das aves (S5): só a vitória entrega; o cliente não as pede nem as escreve sozinho.
climb = execute(next(climb,secs),[road]);
const plume = {...climb.doc.key_items,feather_flame:{at:now+(secs+720)*1000}};
assert.throws(()=>execute(next(climb,secs+200),[{kind:"key",id:"feather_flame"}],{key_items:{...climb.doc.key_items,feather_flame:{at:now}}}),/key_item/);
assert.throws(()=>execute(next(climb,secs+200),[],{key_items:plume}),/mismatch/);
for(let i=30;i<720;i+=30) climb=execute(next(climb,secs+i),[tick(i)]);
const peak = (gift) => ({key_items:plume,regions:{kanto:{...climb.doc.regions.kanto,sites:{...climb.doc.regions.kanto.sites,
	victory_road:{wins:1,best:["easy","normal","hard"].indexOf(climb.metadata.run.mode),at:now+(secs+720)*1000,...(gift?{gift:true}:{})}}}}});
const top = execute(next(climb,secs+720),[win],peak(rules.modes[climb.metadata.run.mode].site_gift));
assert.deepEqual(top.doc.key_items,plume);
assert.throws(()=>execute(next(climb,secs+720),[win],{...peak(rules.modes[climb.metadata.run.mode].site_gift),key_items:climb.doc.key_items}),/mismatch/);
// As três penas e Cianwood abrem as Ilhas Redemoinho (Johto J14); com duas, não.
const depths = {...start,site:"whirl_islands"}, sea = structuredClone(keyed);
sea.state.regions.johto = {sites:{cianwood_gym:{wins:1,best:1,at:now}},badges:{}};
sea.state.key_items = {feather_storm:{at:now},feather_frost:{at:now}};
assert.throws(()=>execute(sea,[depths]),/locked/);
sea.state.key_items.feather_flame = {at:now};
assert.equal(execute(sea,[depths]).metadata.run.site,"whirl_islands");
delete sea.state.regions.johto.sites.cianwood_gym;
assert.throws(()=>execute(sea,[depths]),/locked/);
// Toda carta que o baú sorteia tem de estar em game.card_catalog (chave estrangeira), senão a gravação da vitória cai.
// E todo o álbum do jogo tem de poder sair no baú. Set novo no álbum: migração com as cartas dele e exportar as regras.
const sql = name => readFileSync(new URL(`../migrations/${name}.sql`,import.meta.url),"utf8");
const known = new Set([...sql("20261213231338_online_foundation").matchAll(/^\('([^']+)'\)/gm)].map(m=>m[1]));
for (const [,set,numbers] of sql("20261224013000_full_card_catalog").matchAll(/^\('([^']+)','([^']+)'\)/gm))
  for (const n of numbers.split(" ")) known.add(`${set}-${n}`);
const album = JSON.parse(readFileSync(new URL("../../data/tcg_catalog.json",import.meta.url),"utf8")).sets
  .flatMap(s=>s.cards.map(c=>c.id)).sort();
const drawable = Object.values(rules.cards).flat().sort();
assert.deepEqual(drawable,album);
assert.deepEqual([...known].sort(),album);
// Um milhão de baús com seed fixa: todas as cartas do álbum saem.
let lcg = 12345;
const seeded = () => (lcg = (Math.imul(lcg,1664525)+1013904223)>>>0)/4294967296;
const drawn = {};
for (let i=0;i<1e6;i++) chest("normal",drawn,seeded);
assert.equal(Object.keys(drawn).length,album.length);
console.log("ECONOMY_OK");
