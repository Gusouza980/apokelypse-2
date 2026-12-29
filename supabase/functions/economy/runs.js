import r from "./rules.js";
import {check, integer, own, give} from "./shop.js";
import {chest} from "./random.js";

export function reward(s, gift) {
  s.coins += gift.coins ?? 0;
  s.tickets.t1 += gift.t1 ?? 0;
  s.tickets.t10 += gift.t10 ?? gift.ticket10 ?? 0;
  if (gift.tm) give(s.tms, gift.tm);
}

// Orçamento por conta. Recomeçar a partida não repõe os limites.
export function consume(meta, key, now, burst, rate) {
  const bucket = meta[key] ??= {at:now, left:burst};
  bucket.left = Math.min(burst, bucket.left + (now - bucket.at) * rate / 60000);
  check(bucket.left >= 1, "event_rate");
  bucket.left--;
  bucket.at = now;
}

export function begin(s,meta,e,now,session) {
  check(typeof e.site === "string" && own(r.sites,e.site) && own(r.modes,e.mode) &&
    typeof e.mode === "string" && integer(e.dex) && s.owned[e.dex] && s.partner === e.dex, "run_start");
  const site = r.sites[e.site];
  check(!site.wip,"locked_site");
  if (site.requires) {
    const rec = s.regions?.[site.region];
    check(site.requires.sites.every(id => rec?.sites?.[id]) &&
      Object.keys(rec?.badges ?? {}).length >= site.requires.badges &&
      (site.requires.keys ?? []).every(id => own(s.key_items,id)), "locked_site");
  }
  meta.run = {id:crypto.randomUUID(), session, site:e.site, mode:e.mode, dex:e.dex,
    start:now, last:now, seconds:0, kills:0, bosses:0, checks:0};
  meta.choices = [];
}

// Item-chave achado na run (data/key_items.json). Repetido não dá erro nem muda a data: a gravação pode ser reenviada.
export function keyItem(s,meta,changes,e,now,session) {
  const run = meta.run;
  check(run && run.session === session, "missing_run");
  check(typeof e.id === "string" && own(r.key_items,e.id), "key_item");
  if (own(s.key_items,e.id)) return;
  check(!r.key_items[e.id].on_win, "key_item"); // só a vitória entrega (finish)
  const item = r.key_items[e.id], sites = s.regions?.[r.sites[item.source].region]?.sites;
  check(run.site === item.source && (now - run.start) / 1000 >= item.min_s - r.network_grace &&
    item.needs_sites.every(id => sites?.[id]), "key_item");
  const at = changes.key_items?.[e.id]?.at;
  check(integer(at), "key_date");
  s.key_items[e.id] = {at};
}

export function observe(meta,e,now,session) {
  const run = meta.run;
  check(run && run.session === session, "missing_run");
  // Sem idade máxima: o jogo pode ficar pausado por horas. O tempo de jogo já é limitado pelo relógio a cada aviso.
  const elapsed = (now - run.start) / 1000;
  const dt = (now - run.last) / 1000;
  check([e.seconds,e.kills,e.bosses].every(integer) && e.seconds >= run.seconds &&
    e.kills >= run.kills && e.bosses >= run.bosses &&
    e.seconds <= elapsed + r.network_grace && e.seconds - run.seconds <= dt + r.network_grace &&
    e.kills <= (e.seconds + 1) * r.kills_per_second &&
    e.bosses <= (1 + e.seconds / 60) * r.bosses_per_minute, "invalid_run");
  if (e.seconds - run.seconds > r.max_gap) run.gap = true;
  if (e.seconds > run.seconds && dt >= r.checkpoint_seconds / 2) run.checks++;
  Object.assign(run,{last:now, seconds:e.seconds, kills:e.kills, bosses:e.bosses});
}

export function finish(ctx,e,rng) {
  const {s,meta,changes,now,session,result,details,cards,issuance} = ctx;
  const run = meta.run;
  const checks = run?.checks ?? 0;
  observe(meta,e,now,session);
  const mode = r.modes[run.mode], site = r.sites[run.site];
  check(typeof e.won === "boolean" && integer(e.pickup) && e.pickup <= (e.seconds+1)*r.pickup_coins_per_second &&
    Number.isFinite(e.extra) && e.extra >= 1 && e.extra <= r.extra_multiplier_limit && integer(e.level),"run_report");
  const base = Math.floor(e.seconds/r.payout.seconds_per_coin) + Math.floor(e.kills*r.payout.coins_per_kill)
    + e.bosses*r.payout.coins_per_boss + e.pickup + r.trainer_start_step*(s.tupg.start ?? 0);
  const raw = base * ((1 + r.trainer_coin_step*(s.tupg.coins ?? 0))*e.extra*mode.coins);
  // O cliente multiplica os bônus separadamente. Aceitar o outro arredondamento
  // apenas quando o valor cair sobre a fronteira de meio ponto.
  const coins = Math.round(raw);
  check(integer(e.earned) && (coins === e.earned || Math.abs(Math.abs(raw-e.earned)-0.5) < 1e-8), "payout");
  reward(s,{coins:e.earned,t1:e.seconds > r.payout.ticket_after_seconds ? mode.run_tickets : 0,
    t10:e.won ? mode.win_ticket10 : 0});
  const st = s.stats;
  st.runs = (st.runs ?? 0) + 1;
  st.bestLevel = Math.max(st.bestLevel ?? 0,e.level);
  st.bestTime = Math.max(st.bestTime ?? 0,e.seconds);
  st.totalKills = (st.totalKills ?? 0) + e.kills;
  st.coinsEarned = (st.coinsEarned ?? 0) + e.earned;
  details.run = {id:run.id,site:run.site,mode:run.mode,seconds:e.seconds,kills:e.kills,checks,coins:e.earned};
  if (e.won) {
    check(!run.gap && checks >= Math.floor(site.duration_s/r.max_gap) && e.seconds >= site.duration_s &&
      now - run.start >= (site.duration_s-r.network_grace)*1000 && e.kills > 0,"unverified_win");
    const root = r.roots[run.dex];
    s.pdiff[root] = Math.max(s.pdiff[root] ?? -1,["easy","normal","hard"].indexOf(run.mode));
    if (run.site) {
      const region = changes.regions?.[site.region];
      const old = s.regions?.[site.region] ?? {};
      const record = region?.sites?.[run.site], prior = old.sites?.[run.site];
      const tier = ["easy","normal","hard"].indexOf(run.mode);
      check(record && integer(record.at) && record.wins === (prior?.wins ?? 0)+1 &&
        record.best === Math.max(tier,prior?.best ?? -1),"site_record");
      if (!prior?.gift && mode.site_gift) reward(s,site.reward);
      check(!!record.gift === (!!prior?.gift || (mode.site_gift && Object.keys(site.reward).length>0)),"gift");
      const before = old.badges ?? {}, badges = region.badges ?? {};
      check(Object.keys(before).every(k => badges[k]) &&
        Object.keys(badges).length <= Object.keys(before).length + (site.kind === "gym" && !prior ? 1 : 0),"badges");
      s.regions ??= {};
      s.regions[site.region] = {...old,sites:{...old.sites,[run.site]:record},badges};
      for (const [id,item] of Object.entries(r.key_items))
        if (item.on_win && item.source === run.site && !own(s.key_items,id)) s.key_items[id] = {at:record.at};
      if (site.kind === "final" && region.done) s.regions[site.region].done = region.done;
    }
    details.victory = run.id;
    result.chest = chest(run.mode,cards,rng);
    for (const item of result.chest.items) if (item.kind === "card") issuance.push(item.id);
    s.tcg ??= {};
    s.tcg.chests_opened = (s.tcg.chests_opened ?? 0)+1;
  }
  delete meta.run;
}
