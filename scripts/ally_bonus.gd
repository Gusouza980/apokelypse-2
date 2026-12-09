class_name AllyBonus
extends RefCounted

## Soma das traits dos companheiros no time, aplicada ao jogador (plano companheiros-captura, T2; web:
## ally-traits.js apply). Valores multiplicativos (dano, velocidade, recarga, área, experiência, moedas) acumulam como
## no web (cada trait vale ×(1 + v)); os somados (vida, redução, projéteis, orbes) somam.

var hp := 0.0
var atk := 1.0
var spd := 1.0
var cd := 1.0
var area := 1.0
var xp := 1.0
var coins := 1.0
var dr := 0.0
var shots := 0
var orbit := 0
var crit := 0.0
## Vínculo Duplo: chance somada de escolher duas cartas ao subir de nível (ally-traits.js `double`).
var double_pick := 0.0
## Vínculos de vaga (raridade 5): +1 espaço de golpe, de potenciador e de melhoria por trait.
var slot_dmg := 0
var slot_buf := 0
var slot_stat := 0
## Dano extra por tipo de golpe e dano recebido a menos por tipo de atacante (frações).
var type_atk: Dictionary = {}
var type_def: Dictionary = {}
## Golpes que o Tutor deixa o jogador aprender ao subir de nível.
var learn: Dictionary = {}


func add(t: AllyTrait) -> void:
	var v := t.amount()
	match t.fam:
		"hp":
			hp += v
		"atk":
			atk *= 1.0 + v
		"spd":
			spd *= 1.0 + v
		"cdr":
			cd *= 1.0 - v
		"area":
			area *= 1.0 + v
		"xp":
			xp *= 1.0 + v
		"coins":
			coins *= 1.0 + v
		"dr":
			dr += v
		"shots":
			shots += int(v)
		"crit":
			crit += v
		"orbit":
			orbit += int(v)
		"double":
			double_pick += v
		"slotDmg":
			slot_dmg += int(v)
		"slotBuf":
			slot_buf += int(v)
		"slotStat":
			slot_stat += int(v)
		"typeAtk":
			type_atk[t.type_id] = float(type_atk.get(t.type_id, 0.0)) + v
		"typeDef":
			type_def[t.type_id] = float(type_def.get(t.type_id, 0.0)) + v
		"learn":
			learn[t.move_id] = true


## Soma as traits de todos os companheiros.
static func total(allies: Array) -> AllyBonus:
	var out := AllyBonus.new()
	for ally in allies:
		for t: AllyTrait in (ally.traits as Array[AllyTrait]):
			out.add(t)
	return out
