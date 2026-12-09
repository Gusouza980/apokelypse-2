class_name Vitamins
extends RefCounted

## Vitaminas (js/data/vitamins.js; plano 2026-12-09-naturezas-e-vitaminas). Ao pular a carta de nível, saem duas
## vitaminas ao acaso (ou, com `identity_chance`, duas opções de identidade: troca extra, veto extra ou baga amarga); a
## escolhida vale só nesta run. As doses ficam no parceiro (`vit_stacks`, um PackedInt32Array na ordem de data/vitamins.json)
## e entram na mesma camada dos IVs e da natureza: os atributos da espécie que o charmander.gd guarda em _apply_species
## (ataques e defesas) e o rebuild_stats (vida e velocidade). Nada disto roda por quadro: só ao escolher e ao refazer
## os atributos. Valores rebalanceados (ver o plano): cada dose ≈ metade da carta de atributo equivalente, teto `cap`.

const HP := 0
const PA := 1
const DF := 2
const SA := 3
const SD := 4
const SPD := 5

static var list: Array[Dictionary] = []
static var identity: Array[Dictionary] = []
static var cap := 10
static var pair := 2
static var identity_chance := 0.08
static var _index: Dictionary = {}
static var _amount := PackedFloat32Array()
static var _icons: Dictionary = {}


static func ensure() -> void:
	if not list.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/vitamins.json"))
	if not (parsed is Dictionary):
		push_error("vitamins.json ilegível")
		return
	var d: Dictionary = parsed
	cap = int(d.get("cap", 10))
	pair = int(d.get("pair", 2))
	identity_chance = float(d.get("identity_chance", 0.08))
	for item in d.get("list", []):
		_index[str(item["id"])] = list.size()
		list.append(item)
		_amount.append(float(item.get("amount", 0.0)))
	for item in d.get("identity", []):
		identity.append(item)


## Doses zeradas (uma posição por vitamina).
static func empty() -> PackedInt32Array:
	ensure()
	var out := PackedInt32Array()
	out.resize(list.size())
	return out


static func index_of(id: String) -> int:
	ensure()
	return int(_index.get(id, -1))


static func info(id: String) -> Dictionary:
	ensure()
	var i := index_of(id)
	if i >= 0:
		return list[i]
	for item in identity:
		if str(item["id"]) == id:
			return item
	return {}


static func amount(i: int) -> float:
	ensure()
	return _amount[i] if i >= 0 and i < _amount.size() else 0.0


## Vida máxima a mais (Mais PS).
static func hp_bonus(stacks: PackedInt32Array) -> float:
	return _doses(stacks, HP) * amount(HP)


## Fator do Ataque (Proteína) e do At. Especial (Cálcio) da espécie: 1 + 5% por dose.
static func pa_mul(stacks: PackedInt32Array) -> float:
	return 1.0 + _doses(stacks, PA) * amount(PA)


static func sa_mul(stacks: PackedInt32Array) -> float:
	return 1.0 + _doses(stacks, SA) * amount(SA)


## Defesa (Ferro) e Def. Especial (Zinco) a somar na defesa da espécie.
static func df_add(stacks: PackedInt32Array) -> float:
	return _doses(stacks, DF) * amount(DF)


static func sd_add(stacks: PackedInt32Array) -> float:
	return _doses(stacks, SD) * amount(SD)


## Fator da velocidade (Carbos): 1 + 4% por dose.
static func spd_mul(stacks: PackedInt32Array) -> float:
	return 1.0 + _doses(stacks, SPD) * amount(SPD)


static func _doses(stacks: PackedInt32Array, i: int) -> float:
	return float(mini(stacks[i], cap)) if i < stacks.size() else 0.0


## O que o pular oferece (vitamins.js rollSkip): com `identity_chance`, 2 das 3 de identidade; senão `pair` vitaminas
## diferentes entre as que não chegaram ao teto (se faltar, completa com as de identidade). Cartas {kind: "vitamin", id}.
static func roll_skip(stacks: PackedInt32Array, rng: RandomNumberGenerator) -> Array[Dictionary]:
	ensure()
	var out: Array[Dictionary] = []
	var pool: Array[String] = []
	if rng.randf() >= identity_chance:
		for i in list.size():
			if i >= stacks.size() or stacks[i] < cap:
				pool.append(str(list[i]["id"]))
	_pick_into(out, pool, rng)
	if out.size() < pair:
		var extra: Array[String] = []
		for item in identity:
			extra.append(str(item["id"]))
		_pick_into(out, extra, rng)
	return out


static func _pick_into(out: Array[Dictionary], pool: Array[String], rng: RandomNumberGenerator) -> void:
	while out.size() < pair and not pool.is_empty():
		var k := rng.randi() % pool.size()
		out.append({"kind": "vitamin", "id": pool[k]})
		pool.remove_at(k)


## Ícone (24 px do web para as vitaminas; o desenho de UiIcons para as de identidade).
static func icon(id: String) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var item := info(id)
	var path := str(item.get("icon", "berry"))
	var tex: Texture2D = load(path) as Texture2D if path.begins_with("res://") else UiIcons.stat_icon(path)
	_icons[id] = tex
	return tex
