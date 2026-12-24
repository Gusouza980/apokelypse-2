class_name SafariHerd
extends Node2D

## Estouro da manada da Zona Safari (peça única; 14 Tauros em arrays, um só `_draw`): `warn` s de aviso com a faixa no chão,
## que segue o jogador (ou a isca) até `lock` s antes; depois a manada cruza a faixa e atropela jogador e horda. Com uma isca
## no alcance, ela vira para a isca a `turn` rad/s: é assim que se joga a manada contra a horda. Passada a isca, segue reto.
## A faixa é o shader safari_herd_lane.gdshader; a corrida tem poeira, sombra e casco em arrays fixos.

const DEX := 128
const GROUP := "safari_herd"
const ART := preload("res://assets/maps/safari_hunt.png")
const BODY := preload("res://shaders/safari_herd_body.gdshader")
const LANE := preload("res://shaders/safari_herd_lane.gdshader")
const CameraFollow := preload("res://scripts/camera_follow.gd")
const FEET := Vector2(0, 12) ## do centro do dano ao casco
const PUFFS := 84
const PUFF_S := 0.09
const PUFF_STEP := 0.085
const PLANKS := 48 ## tábuas no ar das cercas derrubadas
const PLANK_S := 0.85
const SHADOW_W: Array[float] = [28.0, 40.0, 44.0, 40.0, 28.0]
const RUMBLE_S := 0.22 ## s entre os trancos do chão

var running := false
var warn_t := 0.0
var pos := PackedVector2Array()
var heading := 0.0
var from := Vector2.ZERO
## Checks.
var player_hits := 0
var horde_hits := 0
var turned := 0.0

var _hunt: SafariHunt
var _c: Dictionary = {}
var _lock := 0.8
var _spd := 430.0
var _width := 230.0
var _far := 900.0
var _r := 28.0
var _dmg := 30.0
var _horde_dmg := 90.0
var _tick := 0.1
var _turn := 1.5
var _bait_r2 := 0.0
var _life := 6.0
var _t := 0.0
var _hit_t := 0.0
var _passed := false
var _hits := PackedInt32Array()
var _tex: Texture2D
var _frame := Vector2(32, 32)
var _frames := 1
var _anchor := Vector2(32, 48)
var _bodies: Node2D ## os Tauros, com o material da profundidade; a poeira e as sombras ficam no nó da manada
var _lane: Polygon2D
var _lane_mat: ShaderMaterial
var _lane_a := 0.0
var _run_t := 0.0
var _rumble_t := 0.0
var _puff_t := 0.0
var _puff_i := 0
var _puff_at := PackedVector2Array()
var _puff_born := PackedFloat32Array()
var _order := PackedInt32Array()
var _map: Node
var _fell := PackedVector2Array()
var _plank_at := PackedVector2Array()
var _plank_v := PackedVector2Array()
var _plank_born := PackedFloat32Array()
var _plank_i := 0


func start(hunt: SafariHunt, c: Dictionary, target: Vector2, angle: float, dmg_k: float, horde_k: float) -> void:
	_hunt = hunt
	add_to_group(GROUP)
	warn_t = float(c["warn"])
	_lock = float(c["lock"])
	_spd = float(c["spd"])
	_width = float(c["width"])
	_far = float(c["far"])
	_r = float(c["r"])
	_dmg = float(c["dmg"]) * dmg_k
	_horde_dmg = float(c["horde_dmg"]) * horde_k
	_tick = float(c["tick"])
	_turn = float(c["turn"])
	_bait_r2 = float(c["bait_r"]) * float(c["bait_r"])
	_life = float(c["life"])
	heading = angle
	from = target - Vector2.from_angle(angle) * _far
	pos.resize(int(c["n"]))
	_hits.resize(64)
	z_index = 4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var walk: Dictionary = SiteEvent.book(DEX).get("Walk", {})
	_tex = load("res://assets/pokemon/%d/Walk.png" % DEX) as Texture2D
	if walk.has("w") and walk.has("h"):
		_frame = Vector2(float(walk["w"]), float(walk["h"]))
	_frames = maxi(1, int(_tex.get_width() / _frame.x))
	_anchor = Vector2(float(walk.get("ax", _frame.x * 0.5)), float(walk.get("ay", _frame.y * 0.75))) * 2.0
	_puff_at.resize(PUFFS)
	_puff_born.resize(PUFFS)
	_puff_born.fill(-99.0)
	for i in pos.size():
		_order.append(i)
	_plank_at.resize(PLANKS)
	_plank_v.resize(PLANKS)
	_plank_born.resize(PLANKS)
	_plank_born.fill(-99.0)
	_map = get_tree().get_first_node_in_group("clearing_map")
	_lane_a = heading
	_make_lane()
	_make_bodies()


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	_bodies.queue_redraw()
	_show(delta)
	if not running:
		warn_t -= delta
		if warn_t > _lock:
			var goal := _hunt.herd_target()
			if from.distance_squared_to(goal) > 1.0:
				heading = from.angle_to_point(goal)
		if warn_t <= 0.0:
			_launch()
		return
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	_steer(delta)
	var step := Vector2.from_angle(heading) * _spd * delta
	for i in pos.size():
		pos[i] += step
	_break_fences()
	_hit_t -= delta
	if _hit_t <= 0.0:
		_hit_t = _tick
		_trample()


## Só desenho: o chão treme cada vez mais forte, a faixa acompanha a mira e os cascos levantam poeira.
func _show(delta: float) -> void:
	_rumble_t -= delta
	if _rumble_t <= 0.0:
		_rumble_t = RUMBLE_S
		CameraFollow.kick_in(get_tree(), (6.0 if running else 2.0 + 3.0 * clampf(_t / 3.0, 0.0, 1.0)) * EliteFx.shake_k(get_tree()))
	if running:
		_run_t += delta
		_puff_t -= delta
		if _puff_t <= 0.0:
			_puff_t = PUFF_S
			_puff()
	else:
		_lane_a = heading
	if _lane.visible:
		_sync_lane()
		_lane.visible = _run_t < 1.5


func _launch() -> void:
	running = true
	var fwd := Vector2.from_angle(heading)
	var side := fwd.orthogonal()
	for i in pos.size():
		var across := (Rng.elite.randf() - 0.5) * _width
		pos[i] = from - fwd * (float(i / 3) * 62.0 + Rng.elite.randf() * 24.0) + side * across
	Sfx.ui(Sfx.BOSS)


func _steer(delta: float) -> void:
	var bait := _hunt.bait
	if _passed or not is_instance_valid(bait):
		return
	var lead := pos[0]
	var to := bait.global_position - lead
	if to.length_squared() > _bait_r2:
		return
	if to.length_squared() < 48.0 * 48.0:
		_passed = true
		return
	var add := clampf(angle_difference(heading, to.angle()), -_turn * delta, _turn * delta)
	turned += absf(add)
	# A manada gira em torno de quem puxa a frente: a formação vira junta.
	heading += add
	for i in range(1, pos.size()):
		pos[i] = lead + (pos[i] - lead).rotated(add)


## Cerca sob os cascos cai até o fim da run (desenho e base juntos). A manada não sente: rota, velocidade e dano são os mesmos.
func _break_fences() -> void:
	if _map == null:
		return
	for i in pos.size():
		SafariLayout.fell(pos[i] + FEET, _r, _fell)
	if _fell.is_empty():
		return
	_map.call("safari_fell", _fell)
	Sfx.at(Sfx.BREAK, _fell[0])
	var fwd := Vector2.from_angle(heading)
	for at in _fell:
		for k in 9:
			_plank_at[_plank_i] = at + Vector2((k - 4) * 20.0, -8.0)
			_plank_v[_plank_i] = fwd * (90.0 + (k * 37) % 110) + Vector2((k * 53) % 90 - 45.0, -150.0 - (k * 71) % 130)
			_plank_born[_plank_i] = _t - (k % 3) * 0.03
			_plank_i = (_plank_i + 1) % PLANKS
	_fell.clear()


func _trample() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var lim := _r + 12.0
	for i in pos.size():
		if player != null and player.global_position.distance_squared_to(pos[i]) < lim * lim and player.has_method("hurt"):
			player.call("hurt", _dmg, "Tauros", Stats.PHYSICAL)
			player_hits += 1
		var found := Combat.each_in_circle(pos[i], _r, _hits, false)
		for k in found:
			if Combat.is_alive(_hits[k]):
				Combat.hurt(_hits[k], _horde_dmg, "Tauros")
				horde_hits += 1


# ---------------------------------------------------------------- desenho

## Faixa no chão: um quad por baixo de todo mundo; no aviso acompanha a mira, na corrida se desfaz.
func _make_lane() -> void:
	_lane = Polygon2D.new()
	_lane.name = "Lane"
	_lane.z_as_relative = false
	_lane.z_index = -3 # acima do chão e do capim, abaixo dos corpos
	var hy := _width * 0.5 + 16.0
	_lane.polygon = PackedVector2Array([Vector2(-40, -hy), Vector2(_far * 2.0, -hy), Vector2(_far * 2.0, hy), Vector2(-40, hy)])
	_lane_mat = ShaderMaterial.new()
	_lane_mat.shader = LANE
	_lane_mat.set_shader_parameter("width", _width)
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null:
		_lane_mat.set_shader_parameter("field", map.call("relief_texture"))
	_lane.material = _lane_mat
	add_child(_lane)
	_sync_lane()


func _make_bodies() -> void:
	_bodies = Node2D.new()
	_bodies.name = "Bodies"
	var mat := ShaderMaterial.new()
	mat.shader = BODY
	mat.set_shader_parameter("frame_h", _frame.y)
	mat.set_shader_parameter("anchor_y", _anchor.y * 0.5)
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null:
		mat.set_shader_parameter("field", map.call("relief_texture"))
	_bodies.material = mat
	_bodies.draw.connect(_draw_bodies)
	add_child(_bodies)


func _sync_lane() -> void:
	_lane.global_position = from
	_lane.rotation = _lane_a
	_lane_mat.set_shader_parameter("from", from)
	_lane_mat.set_shader_parameter("fwd", Vector2.from_angle(_lane_a))
	_lane_mat.set_shader_parameter("clock", _t)
	_lane_mat.set_shader_parameter("heat", 1.0 if warn_t <= _lock else 0.0)
	_lane_mat.set_shader_parameter("fade", clampf(minf(_t * 5.0, 1.0) if not running else 1.0 - _run_t * 0.7, 0.0, 1.0))


## Uma baforada por Tauros a cada PUFF_S, no lugar do casco; a mais velha dá a vaga.
func _puff() -> void:
	for i in pos.size():
		_puff_at[_puff_i] = pos[i] + FEET + Vector2(float((_puff_i * 7) % 5) * 6.0 - 12.0, float((_puff_i * 3) % 4) * 3.0 - 4.0)
		_puff_born[_puff_i] = _t - float(i % 3) * 0.03
		_puff_i = (_puff_i + 1) % PUFFS


func _draw() -> void:
	if not running:
		return
	for k in PUFFS:
		var f := int((_t - _puff_born[k]) / PUFF_STEP)
		if f >= 0 and f < 6:
			draw_texture_rect_region(ART, Rect2((_puff_at[k] / 2.0).round() * 2.0 - Vector2(32, 40), Vector2(64, 64)), Rect2(f * 32, 72, 32, 32))
	for k in PLANKS:
		var age := _t - _plank_born[k]
		if age < PLANK_S:
			var u := floorf(age / 0.05) * 0.05
			var p := _plank_at[k] + _plank_v[k] * u + Vector2(0, 420.0 * u * u)
			draw_texture_rect_region(ART, Rect2((p / 2.0).round() * 2.0 - Vector2(16, 16), Vector2(32, 32)), Rect2(144 + (int(age * 14.0) + k) % 4 * 16, 108, 16, 16))
	for i in pos.size():
		var foot := _foot(i)
		for row in 5: # sombra em degraus de 2 px
			var w := SHADOW_W[row]
			draw_rect(Rect2(foot.x - w * 0.5, foot.y - 6.0 + row * 2.0, w, 2), Color(0.10, 0.04, 0.10, 0.42))


func _foot(i: int) -> Vector2:
	return ((pos[i] + FEET) / 2.0).round() * 2.0


func _draw_bodies() -> void:
	if not running:
		return
	# De trás para a frente (inserção: a ordem quase não muda de um quadro para o outro).
	for i in range(1, _order.size()):
		var who := _order[i]
		var j := i - 1
		while j >= 0 and pos[_order[j]].y > pos[who].y:
			_order[j + 1] = _order[j]
			j -= 1
		_order[j + 1] = who
	var dir := PmdSprite.dir_from_angle(heading)
	for i in _order:
		var f := (int(_t * 14.0) + i * 3) % _frames
		# O corpo pula no meio da passada.
		var hop := 4.0 if f % 4 == 1 else (2.0 if f % 4 == 2 else 0.0)
		_bodies.draw_texture_rect_region(_tex, Rect2(_foot(i) - _anchor - Vector2(0, hop), _frame * 2.0), Rect2(Vector2(float(f), float(dir)) * _frame, _frame))
