class_name Traits
extends RefCounted

## Traits (Emblemas) de espécie (plano docs/plans/2026-12-09-traits.md; web js/data/traits.js). Passivas permanentes
## por LINHA EVOLUTIVA (raiz, Mastery.root_of): saem em 30% das tiradas do gacha com uma raridade (Comum a Lendária) que
## decide o valor e quais famílias podem vir; o jogador escolhe quais leva em cada vaga antes da run.
##
## Save (formato do web, js/core/db.js): `ptraitOwn` raiz -> {id: true} (as que ele tem) e `ptraitSel` raiz ->
## [id ou null, ...] (uma posição por vaga). O id já diz tudo ("família:raridade" ou "família:tipo:raridade"); o valor
## vem da tabela de data/traits.json, como no web (nada de valor sorteado dentro da raridade).
##
## Vagas: `slots_for(dex)` é o único lugar que decide quantas (hoje `slots.base` = 1). O equipar trabalha por índice de
## vaga, o save guarda a lista inteira e a UI desenha N vagas: abrir mais vagas (maestria, no futuro) é só mudar
## `slots_for`. `slots_override` força outra capacidade nos testes.
##
## Na run: `begin_run(dex)` (charmander._apply_species) lê as equipadas UMA vez e deixa os números prontos em variáveis
## estáticas (multiplicadores, somas e PackedFloat32Array por tipo, índice = Mastery.TYPES), que o rebuild_stats, o
## combate e o loot leem. Nada aqui é consultado como Dictionary por entidade nem por quadro.

const PATH := "res://data/traits.json"
const RARITIES := 5

static var chance := 0.30
static var rarity_names: Array[String] = []
static var rarity_weights := PackedFloat32Array()
static var rarity_colors: Array[Color] = []
static var slots_base := 1
static var slots_max := 4
## Testes: capacidade forçada (0 = a de verdade).
static var slots_override := 0
static var families: Array[Dictionary] = []
static var _by: Dictionary = {}
## Testes: a próxima tirada traz esta trait (como debugForce do web).
static var force_next := ""
## Captura de lendário (plano 2026-12-09-traits-captura; traits.js:7-8 LEGPOW_ID e LEGPOW_CHANCE).
static var legpow_id := "legpow:0"
static var legpow_chance := 0.30

## --- Números da run atual (begin_run). Neutros fora da run. ---
static var ids_run: Array[String] = []
static var hp := 0.0
static var atk := 1.0
static var spd := 1.0
static var cd := 1.0
static var area := 1.0
static var xp := 1.0
static var coin := 1.0
static var dr := 0.0
## × na velocidade dos tiros dos inimigos comuns (Emblema do Lodo).
static var shot_mul := 1.0
static var ticket_mul := 1.0
## Soma na chance de ficha de troca/veto dos chefes.
static var tokens := 0.0
static var double_pick := 0.0
static var crit := 0.0
static var slot_dmg := 0
static var slot_buf := 0
static var slot_stat := 0
static var shots := 0
## Probabilidade absoluta somada à do brilhante selvagem (web 0,2/4096).
static var shiny := 0.0
## Fração do dano de contato devolvida a quem bateu.
static var reflect := 0.0
## Taxa de curva dos projéteis do jogador (0 = sem).
static var homing := 0.0
## Poder Lendário: fração somada a todos os atributos da espécie (scale_base).
static var legpow := 0.0
## Por tipo (índice em Mastery.TYPES): dano extra dos golpes do tipo e dano a menos de atacantes do tipo (frações).
static var type_atk := PackedFloat32Array()
static var type_def := PackedFloat32Array()
static var has_type_atk := false
static var has_type_def := false


static func ensure() -> void:
	if not families.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		push_error("traits.json ilegível")
		return
	var d: Dictionary = parsed
	chance = float(d.get("chance", 0.30))
	var rar: Dictionary = d.get("rarity", {})
	for n in rar.get("names", []):
		rarity_names.append(str(n))
	for w in rar.get("weights", []):
		rarity_weights.append(float(w))
	for c in rar.get("colors", []):
		rarity_colors.append(Color(str(c)))
	var sl: Dictionary = d.get("slots", {})
	slots_base = int(sl.get("base", 1))
	slots_max = int(sl.get("max", 4))
	var cap: Dictionary = d.get("capture", {})
	legpow_id = str(cap.get("legpow_id", legpow_id))
	legpow_chance = float(cap.get("legpow_chance", legpow_chance))
	for f in d.get("families", []):
		var fam: Dictionary = f
		families.append(fam)
		_by[str(fam["id"])] = fam
	reset_run()


# ---------------------------------------------------------------- tabela

static func rarity_name(r: int) -> String:
	ensure()
	return rarity_names[clampi(r, 0, rarity_names.size() - 1)]


static func rarity_color(r: int) -> Color:
	ensure()
	return rarity_colors[clampi(r, 0, rarity_colors.size() - 1)]


static func family(id: String) -> Dictionary:
	ensure()
	return _by.get(id, {})


## Valor da família `fam` na raridade `r` (null fora da tabela vira -1).
static func value_of(fam: String, r: int) -> float:
	var f := family(fam)
	var vals: Array = f.get("vals", [])
	if r < 0 or r >= vals.size() or vals[r] == null:
		return -1.0
	return float(vals[r])


static func make_id(fam: String, type: String, r: int) -> String:
	return "%s:%s:%d" % [fam, type, r] if type != "" else "%s:%d" % [fam, r]


## {id, fam, type, r, v} da trait, ou {} se o id não vale (família, raridade, tipo). Só fora do laço quente.
static func parse(id: String) -> Dictionary:
	ensure()
	var p := id.split(":")
	var fam := ""
	var type := ""
	var r := -1
	if p.size() == 3:
		fam = p[0]
		type = p[1]
		r = int(p[2]) if p[2].is_valid_int() else -1
	elif p.size() == 2:
		fam = p[0]
		r = int(p[1]) if p[1].is_valid_int() else -1
	else:
		return {}
	var f := family(fam)
	if f.is_empty() or r < int(f.get("min", 0)) or r >= RARITIES:
		return {}
	var v := value_of(fam, r)
	if v < 0.0:
		return {}
	var typed := bool(f.get("type", false))
	if typed != (type != "") or (typed and Mastery.type_index(type) < 0):
		return {}
	return {"id": id, "fam": fam, "type": type, "r": r, "v": v}


static func is_valid(id: String) -> bool:
	return not parse(id).is_empty()


## Raridade MOSTRADA (cor, nome e ordem): a do id, ou `show_rarity` da família (o Poder Lendário é "legpow:0" como no
## web, mas aparece como Lendária).
static func rarity_of(id: String) -> int:
	var t := parse(id)
	if t.is_empty():
		return -1
	return int(family(str(t["fam"])).get("show_rarity", t["r"]))


## Nome da trait ("Emblema de Fogo"), sem a raridade.
static func name_of(id: String) -> String:
	var t := parse(id)
	if t.is_empty():
		return ""
	var f := family(str(t["fam"]))
	return str(f.get("name", "")).replace("{t}", MoveText.type_name(str(t["type"])))


## Nome com a raridade: "Emblema de Fogo · Rara".
static func full_name(id: String) -> String:
	var t := parse(id)
	return "" if t.is_empty() else "%s · %s" % [name_of(id), rarity_name(int(t["r"]))]


## Efeito com o número: "+9% de dano.".
static func desc(id: String) -> String:
	var t := parse(id)
	if t.is_empty():
		return ""
	var f := family(str(t["fam"]))
	return str(f.get("desc", "")).replace("{v}", _num(float(t["v"]), str(f.get("unit", "pct")))).replace("{t}", MoveText.type_name(str(t["type"])))


static func _num(v: float, unit: String) -> String:
	if unit == "pct":
		return str(roundi(v * 100.0))
	return str(roundi(v))


# ---------------------------------------------------------------- vagas

## Quantas vagas de trait o Pokémon `dex` tem. GANCHO para mais vagas (maestria do web: +1 nos níveis com `slot`,
## mastery.js slotsOfSave): some aqui, e o save, o equipar e a UI já seguem. Hoje: `slots.base` (1).
static func slots_for(_dex: int) -> int:
	ensure()
	if slots_override > 0:
		return mini(slots_override, slots_max)
	return clampi(slots_base, 1, slots_max)


# ---------------------------------------------------------------- sorteio

## Raridade pelos pesos (traits.js pickRarity).
static func roll_rarity(rng: RandomNumberGenerator) -> int:
	ensure()
	var total := 0.0
	for w in rarity_weights:
		total += w
	var x := rng.randf() * total
	for i in rarity_weights.size():
		x -= rarity_weights[i]
		if x <= 0.0:
			return i
	return 0


## Famílias que podem sair na raridade `r` (traits.js roll: min <= r, valor na tabela, sem legpow), na ordem dos dados.
static func pool(r: int) -> Array[String]:
	ensure()
	var out: Array[String] = []
	for f in families:
		if not bool(f.get("ready", true)) or not bool(f.get("gacha", true)):
			continue
		if int(f.get("min", 0)) <= r and value_of(str(f["id"]), r) >= 0.0:
			out.append(str(f["id"]))
	return out


## Uma tirada do gacha (traits.js roll): `chance` de vir uma trait; raridade pelos pesos; família uniforme entre as da
## raridade; tipo uniforme entre os 18. Devolve o id ou "" (nada).
static func roll(rng: RandomNumberGenerator) -> String:
	ensure()
	if force_next != "":
		var forced := force_next
		force_next = ""
		return forced if is_valid(forced) else ""
	if rng.randf() >= chance:
		return ""
	return roll_trait(rng)


## A trait em si (já decidido que vem uma).
static func roll_trait(rng: RandomNumberGenerator) -> String:
	var r := roll_rarity(rng)
	var fams := pool(r)
	var fam := fams[rng.randi() % fams.size()]
	var type := ""
	if bool(family(fam).get("type", false)):
		type = Mastery.TYPES[rng.randi() % Mastery.TYPES.size()]
	return make_id(fam, type, r)


## Trait da captura de lendário (traits.js rollOnLegendary): `legpow_chance` de Poder Lendário se a linha lendária
## ainda não o tem; senão (ou se não saiu) o sorteio comum (`roll`). Linha que não é lendária: só o sorteio comum.
static func roll_on_legend(save: Dictionary, dex: int, rng: RandomNumberGenerator) -> String:
	ensure()
	if force_next != "":
		return roll(rng)
	if bool(Stats.mon_of(root_of(dex)).get("leg", false)) and not owns(save, dex, legpow_id) and rng.randf() < legpow_chance:
		return legpow_id
	return roll(rng)


## Trait de uma captura (plano 2026-12-09-traits-captura): companheiro (run-allies.js metaFromEnemy: `roll`) ou lendário
## (rift.js tryCapture: `roll_on_legend`), sorteada no stream `rng` e concedida NA HORA à linha do capturado, como o web.
## Devolve {id ("" = nenhuma), new (false = a linha já tinha ou não aceita: nada ganho)}. Não grava o arquivo (o fim da
## run grava, com a coleção).
static func roll_capture(dex: int, legend: bool, rng: RandomNumberGenerator) -> Dictionary:
	var save := _save_data()
	var id := roll_on_legend(save, dex, rng) if legend else roll(rng)
	return {"id": id, "new": id != "" and grant(save, dex, id)}


static func _save_data() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var save: Node = tree.root.get_node_or_null("SaveGame") if tree else null
	return save.call("data") if save else {}


# ---------------------------------------------------------------- coleção e vagas no save

static func root_of(dex: int) -> int:
	return Mastery.root_of(dex)


static func _own_bag(save: Dictionary, dex: int, create: bool) -> Dictionary:
	if not (save.get("ptraitOwn") is Dictionary):
		if not create:
			return {}
		save["ptraitOwn"] = {}
	var all: Dictionary = save["ptraitOwn"]
	var key := str(root_of(dex))
	if not (all.get(key) is Dictionary):
		if not create:
			return {}
		all[key] = {}
	return all[key]


static func owns(save: Dictionary, dex: int, id: String) -> bool:
	return _own_bag(save, dex, false).has(id)


## Traits que a linha de `dex` tem, da mais rara para a mais comum (empate: nome).
static func owned(save: Dictionary, dex: int) -> Array[String]:
	var out: Array[String] = []
	for k in _own_bag(save, dex, false).keys():
		if is_valid(str(k)):
			out.append(str(k))
	out.sort_custom(func(a: String, b: String) -> bool:
		var ra := rarity_of(a)
		var rb := rarity_of(b)
		return ra > rb if ra != rb else name_of(a) < name_of(b))
	return out


## Quantas traits o jogador tem somando todas as linhas.
static func owned_total(save: Dictionary) -> int:
	var n := 0
	var all: Variant = save.get("ptraitOwn")
	if all is Dictionary:
		for k in (all as Dictionary).keys():
			var bag: Variant = all[k]
			if bag is Dictionary:
				n += (bag as Dictionary).size()
	return n


## Vagas da linha de `dex` (uma posição por vaga, "" = vazia), já do tamanho de slots_for e só com as que ela tem
## (db.js traitsSel; grava a lista normalizada no save).
static func equipped(save: Dictionary, dex: int) -> Array[String]:
	var n := slots_for(dex)
	var out: Array[String] = []
	var raw: Variant = (save.get("ptraitSel") as Dictionary).get(str(root_of(dex))) if save.get("ptraitSel") is Dictionary else null
	var seen := {}
	for i in n:
		var id := ""
		if raw is Array and i < (raw as Array).size() and raw[i] is String:
			id = str(raw[i])
		if id != "" and (not owns(save, dex, id) or not is_valid(id) or seen.has(id)):
			id = ""
		if id != "":
			seen[id] = true
		out.append(id)
	return out


static func _write_sel(save: Dictionary, dex: int, sel: Array[String]) -> void:
	if not (save.get("ptraitSel") is Dictionary):
		save["ptraitSel"] = {}
	var arr: Array = []
	for id in sel:
		arr.append(id if id != "" else null)
	(save["ptraitSel"] as Dictionary)[str(root_of(dex))] = arr


## Ganha a trait `id` para a linha de `dex` (traits.js grant): repetida não entra (false); a de `leg_only` (Poder
## Lendário) só entra em linha lendária (traits.js:108). A nova vai sozinha para a 1ª vaga vazia. Não grava o arquivo:
## quem chama grava.
static func grant(save: Dictionary, dex: int, id: String) -> bool:
	if not is_valid(id) or owns(save, dex, id):
		return false
	if bool(family(str(parse(id)["fam"])).get("leg_only", false)) and not bool(Stats.mon_of(root_of(dex)).get("leg", false)):
		return false
	_own_bag(save, dex, true)[id] = true
	var sel := equipped(save, dex)
	var empty := sel.find("")
	if empty >= 0:
		sel[empty] = id
	_write_sel(save, dex, sel)
	return true


## Põe `id` na vaga `slot` (db.js setTraitSlot): se ela estava noutra vaga, sai de lá. "" esvazia a vaga.
static func equip(save: Dictionary, dex: int, slot: int, id: String) -> bool:
	var sel := equipped(save, dex)
	if slot < 0 or slot >= sel.size():
		return false
	if id != "" and (not owns(save, dex, id) or not is_valid(id)):
		return false
	if id != "":
		for j in sel.size():
			if j != slot and sel[j] == id:
				sel[j] = ""
	sel[slot] = id
	_write_sel(save, dex, sel)
	return true


static func unequip(save: Dictionary, dex: int, slot: int) -> bool:
	var sel := equipped(save, dex)
	if slot < 0 or slot >= sel.size() or sel[slot] == "":
		return false
	return equip(save, dex, slot, "")


## Vaga em que `id` está (-1 se não está equipada).
static func slot_of(save: Dictionary, dex: int, id: String) -> int:
	return equipped(save, dex).find(id)


## Saneia o que veio do disco (db.js:468-494): tira ids inválidos e linhas desconhecidas, e deixa as vagas do tamanho
## certo, só com as que a linha tem e sem repetir.
static func sanitize(save: Dictionary) -> void:
	ensure()
	if not (save.get("ptraitOwn") is Dictionary):
		save["ptraitOwn"] = {}
	if not (save.get("ptraitSel") is Dictionary):
		save["ptraitSel"] = {}
	var own: Dictionary = save["ptraitOwn"]
	for k in own.keys():
		var bag: Variant = own[k]
		if not (bag is Dictionary) or not str(k).is_valid_int() or Stats.mon_of(int(str(k))).is_empty():
			own.erase(k)
			continue
		for id in (bag as Dictionary).keys():
			if not is_valid(str(id)):
				(bag as Dictionary).erase(id)
	var sel: Dictionary = save["ptraitSel"]
	for k in sel.keys():
		if not str(k).is_valid_int() or not own.has(k):
			sel.erase(k)
			continue
		_write_sel(save, int(str(k)), equipped(save, int(str(k))))


# ---------------------------------------------------------------- run

static func reset_run() -> void:
	ids_run.clear()
	hp = 0.0
	atk = 1.0
	spd = 1.0
	cd = 1.0
	area = 1.0
	xp = 1.0
	coin = 1.0
	dr = 0.0
	shot_mul = 1.0
	ticket_mul = 1.0
	tokens = 0.0
	double_pick = 0.0
	crit = 0.0
	slot_dmg = 0
	slot_buf = 0
	slot_stat = 0
	shots = 0
	shiny = 0.0
	reflect = 0.0
	homing = 0.0
	legpow = 0.0
	type_atk.resize(Mastery.TYPES.size())
	type_atk.fill(0.0)
	type_def.resize(Mastery.TYPES.size())
	type_def.fill(0.0)
	has_type_atk = false
	has_type_def = false


## Começo da run do parceiro `dex`: lê as equipadas da linha no save e resolve os números (uma vez).
static func begin_run(dex: int) -> void:
	ensure()
	var ids: Array[String] = []
	for id in equipped(_save_data(), dex):
		if id != "":
			ids.append(id)
	apply_ids(ids)


## Resolve os números da run a partir das traits `ids` (traits.js mods + apply): o que soma, soma; os × valem
## (1 + soma) como no web.
static func apply_ids(ids: Array[String]) -> void:
	ensure()
	reset_run()
	var sum := {}
	for id in ids:
		var t := parse(id)
		if t.is_empty():
			continue
		ids_run.append(id)
		var fam := str(t["fam"])
		var v := float(t["v"])
		if fam == "typeAtk" or fam == "typeDef":
			var i := Mastery.type_index(str(t["type"]))
			if fam == "typeAtk":
				type_atk[i] += v
				has_type_atk = true
			else:
				type_def[i] += v
				has_type_def = true
			continue
		sum[fam] = float(sum.get(fam, 0.0)) + v
	hp = float(sum.get("hp", 0.0))
	atk = 1.0 + float(sum.get("atk", 0.0))
	spd = 1.0 + float(sum.get("spd", 0.0))
	cd = 1.0 - float(sum.get("cdr", 0.0))
	area = 1.0 + float(sum.get("area", 0.0))
	xp = 1.0 + float(sum.get("xp", 0.0))
	coin = 1.0 + float(sum.get("coins", 0.0))
	dr = float(sum.get("dr", 0.0))
	shot_mul = maxf(0.1, 1.0 - float(sum.get("shotSlow", 0.0)))
	ticket_mul = 1.0 + float(sum.get("tickets", 0.0))
	tokens = float(sum.get("tokens", 0.0))
	double_pick = float(sum.get("double", 0.0))
	crit = float(sum.get("crit", 0.0))
	slot_dmg = int(sum.get("slotDmg", 0.0))
	slot_buf = int(sum.get("slotBuf", 0.0))
	slot_stat = int(sum.get("slotStat", 0.0))
	shots = int(sum.get("shots", 0.0))
	shiny = float(sum.get("shiny", 0.0))
	reflect = float(sum.get("reflect", 0.0))
	homing = float(sum.get("homing", 0.0))
	legpow = float(sum.get("legpow", 0.0))


## Poder Lendário (traits.js applyLegpow): × (1 + legpow) em todos os atributos da espécie `st` (Stats.play_stats), com
## os arredondamentos do web (vida, velocidade e defesas inteiras; ataques com 2 casas). Antes da maestria, como o web
## (game.js:197). Sem a trait devolve `st` igual.
static func scale_base(st: Dictionary) -> Dictionary:
	if legpow <= 0.0:
		return st
	var k := 1.0 + legpow
	st["hp"] = roundf(float(st["hp"]) * k)
	st["pa"] = roundf(float(st["pa"]) * k * 100.0) / 100.0
	st["sa"] = roundf(float(st["sa"]) * k * 100.0) / 100.0
	st["atk"] = maxf(float(st["pa"]), float(st["sa"]))
	st["df"] = roundf(float(st["df"]) * k)
	st["sd"] = roundf(float(st["sd"]) * k)
	st["spd"] = roundf(float(st["spd"]) * k)
	return st


## × no dano de um golpe do tipo `type` (combat.js typeK: traitAtkType). Só com alguma trait de tipo.
static func type_atk_mul(type: String) -> float:
	if not has_type_atk:
		return 1.0
	var i := Mastery.type_index(type)
	return 1.0 + type_atk[i] if i >= 0 else 1.0


## Fração do dano a menos de um atacante dos tipos `a`/`b` (índices em Mastery.TYPES; -1 = nenhum): vale a melhor das
## duas tipagens, como a trait de companheiro (o web olha o tipo do ataque: player.js:438).
static func def_cut(a: int, b: int) -> float:
	if not has_type_def:
		return 0.0
	var cut := 0.0
	if a >= 0 and a < type_def.size():
		cut = type_def[a]
	if b >= 0 and b < type_def.size():
		cut = maxf(cut, type_def[b])
	return minf(0.7, cut)
