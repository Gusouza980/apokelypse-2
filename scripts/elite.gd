class_name Elite
extends RefCounted

## Elite da run (plano 2026-12-08-elites; js/systems/elite.js). Dados e fábrica do elite: um selvagem em nó (WildEnemy, grupo
## "elite") com 5× a vida, 1,4× o dano, 6× o XP e 1 ou 2 afixos. Quem sorteia o calendário é o `EliteRun` (elite_run.gd).

const PATH := "res://data/elite.json"

static var _loaded := false
static var cfg: Dictionary = {}
static var affix_ids: Array[String] = []
static var clash: Dictionary = {}
static var params: Dictionary = {}

## Classe do golpe (`move_class`): 0 outro, 1 área (quebra o Escudo de Raios), 2 projétil (ativa o Reflexo).
const CLASS_AREA := 1
const CLASS_PROJ := 2
const HIST_CAP := 400
## Nome do golpe (como em Combat.hurt) → tipo (índice em Journal.types) e classe. Montado uma vez em ensure().
static var _move_type: Dictionary = {}
static var _move_class: Dictionary = {}
## Relógio do elite (s de run em passo fixo, avançado pelo EliteRun): base do histórico do Espelho.
static var clock := 0.0
## Elites com Espelho vivos: com 0 nenhum golpe é anotado.
static var watch := 0
static var _h_t := PackedFloat32Array()
static var _h_d := PackedFloat32Array()
static var _h_type := PackedInt32Array()
static var _h_n := 0
static var _sum := PackedFloat32Array()


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary:
		push_error("Elite: %s inválido" % PATH)
		return
	cfg = parsed
	for id: Variant in cfg["affixes"]:
		affix_ids.append(str(id))
	clash = cfg["clash"]
	params = cfg["params"]
	var area: Array = cfg["area_kinds"]
	var proj: Array = cfg["proj_kinds"]
	var types: Array = Journal.types
	_sum.resize(types.size())
	_h_t.resize(HIST_CAP)
	_h_d.resize(HIST_CAP)
	_h_type.resize(HIST_CAP)
	var moves: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	if moves is Dictionary:
		for id: Variant in moves:
			var m: Dictionary = moves[id]
			var nm := str(m.get("name", ""))
			if nm == "" or str(m.get("kind", "")) == "buff" or _move_type.has(nm):
				continue
			_move_type[nm] = types.find(str(m.get("type", "")))
			var k := str(m.get("kind", ""))
			_move_class[nm] = CLASS_AREA if area.has(k) else (CLASS_PROJ if proj.has(k) else 0)


static func f(key: String) -> float:
	ensure()
	return float(cfg[key])


## `n` afixos distintos que não se anulam (Reflexo × Escudo de Raios), com o `rng` dado.
static func pick_affixes(n: int, rng: RandomNumberGenerator) -> Array[String]:
	ensure()
	var pool: Array[String] = affix_ids.duplicate()
	var out: Array[String] = []
	while out.size() < n and not pool.is_empty():
		var id: String = pool.pop_at(rng.randi() % pool.size())
		var bad := false
		for o in out:
			if str(clash.get(o, "")) == id:
				bad = true
		if not bad:
			out.append(id)
	return out


static func p(key: String) -> float:
	ensure()
	return float(params[key])


## Parâmetro da entrada épica (`entrance` em data/elite.json, E3). Quem usa por quadro guarda o valor numa variável tipada.
static func en(key: String) -> float:
	ensure()
	return float((cfg["entrance"] as Dictionary)[key])


## Tipo (índice em Journal.types) do golpe `nome`, -1 se não é golpe.
static func move_type(nome: String) -> int:
	return int(_move_type.get(nome, -1))


static func move_class(nome: String) -> int:
	return int(_move_class.get(nome, 0))


## Anota um golpe do jogador no histórico do Espelho (Combat.hurt; só roda com `watch` > 0).
static func note(nome: String, dmg: float) -> void:
	var ty := move_type(nome)
	if ty < 0:
		return
	var i := _h_n % HIST_CAP
	_h_t[i] = clock
	_h_d[i] = dmg
	_h_type[i] = ty
	_h_n += 1


## Tipo que mais machucou nos últimos `mirror_window` s (-1 se nada).
static func top_type() -> int:
	_sum.fill(0.0)
	var win := p("mirror_window")
	for i in mini(_h_n, HIST_CAP):
		if clock - _h_t[i] <= win:
			_sum[_h_type[i]] += _h_d[i]
	var best := -1
	var bv := 0.0
	for k in _sum.size():
		if _sum[k] > bv:
			bv = _sum[k]
			best = k
	return best


static func watch_on() -> void:
	if watch == 0:
		_h_n = 0
	watch += 1


static func watch_off() -> void:
	watch = maxi(0, watch - 1)


## Nome do afixo ("Espelho") e cor.
static func title_of(id: String) -> String:
	ensure()
	return str((cfg["affix_info"] as Dictionary)[id]["title"])


static func color_of(id: String) -> Color:
	ensure()
	return Color(str((cfg["affix_info"] as Dictionary)[id]["color"]))


## "Espelho + Salto".
static func title_all(ids: Array[String]) -> String:
	var parts: Array[String] = []
	for id in ids:
		parts.append(title_of(id))
	return " + ".join(parts)


## Quantos afixos o elite leva no segundo `t` da run.
static func affix_count(t: float) -> int:
	return 2 if t >= f("two_affix_from") else 1


## Quantos elites podem estar vivos ao mesmo tempo no segundo `t`.
static func max_alive(t: float) -> int:
	return 2 if t >= f("second_from") else 1


## Ficha do nó a partir da ficha da espécie `def` e dos fatores do tempo (como ShinyWild.spawn): vida, dano e XP do elite.
static func info_of(def: Dictionary, hp_mul: float, dmg_mul: float, spd_mul: float) -> Dictionary:
	var info := def.duplicate(true)
	info["hp"] = float(def.get("hp", 12)) * hp_mul * f("hp_mul")
	info["dmg"] = float(def.get("dmg", 6)) * dmg_mul * f("dmg_mul")
	info["spd"] = float(def.get("spd", 56)) * spd_mul
	info["xp"] = roundi(float(def.get("xp", 4)) * f("xp_mul"))
	return info


## Cria o nó elite em `at`. Devolve o nó (ou null se a ficha ou o mundo faltam).
static func spawn(tree: SceneTree, def: Dictionary, at: Vector2, hp_mul: float, dmg_mul: float, spd_mul: float, affixes: Array[String], sid := -1) -> Node2D:
	var host: Node = tree.get_first_node_in_group("world")
	if host == null or def.is_empty():
		return null
	var body := Node2D.new()
	body.set_script(load("res://scripts/wild_enemy.gd"))
	host.add_child(body)
	body.global_position = at
	body.call("setup", info_of(def, hp_mul, dmg_mul, spd_mul))
	body.add_to_group("elite")
	body.set("affixes", affixes)
	var fx := EliteAffix.new()
	fx.name = "Affix"
	body.add_child(fx)
	fx.setup(affixes, hp_mul, dmg_mul, spd_mul, sid)
	# Visual permanente (E3): aura, poças, ponto do Salto, barra grande. Só desenho.
	var look := EliteFx.new()
	look.name = "Fx"
	body.add_child(look)
	return body


## Espólio garantido ao cair (elite.js onDie): 12 pilhas de moedas, 1 ticket, 30% de objeto e a chance de ativo da fonte "elite".
static func drop_loot(host: Node, at: Vector2, body: Node = null) -> void:
	ensure()
	var l: Dictionary = cfg["loot"]
	for i in int(l["coin_piles"]):
		var coin := Node2D.new()
		coin.set_script(preload("res://scripts/pickups.gd"))
		host.add_child(coin)
		coin.global_position = at + Vector2(Rng.loot.randf_range(-float(l["spread_x"]), float(l["spread_x"])), Rng.loot.randf_range(-float(l["spread_y"]), float(l["spread_y"])))
		coin.call("setup", "coin")
		coin.set("value", int(l["coin_value"]))
	var Wild := preload("res://scripts/wild_enemy.gd")
	Wild.drop_item(host, "ticket", at + Vector2(Rng.loot.randf_range(-20.0, 20.0), -8.0))
	if Rng.loot.randf() < float(l["item_chance"]):
		Wild.drop_held(host, false, at + Vector2(-22.0, -14.0))
	Wild.drop_actives(host, "elite", at)
	var fx := body.get_node_or_null("Affix") as EliteAffix if body != null else null
	if fx != null:
		give_back(host, at, fx.stolen_xp, fx.stolen_coins)


## Devolve o que o Sifão roubou (XP em gema, moedas em pilhas) onde o elite caiu.
static func give_back(host: Node, at: Vector2, xp: int, coins: int) -> void:
	if xp > 0:
		(preload("res://scripts/wild_enemy.gd")).drop_gem(host, at, xp)
	if coins > 0:
		var n := mini(int(p("siphon_pile_max")), coins)
		for i in n:
			var coin := Node2D.new()
			coin.set_script(preload("res://scripts/pickups.gd"))
			host.add_child(coin)
			coin.global_position = at + Vector2(Rng.loot.randf_range(-30.0, 30.0), Rng.loot.randf_range(-20.0, 20.0))
			coin.call("setup", "coin")
			coin.set("value", ceili(float(coins) / float(n)))
