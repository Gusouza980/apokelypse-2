class_name AllyTrait
extends RefCounted

## Uma trait de vínculo de companheiro (plano companheiros-captura, T1; web: ally-traits.js parse): família, tipo ou
## golpe (quando a família pede), raridade (0 Comum … 4 Lendária) e o valor já lido da tabela de `data/allies.json`.
## `id` é o texto "família:extra:raridade" do web (ex.: "hp:4", "typeAtk:fire:3", "learn:ember:2"), que serve para
## guardar e comparar.

var fam := ""
var type_id := ""
var move_id := ""
var rarity := 0
## Valor cru da tabela: porcentagem inteira (8 = 8%), unidades (vida, vagas, projéteis) ou 1 (tutor).
var value := 0.0
var kind := "" ## "flat", "pct", "count" ou "move" (data/allies.json)


## Valor como fração (0,08) para as famílias em %, ou o número cru para as demais.
func amount() -> float:
	return value / 100.0 if kind == "pct" else value


func id() -> String:
	if move_id != "":
		return "%s:%s:%d" % [fam, move_id, rarity]
	if type_id != "":
		return "%s:%s:%d" % [fam, type_id, rarity]
	return "%s:%d" % [fam, rarity]


## Chave que impede duas traits iguais no mesmo companheiro: família (e tipo ou golpe).
func dup_key() -> String:
	if fam == "learn":
		return "learn:" + move_id
	if type_id != "":
		return "%s:%s" % [fam, type_id]
	return fam
