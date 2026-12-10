extends Node2D

## Laboratório da Ilha Nova, a arena do Mewtwo. Com `cave` (plano kanto, fatia K7: SiteTheme.mewtwo_arena "cave", a Caverna
## Cerúlea), o mesmo roteiro vira o santuário de cristal: as cápsulas viram pilares de cristal que se apagam drenados, as telas
## viram cristais na parede, a porta vira a boca da gruta com a cortina de cristal que se abre, os cabos viram fios de água que
## o Mewtwo ergue e o chão (lab_floor.gdshader `cave`) vira leito de cristal com o rio subterrâneo em volta.
## O roteiro acompanha o tempo local de js/systems/lab-fx.js (segundos depois do teleporte):
## as funções de tempo (_pose, _path, _hover, _lit, _frag_at, camera_at, bars, darkness) são as
## mesmas do port. O visual é o da fatia docs/plans/2026-11-29-mewtwo-surgimento-epico.md:
## piso, parede e luz num shader (lab_floor), brilho aditivo numa camada filha (Glow), onda de
## choque que entorta a tela (psy_shock) e partículas GPU só durante a cinemática.

const TS := 32.0
const RB := 24.0
const RP := 3.7
const DOOR_W := 2.6
const DOOR_H := 4.6
const NCAP := 16
const NFRAG := 44
const SCALE := 4.0

const CHASE0 := 0.25
const CHASE1 := 2.15
const OFF := 2.45
const EMERG := 3.05
const DOOR0 := 3.55
const DOOR1 := 5.05
const SIL := 5.1
const WALK0 := 5.7
const WALK1 := 8.7
const HAND := 9.1
const PUSH := 10.0
const PUSH_END := 11.0
const EYES := 11.8
const SURGE := 12.3
const WAVE := 13.8
const LOWER := 15.0
const FALL := 15.6
const TILT := 16.0
const BACK := 16.7
const END := 17.7

const ST: Array[Color] = [
	Color("#06080d"), Color("#0c1018"), Color("#131a26"), Color("#1c2434"),
	Color("#273148"), Color("#35425e"), Color("#48587a"), Color("#62749a"), Color("#8196bc"),
]
const CY := Color("#2ec0cf")
const CY_SOFT := Color("#7ae8ec")
const PU := Color("#a47cff")
const PU_SOFT := Color("#cdb0ff")
const PU_HOT := Color("#f0e6ff")
const PU_DEEP := Color("#7b5cff")
const AMB := Color("#85691a")
const GRV: Array[float] = [5.0, 8.4, 12.6, 17.4, 21.4]
const SCREEN_U: Array[float] = [-19.4, -16.3, -12.6, -8.4, 8.4, 12.6, 16.3, 19.4]
const FLOOR_HALF := 1800.0
const MAX_LIGHTS := 24
const WISPS := 3

const GLOW_TEX := preload("res://assets/vfx/glow.png")
const SPARK_TEX := preload("res://assets/vfx/spark.png")
const SMOKE_TEX := preload("res://assets/vfx/smoke.png")
const FLOOR_SHADER := preload("res://shaders/lab_floor.gdshader")
const SHOCK_SHADER := preload("res://shaders/psy_shock.gdshader")

var _L := 99.0
var _anim_t := 0.0
var _anim_name := ""
var _caps: Array[Dictionary] = []
var _frags: Array[Dictionary] = []
var _cabs: Array[Dictionary] = []
var _walk: Texture2D
var _charge: Texture2D
var _fight := false
## Santuário de cristal da Caverna Cerúlea (definido antes de entrar na árvore; plano kanto, K7).
var cave := false

# camadas de visual
var _floor: Node2D
var _floor_mat: ShaderMaterial
var _glow: Node2D
var _shock: Node2D
var _shock_mat: ShaderMaterial
var _shock_size := 0.0
var _fx: Node2D
var _aura_fx: GPUParticles2D
var _dust_fx: GPUParticles2D
var _fall_fx: GPUParticles2D
var _drain_fx: Array[GPUParticles2D] = []
var _cable_fx: Array[GPUParticles2D] = []
var _cable_tips := PackedVector2Array()
var _ring_buf := PackedFloat32Array()
var _lit_buf := PackedFloat32Array()
# degradês verticais como textura: retângulos com a mesma textura entram no mesmo lote de desenho
var _tex_down: Texture2D
var _tex_up: Texture2D


func _ready() -> void:
	z_index = -1
	_walk = load("res://assets/pokemon/150/Walk.png")
	_charge = load("res://assets/pokemon/150/Charge.png")
	_build()
	_build_looks()
	_make_layers()


func arm(at: Vector2) -> void:
	global_position = at
	_L = 0.0
	_fight = false
	visible = false
	# A cinemática roda com a árvore pausada: partículas e camadas precisam processar.
	process_mode = Node.PROCESS_MODE_ALWAYS


func set_local(L: float, dt: float) -> void:
	visible = true
	var pose := _pose(L)
	var name := str(pose["name"])
	if name != _anim_name:
		_anim_name = name
		_anim_t = 0.0
	if float(pose["speed"]) > 0.0:
		_anim_t += dt * float(pose["speed"])
	var prev := _L
	_L = L
	_update_floor(L, pose)
	_update_fx(prev, L, pose)
	_update_shock(L)
	queue_redraw()
	_glow.queue_redraw()


func settle() -> void:
	_fight = true
	_L = 99.0
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	if _fx:
		_fx.queue_free()
		_fx = null
		_aura_fx = null
		_dust_fx = null
		_fall_fx = null
		_drain_fx.clear()
		_cable_fx.clear()
	_shock.visible = false
	_update_floor(_L, _pose(_L))
	queue_redraw()
	_glow.queue_redraw()


## Fontes de luz da cena em coordenadas de mundo, para a camada de tela da cinemática
## (mewtwo_intro.gd abre buracos no breu e soma brilho). Devolve quantas foram escritas.
## pos: x, y, raio, força. col: rgb, brilho somado.
func lights(L: float, pos: PackedVector4Array, col: PackedVector4Array) -> int:
	var n := 0
	var here := global_position
	var pose := _pose(L)
	if bool(pose["vis"]) and not _fight:
		var feet: Vector2 = here + (pose["at"] as Vector2)
		var aura := float(pose["aura"])
		n = _put_light(pos, col, n, feet + Vector2(0, -60), 150.0 + 90.0 * aura, 0.55 + 0.5 * aura, PU_SOFT, 1.0)
		var hp := _hands(L)
		if hp > 0.01:
			for sg in [-1.0, 1.0]:
				n = _put_light(pos, col, n, feet + Vector2(sg * 52.0, -50), 70.0 * hp, 0.5 * hp, PU_HOT, 1.2)
	var open := _door_open(L)
	if open > 0.01:
		n = _put_light(pos, col, n, here + Vector2(0, -RB * TS - DOOR_H * TS * 0.4), 150.0 + 140.0 * open, 0.95 * open * _door_fade(L), Color(0.85, 0.75, 1.0), 1.0)
	var lamp := _lamp(L)
	if lamp > 0.05:
		n = _put_light(pos, col, n, here + _lamp_at(), 95.0, 0.75 * lamp, PU, 1.0)
	if L >= WAVE and L < WAVE + 2.0:
		var k := 1.0 - _smooth((L - WAVE) / 2.0)
		n = _put_light(pos, col, n, here, maxf(80.0, (L - WAVE) * 520.0), 0.45 * k, PU_SOFT, 0.6)
	if L < OFF + 0.22:
		var live := 1.0 - clampf((L - OFF) / 0.22, 0.0, 1.0)
		for s in SCREEN_U.size():
			n = _put_light(pos, col, n, here + _screen_at(s), 80.0, 0.6 * live, CY if s % 2 == 0 else PU, 0.8)
	for i in _caps.size():
		var lit := _lit_buf[i] if _lit_buf.size() > i else 0.0
		if lit > 0.15:
			n = _put_light(pos, col, n, here + (_caps[i]["p"] as Vector2) + Vector2(0, -40), 95.0, 0.65 * lit, _glass(i), 0.9)
	return n


## Compressão do ar antes da onda (lab-fx.js drawLight): 0..1.
func surge(L: float) -> float:
	if _fight or L < SURGE or L >= WAVE:
		return 0.0
	return _smooth((L - SURGE) / (WAVE - SURGE))


func camera_at(L: float) -> Dictionary:
	var here := global_position
	var feet := here + _path(L)
	var at := here
	var zoom := 1.0
	if L < OFF:
		at = Vector2(lerpf(here.x - 230.0, here.x + 230.0, _smooth(L / OFF)), here.y - 600.0)
	elif L < WALK0:
		var k := _smooth((L - OFF) / 1.0)
		at = Vector2(lerpf(here.x + 230.0, here.x, k), here.y - 600.0)
	elif L < WALK1 + 0.3:
		at = Vector2(lerpf(here.x, feet.x, 0.6), minf(feet.y + 140.0 + (L - WALK0) * 4.0, here.y - 30.0))
	elif L < EYES:
		at = here + Vector2(0, -30)
		zoom = 1.04
	elif L < SURGE:
		var k2 := _smooth((L - EYES) / 0.55)
		at = here + Vector2(0, lerpf(-30.0, -62.0, k2))
		zoom = lerpf(1.04, 1.32, k2)
	elif L < WAVE:
		at = here + Vector2(0, -58)
		zoom = 1.32 + 0.04 * sin((L - SURGE) * 2.0)
	elif L < LOWER:
		var k3 := _smooth((L - WAVE) / 1.2)
		at = here + Vector2(0, lerpf(-58.0, -20.0, k3))
		zoom = lerpf(1.32, 1.1, k3)
	elif L < BACK:
		at = here + Vector2(0, -20)
		zoom = 1.1
	else:
		var k4 := _smooth((L - BACK) / (END - BACK))
		at = here + Vector2(0, lerpf(-20.0, 48.0, k4))
		zoom = lerpf(1.1, 1.0, k4)
	return {"at": at, "zoom": zoom}


func bars(L: float) -> float:
	if L < DOOR0 + 0.5:
		return 0.0
	var inn := clampf((L - DOOR0 - 0.5) / 0.8, 0.0, 1.0)
	var out := 1.0 - clampf((L - BACK) / 0.8, 0.0, 1.0) if L >= BACK else 1.0
	return inn * out


func darkness(L: float) -> float:
	if L >= 99.0:
		return 0.0
	if L < OFF:
		return 0.55
	if L < SURGE:
		return lerpf(0.72, 0.62, _smooth((L - OFF) / 2.0))
	if L < BACK:
		return lerpf(0.62, 0.4, _smooth((L - SURGE) / 2.5))
	return lerpf(0.4, 0.12, _smooth((L - BACK) / (END - BACK + 0.5)))


func eyes() -> Dictionary:
	if _fight or _L < EYES:
		return {"k": 0.0}
	var pose := _pose(_L)
	if not bool(pose["vis"]):
		return {"k": 0.0}
	var feet: Vector2 = global_position + (pose["at"] as Vector2)
	return {
		"k": float(pose["eyes"]),
		"a": feet + Vector2(-18, -112),
		"b": feet + Vector2(18, -112),
	}


func _process(_delta: float) -> void:
	if not _fight:
		return
	_keep("player")
	_keep("finale")


func _keep(group: String) -> void:
	var limit := (RB - 1.15) * TS
	for node in get_tree().get_nodes_in_group(group):
		var body := node as Node2D
		if body == null:
			continue
		var off := body.global_position - global_position
		if off.length() > limit:
			body.global_position = global_position + off.normalized() * limit


func _draw() -> void:
	var L := _L
	if cave:
		_draw_grotto(L)
		_draw_wall_crystals(L)
	else:
		_draw_door(L)
		_draw_screens(L)
	# sombras primeiro, todas com a mesma textura (um lote só)
	for i in _caps.size():
		_shadow((_caps[i]["p"] as Vector2) + Vector2(0, 6), 26.0, 9.0, 0.8)
	for frag in _frags:
		var st := _frag_at(frag, L)
		var z := float(st["z"])
		_shadow((st["p"] as Vector2) + Vector2(0, 2), 8.0 + z * 0.04, 3.5 + z * 0.015, clampf(0.7 - z * 0.004, 0.2, 0.7))
	for i in _caps.size():
		if cave:
			_draw_pillar(i, L)
		else:
			_draw_capsule(i, L)
	_draw_cables(L)
	for frag in _frags:
		_draw_frag(frag, L)
	if not _fight:
		_draw_mew(L)


# ---------------------------------------------------------------- camadas

func _make_layers() -> void:
	_tex_down = _vtex(Color.WHITE, Color(0.35, 0.35, 0.35))
	_tex_up = _vtex(Color(0.35, 0.35, 0.35), Color.WHITE)
	_lit_buf.resize(NCAP)
	_ring_buf.resize(GRV.size())
	_cable_tips.resize(_cabs.size())
	_floor = Node2D.new()
	_floor.name = "Floor"
	_floor.show_behind_parent = true
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = FLOOR_SHADER
	_floor.material = _floor_mat
	_floor.draw.connect(_draw_floor_quad)
	add_child(_floor)
	var cpos := PackedVector2Array()
	var ctint := PackedVector3Array()
	for i in _caps.size():
		cpos.append(_caps[i]["p"])
		var g := _glass(i)
		ctint.append(Vector3(g.r, g.g, g.b))
	_floor_mat.set_shader_parameter("caps_pos", cpos)
	_floor_mat.set_shader_parameter("caps_tint", ctint)
	_floor_mat.set_shader_parameter("cave", 1.0 if cave else 0.0)
	_glow = Node2D.new()
	_glow.name = "Glow"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_shock = Node2D.new()
	_shock.name = "Shock"
	_shock.z_as_relative = false
	_shock.z_index = 40
	_shock_mat = ShaderMaterial.new()
	_shock_mat.shader = SHOCK_SHADER
	_shock.material = _shock_mat
	_shock.visible = false
	_shock.draw.connect(_draw_shock_quad)
	add_child(_shock)
	_make_fx()


func _make_fx() -> void:
	_fx = Node2D.new()
	_fx.name = "CineFx"
	add_child(_fx)
	# faíscas da aura subindo do corpo (lab-fx.js: 14/s, 40/s depois do SURGE)
	_aura_fx = _emitter(80, 0.9, SPARK_TEX, true, _ramp(PU_HOT, PU_SOFT, PU_DEEP))
	var am := _aura_fx.process_material as ParticleProcessMaterial
	am.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	am.emission_box_extents = Vector3(34, 45, 0)
	am.direction = Vector3(0, -1, 0)
	am.spread = 18.0
	am.initial_velocity_min = 20.0
	am.initial_velocity_max = 60.0
	am.damping_min = 8.0
	am.damping_max = 16.0
	am.scale_min = 0.18
	am.scale_max = 0.4
	# poeira e estilhaços subindo do chão entre o SURGE e a onda
	_dust_fx = _emitter(110, 1.4, SPARK_TEX, false, _ramp(Color(0.8, 0.7, 1.0), Color(0.54, 0.59, 0.69), Color(0.3, 0.32, 0.4)))
	var dm := _dust_fx.process_material as ParticleProcessMaterial
	dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dm.emission_box_extents = Vector3(520, 286, 0)
	dm.direction = Vector3(0, -1, 0)
	dm.spread = 12.0
	dm.initial_velocity_min = 30.0
	dm.initial_velocity_max = 90.0
	dm.gravity = Vector3(0, -20, 0)
	dm.scale_min = 0.12
	dm.scale_max = 0.3
	# poeira da queda dos fragmentos (no anel onde eles flutuam)
	_fall_fx = _emitter(260, 1.1, SMOKE_TEX, false, _ramp(Color(0.6, 0.62, 0.72, 0.5), Color(0.45, 0.48, 0.58, 0.35), Color(0.3, 0.32, 0.4, 0.0)))
	_fall_fx.one_shot = true
	_fall_fx.explosiveness = 0.92
	_fall_fx.emitting = false
	var fm := _fall_fx.process_material as ParticleProcessMaterial
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	fm.emission_ring_axis = Vector3(0, 0, 1)
	fm.emission_ring_radius = 20.0 * TS
	fm.emission_ring_inner_radius = 13.0 * TS
	fm.emission_ring_height = 0.0
	fm.spread = 180.0
	fm.initial_velocity_min = 20.0
	fm.initial_velocity_max = 90.0
	fm.damping_min = 40.0
	fm.damping_max = 80.0
	fm.gravity = Vector3(0, -10, 0)
	fm.scale_min = 0.5
	fm.scale_max = 1.1
	# drenagem: faíscas ciano das cápsulas (até 4 ao mesmo tempo)
	for i in 4:
		var e := _emitter(26, 0.4, SPARK_TEX, true, _ramp(Color.WHITE, CY_SOFT, CY))
		var m := e.process_material as ParticleProcessMaterial
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(14, 45, 0)
		m.direction = Vector3(0, -1, 0)
		m.spread = 30.0
		m.initial_velocity_min = 5.0
		m.initial_velocity_max = 40.0
		m.scale_min = 0.12
		m.scale_max = 0.26
		_drain_fx.append(e)
	# faíscas nas pontas dos cabos erguidos
	for i in _cabs.size():
		var e := _emitter(8, 0.3, SPARK_TEX, true, _ramp(Color.WHITE, Color("#9ff4f0"), CY))
		var m := e.process_material as ParticleProcessMaterial
		m.direction = Vector3(0, -1, 0)
		m.spread = 60.0
		m.initial_velocity_min = 20.0
		m.initial_velocity_max = 80.0
		m.gravity = Vector3(0, 260, 0)
		m.scale_min = 0.1
		m.scale_max = 0.22
		_cable_fx.append(e)


func _emitter(amount: int, life: float, tex: Texture2D, additive: bool, ramp: GradientTexture1D) -> GPUParticles2D:
	var e := GPUParticles2D.new()
	e.amount = amount
	e.lifetime = life
	e.texture = tex
	e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	e.local_coords = false
	e.emitting = false
	e.visibility_rect = Rect2(-2200, -2200, 4400, 4400)
	if additive:
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		e.material = add
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.gravity = Vector3.ZERO
	m.color_ramp = ramp
	m.scale_curve = FireVfx.shrink()
	e.process_material = m
	_fx.add_child(e)
	return e


func _ramp(a: Color, b: Color, c: Color) -> GradientTexture1D:
	var c0 := a
	c0.a = 0.0
	var c3 := c
	c3.a = 0.0
	return FireVfx.ramp(PackedColorArray([c0, a, b, c3]), PackedFloat32Array([0.0, 0.12, 0.55, 1.0]))


func _update_floor(L: float, pose: Dictionary) -> void:
	for i in _caps.size():
		var lit := _lit(i, L)
		if int(_caps[i]["v"]) == 3:
			lit *= 0.2
		_lit_buf[i] = lit
	for r in GRV.size():
		_ring_buf[r] = _ring_alpha(L, GRV[r])
	var m := _floor_mat
	m.set_shader_parameter("caps_lit", _lit_buf)
	m.set_shader_parameter("rings", _ring_buf)
	m.set_shader_parameter("fight", 1.0 if _fight else 0.0)
	if _fight:
		m.set_shader_parameter("mew", Vector4.ZERO)
		m.set_shader_parameter("hands", Vector4.ZERO)
		m.set_shader_parameter("power", 0.0)
		m.set_shader_parameter("door", 0.0)
		m.set_shader_parameter("lamp", 0.35)
		m.set_shader_parameter("wave", Vector2.ZERO)
		m.set_shader_parameter("plat", 0.0)
		return
	var ground: Vector2 = pose["ground"]
	var vis := 1.0 if bool(pose["vis"]) else 0.0
	m.set_shader_parameter("mew", Vector4(ground.x, ground.y, float(pose["aura"]), vis))
	m.set_shader_parameter("hands", Vector4(_hands(L), 0, 0, 0))
	m.set_shader_parameter("power", 1.0 - clampf((L - OFF) / 0.22, 0.0, 1.0))
	m.set_shader_parameter("door", _door_open(L) * _door_fade(L))
	m.set_shader_parameter("lamp", _lamp(L))
	var wave := Vector2.ZERO
	if L >= WAVE and L <= WAVE + 2.0:
		wave = Vector2((L - WAVE) * 520.0, 1.0 - _smooth((L - WAVE) / 2.0))
	m.set_shader_parameter("wave", wave)
	var plat := 0.0
	if L >= SURGE:
		plat = 0.9 * _smooth((L - SURGE) / 0.7)
	if L >= FALL:
		plat = lerpf(plat, 0.3, _smooth((L - FALL) / 1.2))
	if L >= PUSH:
		plat += 0.7 * exp(-(L - PUSH) * 3.0)
	m.set_shader_parameter("plat", plat)


func _update_fx(prev: float, L: float, pose: Dictionary) -> void:
	if _fx == null:
		return
	var here := global_position
	var vis := bool(pose["vis"])
	var feet: Vector2 = here + (pose["at"] as Vector2)
	var aura_on := vis and L >= WALK0 and L < BACK + 0.6
	_aura_fx.global_position = feet + Vector2(0, -45)
	_aura_fx.amount_ratio = 1.0 if L >= SURGE else 0.35
	_aura_fx.emitting = aura_on
	_dust_fx.global_position = here
	_dust_fx.emitting = L >= SURGE and L < WAVE + 0.3
	var want: Array[bool] = [false, false, false, false]
	for cap in _caps:
		var drain := float(cap["drain"])
		if L > drain and L < drain + 0.8:
			var slot := int(cap["rank"]) % 4
			want[slot] = true
			_drain_fx[slot].global_position = here + (cap["p"] as Vector2) + Vector2(0, -55)
	for s in 4:
		_drain_fx[s].emitting = want[s]
	for c in _cabs.size():
		var on := L > WALK0 and L < FALL and _cable_k(_cabs[c], L) > 0.5
		_cable_fx[c].global_position = here + _cable_tips[c]
		_cable_fx[c].emitting = on
	_fall_fx.global_position = here
	if prev < FALL and L >= FALL and L - prev < 0.25:
		_fall_fx.restart()


func _update_shock(L: float) -> void:
	var active := false
	var radius := 0.0
	var power := 0.0
	var at := Vector2.ZERO
	if L >= PUSH and L < PUSH + 1.05:
		var u := (L - PUSH) / 1.05
		radius = lerpf(20.0, 1100.0, _ease(u))
		power = 14.0 * (1.0 - u)
		at = Vector2(0, -20)
		active = true
	elif L >= WAVE and L < WAVE + 1.6:
		var u2 := (L - WAVE) / 1.6
		radius = lerpf(20.0, 1500.0, _ease(u2))
		power = 24.0 * (1.0 - u2)
		active = true
	if _fight:
		active = false
	_shock.visible = active
	if not active:
		return
	_shock.position = at
	_shock_mat.set_shader_parameter("radius", radius)
	_shock_mat.set_shader_parameter("width", 50.0 + radius * 0.06)
	_shock_mat.set_shader_parameter("strength", power)
	_shock_mat.set_shader_parameter("fade", 1.0)
	_shock_size = radius + 160.0
	_shock.queue_redraw()


func _draw_floor_quad() -> void:
	_floor.draw_rect(Rect2(-FLOOR_HALF, -FLOOR_HALF, FLOOR_HALF * 2.0, FLOOR_HALF * 2.0), Color.WHITE)


func _draw_shock_quad() -> void:
	_shock.draw_rect(Rect2(-_shock_size, -_shock_size, _shock_size * 2.0, _shock_size * 2.0), Color.WHITE)


# ---------------------------------------------------------------- peças (mistura normal)

## Retângulo com degradê vertical: cor cheia em cima (ou embaixo, com up) e 35% na outra ponta.
func _vgrad(r: Rect2, col: Color, up: bool = false) -> void:
	draw_texture_rect(_tex_up if up else _tex_down, r, false, col)


func _vtex(top: Color, bottom: Color) -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([top, bottom])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 4
	t.height = 32
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	return t


## Sombra suave no chão: o brilho radial pintado de preto (mistura normal, entra em lote).
func _shadow(at: Vector2, rx: float, ry: float, alpha: float) -> void:
	draw_texture_rect(GLOW_TEX, Rect2(at - Vector2(rx, ry) * 1.3, Vector2(rx, ry) * 2.6), false, Color(0, 0, 0, alpha))


func _draw_door(L: float) -> void:
	var open := 1.0 if _fight else _door_open(L)
	var w := DOOR_W * TS
	var h := DOOR_H * TS
	var y0 := -RB * TS - h
	# moldura e batente
	_vgrad(Rect2(-w - 22.0, y0 - 26.0, w * 2.0 + 44.0, h + 26.0), ST[5])
	draw_rect(Rect2(-w - 22.0, y0 - 26.0, w * 2.0 + 44.0, 3), ST[6])
	for k in 10:
		var stripe := AMB if k % 2 == 0 else Color("#0e0c06")
		draw_rect(Rect2(-w - 8.0 + float(k) * (w * 2.0 + 16.0) / 10.0, y0 - 18.0, (w * 2.0 + 16.0) / 10.0, 10), stripe)
	# vão: breu, ou luz de dentro quando abre
	var inside := Color("#07060f")
	if open > 0.0:
		var fade := _door_fade(L) if not _fight else 0.25
		var hot := Color(0.86, 0.78, 1.0).lerp(inside, 1.0 - open * fade)
		_vgrad(Rect2(-w, y0, w * 2.0, h), hot, true)
	else:
		draw_rect(Rect2(-w, y0, w * 2.0, h), inside)
	# folhas
	var leaf := lerpf(w, w * 0.14, open)
	for side in [-1.0, 1.0]:
		var x0 := -w if side < 0.0 else w - leaf
		_vgrad(Rect2(x0, y0, leaf, h), ST[6])
		if leaf > 30.0:
			draw_rect(Rect2(x0 + 8.0, y0 + 10.0, leaf - 16.0, 2), ST[2])
			draw_rect(Rect2(x0 + 8.0, y0 + h * 0.5, leaf - 16.0, 2), ST[2])
			draw_rect(Rect2(x0 + 8.0, y0 + h - 12.0, leaf - 16.0, 2), ST[2])
		var edge := x0 + leaf - 12.0 if side < 0.0 else x0
		for yy in 8:
			var stripe := AMB if yy % 2 == 0 else Color("#0e0c06")
			draw_rect(Rect2(edge, y0 + float(yy) * h / 8.0, 12, h / 8.0), stripe)
		draw_rect(Rect2(x0, y0, leaf, 2), ST[7])
	# lâmpada de emergência
	var lamp := 0.35 if _fight else _lamp(L)
	var lp := _lamp_at()
	draw_rect(Rect2(lp - Vector2(11, 11), Vector2(22, 22)), ST[1])
	draw_rect(Rect2(lp - Vector2(7, 7), Vector2(14, 14)), Color("#1d1030").lerp(PU_HOT, clampf(lamp, 0.0, 1.0)))


func _draw_screens(L: float) -> void:
	var live := 0.0 if _fight or L >= OFF else 1.0
	var collapse := clampf((L - OFF) / 0.22, 0.0, 1.0) if L >= OFF and L < OFF + 0.22 and not _fight else 0.0
	for s in SCREEN_U.size():
		var p := _screen_at(s)
		var box := Rect2(p.x - 38.0, p.y - 24.0, 76, 48)
		_vgrad(box.grow(5), ST[5])
		draw_rect(box.grow(1), ST[0])
		var ink := CY if s % 2 == 0 else PU
		if live > 0.0:
			draw_rect(box, Color("#04141a"))
			# gráfico ao vivo e linhas de varredura
			for row in 4:
				var y := box.position.y + 8.0 + float(row) * 9.0
				var span := (0.35 + 0.6 * absf(sin(L * (1.3 + float(row) * 0.7) + float(s)))) * (box.size.x - 14.0)
				draw_rect(Rect2(box.position.x + 7.0, y, span, 4), Color(ink.r, ink.g, ink.b, 0.8))
			var scan := box.position.y + fposmod(L * 40.0 + float(s) * 9.0, box.size.y)
			draw_rect(Rect2(box.position.x, scan, box.size.x, 2), Color(1, 1, 1, 0.18))
		elif collapse > 0.0:
			# desligar de CRT: a imagem vira uma linha e depois um ponto
			draw_rect(box, Color("#020608"))
			var hh := maxf(2.0, box.size.y * (1.0 - collapse * 1.6))
			var ww := box.size.x * (1.0 if collapse < 0.6 else 1.0 - (collapse - 0.6) / 0.4 * 0.95)
			draw_rect(Rect2(p.x - ww * 0.5, p.y - hh * 0.5, ww, hh), Color(ink.r, ink.g, ink.b, 0.9).lerp(Color.WHITE, collapse))
		else:
			draw_rect(box, Color("#05080d"))
			draw_rect(Rect2(box.position.x + 8.0, box.position.y + 3.0, 6, box.size.y - 6.0), Color(1, 1, 1, 0.035))


func _draw_capsule(i: int, L: float) -> void:
	var cap: Dictionary = _caps[i]
	var p: Vector2 = cap["p"]
	var lit := _lit_buf[i]
	var v := int(cap["v"])
	var glass := _glass(i)
	# pedestal e tampa
	_vgrad(Rect2(p.x - 19.0, p.y - 8.0, 38, 15), ST[5])
	draw_rect(Rect2(p.x - 19.0, p.y - 8.0, 38, 2), ST[7])
	_vgrad(Rect2(p.x - 17.0, p.y - 88.0, 34, 14), ST[6])
	draw_rect(Rect2(p.x - 11.0, p.y - 93.0, 22, 5), ST[3])
	# tubo
	var body := Rect2(p.x - 13.0, p.y - 74.0, 26, 66)
	if v == 3:
		# vidro estilhaçado: tubo vazio com cacos nas pontas
		draw_rect(body, Color("#05070b"))
		for k in 5:
			var hk := _h(i * 7 + k)
			draw_rect(Rect2(body.position.x + hk * 20.0, body.position.y, 4, 6.0 + hk * 12.0), Color(0.75, 0.85, 1.0, 0.13))
			draw_rect(Rect2(body.position.x + (1.0 - hk) * 20.0, body.end.y - 4.0 - hk * 14.0, 4, 4.0 + hk * 14.0), Color(0.75, 0.85, 1.0, 0.1))
	else:
		var liquid := Color(glass.r * 0.35, glass.g * 0.35, glass.b * 0.42).lerp(glass.lerp(Color.WHITE, 0.2), lit * 0.9)
		_vgrad(body, liquid, true)
		if v == 4:
			# silhueta de um clone em formação
			var ink := Color(0.06, 0.04, 0.12, 0.85)
			draw_rect(Rect2(p.x - 6.0, p.y - 60.0, 10, 9), ink)
			draw_rect(Rect2(p.x - 7.0, p.y - 51.0, 13, 18), ink)
			draw_rect(Rect2(p.x + 4.0, p.y - 36.0, 6, 3), ink)
			draw_rect(Rect2(p.x + 8.0, p.y - 44.0, 3, 9), ink)
		# bolhas subindo
		var t := L if not _fight else 0.0
		for b in 4:
			var ph := _h(i * 11 + b)
			var by := body.end.y - 4.0 - fposmod(t * (22.0 + ph * 20.0) + ph * 60.0, body.size.y - 8.0)
			var bx := body.position.x + 5.0 + ph * (body.size.x - 10.0) + sin(t * 3.0 + ph * 9.0) * 1.5
			var bs := 2.0 + ph * 1.5
			draw_rect(Rect2(bx, by, bs, bs), Color(1, 1, 1, 0.12 + 0.3 * lit))
		if v == 1:
			var crack := Color(0.9, 0.95, 1.0, 0.45)
			draw_rect(Rect2(body.position.x + 16.0, body.position.y + 6.0, 1, 14), crack)
			draw_rect(Rect2(body.position.x + 13.0, body.position.y + 19.0, 6, 1), crack)
			draw_rect(Rect2(body.position.x + 12.0, body.position.y + 20.0, 1, 22), crack)
	# reflexo do vidro e frisos laterais
	draw_rect(Rect2(body.position.x + 4.0, body.position.y + 3.0, 3, body.size.y - 8.0), Color(1, 1, 1, 0.14 + 0.12 * lit))
	draw_rect(Rect2(body.end.x - 4.0, body.position.y + 3.0, 1, body.size.y - 8.0), Color(1, 1, 1, 0.07))
	draw_rect(Rect2(body.position.x - 3.0, body.position.y, 3, body.size.y), ST[4])
	draw_rect(Rect2(body.end.x, body.position.y, 3, body.size.y), ST[2])


# ---------------------------------------------------------------- santuário de cristal (cave, fatia K7)

## Boca da gruta na parede norte: a rocha em volta (polígono irregular, luz em cima), o vão escuro ou a luz de dentro e a
## cortina de cristal em duas folhas facetadas que se abrem como as portas; a lâmpada vira um cristal violeta pendurado.
func _draw_grotto(L: float) -> void:
	var open := 1.0 if _fight else _door_open(L)
	var w := DOOR_W * TS
	var h := DOOR_H * TS
	var y0 := -RB * TS - h
	var rock := PackedVector2Array([Vector2(-w - 46.0, -RB * TS), Vector2(-w - 40.0, y0 + 30.0), Vector2(-w - 18.0, y0 - 22.0),
		Vector2(-w * 0.4, y0 - 40.0), Vector2(w * 0.3, y0 - 36.0), Vector2(w + 20.0, y0 - 18.0), Vector2(w + 44.0, y0 + 36.0),
		Vector2(w + 48.0, -RB * TS)])
	draw_colored_polygon(rock, Color("#0d1d28"))
	draw_polyline(rock, Color("#2c5468"), 3.0)
	var inside := Color("#03080d")
	var arch := PackedVector2Array([Vector2(-w, -RB * TS), Vector2(-w, y0 + 26.0), Vector2(-w * 0.55, y0 + 2.0), Vector2(0, y0 - 6.0),
		Vector2(w * 0.55, y0 + 2.0), Vector2(w, y0 + 26.0), Vector2(w, -RB * TS)])
	var fade := _door_fade(L) if not _fight else 0.25
	draw_colored_polygon(arch, Color(0.6, 0.5, 0.95).lerp(inside, 1.0 - open * fade) if open > 0.0 else inside)
	# cortina de cristal: duas folhas que correm para os lados
	var leaf := lerpf(w, w * 0.14, open)
	for side in [-1.0, 1.0]:
		var x0 := -w if side < 0.0 else w - leaf
		var top := y0 + 20.0
		_vgrad(Rect2(x0, top, leaf, -RB * TS - top), Color("#3fb8c8"))
		var k := 0
		var x := x0
		while x < x0 + leaf - 2.0:
			var ww := minf(14.0, x0 + leaf - x)
			draw_rect(Rect2(x, top, 3.0, -RB * TS - top), Color(0.85, 1.0, 1.0, 0.35) if k % 2 == 0 else Color(0.05, 0.2, 0.28, 0.4))
			draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + ww * 0.5, top - 10.0 - _h(k + int(side) * 7) * 10.0), Vector2(x + ww, top)]),
				Color("#9ff0ff") if k % 2 == 0 else Color("#3aa6b8"))
			x += ww
			k += 1
	# cristal pendurado (a lâmpada de emergência)
	var lamp := 0.35 if _fight else _lamp(L)
	var lp := _lamp_at()
	draw_line(lp + Vector2(0, -26), lp + Vector2(0, -10), Color("#0a141c"), 2.0)
	draw_colored_polygon(PackedVector2Array([lp + Vector2(0, -12), lp + Vector2(8, 0), lp + Vector2(0, 14), lp + Vector2(-8, 0)]),
		Color("#2a1846").lerp(PU_HOT, clampf(lamp, 0.0, 1.0)))


## Cristais da parede (no lugar das telas): um cacho de três prismas que brilha em ciano/violeta enquanto o santuário está
## "ligado" e se apaga piscando no OFF.
func _draw_wall_crystals(L: float) -> void:
	var live := 0.0 if _fight or L >= OFF else 1.0
	var collapse := clampf((L - OFF) / 0.22, 0.0, 1.0) if L >= OFF and L < OFF + 0.22 and not _fight else 0.0
	for s in SCREEN_U.size():
		var p := _screen_at(s)
		var ink := CY if s % 2 == 0 else PU
		var lit := live
		if collapse > 0.0:
			lit = (1.0 - collapse) * (0.5 + 0.5 * signf(sin(collapse * 40.0)))
		var body := Color(0.05, 0.12, 0.17).lerp(ink.lerp(Color.WHITE, 0.25), 0.25 + 0.65 * lit)
		for k in 3:
			var off := float(k - 1) * 14.0
			var hh := 34.0 + float(1 - absi(k - 1)) * 14.0
			var base := p + Vector2(off, 22.0)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-6, 0), base + Vector2(-6, -hh + 8.0), base + Vector2(0, -hh), base + Vector2(6, -hh + 8.0), base + Vector2(6, 0)]), body)
			draw_rect(Rect2(base + Vector2(-5, -hh + 8.0), Vector2(3, hh - 8.0)), Color(1, 1, 1, 0.12 + 0.3 * lit))


## Pilar de cristal (no lugar da cápsula): a rocha do pé, o prisma alto com a face clara, a aresta e a face escura, o miolo
## que acende com a luz da cápsula (`_lit`) e as lascas em volta. Variante 3 = quebrado (toco com cacos), 4 = uma silhueta
## presa no cristal, 1 = trincado.
func _draw_pillar(i: int, L: float) -> void:
	var cap: Dictionary = _caps[i]
	var p: Vector2 = cap["p"]
	var lit := _lit_buf[i]
	var v := int(cap["v"])
	var glass := _glass(i)
	_vgrad(Rect2(p.x - 20.0, p.y - 8.0, 40, 14), Color("#1b3446"))
	draw_rect(Rect2(p.x - 20.0, p.y - 8.0, 40, 2), Color("#3d6a80"))
	var tall := 30.0 if v == 3 else 80.0 + _h(i * 3) * 10.0
	var core := Color(glass.r * 0.3, glass.g * 0.35, glass.b * 0.45).lerp(glass.lerp(Color.WHITE, 0.25), lit * 0.9)
	var top := p.y - 8.0 - tall
	var left := PackedVector2Array([Vector2(p.x - 13.0, p.y - 8.0), Vector2(p.x - 13.0, top + 12.0), Vector2(p.x, top), Vector2(p.x, p.y - 8.0)])
	var right := PackedVector2Array([Vector2(p.x, p.y - 8.0), Vector2(p.x, top), Vector2(p.x + 13.0, top + 12.0), Vector2(p.x + 13.0, p.y - 8.0)])
	draw_colored_polygon(left, core.lerp(Color.WHITE, 0.18))
	draw_colored_polygon(right, core.darkened(0.35))
	draw_line(Vector2(p.x, top), Vector2(p.x, p.y - 8.0), Color(1, 1, 1, 0.25 + 0.3 * lit), 1.5)
	if v == 3:
		# quebrado: a ponta serrilhada e cacos no chão
		for k in 4:
			var hk := _h(i * 7 + k)
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - 13.0 + float(k) * 6.5, top + 12.0), Vector2(p.x - 10.0 + float(k) * 6.5, top - 4.0 - hk * 8.0), Vector2(p.x - 7.0 + float(k) * 6.5, top + 12.0)]), core)
			draw_rect(Rect2(p.x - 26.0 + hk * 52.0, p.y - 2.0, 4, 3), Color(0.7, 0.95, 1.0, 0.5))
	if v == 4:
		# silhueta presa no cristal
		var ink := Color(0.05, 0.03, 0.12, 0.75)
		draw_rect(Rect2(p.x - 5.0, p.y - 62.0, 9, 8), ink)
		draw_rect(Rect2(p.x - 6.0, p.y - 54.0, 12, 18), ink)
		draw_rect(Rect2(p.x + 5.0, p.y - 40.0, 6, 3), ink)
	if v == 1:
		var crack := Color(0.9, 0.97, 1.0, 0.55)
		draw_line(Vector2(p.x - 8.0, top + 20.0), Vector2(p.x - 2.0, top + 36.0), crack, 1.0)
		draw_line(Vector2(p.x - 2.0, top + 36.0), Vector2(p.x - 9.0, top + 52.0), crack, 1.0)
	# lascas no pé
	for k in 3:
		var hk := _h(i * 13 + k)
		var bx := p.x - 18.0 + hk * 36.0
		var bh := 8.0 + hk * 10.0
		draw_colored_polygon(PackedVector2Array([Vector2(bx - 3.0, p.y - 4.0), Vector2(bx, p.y - 4.0 - bh), Vector2(bx + 3.0, p.y - 4.0)]), core.lerp(Color(0.6, 0.95, 1.0), 0.4))


func _draw_cables(L: float) -> void:
	for c in _cabs.size():
		var pts := _cable_points(_cabs[c], L)
		if pts.size() < 2:
			continue
		_cable_tips[c] = pts[pts.size() - 1]
		if cave:
			# fio de água que o Mewtwo ergue do rio
			draw_polyline(pts, Color(0.02, 0.12, 0.16, 0.85), 6.0)
			draw_polyline(pts, Color(0.35, 0.85, 0.95, 0.8), 2.5)
			draw_polyline(pts, Color(0.9, 1.0, 1.0, 0.6), 1.0)
		else:
			draw_polyline(pts, Color("#081218"), 5.0)
			draw_polyline(pts, Color("#1f9fb3"), 2.0)


func _draw_frag(frag: Dictionary, L: float) -> void:
	var st := _frag_at(frag, L)
	var p: Vector2 = st["p"]
	var z := float(st["z"])
	var size: Vector2 = frag["size"]
	draw_set_transform(p - Vector2(0, z), float(st["rot"]), Vector2.ONE)
	var r := Rect2(-size * 0.5, size)
	draw_rect(r.grow(1.0), ST[1])
	draw_rect(r, ST[5].lerp(ST[6], float(frag["shade"])))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), ST[8])
	draw_rect(Rect2(r.position + Vector2(1, 2), Vector2(r.size.x * 0.4, 2)), ST[7])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_mew(L: float) -> void:
	var pose := _pose(L)
	if not bool(pose["vis"]):
		return
	var ground: Vector2 = pose["ground"]
	var feet: Vector2 = pose["at"]
	var z := ground.y - feet.y
	_shadow(ground + Vector2(0, 2), maxf(12.0, 30.0 - z * 0.12), maxf(5.0, 11.0 - z * 0.04), 0.9)
	# contorno roxo (cópias deslocadas por baixo do corpo); mais forte em contraluz na porta
	var lit := _smooth((L - WALK0 - 0.2) / 1.0)
	var rim := clampf(0.3 * float(pose["aura"]) + 0.7 * (1.0 - lit), 0.0, 1.0)
	if rim > 0.02:
		var rc := Color(PU_SOFT.r, PU_SOFT.g, PU_SOFT.b, rim)
		for off in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3)]:
			_mew_sprite(self, pose, rc, off)
	# silhueta escura que ganha cor ao entrar na sala
	_mew_sprite(self, pose, Color(0.1, 0.07, 0.18).lerp(Color.WHITE, lit), Vector2.ZERO)


## Desenha o quadro atual do Mewtwo em `on` (self ou a camada de brilho).
func _mew_sprite(on: CanvasItem, pose: Dictionary, tint: Color, nudge: Vector2) -> void:
	var name := str(pose["name"])
	var tex := _charge if name == "Charge" else _walk
	if tex == null:
		return
	var w := 32.0 if name == "Charge" else 48.0
	var h := 56.0
	var ax := 16.5 if name == "Charge" else 23.5
	var ay := 31.5
	var n := 10 if name == "Charge" else 6
	var frame := int(pose["frame"])
	if float(pose["speed"]) > 0.0:
		frame = int(_anim_t * 8.0) % n
	frame = clampi(frame, 0, n - 1)
	var feet: Vector2 = pose["at"]
	on.draw_set_transform(feet + nudge, float(pose["tilt"]), Vector2(SCALE, SCALE))
	on.draw_texture_rect_region(tex, Rect2(-ax, -ay, w, h), Rect2(frame * w, 0, w, h), tint)
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- brilho (mistura aditiva)

func _draw_glow() -> void:
	var L := _L
	var g := _glow
	# cápsulas
	for i in _caps.size():
		var lit := _lit_buf[i]
		if lit < 0.05:
			continue
		var p: Vector2 = _caps[i]["p"]
		var col := _glass(i)
		_glow_at(p + Vector2(0, -42), Vector2(70, 120) * (0.8 + lit * 0.5), Color(col.r, col.g, col.b, 0.55 * lit))
		_glow_at(p + Vector2(0, -42), Vector2(26, 70), Color(col.r, col.g, col.b, 0.5 * lit))
	# porta e lâmpada
	var open := 1.0 if _fight else _door_open(L)
	var fade := 0.25 if _fight else _door_fade(L)
	if open > 0.01 and fade > 0.01:
		var w := DOOR_W * TS * open
		var y0 := -RB * TS - DOOR_H * TS
		_glow_at(Vector2(0, y0 + DOOR_H * TS * 0.6), Vector2(w * 3.2 + 60.0, DOOR_H * TS * 1.6), Color(0.6, 0.45, 1.0, 0.55 * open * fade))
		# feixe de luz que sai da porta e cai no piso
		var spill := 0.45 * open * fade
		g.draw_polygon(
			PackedVector2Array([Vector2(-w, -RB * TS), Vector2(w, -RB * TS), Vector2(w * 2.6 + 120.0, -RB * TS + 520.0), Vector2(-w * 2.6 - 120.0, -RB * TS + 520.0)]),
			PackedColorArray([Color(0.55, 0.45, 0.9, spill), Color(0.55, 0.45, 0.9, spill), Color(0.3, 0.2, 0.6, 0.0), Color(0.3, 0.2, 0.6, 0.0)]))
	var lamp := 0.35 if _fight else _lamp(L)
	if lamp > 0.05:
		_glow_at(_lamp_at(), Vector2(110, 110), Color(PU.r, PU.g, PU.b, 0.7 * lamp))
	# telas (ou cristais da parede, na gruta) ligadas
	if not _fight and L < OFF + 0.22:
		var live := 1.0 - clampf((L - OFF) / 0.22, 0.0, 1.0)
		for s in SCREEN_U.size():
			var ink := CY if s % 2 == 0 else PU
			_glow_at(_screen_at(s), Vector2(150, 110), Color(ink.r, ink.g, ink.b, 0.35 * live))
	if _fight:
		return
	# pontas dos cabos
	for c in _cabs.size():
		var k := _cable_k(_cabs[c], L)
		if k > 0.3 and L < FALL + 0.3:
			_glow_at(_cable_tips[c], Vector2(36, 36), Color(CY_SOFT.r, CY_SOFT.g, CY_SOFT.b, 0.6 * k))
	# fragmentos presos pela psicocinese
	for frag in _frags:
		var t0 := float(frag["t0"])
		if L < t0 or L >= FALL:
			continue
		var st := _frag_at(frag, L)
		var hold := _smooth((L - t0) / 0.6)
		_glow_at((st["p"] as Vector2) - Vector2(0, float(st["z"])), Vector2(34, 34), Color(PU.r, PU.g, PU.b, 0.45 * hold))
	# energia que sai das cápsulas drenadas e voa até o Mewtwo
	for i in _caps.size():
		var drain := float(_caps[i]["drain"])
		var p: Vector2 = _caps[i]["p"]
		for k in WISPS:
			var t0 := drain + float(k) * 0.16
			var u := (L - t0) / 0.9
			if u < 0.0 or u > 1.0:
				continue
			var tgt := _path(L) if L < WALK1 else Vector2.ZERO
			var bend := (_h(i * 5 + k) - 0.5) * 220.0
			var a := sin(u * PI)
			for tail in 5:
				var uu := maxf(0.0, u - float(tail) * 0.035)
				var e := _smooth(uu)
				var at := Vector2(lerpf(p.x, tgt.x, e) + sin(e * PI) * bend, lerpf(p.y - 70.0, tgt.y - 70.0, e) - sin(e * PI) * 50.0)
				var sz := 18.0 - float(tail) * 2.5
				var col := CY_SOFT.lerp(PU_SOFT, e)
				_glow_at(at, Vector2(sz, sz), Color(col.r, col.g, col.b, a * (0.9 - float(tail) * 0.16)))
	# Mewtwo: aura, contorno, mãos
	var pose := _pose(L)
	if bool(pose["vis"]):
		var feet: Vector2 = pose["at"]
		var aura := float(pose["aura"])
		var rr := 70.0 + 60.0 * aura
		var body := feet + Vector2(0, -60)
		_glow_at(body, Vector2(rr * 2.6, rr * 3.0), Color(0.55, 0.35, 1.0, 0.26 * aura))
		_glow_at(body, Vector2(rr * 1.2, rr * 1.5), Color(0.82, 0.67, 1.0, 0.18 * aura))
		var hp := _hands(L)
		if hp > 0.01:
			for sg in [-1.0, 1.0]:
				var hand := feet + Vector2(sg * 52.0, -54)
				_glow_at(hand, Vector2(70, 70) * hp, Color(1.0, 0.94, 1.0, 0.6 * minf(hp, 1.0)))
				_glow_at(hand, Vector2(150, 150) * hp, Color(0.63, 0.4, 1.0, 0.3 * minf(hp, 1.0)))
	# anéis de energia (lab-fx.js: FX.ring no empurrão, na onda e na queda)
	_ring_fx(L, PUSH, Vector2(0, -20), 12.0, 900.0, 0.9, PU_SOFT, 6.0)
	_ring_fx(L, PUSH, Vector2(0, -20), 20.0, 1100.0, 1.05, PU_DEEP, 4.0)
	_ring_fx(L, WAVE, Vector2.ZERO, 20.0, 1500.0, 1.6, PU_SOFT, 7.0)
	_ring_fx(L, WAVE, Vector2.ZERO, 10.0, 1300.0, 1.5, Color("#8a5ad0"), 4.0)
	_ring_fx(L, FALL, Vector2.ZERO, 10.0, 700.0, 0.6, Color("#9a86d8"), 5.0)


func _ring_fx(L: float, t0: float, at: Vector2, r0: float, r1: float, life: float, col: Color, width: float) -> void:
	var u := (L - t0) / life
	if u < 0.0 or u >= 1.0:
		return
	var r := lerpf(r0, r1, _ease(u))
	var a := 1.0 - u
	_glow.draw_arc(at, r, 0.0, TAU, 128, Color(col.r, col.g, col.b, 0.18 * a), width * 5.0, true)
	_glow.draw_arc(at, r, 0.0, TAU, 128, Color(col.r, col.g, col.b, 0.55 * a), width * 1.6, true)
	_glow.draw_arc(at, r, 0.0, TAU, 128, Color(1, 1, 1, 0.6 * a), maxf(1.5, width * 0.4), true)


func _glow_at(center: Vector2, size: Vector2, col: Color) -> void:
	_glow.draw_texture_rect(GLOW_TEX, Rect2(center - size * 0.5, size), false, col)


# ---------------------------------------------------------------- ajudantes de visual

func _put_light(pos: PackedVector4Array, col: PackedVector4Array, n: int, at: Vector2, radius: float, power: float, tint: Color, glow: float) -> int:
	if n >= MAX_LIGHTS or n >= pos.size() or power <= 0.01:
		return n
	pos[n] = Vector4(at.x, at.y, radius, power)
	col[n] = Vector4(tint.r, tint.g, tint.b, glow)
	return n + 1


func _glass(i: int) -> Color:
	var v := int(_caps[i]["v"])
	if v == 3:
		return ST[3]
	return PU if v == 2 else CY.lerp(PU, 0.35)


func _door_open(L: float) -> float:
	if _fight:
		return 1.0
	return _smooth(clampf((L - DOOR0) / (DOOR1 - DOOR0), 0.0, 1.0)) if L >= DOOR0 else 0.0


## A luz de dentro da porta é mais forte quando a porta abre e o Mewtwo aparece em contraluz.
func _door_fade(L: float) -> float:
	return 1.0 - 0.7 * _smooth((L - WALK1) / 2.5)


func _lamp(L: float) -> float:
	if _fight:
		return 0.35
	return 0.0 if L < EMERG else _smooth((L - EMERG) / 0.25) * (0.6 + 0.4 * sin((L - EMERG) * 4.2))


func _lamp_at() -> Vector2:
	return Vector2((DOOR_W + 1.05) * TS, -RB * TS - 4.2 * TS)


func _screen_at(s: int) -> Vector2:
	return Vector2(SCREEN_U[s] * TS, -RB * TS - 3.2 * TS)


func _hands(L: float) -> float:
	if _fight or L < HAND or L >= LOWER + 0.5:
		return 0.0
	return clampf((L - HAND) / 0.4, 0.0, 1.0) * (1.7 if L >= PUSH and L < PUSH + 0.35 else 1.0)


func _cable_k(cab: Dictionary, L: float) -> float:
	var t0 := float(cab["t0"])
	var k := _smooth(clampf((L - t0) / 1.0, 0.0, 1.0)) if L >= t0 else 0.0
	if L >= FALL:
		k *= 1.0 - _smooth(clampf((L - FALL) / 0.28, 0.0, 1.0))
	return 0.0 if _fight else k


func _h(n: int) -> float:
	return fposmod(sin(float(n) * 12.9898 + 4.1) * 43758.5453, 1.0)


## Formas dos fragmentos (RNG próprio, para não mexer na sequência de _build).
func _build_looks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1508
	for frag in _frags:
		frag["size"] = Vector2(rng.randf_range(9.0, 16.0), rng.randf_range(6.0, 10.0))
		frag["shade"] = rng.randf()


# ---------------------------------------------------------------- roteiro (igual ao port anterior)

func _ring_alpha(L: float, radius: float) -> float:
	var a := 0.08
	if _fight or L >= 99.0:
		return 0.45 + 0.15 * sin(Time.get_ticks_msec() / 1000.0 * 1.6)
	if L < HAND:
		return a
	var rise := 0.0 if L < SURGE else _smooth((L - SURGE - radius * 0.01) / 0.7)
	a = maxf(a, 0.85 * rise)
	if L >= WAVE:
		var dt := L - WAVE - radius / 12.0
		if dt > -0.05:
			a = maxf(a, exp(-maxf(0.0, dt) / 1.1))
	return clampf(a, 0.0, 1.0)


func _lit(i: int, L: float) -> float:
	if _fight:
		return 0.22 if int(_caps[i]["v"]) == 2 else 0.1
	var cap := _caps[i]
	var standby := 0.3
	if int(cap["v"]) == 2:
		standby = 0.2 + 0.12 * sin(L * 1.3 + float(i))
	if L < CHASE0:
		return standby
	if L < OFF:
		var head := (L - CHASE0) / (CHASE1 - CHASE0) * (float(NCAP) + 3.0) - 1.5
		var di := float(cap["rank"]) - head
		if di > 0.6:
			return standby * 0.8
		if di > -0.6:
			return 1.0
		var tail := maxf(0.0, 0.55 * exp(di * 0.9))
		if L >= CHASE1:
			tail *= clampf(1.0 - (L - CHASE1) / (OFF - CHASE1), 0.0, 1.0)
		return tail
	var base := 0.0
	if L >= EMERG:
		var kind := 0.4 if int(cap["v"]) == 2 else 0.34
		base = kind * _smooth((L - EMERG - float(cap["rank"]) * 0.05) / 0.5)
	var drain := float(cap["drain"])
	if L >= drain:
		var k := clampf((L - drain) / 0.55, 0.0, 1.0)
		base = base * (1.0 - _smooth(k))
		if k < 0.25:
			base += 0.5
	if L >= FALL + 0.35:
		base = 0.18 if int(cap["v"]) == 2 else 0.1
	return clampf(base, 0.0, 1.0)


func _pose(L: float) -> Dictionary:
	var path := _path(L)
	var z := _hover(L)
	var vis := L >= SIL and L < 90.0
	var name := "Walk"
	var frame := 0
	var speed := 0.0
	if L >= WALK0 and L < WALK1:
		speed = 1.0
	elif L >= HAND and L < SURGE:
		name = "Charge"
		frame = 4
	elif L >= SURGE and L < LOWER:
		name = "Charge"
		speed = 1.0
	elif L >= LOWER and L < LOWER + 0.5:
		name = "Charge"
		frame = 4
	elif L >= BACK:
		speed = 0.3
	var tilt := 0.0
	if L >= TILT:
		tilt = -0.09 * _smooth((L - TILT) / 0.5) * (1.0 - _smooth((L - BACK) / 0.9))
	var eyes := clampf((L - EYES) / 0.25, 0.0, 1.0)
	if L >= LOWER + 1.5:
		eyes *= 0.4
	var aura := 0.25
	if L >= WALK0 and L < SURGE:
		aura = 0.75 if L >= PUSH and L < PUSH_END + 0.6 else 0.4
	elif L >= SURGE:
		aura = lerpf(0.8, 1.0, clampf((L - SURGE) / 1.4, 0.0, 1.0))
	if L >= LOWER:
		aura *= 1.0 - 0.35 * _smooth((L - LOWER) / 1.2)
	return {
		"ground": path,
		"at": path - Vector2(0, z),
		"vis": vis,
		"name": name,
		"frame": frame,
		"speed": speed,
		"tilt": tilt,
		"eyes": eyes,
		"aura": aura,
	}


func _path(L: float) -> Vector2:
	var door := Vector2(0, -(RB + 1.7) * TS)
	if L < WALK0:
		return door
	var u := clampf((L - WALK0) / (WALK1 - WALK0), 0.0, 1.0)
	var e := 0.3 * u + 0.7 * _smooth(u)
	var sway := sin(u * 5.2) * 9.0 * sin(u * PI)
	return Vector2(sway, lerpf(door.y, 0.0, e))


func _hover(L: float) -> float:
	var z := 22.0 + sin(L * 2.1) * 3.0
	if L >= SURGE:
		z += 12.0 * _smooth((L - SURGE) / 1.2)
	if L >= WAVE:
		z += 4.0 * _smooth((L - WAVE) / 0.8)
	if L >= LOWER:
		z -= 14.0 * _smooth((L - LOWER) / 1.0)
	if L >= BACK:
		z = lerpf(z, 0.0, _smooth((L - BACK) / (END - BACK)))
	return z


func _frag_at(frag: Dictionary, L: float) -> Dictionary:
	var wall: Vector2 = frag["wall"]
	var t0 := float(frag["t0"])
	if L < t0 or (L >= 99.0 and not _fight):
		return {"p": wall, "z": float(frag["z0"]), "rot": float(frag["rot0"])}
	var frozen := _orbit(frag, HAND)
	var hover: Vector2 = frag["hover"]
	if _fight or L >= FALL:
		var tf := 0.0 if _fight else L - FALL
		var zf := 70.0 - 1600.0 * tf * tf
		return {"p": hover, "z": 0.0 if _fight or zf <= 0.0 else zf, "rot": float(frag["rest"])}
	if L >= PUSH:
		var k := _ease(clampf((L - PUSH) / (PUSH_END - PUSH + float(frag["pd"])), 0.0, 1.0))
		var bob := sin((L - PUSH_END) * 1.4 + float(frag["ph"])) * 3.0 if L > PUSH_END else 0.0
		return {"p": frozen.lerp(hover, k), "z": lerpf(40.0, 70.0, k) + bob, "rot": float(frag["rot0"]) + (L - PUSH) * float(frag["spin"])}
	if L >= HAND:
		return {"p": frozen, "z": 40.0, "rot": float(frag["rot0"])}
	var u := _smooth(clampf((L - t0) / 1.0, 0.0, 1.0))
	var orbit := _orbit(frag, L)
	return {
		"p": wall.lerp(orbit, u),
		"z": lerpf(float(frag["z0"]), 40.0, u),
		"rot": float(frag["rot0"]) + (L - t0) * float(frag["spin"]),
	}


func _orbit(frag: Dictionary, L: float) -> Vector2:
	var focus := _path(L) if L < WALK1 else Vector2.ZERO
	var a := float(frag["a0"]) + float(frag["w"]) * (L - float(frag["t0"]))
	var rr := float(frag["r"])
	return focus + Vector2(cos(a) * rr, sin(a) * rr * 0.5)


func _cable_points(cab: Dictionary, L: float) -> PackedVector2Array:
	var t0 := float(cab["t0"])
	var k := _smooth(clampf((L - t0) / 1.0, 0.0, 1.0)) if L >= t0 else 0.0
	if L >= FALL:
		k *= 1.0 - _smooth(clampf((L - FALL) / 0.28, 0.0, 1.0))
	if _fight:
		k = 0.0
	var rest: Array = cab["rest"]
	var mew := _path(minf(L, WALK1))
	var pts := PackedVector2Array()
	for m in rest.size():
		var f := float(m) / float(maxi(1, rest.size() - 1))
		var p: Vector2 = rest[m]
		var lift := 0.0
		if k > 0.001:
			p = p.lerp(mew, k * 0.28 * pow(f, 1.6))
			lift = k * (8.0 + float(cab["zmax"]) * pow(f, 1.25))
		pts.append(p - Vector2(0, lift))
	return pts


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1507
	var angs: Array[float] = []
	for k in range(5, -1, -1):
		angs.append(-PI * 0.5 - (0.28 + 0.2 * float(k)))
	for k in 6:
		angs.append(-PI * 0.5 + (0.28 + 0.2 * float(k)))
	angs.append(PI * 0.5 - 1.05)
	angs.append(PI * 0.5 - 0.42)
	angs.append(PI * 0.5 + 0.42)
	angs.append(PI * 0.5 + 1.05)
	var variants: Array[int] = [0, 1, 2, 4, 1, 2, 3, 0, 4, 1, 3, 2, 0, 1, 2, 3]
	for i in NCAP:
		var a := angs[i]
		var p := Vector2(cos(a), sin(a)) * (RB - 1.35) * TS
		_caps.append({
			"p": p, "v": variants[i], "rank": i,
			"drain": minf(WALK0 + 0.35 + float(i) * 0.22, HAND - 0.15),
		})
	for i in NFRAG:
		var a := -PI * 0.5 + (rng.randf() - 0.5) * 2.6 if rng.randf() < 0.62 else rng.randf() * TAU
		var wall := Vector2(cos(a), sin(a)) * (RB - 0.4) * TS
		var north := 1.0 - clampf(abs(wrapf(a + PI * 0.5, -PI, PI)) / PI, 0.0, 1.0)
		var rim := a + (rng.randf() - 0.5) * 0.3
		var dist := (13.0 + rng.randf() * 7.0) * TS
		_frags.append({
			"wall": wall,
			"z0": rng.randf_range(18.0, 100.0),
			"rot0": rng.randf() * TAU,
			"spin": rng.randf_range(-2.5, 2.5),
			"a0": rng.randf() * TAU,
			"w": rng.randf_range(1.2, 2.4) * (-1.0 if rng.randf() < 0.5 else 1.0),
			"r": rng.randf_range(90.0, 180.0),
			"t0": WALK0 + 0.15 + (1.0 - north) * 2.5,
			"pd": rng.randf() * 0.18,
			"ph": rng.randf() * 6.0,
			"rest": rng.randf() * TAU,
			"hover": Vector2(cos(rim), sin(rim)) * dist,
		})
	var which: Array[int] = [1, 3, 4, 6, 8, 9, 11, 13, 14]
	for n in which.size():
		var cap: Dictionary = _caps[which[n]]
		var p: Vector2 = cap["p"]
		var toward := (-p).normalized()
		var rest: Array[Vector2] = []
		var length := rng.randf_range(150.0, 310.0)
		for m in 13:
			var f := float(m) / 12.0
			rest.append(p + toward * length * f + Vector2(0, 6))
		_cabs.append({"rest": rest, "t0": WALK0 + 0.05 + float(n) * 0.3, "zmax": rng.randf_range(70.0, 130.0)})


func _smooth(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)
