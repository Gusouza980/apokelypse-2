class_name AllySheet
extends RefCounted

## Ficha de um companheiro para a tela de comparação (plano companheiros-captura, T4): a mesma estrutura para quem já
## está no time (RunAlly) e para uma captura que ainda não entrou (AllyMeta), de modo que a tela compare os dois sem
## saber de onde vêm. Só lê; nada aqui altera o jogo.
##
## {dex, name, types: Array, level, bond: int, bond_name, new: bool,
##  stats: {hp, pa, sa, df, sd, spd} (com o IV aplicado, os números do Stats.play_stats),
##  iv: PackedInt32Array, iv_pct: int, attacks: Array[Dictionary], buffs: Array[Dictionary] (golpes como instâncias de
##  data/moves.json com `lvl`), traits: Array[AllyTrait]}

const STAT_KEYS: Array[String] = ["hp", "pa", "sa", "df", "sd", "spd"]
const STAT_NAMES: Array[String] = ["Vida", "Ataque", "Ataque esp.", "Defesa", "Defesa esp.", "Velocidade"]


static func of(source: Object) -> Dictionary:
	var is_meta := source is AllyMeta
	var dex := int(source.get("dex"))
	var mon := Stats.mon_of(dex)
	var iv: PackedInt32Array = source.get("iv")
	var st := Stats.play_stats(mon, iv)
	var numbers := {}
	for k in STAT_KEYS:
		numbers[k] = float(st[k])
	var out := {
		"dex": dex, "name": str(mon.get("name", "")), "types": mon.get("types", []),
		"level": 1 if is_meta else int(source.get("level")),
		"bond": int(source.get("bond")), "bond_name": bond_name(int(source.get("bond"))),
		"new": is_meta, "stats": numbers,
		"iv": iv, "iv_pct": Ivs.pct(iv), "traits": source.get("traits"),
	}
	if is_meta:
		out["attacks"] = _instances(source.get("attacks"))
		out["buffs"] = _instances(source.get("buffs"))
	else:
		out["attacks"] = (source.get("bag").get("moves") as Array).duplicate()
		out["buffs"] = (source.get("bag").get("buffs") as Array).duplicate()
	return out


static func bond_name(bond: int) -> String:
	return str((AllyRoll.data()["bond_rarity"]["names"] as Array)[clampi(bond, 0, 3)])


## Ids de golpe como instâncias no nível 1 (o que o companheiro terá ao entrar).
static func _instances(ids: Array) -> Array[Dictionary]:
	var offer := load("res://scripts/level_offer.gd") as GDScript
	var book: Dictionary = offer.call("_moves_book")
	var out: Array[Dictionary] = []
	for id in ids:
		var inst: Dictionary = (book[id] as Dictionary).duplicate(true)
		inst["lvl"] = 1
		out.append(inst)
	return out


## Tipos dos golpes de ATAQUE (sem repetir, na ordem): são eles que contam nas reações, não os tipos da espécie.
static func attack_types(moves: Array) -> Array[String]:
	var out: Array[String] = []
	for item in moves:
		var t := str((item as Dictionary).get("type", "normal"))
		if not out.has(t):
			out.append(t)
	return out


## Tipos dos golpes de ataque do jogador (MoveBag do nó do grupo "player"); vazio sem jogador.
static func player_attack_types(tree: SceneTree) -> Array[String]:
	var p := tree.get_first_node_in_group("player") if tree else null
	var bag: Node = p.get_node_or_null("MoveBag") if p else null
	return attack_types(bag.get("moves") as Array) if bag else ([] as Array[String])


## Reações do time com quem as forma: [{r: Dictionary (data/reactions.json), who: "Você + Squirtle"}], na ordem de
## data.reactions. `members` = um Array de tipos de ataque por membro (jogador primeiro); `names` = o nome de cada um.
## Carrega reactions.gd na hora (não por nome de classe): ela depende do autoload Combat e esta ficha é usada por checks
## soltos que compilam antes dos autoloads.
static func team_reaction_rows(members: Array, names: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var reactions := load("res://scripts/reactions.gd") as GDScript
	for r: Dictionary in reactions.call("team_reactions", members):
		var pairs: PackedStringArray = []
		for i in members.size():
			for j in range(i + 1, members.size()):
				if _pair_makes(members[i] as Array, members[j] as Array, str(r["id"])):
					pairs.append("%s + %s" % [names[i], names[j]])
		out.append({"r": r, "who": ", ".join(pairs)})
	return out


static func _pair_makes(a: Array, b: Array, id: String) -> bool:
	var reactions := load("res://scripts/reactions.gd") as GDScript
	for x in a:
		for y in b:
			if str((reactions.call("pair_info", str(x), str(y)) as Dictionary).get("id", "")) == id:
				return true
	return false
