import r from "./rules.js";
import {check, integer, own, purchase} from "./shop.js";
import {secureRandom, pull, readIV} from "./random.js";
import {begin, keyItem, observe, consume, finish, reward} from "./runs.js";

const plain = v => v !== null && typeof v === "object" && !Array.isArray(v);
const equal = (a,b) => a === b || (a && b && typeof a === "object" && typeof b === "object" &&
  Array.isArray(a) === Array.isArray(b) && Object.keys(a).length === Object.keys(b).length &&
  Object.keys(a).every(k => own(b,k) && equal(a[k],b[k])));
const objects = ["stats","shiny","shinyOff","ptraitOwn","ptraitSel","bag","tms","ptm","pnat","tmbuy","tupg","pupg","pdiff","key_items"];
const clientSections = ["seen","shinyOff","skins","skinPick","pstart","pstart2","pbond","mstones","mseq",
  "pmastery","pmasteryXp","pmasteryOver","ptraitSel","legends","missions","evoMoves"];
const calculated = ["coins","tickets","bag","tms","ptm","pnat","tmbuy","pupg","tupg","pdiff","ach","regions","shiny","key_items"];
const counters = ["pulls","runs","totalKills","bestTime","bestLevel","coinsEarned"];

function journal(ctx,e) {
  const {changes:c,s,meta,now} = ctx;
  if (e.kind === "achievement") {
    check(own(r.ach,e.id) && !s.ach?.[e.id] && integer(c.ach?.[e.id]),"achievement");
    const {goal,value:v,reward:gift} = r.ach[e.id];
    const amount = v.kind === "owned" ? Object.keys(c.owned ?? s.owned).length :
      v.kind === "legends" ? Object.keys(c.legends ?? s.legends ?? {}).length :
      (c.stats ?? s.stats)[v.key] / (v.kind === "stat_minutes" ? 60 : 1);
    check(amount >= (goal === "dex_total" ? Object.keys(r.names).length : goal),"goal");
    (s.ach ??= {})[e.id] = c.ach[e.id];
    reward(s,gift);
    return;
  }
  const list = e.weekly ? "weekly" : "daily", key = e.weekly ? "week" : "day";
  const period = c.missions?.[key], old = s.missions;
  const mission = c.missions?.[list]?.find(m => m.id === e.id);
  check(own(r.missions,e.id) && typeof period === "string" && mission?.claimed &&
    integer(mission.prog) && mission.prog >= mission.goal && r.missions[e.id].goals.includes(mission.goal),"mission");
  const date = new Date(now + r.shop.utc_offset_hours*3600000);
  const day = "d"+date.toISOString().slice(0,10).replaceAll("-","");
  date.setUTCDate(date.getUTCDate()+4-(date.getUTCDay()||7));
  const year = date.getUTCFullYear();
  const week = "w"+year+"-"+String(1+Math.floor((date.getTime()-Date.UTC(year,0,1))/604800000)).padStart(2,"0");
  check(period === (e.weekly ? week : day),"period");
  if (meta[list]?.period !== period) meta[list] = {period, ids:[]};
  const ids = meta[list].ids;
  check(!ids.includes(e.id) && ids.length < (e.weekly ? 2 : 3) &&
    !(old?.[key] === period && old[list]?.some(m => m.id === e.id && m.claimed)),"already_claimed");
  ids.push(e.id);
  reward(s,r.missions[e.id].reward);
}

function gacha(ctx,e,rng) {
  const {s,meta,result,now,details} = ctx;
  check([1,10].includes(e.count) && integer(e.gen) && r.banners[e.gen]?.length && !result.draws,"banner");
  if (s.tickets.t1 >= e.count) s.tickets.t1 -= e.count;
  else {
    check(e.count === 10 && s.tickets.t10 >= 1,"tickets");
    s.tickets.t10--;
  }
  result.draws = pull(s,e.count,e.gen,now,rng);
  meta.choices = result.draws.filter(d => !d.fresh).map(({dex,iv}) => ({dex,iv}));
  details.draws = result.draws.map(({dex,ball,shiny,refund}) => ({dex,ball,shiny,refund}));
  result.values = Object.fromEntries(["coins","tickets","owned","stats","shiny","shinyOff","ptraitOwn","ptraitSel"].map(k=>[k,s[k]]));
}

function applyCollection(ctx,finished) {
  const {s,changes:c,meta} = ctx;
  if (c.owned) {
    check(plain(c.owned) && Object.keys(s.owned).every(id => own(c.owned,id)),"owned");
    for (const [id,entry] of Object.entries(c.owned)) {
      check(own(r.names,id) && plain(entry),"species");
      const iv = readIV(entry.iv);
      check(iv.every(n => integer(n) && n <= r.ivs.max),"iv");
      if (!s.owned[id]) {
        check(ctx.wild.has(+id) || (finished && ctx.caught.has(+id) &&
          meta.choices.some(x => x.dex === +id && equal(x.iv,iv))),"capture");
      } else if (!equal(iv,readIV(s.owned[id].iv))) {
        check(meta.choices?.some(x => x.dex === +id && equal(x.iv,iv)),"iv_choice");
      }
    }
    s.owned = c.owned;
  }
  if (c.ptraitOwn) {
    check(plain(c.ptraitOwn) && (meta.run || finished || equal(c.ptraitOwn,s.ptraitOwn)), "traits");
    s.ptraitOwn = c.ptraitOwn;
  }
  if (c.stats) {
    check(plain(c.stats) && counters.every(k => (c.stats[k] ?? 0) === (s.stats[k] ?? 0)),"stats");
    s.stats = c.stats;
  }
  for (const key of clientSections) if (own(c,key)) {
    check(plain(c[key]), "section");
    s[key] = c[key];
  }
}

export function apply(input, snapshot, session, rng=secureRandom()) {
  const {changes,events=[]} = input;
  check(plain(changes) && Array.isArray(events) && events.length<=256,"request");
  check(Object.keys(changes).every(k => [...clientSections,...calculated,"owned","partner","ptraitOwn","stats"].includes(k)),"protected");
  const {state:s,meta,cards,now} = snapshot;
  for (const k of objects) s[k] ??= {};
  s.tickets ??= {t1:0,t10:0};
  const details = {kinds:events.map(e=>e.kind),before:s.coins};
  const ctx = {s,meta,cards,now,changes,session,result:{},details,issuance:[],wild:new Set(),caught:new Set()};
  if (changes.partner !== undefined) {
    check(integer(changes.partner) && s.owned[changes.partner],"partner");
    s.partner = changes.partner;
  }
  let finished = false, draw;
  for (const e of events) {
    check(plain(e),"event");
    switch (e.kind) {
      case "start": begin(s,meta,e,now,session); break;
      case "key": keyItem(s,meta,changes,e,now,session); break;
      case "tick": observe(meta,e,now,session); break;
      case "finish":
        check(!finished && Array.isArray(e.caught) && e.caught.length <= r.max_run_captures &&
          e.caught.length <= 1 + Math.floor(e.seconds/r.capture_interval),"finish");
        finish(ctx,e,rng);
        finished = true;
        meta.choices = e.caught.map(({dex,iv}) => {
          check(integer(dex) && r.roots[dex] === dex && Array.isArray(iv) && iv.length===6 &&
            iv.every(value => integer(value) && value <= r.ivs.max),"capture");
          ctx.caught.add(dex);
          return {dex,iv};
        });
        break;
      case "drop":
        check(meta.run?.session === session && ["t1","t10"].includes(e.id),"drop");
        if (e.id === "t1") consume(meta,"single",now,r.ticket_burst,r.tickets_per_minute);
        else consume(meta,"ten",now,r.ten_burst,r.ten_per_minute);
        s.tickets[e.id]++;
        break;
      case "wild": {
        check(meta.run?.session === session && integer(e.dex) && r.shiny[e.dex],"shiny");
        consume(meta,"wild",now,r.shiny_burst,r.shiny_per_minute);
        ctx.wild.add(e.dex);
        ctx.wild.add(r.roots[e.dex]);
        let fresh = false;
        for (const id of r.shiny[e.dex]) if (!s.shiny[id]) {
          check(integer(changes.shiny?.[id]?.at),"shiny_date");
          s.shiny[id] = {at:changes.shiny[id].at,from:"wild"};
          fresh=true;
        }
        if (!fresh) s.coins += r.repeat_coins;
        break;
      }
      case "achievement": case "mission": journal(ctx,e); break;
      case "buy": case "upgrade": case "teach": case "mint": purchase(s,e,now); break;
      case "pull": check(!draw,"pull"); draw=e; break;
      default: check(false,"event");
    }
  }
  applyCollection(ctx,finished);
  for (const key of calculated) if (own(changes,key)) check(equal(changes[key],s[key]),"mismatch_"+key);
  if (draw) {
    check(!finished,"pull");
    gacha(ctx,draw,rng);
  }
  if (ctx.result.chest) s.coins += ctx.result.chest.total_bonus_coins;
  check(integer(s.coins) && integer(s.tickets.t1) && integer(s.tickets.t10),"wallet");
  s.updated = now;
  details.after=s.coins;
  details.tickets=s.tickets;
  details.cards=ctx.issuance;
  return {doc:s,metadata:meta,result:ctx.result,details,issuance:ctx.issuance};
}
