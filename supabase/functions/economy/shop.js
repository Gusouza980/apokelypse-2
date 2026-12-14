import r from "./rules.js";

export class Denied extends Error {}
export function check(ok, reason) {
  if (!ok) throw new Denied(reason);
}
export const own = (obj,key) => Object.hasOwn(obj,key);
export const integer = n => Number.isSafeInteger(n) && n >= 0;
const root = id => r.roots[id];

function shopRandom(seed) {
  let h = 2166136261;
  for (const c of seed) h = Math.imul(h ^ c.charCodeAt(0), 16777619);
  return () => {
    h = (h + 0x6D2B79F5) | 0;
    let t = Math.imul(h ^ h >>> 15, h | 1);
    t ^= t + Math.imul(t ^ t >>> 7, t | 61);
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
}

function learn(s,id) {
  return (r.learn[id] ?? []).map(i => r.moves[i]).filter(m => !s.ptm[root(id)]?.includes(m));
}

export function daily(s,day) {
  const seed = r.shop.seed_prefix + day;
  const rng = shopRandom(seed);
  const all = [...r.moves];
  for (let i = all.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i+1));
    [all[i],all[j]] = [all[j],all[i]];
  }
  const list = all.slice(0,r.shop.daily);
  const mine = learn(s,s.partner).sort();
  if (mine.length && !list.some(m => mine.includes(m))) {
    list[list.length-1] = mine[Math.floor(shopRandom(seed + ":" + s.partner)() * mine.length)];
  }
  return list;
}

export function give(bag,id) {
  bag[id] = Math.min(r.shop.stack_cap,(bag[id] ?? 0) + 1);
}

export function purchase(s,e,now) {
  let cost;
  if (e.kind === "upgrade") {
    const {group,id,dex} = e;
    check(["poke","trainer"].includes(group) && own(r[group],id),"upgrade");
    const row = r[group][id];
    let levels = s.tupg;
    if (group === "poke") {
      check(integer(dex) && s.owned[dex],"partner");
      const key = root(dex);
      levels = s.pupg[key] ??= {};
      const cap = r.cap[["easy","normal","hard"][s.pdiff?.[key]] ?? "base"];
      // Como Upgrades.spent no jogo: nível acima do máximo (save do web: slotsDmg 4) não conta no teto.
      check(Object.entries(r.poke).reduce((n,[k,v]) => n + Math.min(levels[k] ?? 0,v.prices.length),0) < cap,"cap");
    }
    const level = levels[id] ?? 0;
    check(integer(level) && level < row.prices.length && (!row.needs || levels[row.needs] > 0),"level");
    cost = row.prices[level];
    levels[id] = level + 1;
  } else if (e.kind === "buy") {
    check(typeof e.key === "string","item");
    const tm = e.key.startsWith("tm:");
    const id = tm ? e.key.slice(3) : e.key;
    const bag = tm ? s.tms : s.bag;
    if (tm) {
      const day = new Date(now + r.shop.utc_offset_hours * 3600000).toISOString().slice(0,10).replaceAll("-","");
      const history = s.tmbuy[day] ?? [];
      check(daily(s,day).includes(id) && history.filter(v => v === id).length < r.shop.tm_daily_limit,"rotation");
      check(Object.keys(s.owned).some(d => learn(s,d).includes(id)),"learner");
      s.tmbuy = {[day]: [...history,id]};
      cost = r.prices[id];
    } else {
      check(own(r.shop.items,id),"item");
      cost = r.shop.items[id].price;
    }
    check((bag[id] ?? 0) < r.shop.stack_cap,"stock");
    give(bag,id);
  } else {
    check(integer(e.dex) && s.owned[e.dex],"partner");
    const key = root(e.dex);
    const mint = e.kind === "mint";
    const bag = mint ? s.bag : s.tms;
    const id = mint ? "mint" : e.id;
    check(bag[id] > 0,"stock");
    if (mint) {
      check(r.natures.includes(e.nature) && integer(e.at),"nature");
      s.pnat[key] = [e.nature,e.at];
    } else {
      check(learn(s,e.dex).includes(id),"learner");
      (s.ptm[key] ??= []).push(id);
    }
    if (!--bag[id]) delete bag[id];
    return;
  }
  check(integer(cost) && s.coins >= cost,"balance");
  s.coins -= cost;
}
