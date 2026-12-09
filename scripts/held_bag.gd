class_name HeldBag
extends Node

## Objetos equipáveis da run (plano 2026-12-08-itens, B2; js/systems/items.js). Filho do Charmander; nasce vazio a cada
## run. Guarda o que está equipado e soma os efeitos de atributo (aplicados em Charmander.rebuild_stats). Os ganchos de
## combate (B3) leem `has_hook`. Sem laço quente: tudo é recalculado só quando a lista muda.

signal changed
## Chegou um objeto e não há espaço: a tela de troca responde com `swap_pick(slot)` (ou -1 para descartar).
signal swap_requested(item: int)

const GROUP := "held_bag"

var owned: Array[int] = []
var _pending := HeldItems.NONE
var _queued: Array[int] = []

# Agregados (recalculados em `_recalc`).
var atk := 1.0
var cd := 1.0
var spd := 1.0
var xp := 1.0
var coin := 1.0
var magnet := 1.0
var radius := 1.0
var phys := 1.0
var spec := 1.0
var elite := 1.0
var reduce := 0.0
var reduce_root := 0.0 ## Evolitis: só enquanto o Pokémon está na forma inicial
var crit := 0.0
var crit_dmg := 0.0
var count := 0
var luck := 0
var regen_pct := 0.0
var type_mul := {} ## tipo → multiplicador (objetos de tipo)
var _hooks := {}

## Ganchos de combate (items.js): bools para o laço quente não consultar o Dictionary.
var active := false ## há algum objeto equipado
var h_bell := false
var h_stun := false
var h_chain := false
var h_orb := false
var h_thorns := false
var h_metro := false
var h_crystal := false
var h_wrock := false ## Rocha do Clima
var escape_on := false ## Sino de Fuga: vida baixa
var metro_bonus := 0.0
var _bell_budget := 4.0
var _orb_cd := 0.0
var _sash_cd := 0.0
var _clay_cd := 0.0
var _balloon_cd := 0.0
var _balloon_first := true
var _berry_used := false
var _feather_used := false
var _out := PackedInt32Array()

@onready var _player: Node = get_parent()


func _ready() -> void:
	add_to_group(GROUP)
	HeldItems.ensure()
	_out.resize(16)
	_recalc(false)


static func of(tree: SceneTree) -> HeldBag:
	return tree.get_first_node_in_group(GROUP) as HeldBag


func capacity() -> int:
	return clampi(Upgrades.run_held_slots, 1, 4)


func has_hook(h: String) -> bool:
	return _hooks.has(h)


func param(h: String, key: String, fallback := 0.0) -> float:
	return float(_hooks.get(h, {}).get(key, fallback))


func has_item(i: int) -> bool:
	return owned.has(i)


## Tipos úteis ao build (tipos do Pokémon e dos golpes) para o sorteio dos objetos de tipo.
func useful_types() -> Dictionary:
	var out := {}
	if _player == null:
		return out
	var mon: Dictionary = Stats.mon_of(int(_player.get("species")))
	for t: Variant in mon.get("types", []):
		out[str(t)] = true
	var mb: Node = _player.get("bag")
	if mb != null:
		for mv: Variant in mb.get("moves"):
			var t := str((mv as Dictionary).get("type", ""))
			if t != "":
				out[t] = true
	return out


## Equipa se houver espaço; senão guarda para a tela de troca. Devolve true se equipou na hora.
func offer(item: int) -> bool:
	if item < 0 or owned.has(item):
		return false
	if owned.size() < capacity():
		owned.append(item)
		_recalc()
		return true
	if _pending != HeldItems.NONE:
		_queued.append(item)
		return false
	_pending = item
	swap_requested.emit(item)
	return false


func pending() -> int:
	return _pending


## Recarga do objeto com gancho `hook` para a HUD (B5): segundos que faltam (Faixa Focus, Argila Leve, Balão de Ar),
## INF se já foi gasto na run (Baga Oran, Pluma Resistente) e 0 se está pronto ou não tem recarga. Só lê; sem alocar.
func recharge_left(hook: String) -> float:
	match hook:
		"sash":
			return _sash_cd
		"clay":
			return _clay_cd
		"balloon":
			return 0.0 if _balloon_first else _balloon_cd
		"berry":
			return INF if _berry_used else 0.0
		"feather":
			return INF if _feather_used else 0.0
	return 0.0


## Resposta da tela de troca: slot ≥ 0 troca por esse espaço; -1 descarta o novo.
func swap_pick(slot: int) -> void:
	if _pending != HeldItems.NONE and slot >= 0 and slot < owned.size():
		owned[slot] = _pending
	_pending = HeldItems.NONE
	_recalc()
	if not _queued.is_empty():
		var nxt: int = _queued.pop_front()
		_pending = nxt
		swap_requested.emit(nxt)


func _recalc(rebuild := true) -> void:
	atk = 1.0; cd = 1.0; spd = 1.0; xp = 1.0; coin = 1.0; magnet = 1.0; radius = 1.0
	phys = 1.0; spec = 1.0; elite = 1.0
	reduce = 0.0; reduce_root = 0.0; crit = 0.0; crit_dmg = 0.0; count = 0; luck = 0; regen_pct = 0.0
	type_mul = {}
	_hooks = {}
	var types := {}
	if _player != null:
		for t: Variant in Stats.mon_of(int(_player.get("species"))).get("types", []):
			types[str(t)] = true
	for i in owned:
		var m: Dictionary = HeldItems.muls[i]
		atk *= float(m.get("atk", 1.0)); cd *= float(m.get("cd", 1.0)); spd *= float(m.get("spd", 1.0))
		xp *= float(m.get("xp", 1.0)); coin *= float(m.get("coin", 1.0)); magnet *= float(m.get("magnet", 1.0))
		radius *= float(m.get("radius", 1.0)); phys *= float(m.get("phys", 1.0)); spec *= float(m.get("spec", 1.0))
		elite *= float(m.get("elite", 1.0))
		var a: Dictionary = HeldItems.adds[i]
		if HeldItems.conds[i] == "root_form":
			reduce_root += float(a.get("reduce", 0.0))
		else:
			reduce += float(a.get("reduce", 0.0))
		crit += float(a.get("crit", 0.0)); crit_dmg += float(a.get("crit_dmg", 0.0))
		count += int(a.get("count", 0)); luck += int(a.get("luck", 0)); regen_pct += float(a.get("regen_pct", 0.0))
		var rt: Dictionary = HeldItems.regen_types[i]
		if not rt.is_empty():
			regen_pct += float(rt["hi"]) if types.has(str(rt["type"])) else float(rt["lo"])
		var ty: String = HeldItems.types[i]
		if ty != "":
			type_mul[ty] = float(type_mul.get(ty, 1.0)) * HeldItems.type_boost
		var h: String = HeldItems.hooks[i]
		if h != "":
			_hooks[h] = HeldItems.params[i]
	active = not owned.is_empty()
	h_bell = _hooks.has("bell")
	h_stun = _hooks.has("stun")
	h_chain = _hooks.has("chain")
	h_orb = _hooks.has("lifeorb")
	h_thorns = _hooks.has("thorns")
	h_metro = _hooks.has("metro")
	h_crystal = _hooks.has("crystal")
	h_wrock = _hooks.has("weatherrock")
	if _player != null:
		_player.set("weather_immune", h_wrock)
	if not h_metro:
		metro_bonus = 0.0
	set_physics_process(active)
	# Evolitis: o Pokémon da run não evolui no port, então vale sempre (a forma inicial é a única).
	reduce += reduce_root
	Upgrades.run_held_coin = coin
	Upgrades.run_held_luck = luck
	changed.emit()
	if rebuild and _player != null and _player.has_method("rebuild_stats"):
		_player.call("rebuild_stats")


## Multiplicador por golpe (lido uma vez por lançamento, em Combat.attack_mul): físico/especial, tipo e Metrônomo.
func cast_mul(cat: int, type: String) -> float:
	var m := 1.0 + metro_bonus
	if cat == Stats.PHYSICAL:
		m *= phys
	elif cat == Stats.SPECIAL:
		m *= spec
	if type != "" and not type_mul.is_empty():
		m *= float(type_mul.get(type, 1.0))
	if h_wrock and Weather.kind != "":
		m *= param("weatherrock", "mul", 1.0) # Rocha do Clima: +20% com clima (player.js:210)
	return m


func _is_elite(ref: int) -> bool:
	if ref >= 0:
		return false
	var n: Node = Combat.node_of(ref)
	return n != null and (n.is_in_group("boss") or n.is_in_group("legend") or n.is_in_group("elite"))


## Chefes e lendários levam o bônus da Presa Navalha.
func elite_mul(ref: int) -> float:
	return elite if elite != 1.0 and _is_elite(ref) else 1.0


## Depois de um acerto do jogador em `ref` (Combat.strike): Concha Sino, Pedra do Rei, Cadeia de Raios, Orbe da Vida.
func on_hit(ref: int, dmg: float, crit: bool) -> void:
	var p := _player as Node2D
	if p == null:
		return
	if h_bell:
		var heal := minf(dmg * param("bell", "frac"), minf(_bell_budget, param("bell", "cap")))
		if heal > 0.0 and float(p.get("hp")) < float(p.get("max_hp")):
			_bell_budget -= heal
			p.set("hp", minf(float(p.get("max_hp")), float(p.get("hp")) + heal))
	if h_stun and Combat.is_alive(ref) and not Combat.is_heavy(ref) and Rng.combat.randf() < param("stun", "chance"):
		Combat.stun(ref, param("stun", "secs"))
	if h_chain and crit and Combat.is_alive(ref):
		var n := Combat.each_in_circle(Combat.pos(ref), param("chain", "reach"), _out, false)
		var left := int(param("chain", "count"))
		for k in n:
			if left <= 0:
				break
			if _out[k] != ref:
				Combat.hurt(_out[k], dmg * param("chain", "frac"), "Cadeia de Raios")
				left -= 1
	if h_orb and _orb_cd <= 0.0:
		_orb_cd = 0.5 # o web cobra por ataque; aqui no máximo a cada 0,5 s para não depender de cada acerto
		p.set("hp", maxf(1.0, float(p.get("hp")) - param("lifeorb", "cost") * float(p.get("max_hp"))))


## Abate do jogador: Metrônomo soma, Sino de Cristal cura (`big` = chefe ou lendário).
func on_kill(big: bool) -> void:
	if h_metro:
		metro_bonus = minf(param("metro", "cap"), metro_bonus + param("metro", "step"))
	if h_crystal and _player != null:
		var mx := float(_player.get("max_hp"))
		_player.set("hp", minf(mx, float(_player.get("hp")) + mx * (param("crystal", "big") if big else param("crystal", "small"))))


## Antes de o Charmander perder vida: Balão de Ar esquiva (devolve -1); Faixa Focus e Pluma seguram o golpe mortal.
func incoming(taken: float) -> float:
	var hp := float(_player.get("hp"))
	if _hooks.has("balloon") and (_balloon_first or _balloon_cd <= 0.0):
		_balloon_first = false
		_balloon_cd = param("balloon", "cool")
		return -1.0
	if taken >= hp:
		if _hooks.has("sash") and _sash_cd <= 0.0:
			_sash_cd = param("sash", "cool")
			_player.call("grace", param("sash", "grace"))
			return maxf(0.0, hp - 1.0)
		if _hooks.has("feather") and not _feather_used:
			_feather_used = true
			var mx := float(_player.get("max_hp"))
			_player.call("grace", param("feather", "grace"))
			return -(mx * param("feather", "heal")) - 2.0 # negativo < -1: cura em vez de dano (ver Charmander.hurt)
	return taken


## Depois de o Charmander perder vida: Metrônomo zera, Argila Leve, Baga Oran, Capacete Áspero.
func after_hit(taken: float) -> void:
	metro_bonus = 0.0
	var mx := float(_player.get("max_hp"))
	if _hooks.has("clay") and _clay_cd <= 0.0 and taken > param("clay", "frac") * mx:
		_clay_cd = param("clay", "cool")
		_player.call("add_shield", param("clay", "secs"))
	var hp := float(_player.get("hp"))
	if _hooks.has("berry") and not _berry_used and hp > 0.0 and hp < param("berry", "below") * mx:
		_berry_used = true
		_player.set("hp", minf(mx, hp + param("berry", "heal") * mx))
	if h_thorns:
		var lvl := 1.0
		var run := get_tree().get_first_node_in_group("run")
		if run != null and run.get("level") != null:
			lvl = float(run.get("level"))
		Combat.hit_circle((_player as Node2D).global_position, param("thorns", "reach"), param("thorns", "base") + param("thorns", "per_level") * lvl, "Capacete Áspero")


func _physics_process(delta: float) -> void:
	_orb_cd = maxf(0.0, _orb_cd - delta)
	_sash_cd = maxf(0.0, _sash_cd - delta)
	_clay_cd = maxf(0.0, _clay_cd - delta)
	_balloon_cd = maxf(0.0, _balloon_cd - delta)
	if h_bell:
		_bell_budget = minf(param("bell", "cap"), _bell_budget + param("bell", "rate") * delta)
	var hp := float(_player.get("hp"))
	var mx := float(_player.get("max_hp"))
	if _hooks.has("burn"):
		_player.set("hp", maxf(1.0, hp - param("burn", "rate") * mx * delta))
	if _hooks.has("lum") and float(_player.get("slow_t")) > 0.0:
		_player.set("slow_t", 0.0)
	if _hooks.has("escape"):
		var low := hp < param("escape", "below") * mx
		if low != escape_on:
			escape_on = low
			_player.call("rebuild_stats")
