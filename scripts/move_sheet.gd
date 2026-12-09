class_name MoveSheet
extends RefCounted

## Ficha de um golpe na subida de nível (plano hud-subida-de-nivel, T2): linhas "rótulo · atual →
## próximo" e efeitos ao acertar, com os números do port. Mesma escolha de linhas do web
## (js/ui/run-ui.js moveDetailHtml, ldRow, moveEffectsHtml); as contas são as do port: dano ×
## Combat.attack_mul(cat do golpe), recarga × cd_mul, DoTs com data/balance.json.

const BagScript := preload("res://scripts/move_bag.gd")
const OfferScript := preload("res://scripts/level_offer.gd")

## Formas em que o DPS aproximado faz sentido (run-ui.js DPS_KINDS).
const DPS_KINDS: Array[String] = ["projectile", "nova", "cone", "homing", "bounce", "boomerang", "meteor",
	"mine", "quake", "melee", "pulse", "dash", "shove", "stun"]
## Estado de cada tipo (plano estados-de-tipo): rótulo e os números de Balance.
const TYPE_STATE := {"water": "Encharcado", "electric": "Paralisia", "grass": "Drenado", "psychic": "Confusão"}

## Rótulo de cada canal de potenciador.
const BUFF_LABEL := {"atk": "Ataque", "patk": "Ataque físico", "satk": "Ataque especial", "spd": "Velocidade",
	"def": "Defesa", "regen": "Regeneração"}
const PIERCE_ALL := 99.0 ## perfuração a partir daqui é "todos"
const UP := 1
const DOWN := -1
const SAME := 0


## Golpe no nível seguinte ({} se já está no máximo).
static func next_of(move: Dictionary) -> Dictionary:
	return BagScript.leveled(move)


## Golpe evoluído: `evo_mods` aplicado numa CÓPIA com a mesma conta de MoveBag.evolve (o golpe do jogador não muda);
## {} se não evolui ou já evoluiu. Para a ficha mostrar "antes » depois" da evolução.
static func evolved_of(move: Dictionary) -> Dictionary:
	var mods: Dictionary = move.get("evo_mods", {})
	if mods.is_empty() or bool(move.get("evolved", false)):
		return {}
	var item := move.duplicate(true)
	BagScript.apply_mods(item, mods)
	item["evolved"] = true
	return item


## O que a evolução do golpe dá (o texto da carta dourada, LevelOffer._evo_text); "" se não há texto.
static func evo_text(id: String) -> String:
	return OfferScript._evo_text(id)


## Linhas {label, cur, next, dir}. `cur` vazio = golpe novo (só o valor). `dmg_mul` e `cd_mul` vêm
## do jogador.
## `multi`: golpes a mais por uso do jogador (Multigolpe do acampamento e Rajada extra da subida de nível), somados ao mínimo e ao máximo.
static func rows(cur: Dictionary, next: Dictionary, dmg_mul: float, cd_mul: float, multi := 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var has := not cur.is_empty()
	var kind := str(next.get("kind", ""))
	if kind == "buff":
		_row(out, "Recarga", _cd(cur, cd_mul) if has else NAN, _cd(next, cd_mul), "%.2f s", true)
		_row(out, "Acúmulos máx.", _f(cur, "stacks") if has else NAN, _f(next, "stacks"), "%d", false)
		_row(out, "Duração", _f(cur, "dur") if has else NAN, _f(next, "dur"), "%.1f s", false)
		var now_lines: Array[Dictionary] = buff_channels(cur) if has else ([] as Array[Dictionary])
		var next_lines := buff_channels(next)
		for k in next_lines.size():
			var n_line: Dictionary = next_lines[k]
			var c_line := _find_channel(now_lines, str(n_line["key"]))
			_row(out, str(n_line["label"]) + " por acúmulo", float(c_line["value"]) if not c_line.is_empty() else NAN,
				float(n_line["value"]), str(n_line["fmt"]), false)
		return out
	_row(out, "Dano base", _f(cur, "dmg") if has else NAN, _f(next, "dmg"), "%d", false)
	if absf(dmg_mul - 1.0) > 0.005:
		_row(out, "Dano com seu ataque", _f(cur, "dmg") * dmg_mul if has else NAN, _f(next, "dmg") * dmg_mul, "%d", false)
	_row(out, "Recarga", _cd(cur, cd_mul) if has else NAN, _cd(next, cd_mul), "%.2f s", true)
	var count_label := str(MoveText.COUNT_LABEL.get(kind, ""))
	if count_label != "" and next.has("count"):
		_row(out, count_label, _f(cur, "count") if has else NAN, _f(next, "count"), "%d", false)
	if DPS_KINDS.has(kind) and _cd(next, cd_mul) > 0.0 and _f(next, "dmg") > 0.0:
		var per_next := _per_use(next) * dmg_mul
		var per_cur := _per_use(cur) * dmg_mul if has else NAN
		if _f(next, "count") > 1.0:
			_row(out, "Dano por uso", per_cur, per_next, "%d", false)
		_row(out, "DPS aprox.", per_cur / _cd(cur, cd_mul) if has else NAN, per_next / _cd(next, cd_mul), "%d/s", false)
	for spec: Array in [["radius", "Área", "%d"], ["dur", "Duração", "%.1f s"], ["width", "Largura", "%d"],
			["pierce", "Perfuração", "%d"], ["bounce", "Ricochetes", "%d"], ["speed", "Velocidade", "%d"],
			["charge", "Carga", "%.2f s"], ["pull", "Puxão", "%d"]]:
		var key := str(spec[0])
		if key == "pierce" and _f(next, key) >= PIERCE_ALL:
			# 999 em moves.json é "atravessa tudo".
			out.append({"label": "Perfuração", "cur": "", "next": "todos", "dir": SAME})
			continue
		if _f(next, key) > 0.0:
			_row(out, str(spec[1]), _f(cur, key) if has else NAN, _f(next, key), str(spec[2]), key == "charge")
	# Golpes por uso (hitsMin/hitsMax somam a cada melhora).
	if _f(next, "hitsMax") > 0.0:
		_hits_row(out, cur if has else {}, next, multi)
	if _f(next, "crit") > 0.0:
		_row(out, "Crítico", _f(cur, "crit") * 100.0 if has else NAN, _f(next, "crit") * 100.0, "%d%%", false)
	# Campos que já aparecem em "Ao acertar" (empurrão, atordoamento) ou que só importam quando crescem: linha só
	# quando mudam, para a ficha não repetir o mesmo número.
	if has:
		for spec: Array in [["knock", "Empurrão", "%d", 1.0], ["stun", "Atordoa", "%.2f s", 1.0],
				["arc", "Ângulo", "%d graus", rad_to_deg(1.0)], ["size", "Tamanho", "%.1f", 1.0], ["frags", "Fragmentos", "%d", 1.0]]:
			var key := str(spec[0])
			var k := float(spec[3])
			if key == "arc" and str(next.get("id", "")) == "megahorn":
				continue # a chifrada é uma faixa e não usa o arco (os dados guardam o do web)
			if _f(next, key) > 0.0 and absf(_f(cur, key) - _f(next, key)) > 1e-6:
				_row(out, str(spec[1]), _f(cur, key) * k, _f(next, key) * k, str(spec[2]), false)
	return out


## Golpes por uso com o bônus do jogador, como o lançamento (MoveCaster._adjusted; web combat.js rollHits): entre 1 e `hits_cap`, e o máximo nunca abaixo do mínimo.
static func hits_of(move: Dictionary, key: String, multi: int) -> int:
	var cap := int(Balance.syn["hits_cap"])
	var low := clampi(roundi(_f(move, "hitsMin")) + multi, 1, cap)
	if key == "hitsMin":
		return low
	return clampi(roundi(_f(move, "hitsMax")) + multi, low, cap)


## "Golpes por uso" mín.–máx. (golpes multi-acerto: Míssil Agulha, Semente Bala...).
static func _hits_row(out: Array[Dictionary], cur: Dictionary, next: Dictionary, multi := 0) -> void:
	var n_lo := hits_of(next, "hitsMin", multi)
	var n_hi := hits_of(next, "hitsMax", multi)
	var next_text := "%d" % n_hi if n_lo == n_hi else "%d-%d" % [n_lo, n_hi]
	var cur_text := ""
	var dir := SAME
	if not cur.is_empty():
		var c_lo := hits_of(cur, "hitsMin", multi)
		var c_hi := hits_of(cur, "hitsMax", multi)
		if c_lo != n_lo or c_hi != n_hi:
			cur_text = "%d" % c_hi if c_lo == c_hi else "%d-%d" % [c_lo, c_hi]
			dir = UP if n_lo + n_hi > c_lo + c_hi else DOWN
	out.append({"label": "Golpes por uso", "cur": cur_text, "next": next_text, "dir": dir})


## Efeitos ao acertar, com os números reais (run-ui.js moveEffectsHtml, com as regras do port).
static func effects(move: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if str(move.get("kind", "")) == "buff":
		return _buff_effects(move)
	var burn := _f(move, "burn")
	if burn > 0.0:
		out.append("Queimadura: +%s acúmulo · %s de dano por acúmulo a cada %s s" % [
			_n(burn), _n(Balance.burn_damage_per_stack), _n(Balance.burn_tick)])
	var poison := _f(move, "poison")
	if poison > 0.0:
		out.append("Veneno: +%s (máx. %d) · %s%% da vida + %s por acúmulo a cada %s s, %s s" % [
			_n(poison), Balance.poison_cap, _n(Balance.poison_hp_pct * 100.0), _n(Balance.poison_stack_flat),
			_n(Balance.poison_every), _n(Balance.poison_dur)])
	var slow := _f(move, "slow")
	if slow > 0.0:
		out.append("Lentidão: -%d%% de velocidade por %s s" % [roundi(minf(Balance.slow_hit_cap, slow) * 100.0), _n(Balance.slow_dur)])
	var stun := _f(move, "stun")
	if stun > 0.0:
		out.append("Atordoa: %s s" % _n(stun))
	var knock := _f(move, "knock")
	if knock > 0.0:
		out.append("Empurrão: %d" % roundi(knock))
	var drain := _f(move, "drain")
	if drain > 0.0:
		out.append("Absorve vida: +%s por golpe" % _n(drain))
	var type_id := str(move.get("type", ""))
	if str(move.get("kind", "")) != "buff" and TYPE_STATE.has(type_id):
		out.append(_type_state(type_id))
	if _f(move, "homing") > 0.0:
		out.append("Teleguiado: persegue o inimigo")
	return out


## Com que atributo o golpe evolui (evo_needs), ou se já pode evoluir (run-ui.js: evo.ready); "" se não
## evolui ou já evoluiu. `stacks`: as melhorias de nível do jogador (stat_stacks).
static func evo_line(move: Dictionary, stacks: Dictionary) -> String:
	var need := str(move.get("evo_needs", ""))
	if need == "" or bool(move.get("evolved", false)):
		return ""
	var title := need
	for spec: Dictionary in OfferScript.STATS:
		if str(spec["id"]) == need:
			title = str(spec["title"])
	if int(move.get("lvl", 0)) >= int(move.get("max_lvl", 5)) and int(stacks.get(need, 0)) > 0:
		return "pronto para evoluir."
	return "no nível máximo, com %s." % title


## Canais de um potenciador como linhas {key, label, value, fmt}: ataque, defesa, velocidade, regeneração, e o
## bônus de dano por tipo e a defesa por tipo (data/moves.json: stats, stat+amount, typeBoost, defType).
static func buff_channels(move: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var amounts: Dictionary = {}
	if move.has("stats"):
		amounts = move["stats"]
	elif move.has("stat"):
		amounts = {str(move["stat"]): float(move.get("amount", 0.0))}
	for key: Variant in amounts:
		var name := str(key)
		var regen := name == "regen"
		out.append({"key": name, "label": str(BUFF_LABEL.get(name, name)), "value": float(amounts[key]) * (1.0 if regen else 100.0),
			"fmt": "%.1f vida/s" if regen else "%d%%"})
	for spec: Array in [["typeBoost", "Dano %s", "tb:"], ["defType", "Dano %s recebido, redução", "dt:"]]:
		var map: Variant = move.get(str(spec[0]), {})
		for t: Variant in (map as Dictionary):
			out.append({"key": str(spec[2]) + str(t), "label": str(spec[1]) % MoveText.type_name(str(t)),
				"value": float((map as Dictionary)[t]) * 100.0, "fmt": "%d%%"})
	return out


static func _find_channel(lines: Array, key: String) -> Dictionary:
	for item in lines:
		if str((item as Dictionary)["key"]) == key:
			return item
	return {}


static func _buff_effects(move: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var n := int(move.get("stacks", 1))
	for line: Dictionary in buff_channels(move):
		var per := float(line["value"])
		var regen := str(line["key"]) == "regen"
		var unit := " de vida por segundo" if regen else "%"
		var per_text := _n(per) if regen else "%d" % roundi(per)
		var total := _n(per * float(n)) if regen else "%d" % roundi(per * float(n))
		out.append("%s: +%s%s por acúmulo (até +%s%s)" % [str(line["label"]), per_text, unit, total, unit])
	out.append("Cada lançamento soma 1 acúmulo e renova %s s; passado o tempo, zeram." % _n(_f(move, "dur")))
	out.append("Só o melhor potenciador de cada atributo vale; eles não somam.")
	if _f(move, "confAdd") > 0.0:
		out.append("Seus golpes Psíquicos põem +%s de Confusão por golpe, por acúmulo." % _n(_f(move, "confAdd")))
	if _f(move, "mindAdd") > 0.0:
		out.append("A Ressonância dos golpes Psíquicos sobe +%s por acúmulo." % _n(_f(move, "mindAdd")))
	if _f(move, "confDur") > 0.0:
		out.append("A Confusão dura +%s s por acúmulo." % _n(_f(move, "confDur")))
	if _f(move, "drag") > 0.0:
		out.append("Você anda -%s%% por acúmulo (até 6)." % _n(_f(move, "drag") * 100.0))
	var cost := _f(move, "hpCostPerLevel")
	if cost > 0.0:
		out.append("Custo: %s%% da vida atual por nível de golpe, a cada lançamento." % _n(cost * 100.0))
	if _f(move, "delay") > 0.0:
		out.append("Faz efeito só %s s depois de lançado." % _n(_f(move, "delay")))
	return out


static func _type_state(type_id: String) -> String:
	match type_id:
		"water":
			return "Encharcado: +1 por golpe (máx. %d) · %s s · até +%d%% de dano Elétrico" % [
				Balance.soak_cap, _n(Balance.soak_dur), roundi(Balance.soak_max * 100.0)]
		"electric":
			return "Paralisia: +1 por golpe (máx. %d) · %s s · trava %s s ao encher" % [
				Balance.para_cap, _n(Balance.para_dur), _n(Balance.para_stun)]
		"grass":
			return "Drenado: +1 por golpe (máx. %d) · %s s · cura você com %d%% do dano" % [
				Balance.leech_cap, _n(Balance.leech_dur), roundi(Balance.leech_heal * 100.0)]
		_:
			return "Confusão: +1 por golpe (máx. %d) · %s s" % [Balance.conf_cap, _n(Balance.conf_dur)]


static func _row(out: Array[Dictionary], label: String, cur: float, next: float, fmt: String, low_is_better: bool) -> void:
	var dir := SAME
	var cur_text := ""
	if not is_nan(cur) and absf(cur - next) > 1e-6:
		cur_text = _fmt(fmt, cur)
		var better := next < cur if low_is_better else next > cur
		dir = UP if better else DOWN
	out.append({"label": label, "cur": cur_text, "next": _fmt(fmt, next), "dir": dir})


static func _fmt(fmt: String, v: float) -> String:
	var text := fmt % (roundi(v) if fmt.begins_with("%d") else v)
	return text.replace(".", ",")


static func _f(move: Dictionary, key: String) -> float:
	return float(move.get(key, 0.0)) if not move.is_empty() else 0.0


static func _cd(move: Dictionary, cd_mul: float) -> float:
	return _f(move, "cd") * cd_mul


static func _per_use(move: Dictionary) -> float:
	return _f(move, "dmg") * maxf(1.0, _f(move, "count"))


## Número curto com vírgula: 2 → "2", 0.55 → "0,55".
static func _n(v: float) -> String:
	var text := ("%d" % roundi(v)) if absf(v - roundf(v)) < 1e-4 else ("%.2f" % v).rstrip("0")
	return text.replace(".", ",")
