class_name Stats
extends RefCounted

## Atributos do parceiro e categorias dos golpes (js/systems/stats.js e js/data/ivs.js apply; plano
## ivs-e-bolas-do-gacha, T6). Cada golpe é físico ou especial (`cat` em moves.json); os físicos pegam o
## Ataque da espécie (`pa`) e os especiais o Ataque Especial (`sa`), os dois já com o IV aplicado.

const PHYSICAL := 0
const SPECIAL := 1
const NONE := -1
const DEFAULT_DEF := 75.0

## Pokédex por número, lida uma vez (CLAUDE.md 2.3). Também serve o Charmander (_mon) e as defesas.
static var _dex_by: Dictionary = {}


## 0 físico, 1 especial, -1 sem categoria (potenciadores).
static func cat_index(cat: String) -> int:
	if cat == "physical":
		return PHYSICAL
	if cat == "special":
		return SPECIAL
	return NONE


## Atributos que o parceiro leva para a run: os da espécie (pokedex.json) vezes o multiplicador do IV
## de cada um (ivs.js apply). `atk` é o maior dos dois ataques. Sem maestria, shiny nem papel evolutivo:
## o port não tem esses sistemas.
## `shiny_mul`: fator do brilhante (Balance.shiny.stat_mul = 1,15, util.js playStats): vida, ataque físico, ataque especial e velocidade; as defesas não mudam.
static func play_stats(mon: Dictionary, iv: PackedInt32Array, shiny_mul := 1.0) -> Dictionary:
	var atk := float(mon.get("atk", 1.0))
	var pa := float(mon.get("pa", atk))
	var sa := float(mon.get("sa", atk))
	pa = roundf(roundf(pa * Ivs.mul(iv[Ivs.ATK]) * 100.0) / 100.0 * shiny_mul * 100.0) / 100.0
	sa = roundf(roundf(sa * Ivs.mul(iv[Ivs.SPA]) * 100.0) / 100.0 * shiny_mul * 100.0) / 100.0
	return {
		"hp": roundf(roundf(float(mon.get("hp", 88.0)) * Ivs.mul(iv[Ivs.HP])) * shiny_mul),
		"pa": pa, "sa": sa, "atk": maxf(pa, sa),
		"df": roundf(float(mon.get("df", DEFAULT_DEF)) * Ivs.mul(iv[Ivs.DEF])),
		"sd": roundf(float(mon.get("sd", DEFAULT_DEF)) * Ivs.mul(iv[Ivs.SDF])),
		"spd": roundf(roundf(float(mon.get("spd", 105.0)) * Ivs.mul(iv[Ivs.SPD])) * shiny_mul),
	}


## A espécie `dex` do pokedex.json ({} se não existe).
static func mon_of(dex: int) -> Dictionary:
	if _dex_by.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
		if parsed is Array:
			for item in parsed:
				if item is Dictionary:
					_dex_by[int(item.get("dex", 0))] = item
	return _dex_by.get(dex, {})


## Fator do dano para quem tem a defesa `def` (stats.js guard): 1 com a média (75), até 22 % menos com
## muita defesa e até 25 % mais com pouca. Calculado ao carregar, nunca por golpe.
static func guard(def: float) -> float:
	var bal := (Engine.get_main_loop() as SceneTree).root.get_node("Balance")
	var ref: float = bal.get("guard_ref")
	return clampf(pow(ref / maxf(5.0, def), float(bal.get("guard_exp"))), float(bal.get("guard_lo")), float(bal.get("guard_hi")))


## Fatores [físico, especial] de quem tem essas defesas (para o dano que ele recebe).
static func guards(df: float, sd: float) -> PackedFloat32Array:
	return PackedFloat32Array([guard(df), guard(sd)])


## Fatores [físico, especial] da espécie `dex` (sem o IV: inimigos não têm).
static func guards_of_dex(dex: int) -> PackedFloat32Array:
	var mon := mon_of(dex)
	return guards(float(mon.get("df", DEFAULT_DEF)), float(mon.get("sd", DEFAULT_DEF)))


## Lado forte (stats.js sideOf): especial se o Ataque Especial é maior que o Ataque; empate, físico.
static func side_of_dex(dex: int) -> int:
	var mon := mon_of(dex)
	if not mon.has("pa") or not mon.has("sa"):
		return PHYSICAL
	return SPECIAL if float(mon["sa"]) > float(mon["pa"]) else PHYSICAL
