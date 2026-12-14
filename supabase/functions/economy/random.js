import rules from "./rules.js";

export function secureRandom() {
  const values = new Uint32Array(256);
  let i = values.length;
  return () => {
    if (i === values.length) {
      crypto.getRandomValues(values);
      i = 0;
    }
    return values[i++] / 4294967296;
  };
}

export function weighted(weights, rng) {
  let point = rng() * weights.reduce((a, b) => a + b, 0);
  for (const [i, weight] of weights.entries()) {
    if ((point -= weight) < 0) return i;
  }
  return weights.length - 1;
}

const stats = ["hp", "atk", "spa", "def", "sdf", "spd"];
export const asIV = values => Object.fromEntries(stats.map((stat, i) => [stat, values[i]]));
export function readIV(iv) {
  if (!iv) return stats.map(() => rules.ivs.neutral);
  return stats.map(key => iv[key] ?? (key === "spa" ? iv.atk : rules.ivs.neutral));
}

function rollIV(ball, ref, rng) {
  const max = rules.ivs.max;
  const random = (lo, hi) => lo + Math.floor(rng() * (hi - lo + 1));
  const draw = () => stats.map(() => random(0, max));
  if (!ref.length) return draw();
  const sum = a => a.reduce((x,y) => x + y, 0);
  const total = sum(ref);
  let sign = weighted(rules.ivs.outcome[ball], rng) - 1;
  if ((sign < 0 && !total) || (sign > 0 && total === max * stats.length)) sign *= -1;
  if (sign > 0 && ball === 3 && rng() < rules.ivs.master_perfect) {
    return ref.includes(max) ? ref.map(v => Math.min(v + 1, max)) : ref.map(v => random(v + 1, max));
  }
  for (let i = 0; i < 200; i++) {
    const iv = draw();
    if (Math.sign(sum(iv) - total) === sign) return iv;
  }
  let left = total + sign;
  return stats.map((_, i) => {
    const v = random(Math.max(0, left - max * (stats.length - i - 1)), Math.min(left, max));
    left -= v;
    return v;
  });
}

const pick = (list, rng) => list[Math.floor(rng() * list.length)];

export function pull(s, count, gen, now, rng) {
  const pool = rules.banners[gen];
  const weights = rules.weights[Math.min(s.tupg?.gachaball ?? 0, rules.weights.length - 1)];
  const missing = id => rules.shiny[id]?.length && !rules.shiny[id].some(n => s.shiny[n]);
  const draws = [];
  for (let i = 0; i < count; i++) {
    let dex = pick(pool, rng);
    let shiny = rng() < 1 / rules.gacha.shiny_one_in;
    if (shiny && !missing(dex)) {
      const possible = pool.filter(missing);
      if (possible.length) dex = pick(possible, rng);
      else shiny = false;
    }
    const fresh = !s.owned[dex];
    const ball = weighted(weights, rng);
    const ref = fresh ? [] : readIV(s.owned[dex].iv);
    const iv = rollIV(ball, ref, rng);
    const refund = fresh || shiny ? 0 : rules.gacha.refund[ball];
    if (fresh) s.owned[dex] = { at: now, from: "gacha", iv: asIV(iv) };
    if (shiny) {
      for (const id of rules.shiny[dex]) s.shiny[id] ??= { at: now, from: "gacha" };
      delete s.shinyOff[dex];
    }
    let trait = "", trait_new = false;
    if (rng() < rules.trait_chance) {
      const rarity = weighted(rules.trait_weights, rng);
      const fam = pick(rules.traits[rarity], rng);
      trait = fam + (fam.endsWith(":") ? pick(rules.types, rng) : "") + ":" + rarity;
      const owned = s.ptraitOwn[dex] ??= {};
      trait_new = !owned[trait];
      owned[trait] = true;
      if (trait_new && !s.ptraitSel[dex]?.[0]) s.ptraitSel[dex] = [trait];
    }
    s.coins += refund;
    draws.push({dex, name: rules.names[dex], ball, fresh, iv, ref, refund, shiny, shiny_new:shiny, trait, trait_new});
  }
  s.stats.pulls = (s.stats.pulls ?? 0) + count;
  return draws;
}

export function chest(mode, counts, rng) {
  const cfg = rules.tcg.victory_chest[mode];
  const tiers = rules.tcg.tier_order.filter(t => rules.cards[t]?.length);
  const weights = tiers.map(t => rules.tcg.tiers[t].weight * (["common","uncommon"].includes(t) ? 1 : cfg.rare_boost));
  const kinds = ["card","coins"];
  while (kinds.length < cfg.rolls) kinds.push(rng() < cfg.card_chance ? "card" : "coins");
  for (let i = kinds.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [kinds[i],kinds[j]] = [kinds[j],kinds[i]];
  }
  let total_bonus_coins = 0, new_cards = 0;
  const items = kinds.map(kind => {
    if (kind === "coins") {
      const [lo,hi] = cfg.coin_range;
      const amount = 5 * Math.round((lo + Math.floor(rng() * (hi - lo + 1))) / 5);
      total_bonus_coins += amount;
      return {kind,amount};
    }
    const tier = tiers[weighted(weights, rng)];
    const id = pick(rules.cards[tier], rng);
    const count = counts[id] = (counts[id] ?? 0) + 1;
    const refund_coins = count === 1 ? 0 : rules.tcg.tiers[tier].dup_coins;
    if (count === 1) new_cards++;
    total_bonus_coins += refund_coins;
    return {kind, id, tier, count, is_new: count === 1, refund_coins};
  });
  return {mode, items, total_bonus_coins, new_cards};
}
