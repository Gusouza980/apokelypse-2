class_name Mastery
extends RefCounted

## Maestria por tipo (plano docs/plans/2026-12-09-maestria.md), como js/data/mastery.js:
## - cada Pokémon (forma inicial da linha) ganha até 3 medalhas por tipo com os abates acumulados dele
##   (1×, 2× e 4× killsForLevelUp do nível do tipo; o tipo secundário pede o dobro);
## - cada medalha é +1 nível do tipo (até 30); o nível dá bônus gerais (data/mastery.json "levels") e, nos
##   níveis 10, 20 e 30, os bônus temáticos do tipo ("themes"), que fortalecem o estado de tipo dele.
## O save segue o formato do web (pmastery, pmasteryXp, pmasteryOver). Os bônus da run são resolvidos UMA vez em
## `begin_run` em variáveis estáticas tipadas; os laços de combate só leem esses números (CLAUDE.md 1.4).
##
## API de leitura para a Pokédex (sem estado próprio): `of(dex)`, `done(dex)`, `medals(dex)`, `marks(dex, sec)`,
## `kills_of(dex)`, `level(type)`.

const PATH := "res://data/mastery.json"
## Ordem dos tipos = data/missions.json "types" (Journal.types): os índices de tipo do combate são estes.
const TYPES: Array[String] = ["normal", "fire", "water", "grass", "electric", "ice", "fighting", "poison", "ground",
	"flying", "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy"]
const FIRE := 1 ## índice do Fogo em TYPES
## Índices dos tipos com temático de dano por estado (state_hit; Combat._mastery_state_on).
const ELECTRIC := 4
const ICE := 5
const FLYING := 9
const DARK := 15
const STEEL := 16
const FAIRY := 17

static var _data: Dictionary = {}
static var _levels: Array = []
static var _themes: Dictionary = {}
static var _weak_to: Dictionary = {}
static var _type_ix: Dictionary = {}
static var _root: Dictionary = {}
static var _kills_for: Array = []
static var _medal_mul: Array = []
static var max_level := 30
static var max_medals := 3
static var sec_need_mul := 2
static var legacy_need := 5000
static var evo_floor := 8
static var w_typed_prim := 1.0
static var w_typed_sec := 0.6
static var w_global_prim := 0.7
static var w_global_sec := 0.3
static var w_theme_prim := 1.0
static var w_theme_sec := 0.6

# --- Bônus da run (begin_run). Neutros fora da run. ---------------------------------------------
## Por tipo (índice em TYPES): dano (×), recarga (×) e crítico (+) dos golpes daquele tipo.
static var dmg_by := PackedFloat32Array()
static var cd_by := PackedFloat32Array()
static var crit_by := PackedFloat32Array()
## Por tipo do ATACANTE (índice em TYPES): quanto do dano recebido some (resistência contra as fraquezas).
static var se_cut := PackedFloat32Array()
static var evo_drop := 0
static var hp_evo := 0.0 ## vida somada à nova espécie na evolução (a mesma do começo da run)
## Temáticos (data/mastery.json "themes"): fatores lidos por evento (acerto, tique, aplicação de estado).
static var burn_dmg := 1.0
static var burn_cd := 1.0
static var soak_dur := 1.0
static var soak_hit := 0.0
static var leech_dmg := 1.0
static var leech_heal := 1.0
static var para_stun := 1.0
static var cold_freeze := 1.0
static var brittle_add := 0.0
static var vuln_mul := 1.0
static var poison_dmg := 1.0
static var poison_dur := 1.0
static var root_mul := 1.0
static var blind_mul := 1.0
static var reso_mul := 1.0
static var conf_dur := 1.0
static var infest_spread := 0.0
static var infest_time := 1.0
static var shat_share := 1.0
static var shat_cap := 1.0
static var ghost_dot := 0.0
static var dragon_k := 1.0
static var wound_add := 0.0
static var fear_dur := 1.0
static var magnet_mul := 1.0
static var weak_mul := 1.0
## Temático de dano direto por estado (índice em TYPES; 0 = nada): golpes do tipo batem × (1 + valor) em alvo que
## já tem o estado do tipo (Elétrico: Paralisia; Gelo: Frio; Voador: Cegueira; Sombrio: Anticura ou Medo; Aço:
## Armadura rota; Fada: Fraqueza). Lido no Combat.strike, uma comparação por acerto quando é 0.
## 64 bits como os outros fatores estáticos: em 32 bits, 100 × 1,08 dá 107,99 e a horda fere em inteiros (107).
static var state_hit := PackedFloat64Array()
## Chave do temático -> tipo (data/mastery.json "themes"), para preencher state_hit.
const STATE_HIT_KEYS := {"para_hit": "electric", "cold_hit": "ice", "blind_hit": "flying", "dark_hit": "dark",
	"break_hit": "steel", "weak_hit": "fairy"}
## O resumo da run atual (bonus_for), para a UI e os checks.
static var run_bonus: Dictionary = {}


static func ensure() -> void:
	if not _data.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		push_error("Mastery: não leu %s" % PATH)
		return
	_data = parsed
	_levels = _data["levels"]
	_themes = _data["themes"]
	_weak_to = _data["weak_to"]
	_kills_for = _data["kills_for_level"]
	_medal_mul = _data["medal_mul"]
	max_level = int(_data["max"])
	max_medals = int(_data["max_medals"])
	sec_need_mul = int(_data["sec_need_mul"])
	legacy_need = int(_data["legacy_need"])
	evo_floor = int(_data["evo_floor"])
	var w: Dictionary = _data["weights"]
	w_typed_prim = float(w["typed_prim"])
	w_typed_sec = float(w["typed_sec"])
	w_global_prim = float(w["global_prim"])
	w_global_sec = float(w["global_sec"])
	w_theme_prim = float(w["theme_prim"])
	w_theme_sec = float(w["theme_sec"])
	for i in TYPES.size():
		_type_ix[TYPES[i]] = i
	var evo: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
	if evo is Dictionary:
		for key in (evo as Dictionary).keys():
			_root[int(str(key))] = int((evo[key] as Dictionary).get("root", int(str(key))))
	if dmg_by.is_empty():
		reset_run()


static func data() -> Dictionary:
	ensure()
	return _data


static func type_index(type: String) -> int:
	ensure()
	return int(_type_ix.get(type, -1))


static func type_name(type: String) -> String:
	return MoveText.type_name(type)


static func root_of(dex: int) -> int:
	ensure()
	return int(_root.get(dex, dex))


## Tipos da forma inicial da linha (as medalhas são dela, como no web).
static func types_of(dex: int) -> Array:
	return Stats.mon_of(root_of(dex)).get("types", [])


# ================================================================ save (formato do web)

static func _save() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var sg := tree.root.get_node_or_null("SaveGame") if tree else null
	return sg.call("data") if sg else {}


static func _bag(save: Dictionary, key: String) -> Dictionary:
	if not (save.get(key) is Dictionary):
		save[key] = {}
	return save[key]


## Medalhas de um registro (aceita o formato antigo done/medalNeed, mastery.js medalArr).
static func _medal_arr(rec: Dictionary, sec: bool) -> Array:
	var raw: Variant = rec.get("sm" if sec else "pm")
	var out: Array = []
	if raw is Array:
		for v in raw:
			if out.size() < max_medals:
				out.append(maxi(0, int(v)))
		return out
	if sec:
		if rec.get("doneSec", 0):
			out.append(int(rec.get("medalNeedSec", 0)) if int(rec.get("medalNeedSec", 0)) > 0 else 3000)
		return out
	if rec.get("done", 0):
		out.append(int(rec.get("medalNeed", 0)) if int(rec.get("medalNeed", 0)) > 0 else legacy_need)
	return out


static func _norm(rec: Dictionary) -> Dictionary:
	ensure()
	rec["kills"] = maxi(0, int(rec.get("kills", 0)))
	rec["pm"] = _medal_arr(rec, false)
	rec["sm"] = _medal_arr(rec, true)
	rec["done"] = (int(rec.get("done", 0)) if int(rec.get("done", 0)) > 0 else _now_ms()) if not (rec["pm"] as Array).is_empty() else 0
	rec["doneSec"] = (int(rec.get("doneSec", 0)) if int(rec.get("doneSec", 0)) > 0 else _now_ms()) if not (rec["sm"] as Array).is_empty() else 0
	rec.erase("medalNeed")
	rec.erase("medalNeedSec")
	return rec


static func _rec_in(save: Dictionary, root: int, create: bool) -> Dictionary:
	var bag := _bag(save, "pmastery")
	var key := str(root)
	if bag.get(key) is Dictionary:
		return _norm(bag[key])
	var rec := {"kills": 0, "done": 0, "doneSec": 0, "pm": [], "sm": []}
	if create:
		bag[key] = rec
	return rec


## Registro da linha de `dex`: {kills, done, doneSec, pm, sm} (pm/sm = abates pedidos por medalha ganha).
static func of(dex: int) -> Dictionary:
	return _rec_in(_save(), root_of(dex), false)


## Tem a primeira medalha do tipo principal ("Maestria obtida" na Pokédex do web).
static func done(dex: int) -> bool:
	return not (of(dex)["pm"] as Array).is_empty()


## Medalhas (principal, secundário).
static func medals(dex: int) -> Vector2i:
	var rec := of(dex)
	return Vector2i((rec["pm"] as Array).size(), (rec["sm"] as Array).size())


static func kills_of(dex: int) -> int:
	return int(of(dex)["kills"])


static func level_in(save: Dictionary, type: String) -> int:
	ensure()
	var xp: Variant = save.get("pmasteryXp", {})
	if not (xp is Dictionary):
		return 0
	return clampi(int((xp as Dictionary).get(type, 0)) / 10, 0, max_level)


static func level(type: String) -> int:
	return level_in(_save(), type)


static func total_levels() -> int:
	var save := _save()
	var n := 0
	for t in TYPES:
		n += level_in(save, t)
	return n


static func medal_count() -> int:
	var n := 0
	var bag: Variant = _save().get("pmastery", {})
	if bag is Dictionary:
		for key in (bag as Dictionary).keys():
			if bag[key] is Dictionary:
				n += _medal_arr(bag[key], false).size() + _medal_arr(bag[key], true).size()
	return n


## Abates para subir do nível `from` (mastery.js killsForLevelUp).
static func kills_for_level_up(from: int) -> int:
	ensure()
	var next := from + 1
	for pair: Array in _kills_for:
		if next <= int(pair[0]):
			return int(pair[1])
	return int((_kills_for.back() as Array)[1])


static func medal_mul(sec: bool, idx: int) -> int:
	ensure()
	return (sec_need_mul if sec else 1) * int(_medal_mul[clampi(idx, 0, _medal_mul.size() - 1)])


## Abates acumulados que a medalha nº `idx` daquele tipo pede com o nível de agora (mastery.js needFor).
static func need_in(save: Dictionary, dex: int, sec: bool, idx: int) -> int:
	var tl := types_of(dex)
	var t := str(tl[1]) if sec and tl.size() > 1 else (str(tl[0]) if not sec and tl.size() > 0 else "")
	if t == "":
		return 0
	return kills_for_level_up(level_in(save, t)) * medal_mul(sec, idx)


## Divisórias da barra (mastery.js progressMarks): limiar de cada medalha (as ganhas ficam congeladas).
## {type, marks: [3 ints], count, lv} ou {} se a linha não tem esse tipo.
static func marks(dex: int, sec: bool) -> Dictionary:
	var tl := types_of(dex)
	if (sec and tl.size() < 2) or tl.is_empty():
		return {}
	var t := str(tl[1] if sec else tl[0])
	var save := _save()
	var rec := _rec_in(save, root_of(dex), false)
	var arr: Array = rec["sm" if sec else "pm"]
	var out: Array[int] = []
	var top := 0
	for i in max_medals:
		top = maxi(top, int(arr[i]) if i < arr.size() else need_in(save, dex, sec, i))
		out.append(top)
	return {"type": t, "marks": out, "count": arr.size(), "lv": level_in(save, t)}


## Abates que a próxima medalha pede (0 com as 3).
static func next_need(dex: int, sec: bool) -> int:
	var m := marks(dex, sec)
	if m.is_empty() or int(m["count"]) >= max_medals:
		return 0
	return int((m["marks"] as Array)[int(m["count"])])


## Linhas iniciais que o jogador tem, separadas pelo papel do tipo (mastery.js roster).
static func roster(type: String) -> Dictionary:
	var prim: Array[int] = []
	var sec: Array[int] = []
	var tree := Engine.get_main_loop() as SceneTree
	var cfg := tree.root.get_node_or_null("RunConfig") if tree else null
	if cfg == null:
		return {"prim": prim, "sec": sec}
	var seen := {}
	var owned: Array = cfg.get("owned")
	for d: int in owned:
		var r := root_of(d)
		if seen.has(r):
			continue
		seen[r] = true
		var tl := types_of(r)
		if tl.size() > 0 and str(tl[0]) == type:
			prim.append(r)
		elif tl.size() > 1 and str(tl[1]) == type:
			sec.append(r)
	prim.sort()
	sec.sort()
	return {"prim": prim, "sec": sec}


## Níveis da barra antiga (mastery.js consumeOver): quantos níveis `kills` pagam a partir de `start`.
static func _consume_over(kills: int, start: int) -> int:
	var lv := clampi(start, 0, max_level)
	var left := maxi(0, kills)
	var first := lv
	while lv < max_level:
		var need := kills_for_level_up(lv)
		if left < need:
			break
		left -= need
		lv += 1
	return lv - first


## Refaz pmasteryXp (décimos de nível por tipo) a partir das medalhas e da barra antiga (mastery.js rebuildXp).
static func rebuild_xp(save: Dictionary) -> void:
	ensure()
	var xp := {}
	var bag := _bag(save, "pmastery")
	for key in bag.keys():
		if not (bag[key] is Dictionary):
			continue
		var tl: Array = Stats.mon_of(int(str(key))).get("types", [])
		if tl.is_empty():
			continue
		var a := _medal_arr(bag[key], false).size()
		var b := _medal_arr(bag[key], true).size()
		if a > 0:
			xp[str(tl[0])] = int(xp.get(str(tl[0]), 0)) + 10 * a
		if b > 0 and tl.size() > 1:
			xp[str(tl[1])] = int(xp.get(str(tl[1]), 0)) + 10 * b
	var over := _bag(save, "pmasteryOver")
	for t in TYPES:
		var medal_lv := mini(max_level, int(xp.get(t, 0)) / 10)
		var extra := _consume_over(int(over.get(t, 0)), medal_lv)
		if extra > 0:
			xp[t] = int(xp.get(t, 0)) + extra * 10
		if int(xp.get(t, 0)) > 0:
			xp[t] = mini(max_level * 10, int(xp[t]))
		else:
			xp.erase(t)
	save["pmasteryXp"] = xp


## Dá as medalhas que os abates de `root` já pagam (mastery.js step). Anota cada uma em `got`
## ({type, sec, idx, need}). Devolve se deu alguma.
static func _step(save: Dictionary, root: int, kills: int, got: Array) -> bool:
	var any := false
	var tl := types_of(root)
	for sec: bool in [false, true]:
		if sec and tl.size() < 2:
			continue
		for guard in max_medals:
			var rec := _rec_in(save, root, true)
			var arr: Array = rec["sm" if sec else "pm"]
			if arr.size() >= max_medals:
				break
			var need := need_in(save, root, sec, arr.size())
			if need <= 0 or kills < need:
				break
			arr.append(need)
			rec["sm" if sec else "pm"] = arr
			if sec:
				rec["doneSec"] = int(rec["doneSec"]) if int(rec["doneSec"]) > 0 else _now_ms()
			else:
				rec["done"] = int(rec["done"]) if int(rec["done"]) > 0 else _now_ms()
			rebuild_xp(save)
			got.append({"type": str(tl[1] if sec else tl[0]), "sec": sec, "idx": arr.size() - 1, "need": need})
			any = true
	return any


## Fim da run (mastery.js endRun): soma os abates na linha do Pokémon jogado e dá as medalhas que eles pagam.
## Não grava (quem chama grava: SaveGame.record_run logo depois). Devolve o resumo para o fim da run:
## {dex, name, kills, total, medals: [{type, sec, idx, need}], rows: [{type, sec, count, have, need, lv_from, lv_to}]}.
static func end_run(dex: int, kills: int) -> Dictionary:
	return end_run_in(_save(), dex, kills)


static func end_run_in(save: Dictionary, dex: int, kills: int) -> Dictionary:
	ensure()
	var root := root_of(dex)
	var tl := types_of(root)
	if tl.is_empty() or save.is_empty():
		return {}
	var rec := _rec_in(save, root, true)
	var before := int(rec["kills"])
	var gained := maxi(0, kills)
	var lv_from: Array[int] = []
	for t in tl:
		lv_from.append(level_in(save, str(t)))
	var got: Array = []
	_step(save, root, before + gained, got)
	_rec_in(save, root, true)["kills"] = before + gained
	var rows: Array = []
	for k in tl.size():
		var sec := k == 1
		var r := _rec_in(save, root, false)
		var count := (r["sm" if sec else "pm"] as Array).size()
		rows.append({"type": str(tl[k]), "sec": sec, "count": count, "have": before + gained,
			"need": need_in(save, root, sec, count) if count < max_medals else 0,
			"lv_from": lv_from[k], "lv_to": level_in(save, str(tl[k]))})
	return {"dex": root, "name": str(Stats.mon_of(root).get("name", "#%d" % root)), "kills": gained,
		"total": before + gained, "medals": got, "rows": rows}


## Medalhas que os abates DESTA run ainda podem pagar (aviso na HUD, hud_medal.gd; ajuste pós-aprovação do plano).
## Simula o end_run numa cópia do save (os limiares mudam com o nível que cada medalha dá), uma vez no começo da run.
## [{type, sec, idx, need, lv, gain}] em ordem de `gain` (abates da run que pagam a medalha). Não muda o save: a
## medalha continua sendo dada só no fim da run (end_run).
static func run_goals(dex: int) -> Array[Dictionary]:
	return run_goals_in(_save(), dex)


static func run_goals_in(save: Dictionary, dex: int) -> Array[Dictionary]:
	ensure()
	var out: Array[Dictionary] = []
	var root := root_of(dex)
	var tl := types_of(root)
	if tl.is_empty() or save.is_empty():
		return out
	var sim := {"pmastery": (save.get("pmastery", {}) as Dictionary).duplicate(true),
		"pmasteryXp": (save.get("pmasteryXp", {}) as Dictionary).duplicate(true),
		"pmasteryOver": (save.get("pmasteryOver", {}) as Dictionary).duplicate(true)}
	var rec := _rec_in(sim, root, true)
	var before := int(rec["kills"])
	for sec: bool in [false, true]:
		if sec and tl.size() < 2:
			continue
		var t := str(tl[1] if sec else tl[0])
		for guard in max_medals:
			var arr: Array = rec["sm" if sec else "pm"]
			if arr.size() >= max_medals:
				break
			var need := need_in(sim, root, sec, arr.size())
			if need <= 0:
				break
			arr.append(need)
			rec["sm" if sec else "pm"] = arr
			rebuild_xp(sim)
			if need > before:
				out.append({"type": t, "sec": sec, "idx": arr.size() - 1, "need": need, "lv": level_in(sim, t), "gain": need - before})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["gain"]) < int(b["gain"]) or (int(a["gain"]) == int(b["gain"]) and not bool(a["sec"]) and bool(b["sec"])))
	return out


## Carga do save (mastery.js sanitize): limpa registros ruins e dá medalhas pendentes (limiar mudou, save antigo).
static func sanitize(save: Dictionary) -> void:
	ensure()
	var bag := _bag(save, "pmastery")
	_bag(save, "pmasteryXp")
	var over := _bag(save, "pmasteryOver")
	for key in bag.keys():
		if not (bag[key] is Dictionary) or Stats.mon_of(int(str(key))).is_empty():
			bag.erase(key)
			continue
		_norm(bag[key])
	for t in over.keys():
		if not _type_ix.has(str(t)):
			over.erase(t)
		else:
			over[t] = maxi(0, int(over[t]))
	for guard in 800:
		rebuild_xp(save)
		var granted := false
		for key in bag.keys():
			var got: Array = []
			if _step_one(save, int(str(key)), got):
				granted = true
				break
		if not granted:
			break
	rebuild_xp(save)


## Uma medalha pendente de `root`, se os abates dela já pagam (grantPending).
static func _step_one(save: Dictionary, root: int, got: Array) -> bool:
	var tl := types_of(root)
	var rec := _rec_in(save, root, true)
	for sec: bool in [false, true]:
		if sec and tl.size() < 2:
			continue
		var arr: Array = rec["sm" if sec else "pm"]
		if arr.size() >= max_medals:
			continue
		var need := need_in(save, root, sec, arr.size())
		if need > 0 and int(rec["kills"]) >= need:
			arr.append(need)
			rec["sm" if sec else "pm"] = arr
			rec["doneSec" if sec else "done"] = _now_ms()
			got.append(need)
			return true
	return false


# ================================================================ bônus

## Bônus gerais somados até o nível `lv` de um tipo (mastery.js modsOf) e quantos temáticos abriu.
static func mods_at(lv: int) -> Dictionary:
	ensure()
	var out := {"dmg": 0.0, "cdr": 0.0, "crit": 0.0, "se": 0.0, "hp": 0.0, "atk": 0.0, "df": 0.0, "sd": 0.0, "spd": 0.0,
		"xp": 0.0, "evo": 0.0, "themes": 0}
	for i in clampi(lv, 0, _levels.size()):
		var row: Dictionary = _levels[i]
		for key: String in row.keys():
			if key == "theme":
				out["themes"] = int(out["themes"]) + 1
			else:
				out[key] = float(out[key]) + float(row[key])
	return out


## Bônus da run para quem joga com os tipos `types` (do Pokémon jogado) e os níveis `levels` (tipo -> nível).
## {typed: {tipo: {dmg, cdr, crit, se}}, global: {hp, atk, df, sd, spd, xp, evo}, theme: {chave: soma}}.
static func bonus_for(types: Array, levels: Dictionary) -> Dictionary:
	ensure()
	var typed := {}
	var glob := {"hp": 0.0, "atk": 0.0, "df": 0.0, "sd": 0.0, "spd": 0.0, "xp": 0.0, "evo": 0.0}
	var theme := {}
	var dual := types.size() > 1 and str(types[1]) != str(types[0])
	for k in (2 if dual else mini(1, types.size())):
		var t := str(types[k])
		var m := mods_at(int(levels.get(t, 0)))
		var wt := w_typed_prim if k == 0 else w_typed_sec
		var wg := (w_global_prim if k == 0 else w_global_sec) if dual else 1.0
		var wth := w_theme_prim if k == 0 else w_theme_sec
		typed[t] = {"dmg": float(m["dmg"]) * wt, "cdr": float(m["cdr"]) * wt, "crit": float(m["crit"]) * wt, "se": float(m["se"]) * wt}
		for key: String in glob.keys():
			glob[key] = float(glob[key]) + float(m[key]) * wg
		var tiers: Array = (_themes.get(t, {}) as Dictionary).get("tiers", [])
		for i in mini(int(m["themes"]), tiers.size()):
			var tier: Dictionary = tiers[i]
			var key := str(tier["key"])
			theme[key] = float(theme.get(key, 0.0)) + float(tier["add"]) * wth
	glob["evo"] = roundf(float(glob["evo"]))
	return {"typed": typed, "global": glob, "theme": theme, "types": types.duplicate()}


## Níveis de agora dos tipos dados (para bonus_for).
static func levels_of(types: Array) -> Dictionary:
	var save := _save()
	var out := {}
	for t in types:
		out[str(t)] = level_in(save, str(t))
	return out


## Volta tudo ao neutro (fora da run, cena de estresse, começo de cada run).
static func reset_run() -> void:
	var n := TYPES.size()
	dmg_by.resize(n)
	cd_by.resize(n)
	crit_by.resize(n)
	se_cut.resize(n)
	state_hit.resize(n)
	dmg_by.fill(1.0)
	cd_by.fill(1.0)
	crit_by.fill(0.0)
	se_cut.fill(0.0)
	state_hit.fill(0.0)
	evo_drop = 0
	hp_evo = 0.0
	burn_dmg = 1.0
	burn_cd = 1.0
	soak_dur = 1.0
	soak_hit = 0.0
	leech_dmg = 1.0
	leech_heal = 1.0
	para_stun = 1.0
	cold_freeze = 1.0
	brittle_add = 0.0
	vuln_mul = 1.0
	poison_dmg = 1.0
	poison_dur = 1.0
	root_mul = 1.0
	blind_mul = 1.0
	reso_mul = 1.0
	conf_dur = 1.0
	infest_spread = 0.0
	infest_time = 1.0
	shat_share = 1.0
	shat_cap = 1.0
	ghost_dot = 0.0
	dragon_k = 1.0
	wound_add = 0.0
	fear_dur = 1.0
	magnet_mul = 1.0
	weak_mul = 1.0
	run_bonus = {}


## Começo da run do jogador (mastery.js applyRun): resolve os bônus do Pokémon `dex` (tipos da forma jogada,
## níveis do save) e aplica nos `perks` dele (Upgrades.Perks) e nas estáticas que o combate lê.
static func begin_run(dex: int, perks: RefCounted) -> Dictionary:
	ensure()
	reset_run()
	var types: Array = Stats.mon_of(dex).get("types", [])
	return apply(bonus_for(types, levels_of(types)), perks)


## Aplica um resumo de bonus_for (os checks montam o resumo à mão).
static func apply(b: Dictionary, perks: RefCounted) -> Dictionary:
	ensure()
	reset_run()
	run_bonus = b
	var typed: Dictionary = b.get("typed", {})
	var types: Array = b.get("types", [])
	for t: String in typed.keys():
		var i := type_index(t)
		if i < 0:
			continue
		var row: Dictionary = typed[t]
		dmg_by[i] = 1.0 + float(row["dmg"])
		cd_by[i] = 1.0 - float(row["cdr"])
		crit_by[i] += float(row["crit"])
	# Resistência (mastery.js seAgainst): contra um atacante, vale o melhor `se` entre os tipos do jogador
	# cujas fraquezas incluem o tipo dele.
	for t: String in typed.keys():
		var se := float((typed[t] as Dictionary)["se"])
		if se <= 0.0:
			continue
		for atk in _weak_to.get(t, []):
			var j := type_index(str(atk))
			if j >= 0:
				se_cut[j] = maxf(se_cut[j], se)
	var glob: Dictionary = b.get("global", {})
	evo_drop = int(glob.get("evo", 0.0))
	var th: Dictionary = b.get("theme", {})
	burn_dmg = 1.0 + float(th.get("burn_dmg", 0.0))
	burn_cd = 1.0 - float(th.get("burn_cd", 0.0))
	soak_dur = 1.0 + float(th.get("soak_dur", 0.0))
	soak_hit = float(th.get("soak_hit", 0.0))
	leech_dmg = 1.0 + float(th.get("leech_dmg", 0.0))
	leech_heal = 1.0 + float(th.get("leech_heal", 0.0))
	para_stun = 1.0 + float(th.get("para_stun", 0.0))
	cold_freeze = 1.0 + float(th.get("cold_freeze", 0.0))
	brittle_add = float(th.get("brittle_add", 0.0))
	vuln_mul = 1.0 + float(th.get("vuln_mul", 0.0))
	poison_dmg = 1.0 + float(th.get("poison_dmg", 0.0))
	poison_dur = 1.0 + float(th.get("poison_dur", 0.0))
	root_mul = 1.0 + float(th.get("root_mul", 0.0))
	blind_mul = 1.0 + float(th.get("blind_mul", 0.0))
	reso_mul = 1.0 + float(th.get("reso_mul", 0.0))
	conf_dur = 1.0 + float(th.get("conf_dur", 0.0))
	infest_spread = float(th.get("infest_spread", 0.0))
	infest_time = 1.0 + float(th.get("infest_time", 0.0))
	shat_share = 1.0 + float(th.get("shat_share", 0.0))
	shat_cap = 1.0 + float(th.get("shat_cap", 0.0))
	ghost_dot = float(th.get("ghost_dot", 0.0))
	dragon_k = 1.0 + float(th.get("dragon_k", 0.0))
	wound_add = float(th.get("wound_add", 0.0))
	fear_dur = 1.0 + float(th.get("fear_dur", 0.0))
	magnet_mul = 1.0 + float(th.get("magnet_mul", 0.0))
	weak_mul = 1.0 + float(th.get("weak_mul", 0.0))
	for pair: Array in [["crit_electric", "electric"], ["crit_ghost", "ghost"], ["crit_dark", "dark"]]:
		if th.has(pair[0]):
			crit_by[type_index(str(pair[1]))] += float(th[pair[0]])
	for key: String in STATE_HIT_KEYS.keys():
		if th.has(key):
			state_hit[type_index(str(STATE_HIT_KEYS[key]))] = float(th[key])
	# Normal (sem estado de tipo): o equilíbrio vai na recarga e no dano dos golpes Normais.
	dmg_by[0] *= 1.0 + float(th.get("dmg_normal", 0.0))
	cd_by[0] *= 1.0 - float(th.get("cd_normal", 0.0))
	hp_evo = float(glob.get("hp", 0.0)) + float(th.get("hp_add", 0.0))
	if perks != null:
		perks.set("hp", float(perks.get("hp")) + float(th.get("hp_add", 0.0)))
		perks.set("xp_mul", float(perks.get("xp_mul")) * (1.0 + float(glob.get("xp", 0.0))))
		perks.set("melee_reach_mul", float(perks.get("melee_reach_mul")) * (1.0 + float(th.get("reach_add", 0.0))))
		perks.set("dmg_reduce", float(perks.get("dmg_reduce")) + float(th.get("guard_add", 0.0)))
		perks.set("spd_mul", float(perks.get("spd_mul")) * (1.0 + float(th.get("spd_add", 0.0))))
		perks.set("regen", float(perks.get("regen")) + float(th.get("regen_add", 0.0)))
	return b


## Atributos de base com a maestria (mastery.js addBase): vida, defesas e velocidade somadas; o ataque em %
## (DESVIO: o web soma +0,3 ao pa/sa ≈ +30% de dano por nível; aqui +2%). Muda `st` (Stats.play_stats).
static func add_base(st: Dictionary) -> Dictionary:
	var glob: Dictionary = run_bonus.get("global", {})
	if glob.is_empty():
		return st
	var k := 1.0 + float(glob.get("atk", 0.0))
	st["hp"] = float(st["hp"]) + float(glob.get("hp", 0.0))
	st["pa"] = float(st["pa"]) * k
	st["sa"] = float(st["sa"]) * k
	st["atk"] = maxf(float(st["pa"]), float(st["sa"]))
	st["df"] = float(st["df"]) + float(glob.get("df", 0.0))
	st["sd"] = float(st["sd"]) + float(glob.get("sd", 0.0))
	st["spd"] = float(st["spd"]) + float(glob.get("spd", 0.0))
	return st


## Nível de evolução com a maestria (mastery.js evoNeed): nunca abaixo de 8; 0 = sem evolução por nível.
static func evo_at(at: int) -> int:
	if at <= 0:
		return at
	return maxi(evo_floor, at - evo_drop)


## Fator de dano dos golpes do tipo `type` (combat.js typed 'dmg'). Uma busca por lançamento, não por acerto.
static func dmg_mul(type: String) -> float:
	var i := int(_type_ix.get(type, -1))
	return dmg_by[i] if i >= 0 and i < dmg_by.size() else 1.0


## Fator de recarga dos golpes do tipo `type` (mastery.js moveCdMul).
static func cd_mul(type: String) -> float:
	var i := int(_type_ix.get(type, -1))
	return cd_by[i] if i >= 0 and i < cd_by.size() else 1.0


## Crítico da maestria nos golpes de Fogo que ferem sem perfil (nós do Fogo: Brasa, Lança-chamas, Giro de Fogo).
static func fire_crit() -> float:
	return crit_by[FIRE] if crit_by.size() > FIRE else 0.0


static func crit_of(type: String) -> float:
	var i := int(_type_ix.get(type, -1))
	return crit_by[i] if i >= 0 and i < crit_by.size() else 0.0


# ================================================================ textos

static func _pct(v: float) -> String:
	var p := v * 100.0
	if absf(p - roundf(p)) < 0.05:
		return str(roundi(p))
	return ("%.1f" % p).replace(".", ",")


## Texto do bônus do nível `n` (1..30) do tipo `type` (mastery.js perkLabel; os temáticos têm o texto do tipo).
static func perk_label(n: int, type: String) -> String:
	ensure()
	if n < 1 or n > _levels.size():
		return ""
	var row: Dictionary = _levels[n - 1]
	var tn := type_name(type)
	if row.has("theme"):
		var tiers: Array = (_themes.get(type, {}) as Dictionary).get("tiers", [])
		var i := int(row["theme"])
		return str((tiers[i] as Dictionary)["text"]) if i < tiers.size() else ""
	if row.has("dmg"):
		return "+%s%% de dano dos golpes de %s" % [_pct(float(row["dmg"])), tn]
	if row.has("se"):
		return "−%s%% de dano das fraquezas de %s" % [_pct(float(row["se"])), tn]
	if row.has("hp"):
		return "+%d de vida de base" % int(row["hp"])
	if row.has("atk"):
		return "+%s%% de Ataque e Ataque Especial" % _pct(float(row["atk"]))
	if row.has("df"):
		return "+%d de Defesa de base" % int(row["df"])
	if row.has("sd"):
		return "+%d de Defesa Especial de base" % int(row["sd"])
	if row.has("spd"):
		return "+%d de Velocidade de base" % int(row["spd"])
	if row.has("evo"):
		return "Evolui %d nível antes" % int(row["evo"])
	if row.has("cdr"):
		return "−%s%% de recarga dos golpes de %s" % [_pct(float(row["cdr"])), tn]
	if row.has("xp"):
		return "+%s%% de experiência" % _pct(float(row["xp"]))
	if row.has("crit"):
		return "+%s%% de crítico nos golpes de %s" % [_pct(float(row["crit"])), tn]
	return ""


## O nível `n` é um bônus temático do tipo?
static func is_theme(n: int) -> bool:
	ensure()
	return n >= 1 and n <= _levels.size() and (_levels[n - 1] as Dictionary).has("theme")


## Nome do estado que os temáticos do tipo fortalecem ("Queimadura").
static func theme_state(type: String) -> String:
	ensure()
	return str((_themes.get(type, {}) as Dictionary).get("state", ""))


## Os 30 níveis de um tipo: [{n, text, theme, got}] com o nível de agora.
static func level_rows(type: String) -> Array[Dictionary]:
	ensure()
	var lv := level(type)
	var out: Array[Dictionary] = []
	for n in range(1, _levels.size() + 1):
		out.append({"n": n, "text": perk_label(n, type), "theme": is_theme(n), "got": n <= lv})
	return out


## Totais do tipo no nível `lv` (o que aquele nível já dá a um Pokémon do tipo como principal), em linhas curtas.
static func total_lines(type: String, lv: int) -> Array[String]:
	ensure()
	var m := mods_at(lv)
	var tn := type_name(type)
	var out: Array[String] = []
	if float(m["dmg"]) > 0.0:
		out.append("+%s%% de dano de %s" % [_pct(float(m["dmg"])), tn])
	if float(m["atk"]) > 0.0:
		out.append("+%s%% de ataque" % _pct(float(m["atk"])))
	if float(m["cdr"]) > 0.0:
		out.append("−%s%% de recarga de %s" % [_pct(float(m["cdr"])), tn])
	if float(m["crit"]) > 0.0:
		out.append("+%s%% de crítico de %s" % [_pct(float(m["crit"])), tn])
	if float(m["se"]) > 0.0:
		out.append("−%s%% de dano das fraquezas" % _pct(float(m["se"])))
	if float(m["hp"]) > 0.0:
		out.append("+%d de vida" % int(m["hp"]))
	if float(m["xp"]) > 0.0:
		out.append("+%s%% de experiência" % _pct(float(m["xp"])))
	if float(m["evo"]) > 0.0:
		out.append("evolui %d nível(is) antes" % int(m["evo"]))
	var tiers: Array = (_themes.get(type, {}) as Dictionary).get("tiers", [])
	for i in mini(int(m["themes"]), tiers.size()):
		out.append(str((tiers[i] as Dictionary)["text"]))
	return out


# ================================================================ equilíbrio

## Fator de ataque estimado (plano, seção 5) de um Pokémon de tipos `types` com os níveis `levels`, nos golpes
## do tipo principal: ataque × dano do tipo × crítico (× 1,5) × recarga × valor estimado dos temáticos.
## Devolve {offense, prim, sec, defense}.
static func power(types: Array, levels: Dictionary) -> Dictionary:
	ensure()
	var b := bonus_for(types, levels)
	var bal := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Balance")
	var crit_mul := float(bal.get("crit_mul")) if bal else 1.5
	var glob: Dictionary = b["global"]
	var th: Dictionary = b["theme"]
	var all := 1.0 + float(glob["atk"])
	var out := {"prim": 1.0, "sec": 1.0}
	for k in types.size():
		var t := str(types[k])
		if not (b["typed"] as Dictionary).has(t):
			continue
		var row: Dictionary = b["typed"][t]
		var w := w_theme_prim if k == 0 else w_theme_sec
		var themed := float((_themes.get(t, {}) as Dictionary).get("value", 0.0)) * w * float(mini(int(mods_at(int(levels.get(t, 0)))["themes"]), 3)) / 3.0
		var f := all * (1.0 + float(row["dmg"])) * (1.0 + float(row["crit"]) * (crit_mul - 1.0)) / (1.0 - float(row["cdr"])) * (1.0 + themed)
		out["prim" if k == 0 else "sec"] = f
	out["offense"] = maxf(float(out["prim"]), float(out["sec"]))
	var se := 0.0
	for t: String in (b["typed"] as Dictionary).keys():
		se = maxf(se, float((b["typed"][t] as Dictionary)["se"]))
	out["defense"] = (1.0 + float(glob["hp"]) / 90.0) / ((1.0 - float(th.get("guard_add", 0.0))) * (1.0 - se / 3.0))
	return out


static func _now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)
