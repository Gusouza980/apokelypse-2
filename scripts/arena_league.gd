extends Node

## Um único perigo por vez. A horda e a arena usam a mesma geometria, em px de mundo.
const Parts := preload("res://scripts/fx_particles.gd")
const FX := preload("res://shaders/league_event.gdshader")
const COLORS := [Color("91f6ff"), Color("ffae61"), Color("db96ff"), Color("ffdf79")]
const EXTENT := 810.0
static var _book: Dictionary = {}
var _run: Node
var _map: Node
var _player: Node2D
var _rift: Node
var _camera: Camera2D
var _arena: GymArena
var _stage := -1
var _battle := false
var _rage := false
var _quad: Polygon2D
var _mat: ShaderMaterial
var _air: GPUParticles2D
var _warn := 0.0
var _active := 0.0
var _every := 0.0
var _width := 0.0
var _spacing := 0.0
var _radius := 0.0
var _wind := 0.0
var _slow := 0.0
var _damage := 0.0
var _title := ""
var _hint := ""
var _sound := 0
var _rage_interval := 1.0
var _cycle := 0
var _clock := 0.0
var _hit := false
var _axis := Vector2.RIGHT


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if _book.is_empty():
		_book = JSON.parse_string(FileAccess.get_file_as_string("res://data/league_halls.json"))
	_map = get_tree().get_first_node_in_group("clearing_map")
	_run = get_tree().get_first_node_in_group("run")
	_rift = _run.get_node_or_null("Rift")
	_quad = Polygon2D.new()
	_quad.polygon = PackedVector2Array([Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)])
	_quad.scale = Vector2.ONE * EXTENT
	_quad.z_as_relative = false
	_quad.z_index = -1
	_mat = ShaderMaterial.new()
	_mat.shader = FX
	_quad.material = _mat
	_quad.hide()
	add_child(_quad)
	set_physics_process(false)


func watch(run: Node) -> void:
	run.connect("league_changed", _change)
	_air = GPUParticles2D.new()
	_air.amount = 115
	_air.lifetime = 4.0
	_air.preprocess = 3.0
	_air.local_coords = false
	_air.visibility_rect = Rect2(-1400, -900, 2800, 1800)
	_air.z_index = 3
	_air.fixed_fps = 20
	add_child(_air)


func _change(stage: int, battle: bool) -> void:
	stop()
	if stage < 0 or stage >= COLORS.size():
		_air.emitting = false
		return
	# A neve, as brasas, os fogos-fátuos e as faíscas atravessam a entrada do líder.
	if battle:
		return
	_map.call("dress_league_hall", stage, _book.stages[stage])
	if stage > 0:
		Sfx.ui(Sfx.SURGE)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(970, 570, 0)
	pm.particle_flag_disable_z = true
	pm.gravity = [Vector3(8,35,0), Vector3(9,-16,0), Vector3(-4,-12,0), Vector3(-115,21,0)][stage]
	pm.scale_min = 2.0
	pm.scale_max = 4.0
	pm.color = Color(COLORS[stage], 0.65)
	_air.process_material = pm
	_air.restart()
	var cfg := get_node("/root/RunConfig")
	_start(stage, float(cfg.call("boss_dmg_mul")) * float(cfg.get("threat")))


func setup(arena: GymArena, _cfg: Dictionary, dmg_k: float) -> void:
	_battle = true
	_arena = arena
	_arena.floor_material().set_shader_parameter("reliefs", load("res://assets/maps/league_reliefs.png"))
	_camera = Camera2D.new()
	add_child(_camera)
	_frame_arena()
	get_viewport().size_changed.connect(_frame_arena)
	_camera.make_current()
	_mat.set_shader_parameter("disc", Vector3(arena.center.x, arena.center.y, arena.radius - ArenaGrid.RING))
	_start(arena.gym.league_stage, dmg_k)


## Deixa a faixa do chefe acima do disco e a barra dos golpes abaixo dele.
func _frame_arena() -> void:
	var view := get_viewport().get_visible_rect().size
	var z := minf(view.x * 0.94, view.y * 0.69) / (2.0 * _arena.radius)
	_camera.zoom = Vector2.ONE * z
	_camera.global_position = _arena.center - Vector2(0.0, view.y * 0.034 / z)


func _start(stage: int, dmg_k: float) -> void:
	_stage = stage
	var c: Dictionary = _book.stages[stage]
	_title = c.name
	_hint = c.hint
	_sound = Sfx.shot_id("nova", c.kind)
	_warn = c.warn_s
	_active = c.active_s
	_damage = c.damage * dmg_k
	_width = c.width
	_every = c.every_s * (float(_book.arena_interval_k) if _battle else 1.0)
	_spacing = _book.spacing
	_radius = _book.ring_radius
	_rage_interval = _book.rage_interval_k
	_slow = _book.slow_s
	_wind = _book.wind_speed
	_cycle = 0
	_clock = -_every * 0.55
	_mat.set_shader_parameter("stage", stage)
	_mat.set_shader_parameter("width_px", _width)
	_mat.set_shader_parameter("spacing", _spacing)
	_mat.set_shader_parameter("tint", COLORS[stage])
	set_physics_process(true)


func set_rage(on: bool) -> void:
	_rage = on


func stop() -> void:
	if _battle and is_instance_valid(_player):
		var follow := _player.get_node_or_null("Camera") as Camera2D
		if follow != null:
			follow.make_current()
	set_physics_process(false)
	_quad.hide()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	if _air != null:
		_air.global_position = _player.global_position
	if _rift != null and _rift.call("busy"):
		_quad.hide()
		_clock = -_every * 0.55
		return
	if _run.get("state") != "playing" or bool(_player.get("down")):
		return
	var prev := _clock
	_clock += delta
	if _clock < 0.0:
		return
	if prev < 0.0:
		_hit = false
		_axis = Vector2.from_angle(float(_cycle % 4) * PI / 4.0)
		_quad.global_position = _player.global_position
		_quad.rotation = _axis.angle()
		_quad.show()
		_run.call("announce", "%s\n%s" % [_title, _hint], _warn, "boss")
		Sfx.at(Sfx.shot_id("buff", "psychic"), _quad.global_position)
	if _clock >= _warn + _active:
		_quad.hide()
		_cycle += 1
		_clock -= _every * (_rage_interval if _rage else 1.0)
		return
	var t := (_clock - _warn) / _active
	var ring := _radius * (1.0 - maxf(t, 0.0))
	_mat.set_shader_parameter("progress", t if t >= 0.0 else _clock / _warn - 1.0)
	_mat.set_shader_parameter("ring", ring)
	if t < 0.0:
		return
	if prev < _warn:
		Sfx.at(_sound, _quad.global_position)
		if _stage == 1:
			Sfx.ui(Sfx.QUAKE)
			for k in range(-1, 2):
				Parts.burst(get_tree(), Parts.DEBRIS, _quad.global_position + _axis * k * _spacing,
					16, 180.0, -PI * 0.5, PI, COLORS[_stage], 4.0, 0.48)
	if _stage == 3:
		_player.global_position = _map.call("push_out", _player.global_position + _axis * _wind * delta, 12.0)
	if not _hit and touches((_player.global_position - _quad.global_position).rotated(-_quad.rotation), ring):
		_hit = true
		if _stage == 0:
			_player.set("slow_t", maxf(float(_player.get("slow_t")), _slow))
		_player.call("hurt_area", _damage, _title)


## O evento da câmara está avisando ou ferindo agora? (GymMon adia os golpes grandes dos kits.)
func busy() -> bool:
	return is_physics_processing() and _quad.visible and _clock >= 0.0 and _clock < _warn + _active


func touches(p: Vector2, ring: float) -> bool:
	if absf(p.x) > EXTENT or absf(p.y) > EXTENT:
		return false
	match _stage:
		0:
			return minf(absf(p.y), absf(absf(p.y) - _spacing)) <= _width
		1:
			var x := clampf(roundf(p.x / _spacing), -1.0, 1.0) * _spacing
			return p.distance_squared_to(Vector2(x, 0)) <= _width * _width
		2:
			var inner := maxf(0.0, ring - _width)
			return p.length_squared() >= inner * inner and p.length_squared() <= (ring + _width) * (ring + _width)
	return minf(absf(p.x), absf(p.y)) <= _width
