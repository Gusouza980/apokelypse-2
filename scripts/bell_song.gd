class_name BellSong
extends SiteEvent

## A Torre Sino (plano docs/plans/2026-12-24-johto.md, J13; números em data/site_themes.json events.bell_song; terreno em BellLayout,
## regra dos sinos em BellChime). Dura a run toda, fora do calendário comum:
## - andar contra um sino o toca; a onda acorda o vizinho, cada um mais forte. O de ouro fere, o de vidro atordoa e puxa as
##   gemas, o de guizos dá dano e cura;
## - uma corrente de `need` sinos acorda o Grande Sino do andar: a onda dele varre o andar, dá dano por um bom tempo e abre a porta da
##   escada. Se a corrente não sair, a porta abre sozinha em `open_at`: ninguém fica preso;
## - de `shade.at` em diante a sombra do Ho-Oh passa e deixa um sino em fogo sagrado: quem o toca cura e ganha um passo;
## - cada Grande Sino acordado (`woken`) faz os sinos da luta final descansarem menos (arena_bell.gd).

const GROUP := "bell_song"
const SITE := BellLayout.SITE
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const ChestScript := preload("res://scripts/chest.gd")
const KIND_COLOR: Array[Color] = [Color("ffd873"), Color("a9f2ee"), Color("ffb3cf"), Color("fff6d6")]

## Grandes Sinos acordados nesta run (a arena lê).
static var woken := 0

var chime: BellChime
var marks: BellMarks
var awake := PackedByteArray([0, 0, 0])
var shade_t := -1.0 ## 0 a 1: a sombra do Ho-Oh atravessando; -1 = nenhuma
var shade_bell := -1
var hint := ""
var hint_s := 0.0
## Checks.
var struck := 0
var stunned := 0
var pulled := 0
var shades := 0
var usec := 0.0
var ticks := 0

var _c: Dictionary = {}
var _k: Dictionary = {}
var _hud: BellHud
var _stopped := false
var _tick := 0
var _shade_next := 0.0
var _state := PackedFloat32Array()


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_c = c
	_k = c["kinds"]
	woken = 0
	_shade_next = float(c["shade"]["at"])
	chime = BellChime.new()
	chime.name = "Chime"
	add_child(chime)
	chime.setup(c["chime"])
	for i in BellLayout.BELLS.size():
		var g := i - BellLayout.FIRST_GREAT
		chime.add(BellLayout.foot(i), BellLayout.BELLS[i].z, int(c["need"][g]) if g >= 0 else 0)
	chime.rang.connect(_on_rang)
	chime.dull.connect(_on_dull)
	_state.resize(BellLayout.BELLS.size())
	_hud = BellHud.new()
	_hud.name = "BellHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if host == null or _stopped:
		return
	marks = BellMarks.new()
	marks.name = "BellMarks"
	host.add_child(marks)
	marks.setup(self)
	for at in BellLayout.CHEST:
		var chest := Node2D.new()
		chest.set_script(ChestScript)
		host.add_child(chest)
		chest.call("setup", ChestScript.BIG, at)
	BellArenaArt.warm(host as Node2D, _hud) # o terraço e a entrada do Ho-Oh ficam prontos já (J13, entrada e arena)
	_show()


## O final começou (GymBattle): os sinos do mapa calam.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	chime.quiet()
	chime.locked = true
	shade_t = -1.0
	if is_instance_valid(marks):
		marks.queue_free()
	marks = null
	_hud.visible = false


func playing() -> bool:
	return not _stopped and marks != null and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		return
	var t0 := Time.get_ticks_usec()
	_tick += 1
	hint_s = maxf(0.0, hint_s - delta)
	BellLayout.floor_now = BellLayout.floor_at(player.global_position.y)
	chime.tick(delta, player)
	_waves()
	_doors()
	_shade(delta)
	_show()
	ticks += 1
	usec += float(Time.get_ticks_usec() - t0)


## Andar, 0 a 2, e o Grande Sino dele.
func great() -> int:
	return BellLayout.FIRST_GREAT + BellLayout.floor_now


# ---------------------------------------------------------------- ondas

func _waves() -> void:
	# Cada onda acerta a horda de três em três passos, na faixa que andou desde a última vez.
	for w in chime.w_at.size():
		var full := chime.w_r[w] >= chime.w_max[w]
		if not full and (_tick + chime.w_from[w]) % 3 != 0:
			continue
		_strike(chime.w_at[w], chime.w_mark[w], chime.w_r[w], chime.w_kind[w], chime.w_step[w])
		chime.w_mark[w] = chime.w_r[w]


func _strike(at: Vector2, r0: float, r1: float, kind: int, step: int) -> void:
	var horde := _horde()
	if horde == null:
		return
	var a := r0 * r0
	var b := r1 * r1
	var hurt_k := 0.0
	var stun_s := 0.0
	match kind:
		BellLayout.GOLD:
			hurt_k = float(_k["gold"]["foe_k"]) + float(_k["gold"]["step_k"]) * float(step - 1)
		BellLayout.GLASS:
			stun_s = float(_k["glass"]["stun_s"]) + float(_k["glass"]["step_s"]) * float(step - 1)
		BellLayout.SUZU:
			return
		BellLayout.GREAT:
			hurt_k = float(_k["great"]["foe_k"])
			stun_s = float(_k["great"]["stun_s"])
	for i in range(horde.count - 1, -1, -1):
		var d := horde.pos[i].distance_squared_to(at)
		if d < a or d >= b or (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		if stun_s > 0.0:
			horde.stun_for(i, stun_s)
			stunned += 1
		if hurt_k > 0.0:
			struck += 1
			horde.hurt(i, horde.max_hp[i] * hurt_k, "Sino")
	if hurt_k > 0.0:
		for body in Combat.enemy_nodes():
			var d := body.global_position.distance_squared_to(at)
			if d >= a and d < b:
				body.call("hurt", float(body.get("max_hp")) * float(_k["gold"]["boss_k"]), "Sino")


func _on_rang(i: int, step: int, fire: bool) -> void:
	var player := _player()
	var kind := chime.kind[i]
	var at := chime.foot[i]
	Parts.burst(get_tree(), Parts.LEAF, at + Vector2(0, -50), 6, 150.0, -PI * 0.5, TAU, Color("a84a4c"), 5.0, 0.8)
	if fire and player != null:
		_heal(player, float(_c["shade"]["heal"]))
		say("Fogo sagrado: vida e +1 passo", 2.4)
	match kind:
		BellLayout.GLASS:
			_pull(at, chime.reach)
		BellLayout.SUZU:
			if player != null:
				_heal(player, float(_k["suzu"]["heal"]))
			_boon(float(_k["suzu"]["boon"]) + float(_k["suzu"]["step_k"]) * float(step - 1), float(_k["suzu"]["boon_s"]), "GUIZOS")
		BellLayout.GREAT:
			_awake(i - BellLayout.FIRST_GREAT)


func _on_dull(i: int, step: int) -> void:
	var n := chime.need[i]
	say("Pesado demais: só acorda com uma corrente de %d sinos" % n if step == 0 else "A onda chegou fraca: %d de %d" % [step, n], 3.0)


func say(text: String, secs: float) -> void:
	hint = text
	hint_s = secs


func _heal(player: Node2D, k: float) -> void:
	player.set("hp", minf(float(player.get("max_hp")), float(player.get("hp")) + float(player.get("max_hp")) * k))
	Sfx.ui(Sfx.HEAL)


## A bênção mais forte fica: um guizo não apaga a do Grande Sino.
func _boon(k: float, secs: float, name_: String) -> void:
	if not SiteBoon.on() or SiteBoon.mul("") <= 1.0 + k or SiteBoon.left < 2.0:
		SiteBoon.grant("", 0.0, k, secs, name_)


func _pull(at: Vector2, r: float) -> void:
	for g in get_tree().get_nodes_in_group("pickup"):
		var n := g as Node2D
		if n != null and g.get("pulled") == false and n.global_position.distance_squared_to(at) < r * r:
			g.set("pulled", true)
			pulled += 1


func _awake(f: int) -> void:
	Cam.rumble_in(get_tree(), 3.0, 0.6)
	_pull(BellLayout.foot(BellLayout.FIRST_GREAT + f), chime.great_r)
	_boon(float(_k["great"]["boon"]), float(_k["great"]["boon_s"]), "GRANDE SINO")
	if awake[f] == 0:
		awake[f] = 1
		woken += 1
		var tail := "A porta da escada abriu!" if f < 2 and BellLayout.open[f] == 0 else "O Ho-Oh ouviu lá do alto" if f == 2 else "Sinos mais prontos na luta final"
		_announce("GRANDE SINO %d de 3! %s" % [woken, tail], 4.0, "shiny")
	if f < 2:
		unlock(f)


func unlock(f: int) -> void:
	if BellLayout.open[f] == 1:
		return
	BellLayout.open[f] = 1
	get_tree().call_group("clearing_map", "retile", BellLayout.STAIRS[f])
	var d := BellLayout.door(f)
	var mid := (Vector2(d.position) + Vector2(d.size) * 0.5) * 32.0
	Sfx.ui(Sfx.TEMPLE_CREAK)
	for k in 5:
		Parts.burst(get_tree(), Parts.DEBRIS, mid + Vector2(-120 + 60 * k, 10), 4, 190.0, PI * 0.5, 2.4, Color("d8b14a"), 4.0, 0.7, mid.y + 40.0)


func _doors() -> void:
	var t := float(_run.get("time"))
	for f in 2:
		if BellLayout.open[f] == 0 and t >= float(_c["open_at"][f]):
			unlock(f)
			_announce("A porta do %s se abriu" % ["salão", "mirante"][f], 3.0)


# ---------------------------------------------------------------- a sombra do Ho-Oh

func _shade(delta: float) -> void:
	var s: Dictionary = _c["shade"]
	if shade_t < 0.0:
		if float(_run.get("time")) < _shade_next:
			return
		_shade_next = float(_run.get("time")) + float(s["every"])
		var p := _player().global_position
		var best_d := INF
		shade_bell = -1
		for i in BellLayout.FIRST_GREAT:
			var d := absf(chime.foot[i].distance_to(p) - 300.0)
			if chime.state[i] == BellChime.READY and d < best_d and BellLayout.floor_at(chime.foot[i].y) == BellLayout.floor_now:
				best_d = d
				shade_bell = i
		if shade_bell < 0:
			return
		shades += 1
		shade_t = 0.0
		Sfx.ui(Sfx.LEGEND)
		say("A sombra do Ho-Oh: um sino em fogo sagrado!", 3.4)
		return
	var before := shade_t
	shade_t += delta / float(s["cross_s"])
	if before < 0.5 and shade_t >= 0.5:
		chime.ignite(shade_bell, float(s["fire_s"]))
	if shade_t >= 1.0:
		shade_t = -1.0


## Estado de cada sino para o shader das peças.
func _show() -> void:
	var diff := false
	for i in _state.size():
		var s := float(chime.state[i])
		if s == 0.0 and chime.push[i] > 0.0:
			s = 1.0
		if s != _state[i]:
			_state[i] = s
			diff = true
	if diff or _tick == 1:
		get_tree().call_group("clearing_map", "set_tower", &"bell_state", _state, true)
