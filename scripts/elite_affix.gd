class_name EliteAffix
extends Node

## Afixos do elite (plano 2026-12-08-elites, E2; js/systems/elite.js). Filho "Affix" do nó elite (WildEnemy): guarda o estado de
## cada afixo, corta o dano que chega (`on_hurt`) e roda a parte ativa (`_physics_process`: Salto, Invocador, Trampeiro, Sifão,
## Furioso). Um elite = um nó, então não é laço de massa. O desenho (aura, poças, ponto do Salto, barra) é da fatia E3 e lê
## os campos públicos daqui.

var ids: Array[String] = []
var body: Node2D
var mirror_type := -1 ## índice em Journal.types do tipo resistido (-1 = nenhum)
var mirror_t := 0.0
var shield := 0.0
var shield_max := 0.0
var refl_cd := 0.0
var blink_t := 0.0
var blink_left := -1.0 ## > 0: aviso do Salto em curso
var blink_at := Vector2.ZERO
var sum_t := 0.0
var minions := PackedInt32Array()
var pool_pos := PackedVector2Array() ## poças do Trampeiro
var pool_age := PackedFloat32Array()
var trap_t := 0.0
var sif_t := 0.0
var stolen_xp := 0
var stolen_coins := 0
var rage := 0
var hp_mul := 1.0
var dmg_mul := 1.0
var spd_mul := 1.0

var _player: Node2D
var _horde: HordeSystem
var _run: Node
var _watching := false


func setup(affixes: Array[String], hp_mul_: float, dmg_mul_: float, spd_mul_: float, _sid := -1) -> void:
	ids = affixes
	hp_mul = hp_mul_
	dmg_mul = dmg_mul_
	spd_mul = spd_mul_
	body = get_parent() as Node2D
	mirror_t = 0.0
	blink_t = Elite.p("blink_every") * Elite.p("blink_first_k")
	sum_t = Elite.p("summon_first")
	trap_t = Elite.p("trap_first")
	sif_t = Elite.p("siphon_first")
	if ids.has("rayshield"):
		shield_max = roundf(float(body.get("max_hp")) * Elite.p("shield_frac"))
		shield = shield_max
	if ids.has("mirror"):
		_watching = true
		Elite.watch_on()


func _exit_tree() -> void:
	if _watching:
		_watching = false
		Elite.watch_off()


func _ensure_refs() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _horde == null:
		_horde = get_tree().get_first_node_in_group("horde") as HordeSystem
	if _run == null:
		_run = get_tree().get_first_node_in_group("run")


## Corta o dano que o elite recebe (Espelho, Escudo de Raios, Reflexo). `nome`: golpe do jogador; `crit`: acerto crítico.
func on_hurt(amount: float, nome: String, crit: bool) -> float:
	var ty := Elite.move_type(nome)
	var cls := Elite.move_class(nome)
	if ids.has("mirror") and mirror_type >= 0 and ty == mirror_type:
		amount *= Elite.p("mirror_cut")
	if ids.has("rayshield") and shield > 0.0:
		if crit or cls == Elite.CLASS_AREA:
			var take := minf(shield, amount)
			shield -= take
			amount -= take
		else:
			amount *= Elite.p("shield_bleed")
	if ids.has("reflect") and cls == Elite.CLASS_PROJ and refl_cd <= 0.0:
		_ensure_refs()
		if _player != null and float(_player.get("hp")) > 0.0:
			refl_cd = Elite.p("reflect_cd")
			var back := minf(amount * Elite.p("reflect_frac"), float(_player.get("max_hp")) * Elite.p("reflect_cap"))
			_player.call("hurt", maxf(1.0, back), "Reflexo", Stats.NONE, ty, -1)
	return amount


func _physics_process(delta: float) -> void:
	if body == null or float(body.get("hp")) <= 0.0:
		return
	_ensure_refs()
	if refl_cd > 0.0:
		refl_cd -= delta
	# Grito de entrada (E3): o elite não ataca; os relógios dos afixos só começam depois.
	if float(body.get("hold_t")) > 0.0:
		return
	if ids.has("mirror"):
		mirror_t -= delta
		if mirror_t <= 0.0:
			mirror_t = Elite.p("mirror_every")
			mirror_type = Elite.top_type()
	var alive := _player != null and float(_player.get("hp")) > 0.0
	if ids.has("furious"):
		_rage()
	if ids.has("summoner") and alive and _near(Elite.p("act_range")):
		sum_t -= delta
		if sum_t <= 0.0:
			sum_t = Elite.p("summon_every")
			_summon()
	if ids.has("trapper"):
		_traps(delta, alive)
	if ids.has("siphon") and alive:
		_siphon(delta)
	if ids.has("blink") and alive and float(body.get("stun_t")) <= 0.0:
		_blink(delta)


func _near(r: float) -> bool:
	return body.global_position.distance_squared_to(_player.global_position) < r * r


## Furioso: +7% de velocidade e de dano por degrau de 10% de vida perdida (até 9 degraus).
func _rage() -> void:
	var steps := mini(int(Elite.p("rage_max")), floori((1.0 - float(body.get("hp")) / float(body.get("max_hp"))) * 10.0))
	if steps <= rage:
		return
	var k := pow(1.0 + Elite.p("rage_step"), float(steps - rage))
	rage = steps
	body.set("speed", float(body.get("speed")) * k)
	body.set("touch", float(body.get("touch")) * k)


## Invocador: 3 capangas da mesma espécie (vida 30%, velocidade ×1,1, dano 50%), até 6 vivos.
func _summon() -> void:
	if _horde == null:
		return
	var n := 0
	for i in range(minions.size() - 1, -1, -1):
		if Combat.is_alive(minions[i]):
			n += 1
		else:
			minions.remove_at(i)
	if Combat.common_alive() > RunConfig.diff.alive_cap + int(Elite.p("summon_cap_extra")):
		return
	var sid := 0
	var dex := int(body.get("dex"))
	for s in _horde.species_count():
		if int(_horde.species_dex[s]) == dex:
			sid = s
			break
	var cap := int(Elite.p("summon_max"))
	for k in int(Elite.p("summon_n")):
		if n >= cap:
			break
		var ang := Rng.elite.randf() * TAU
		var at := body.global_position + Vector2(cos(ang) * 34.0, sin(ang) * 26.0)
		var ref := _horde.spawn(sid, at, hp_mul * Elite.p("summon_hp"), dmg_mul * Elite.p("summon_dmg"), spd_mul * Elite.p("summon_spd"))
		if ref >= 0:
			minions.append(ref)
			n += 1


## Trampeiro: poças pegajosas perto do jogador (aviso, vida, lentidão); somem com o elite.
func _traps(delta: float, alive: bool) -> void:
	var life := Elite.p("trap_life")
	var warn := Elite.p("trap_warn")
	var rr := Elite.p("trap_r") + 6.0
	for i in range(pool_pos.size() - 1, -1, -1):
		pool_age[i] += delta
		if pool_age[i] >= life:
			pool_pos.remove_at(i)
			pool_age.remove_at(i)
		elif alive and pool_age[i] >= warn and pool_pos[i].distance_squared_to(_player.global_position) < rr * rr:
			_player.set("slow_t", maxf(float(_player.get("slow_t")), Elite.p("trap_slow_s")))
	if not alive or not _near(Elite.p("act_range")):
		return
	trap_t -= delta
	if trap_t <= 0.0 and pool_pos.size() < int(Elite.p("trap_max")):
		trap_t = Elite.p("trap_every")
		var ang := Rng.elite.randf() * TAU
		var d := Rng.elite.randf_range(0.0, Elite.p("trap_spread"))
		pool_pos.append(_player.global_position + Vector2(cos(ang) * d, sin(ang) * d * 0.8))
		pool_age.append(0.0)


## Sifão: depois de `siphon_first` s vivo, rouba XP e moedas do jogador a cada 3 s (devolve ao cair).
func _siphon(delta: float) -> void:
	if _run == null:
		return
	sif_t -= delta
	if sif_t > 0.0:
		return
	if not _near(Elite.p("siphon_range")):
		sif_t = 0.5
		return
	sif_t = Elite.p("siphon_every")
	var xp := mini(int(float(_run.get("xp"))), maxi(1, roundi(float(_run.get("xp_next")) * Elite.p("siphon_xp"))))
	var coins := mini(int(_run.get("pickup_coins")), int(Elite.p("siphon_coins")))
	if xp <= 0 and coins <= 0:
		return
	_run.set("xp", float(_run.get("xp")) - float(xp))
	_run.set("pickup_coins", int(_run.get("pickup_coins")) - coins)
	stolen_xp += xp
	stolen_coins += coins
	DamageNumbers.emit(get_tree(), _player.global_position + Vector2(-20.0, -34.0), "-%d XP" % xp, 14, Elite.color_of("siphon"), true)


## Salto: marca um ponto perto do jogador, avisa `blink_warn` s (zona de dano) e vai para lá.
func _blink(delta: float) -> void:
	if blink_left > 0.0:
		blink_left -= delta
		if blink_left <= 0.0:
			blink_left = -1.0
			body.global_position = blink_at
			blink_t = Elite.p("blink_every")
		return
	blink_t -= delta
	if blink_t > 0.0:
		return
	var hovers := bool(body.get("hovers"))
	for i in 14:
		var ang := Rng.elite.randf() * TAU
		var d := Rng.elite.randf_range(Elite.p("blink_d_lo"), Elite.p("blink_d_hi"))
		var at := _player.global_position + Vector2(cos(ang) * d, sin(ang) * d * 0.8)
		if not (preload("res://scripts/wild_enemy.gd")).can_step(at, hovers):
			continue
		blink_at = at
		blink_left = Elite.p("blink_warn")
		if _horde != null and _horde.hazards != null:
			_horde.hazards.add_zone(at, Elite.p("blink_r"), blink_left, float(body.get("touch")) * Elite.p("blink_dmg"), Elite.color_of("blink"), HazardSystem.LABEL_JUMP)
		return
	blink_t = 1.0
