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
