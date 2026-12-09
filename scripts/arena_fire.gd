extends Node

## Mecânica de Fogo da arena do ginásio (Blaine; plano docs/plans/2026-12-09-kanto.md, fatia K5f). Carregada pela GymArena
## pelo id "fire" dos dados (data/gyms.json `arenas.fire`). A cratera de Cinnabar, sobre as ruínas da mansão: rios de magma
## (peça chata do layout), ilhas de basalto alto e pontes de obsidiana (marcas de chão), muros da mansão, agulhas de
## obsidiana e gêiseres de vapor (peças). Três peças da mecânica:
## - Lava que sobe e recua: cada tile de chão tem uma altura (distância andando até o rio de magma, com um tremor por hash;
##   ilhas, pontes e peças no teto). O nível da lava corre num ciclo calmo → aviso → subida → cheia → descida, com alvos que
##   se alternam (mais altos com o ás em fúria). Onde a altura (mistura bilinear dos 4 tiles em volta, a mesma conta do
##   shader) fica abaixo do nível é lava. O aviso é o chão que racha e acende onde a lava vai chegar. Ilhas e pontes nunca
##   viram lava, e os alvos deixam sempre chão seco perto (o check confere a fração segura e a distância até ela).
## - Queimadura: o jogador que fica na lava perde vida em tiques curtos e pequenos (Charmander.hurt_area, sem a proteção do
##   `hurt`) e, ao sair, a queimadura segue um pouco. Jogador de tipo Fogo: dano menor e sem queimadura; quem voa
##   (`hovers`) passa por cima. A horda na lava leva queimadura (a de Fogo é imune).
## - Gêiseres: de tempos em tempos o gêiser mais perto do jogador chia (anel de aviso no chão) e explode em vapor: fere quem
##   está perto (golpe comum) e esfria a lava em volta, que vira crosta segura por um tempo (a saída que a arena oferece).
## Os Pokémon do líder (Fogo) são imunes: nada aqui os consulta. Fúria do ás: alvos mais altos (a lava fecha o espaço),
## ciclo mais curto e gêiseres mais frequentes.
## O desenho é o shader do chão (shaders/gym_floor_fire.gdshader: basalto em colunas, rios, lava, aviso, crosta, pontes,
## ilhas, gêiseres e a parede da cratera), um quad de calor que treme o ar sobre a lava (shaders/gym_haze_fire.gdshader, a
## única leitura de tela da arena) e um quad no ar (shaders/gym_air_fire.gdshader: brilho, fumaça, colunas de vapor). As
## alturas vão uma vez para uma textura pequena (um texel por tile); por tique só sobem uns uniforms. Brasas e cinzas no
## ar são GPUParticles2D (dois nós, peças únicas). Estado em arrays paralelos; um _physics_process; zero alocação no laço
## (CLAUDE.md 1.4). Sem sorteio: o ciclo é um calendário fixo e o gêiser é o mais perto do jogador.

const Parts := preload("res://scripts/fx_particles.gd")
const Fx := preload("res://scripts/fire_fx.gd")
const Vfx := preload("res://scripts/fire_vfx.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const AIR_SHADER := preload("res://shaders/gym_air_fire.gdshader")
const HAZE_SHADER := preload("res://shaders/gym_haze_fire.gdshader")
const TILE := 32.0
const MAX_GEYSERS := 4
## Altura guardada na textura: (h + 1) × H_STEP em 8 bits (h de −1 a ~8); o script usa o mesmo valor quantizado.
const H_STEP := 28.0
## Tipo do tile na textura (canal G): chão, rio de magma, ponte, ilha, peça sólida, gêiser.
enum { K_FLOOR, K_RIVER, K_BRIDGE, K_ISLE, K_PIECE, K_GEYSER }
enum { CALM, WARN, RISE, HOLD, FALL }
const PHASES: Array[String] = ["calm", "warn", "rise", "hold", "fall"]
const RECEDE_S := 4.0 ## a crosta que a lava deixa ao recuar esfria em tantos s (só desenho)
const STEAM_S := 1.3 ## a coluna de vapor do gêiser (só desenho)
const FLAME_EVERY := 0.12 ## brasas no pé de quem queima (s)

var arena: GymArena
var raging := false
var clock := 0.0
## Checks: ondas de lava, tiques de lava e de queimadura no jogador, exposição atual (s), horda queimada, erupções e
## crostas criadas pelos gêiseres.
var waves := 0
var lava_ticks := 0
var burn_ticks := 0
var exposure := 0.0
var foe_burned := 0
var eruptions := 0
var geyser_hits := 0

var _on := true
var _player: Node2D
var _mat: ShaderMaterial
var _air: Polygon2D
var _air_mat: ShaderMaterial
var _haze: Polygon2D
var _haze_mat: ShaderMaterial
var _fx: Node2D
var _embers: GPUParticles2D
var _ash: GPUParticles2D
var _map_tex: ImageTexture
var _announced_lava := false
var _announced_geyser := false
# Grade (cópia da ArenaGrid na montagem): origem em tiles, tamanho, altura quantizada e tipo de cada tile.
var _origin := Vector2i.ZERO
var _cols := 0
var _rows := 0
var _h := PackedFloat32Array()
var _kind := PackedByteArray()
var _cap := 7.0
# Ciclo da lava (dos dados).
var _calm := 4.5
var _rage_calm := 2.0
var _warn := 1.6
var _rage_warn := 1.3
var _rise := 2.2
var _rage_rise := 1.6
var _hold := 5.0
var _rage_hold := 6.0
var _fall := 2.4
var _levels := PackedFloat32Array([2.2, 3.4])
var _rage_levels := PackedFloat32Array([3.6, 4.6])
var _phase := CALM
var _phase_left := 4.0
var _span := 1.0 ## duração da fase atual (para o 0..1 do desenho)
var _level := 0.0
var _target := 0.0
var _peak := 0.0 ## o nível mais alto da última onda (a crosta que fica ao recuar)
var _recede := 0.0 ## s desde que a lava acabou de recuar
var _wave_i := 0
# Queimadura (dos dados).
var _expose := 0.25
var _tick := 0.5
var _p_dmg := 5.0
var _fire_k := 0.5
var _after := 1.8
var _after_tick := 0.6
var _after_dmg := 2.0
var _tick_left := 0.0
var _after_left := 0.0
var _after_tick_left := 0.0
var _on_lava := false
var _fire_player := false
var _fire_dex := -1
var _flame_left := 0.0
# Horda.
var _foe_burn := 2
var _foe_every := 0.5
var _foe_left := 0.5
var _fire_type := -1
# Gêiseres: centro (pé do vapor), bloco, aviso que falta, idade da coluna de vapor, crosta que esfria (s que faltam).
var _g_pos := PackedVector2Array()
var _g_block: Array[ArenaBlock] = []
var _g_warn := PackedFloat32Array()
var _g_steam := PackedFloat32Array()
var _g_cool := PackedFloat32Array()
var _g_n := 0
var _gy_every := 5.5
var _gy_rage_every := 3.5
var _gy_warn := 1.1
var _gy_r := 50.0
var _gy_dmg := 14.0
var _gy_foe := 40.0
var _cool_r := 76.0
var _cool_s := 6.0
var _gy_left := 6.0
var _steam_pts: Array[GPUParticles2D] = []
# Sons.
var _snd_rumble := -1
var _snd_steam := -1
var _snd_sizzle := -1
# Uniforms (pré-alocados).
var _u_gys := PackedVector4Array()
var _u_cool := PackedVector4Array()


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	var lv: Dictionary = cfg["lava"]
	_calm = float(lv["calm"])
	_rage_calm = float(lv["rage_calm"])
	_warn = float(lv["warn"])
	_rage_warn = float(lv["rage_warn"])
	_rise = float(lv["rise"])
	_rage_rise = float(lv["rage_rise"])
	_hold = float(lv["hold"])
	_rage_hold = float(lv["rage_hold"])
	_fall = float(lv["fall"])
	_levels = _floats(lv["levels"])
	_rage_levels = _floats(lv["rage_levels"])
	_cap = float(lv["cap"])
	_phase = CALM
	_phase_left = float(lv["first"])
	_span = _phase_left
	var bn: Dictionary = cfg["burn"]
	_expose = float(bn["expose"])
	_tick = float(bn["tick"])
	_p_dmg = float(bn["dmg"]) * dmg_k
	_fire_k = float(bn["fire_k"])
	_after = float(bn["after"])
	_after_tick = float(bn["after_tick"])
	_after_dmg = float(bn["after_dmg"]) * dmg_k
	var fo: Dictionary = cfg["foe"]
	_foe_burn = int(fo["burn"])
	_foe_every = float(fo["every"])
	_foe_left = _foe_every
	_fire_type = Journal.types.find("fire")
	var gy: Dictionary = cfg["geyser"]
	_gy_every = float(gy["every"])
	_gy_rage_every = float(gy["rage_every"])
	_gy_warn = float(gy["warn"])
	_gy_r = float(gy["r"])
	_gy_dmg = float(gy["dmg"]) * dmg_k
	_gy_foe = float(gy["foe_dmg"])
	_cool_r = float(gy["cool_r"])
	_cool_s = float(gy["cool_s"])
	_gy_left = float(gy["first"])
	_build_heights(float(lv["jitter"]))
	for b in a.blocks:
		if b.style == "geyser" and _g_n < MAX_GEYSERS:
			_g_pos.append((Vector2(b.tiles.position) + Vector2(b.tiles.size) * 0.5) * TILE)
			_g_block.append(b)
			_g_n += 1
	_g_warn.resize(_g_n)
	_g_warn.fill(0.0)
	_g_steam.resize(_g_n)
	_g_steam.fill(-1.0)
	_g_cool.resize(_g_n)
	_g_cool.fill(0.0)
	_u_gys.resize(MAX_GEYSERS)
	_u_cool.resize(MAX_GEYSERS)
	_snd_rumble = Sfx.shot_id("quake", "ground")
	_snd_steam = Sfx.shot_id("nova", "water")
	_snd_sizzle = Sfx.shot_id("aura", "fire")
	var fl: Dictionary = cfg.get("floor", {})
	_mat = a.floor_material()
	_map_tex = ImageTexture.create_from_image(_map_image())
	_haze = _quad("FireHaze", HAZE_SHADER)
	_haze_mat = _haze.material as ShaderMaterial
	_air = _quad("FireAir", AIR_SHADER)
	_air_mat = _air.material as ShaderMaterial
	var steam := Color(str(fl.get("steam", "#ece6e0")))
	var lava: Array = fl.get("lava", ["#3a0a05", "#8c1d07", "#e2460d", "#ff9b2b", "#ffe8a6"])
	_air_mat.set_shader_parameter("steam", Vector3(steam.r, steam.g, steam.b))
	_air_mat.set_shader_parameter("lava", _vec3s(lava))
	for m: ShaderMaterial in [_mat, _air_mat, _haze_mat]:
		if m == null:
			continue
		m.set_shader_parameter("lava_map", _map_tex)
		m.set_shader_parameter("grid_origin", Vector2(_origin) * TILE)
		m.set_shader_parameter("grid_size", Vector2i(_cols, _rows))
		m.set_shader_parameter("center", a.center)
		m.set_shader_parameter("radius", a.radius)
		m.set_shader_parameter("cap_h", _cap)
	_fx = Node2D.new()
	_fx.name = "FireStatus"
	_fx.z_as_relative = false
	_fx.z_index = 2
	_fx.draw.connect(_draw_status)
	a.add_child(_fx)
	_make_particles(lava)
	_upload()


func _floats(list: Variant) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for v: Variant in list:
		out.append(float(v))
	return out


func _vec3s(list: Variant) -> PackedVector3Array:
	var out := PackedVector3Array()
	for c: Variant in list:
		var cc := Color(str(c))
		out.append(Vector3(cc.r, cc.g, cc.b))
	return out


## Alturas da lava a partir da ArenaGrid montada: BFS de 4 vizinhos a partir do rio ('~') por tudo que não é peça sólida
## (chão, ilhas e pontes deixam passar a distância, mas ficam no teto); mais o tremor por hash. Quantizada como a textura.
func _build_heights(jitter: float) -> void:
	_origin = ArenaGrid.origin
	_cols = ArenaGrid.cols
	_rows = ArenaGrid.rows
	var n := _cols * _rows
	_h.resize(n)
	_kind.resize(n)
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)
	var queue := PackedInt32Array()
	var river := "~".unicode_at(0)
	var isle := "b".unicode_at(0)
	var bridge := "=".unicode_at(0)
	for i in n:
		var ch := int(ArenaGrid.cell_char[i])
		if ch == river:
			_kind[i] = K_RIVER
			dist[i] = 0
			queue.append(i)
		elif ch == isle:
			_kind[i] = K_ISLE
		elif ch == bridge:
			_kind[i] = K_BRIDGE
		elif ArenaGrid.solid[i] != 0:
			_kind[i] = K_PIECE
		else:
			_kind[i] = K_FLOOR
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % _cols
		var y := i / _cols
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx := x + o.x
			var ny := y + o.y
			if nx < 0 or ny < 0 or nx >= _cols or ny >= _rows:
				continue
			var j := ny * _cols + nx
			if dist[j] >= 0 or _kind[j] == K_PIECE or _kind[j] == K_RIVER:
				continue
			dist[j] = dist[i] + 1
			queue.append(j)
	for i in n:
		var h := _cap
		match _kind[i]:
			K_RIVER:
				h = -1.0
			K_FLOOR:
				if dist[i] >= 0:
					var x := i % _cols + _origin.x
					var y := i / _cols + _origin.y
					h = minf(_cap, float(dist[i]) - 0.35 + PmdHash.unit(x, y, 1777) * jitter)
		_h[i] = float(clampi(roundi((h + 1.0) * H_STEP), 0, 255)) / H_STEP - 1.0
	# Gêiseres no tipo da textura (o chão desenha a boca chamuscada em volta).
	for b in arena.blocks:
		if b.style != "geyser":
			continue
		for yy in b.tiles.size.y:
			for xx in b.tiles.size.x:
				var t := b.tiles.position + Vector2i(xx, yy) - _origin
				if t.x >= 0 and t.y >= 0 and t.x < _cols and t.y < _rows:
					_kind[t.y * _cols + t.x] = K_GEYSER


func _map_image() -> Image:
	var img := Image.create(_cols, _rows, false, Image.FORMAT_RGBA8)
	for y in _rows:
		for x in _cols:
			var i := y * _cols + x
			var q := (_h[i] + 1.0) * H_STEP
			img.set_pixel(x, y, Color(q / 255.0, float(_kind[i]) / 255.0, 0.0, 1.0))
	return img


func _quad(nm: String, shader: Shader) -> Polygon2D:
	var q := Polygon2D.new()
	q.name = nm
	var h := arena.radius + 160.0
	q.polygon = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	q.position = arena.center
	q.z_as_relative = false
	q.z_index = 2 # acima de quem anda (0 e 1), abaixo dos efeitos de golpe (3+)
	var m := ShaderMaterial.new()
	m.shader = shader
	q.material = m
	arena.add_child(q)
	return q


## Brasas que sobem do chão da cratera e cinza que cai devagar (GPU, dois nós), mais um fiapo de vapor em cada gêiser.
func _make_particles(lava: Array) -> void:
	var span := arena.radius
	_embers = Vfx.emitter(150, 3.4, Vfx.tex("res://assets/vfx/spark.png"), true)
	_embers.name = "FireEmbers"
	_embers.local_coords = false
	_embers.position = arena.center
	_embers.visibility_rect = Rect2(-span - 80.0, -span - 160.0, span * 2.0 + 160.0, span * 2.0 + 240.0)
	_embers.z_as_relative = false
	_embers.z_index = 2
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(span * 0.92, span * 0.92, 0.0)
	m.direction = Vector3(0, -1, 0)
	m.spread = 25.0
	m.initial_velocity_min = 22.0
	m.initial_velocity_max = 60.0
	m.gravity = Vector3(4, -10, 0)
	m.damping_min = 2.0
	m.damping_max = 5.0
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 6.0
	m.turbulence_noise_scale = 3.0
	m.turbulence_influence_min = 0.05
	m.turbulence_influence_max = 0.16
	m.scale_min = 0.14
	m.scale_max = 0.3
	m.color_ramp = Vfx.ramp(PackedColorArray([Color(1, 0.95, 0.65, 0.0), Color(Color(str(lava[4])), 1.0), Color(Color(str(lava[3])), 0.95),
		Color(Color(str(lava[2])), 0.6), Color(Color(str(lava[1])), 0.0)]), PackedFloat32Array([0.0, 0.08, 0.35, 0.75, 1.0]))
	_embers.process_material = m
	_embers.use_fixed_seed = true
	_embers.seed = 58
	_embers.preprocess = 2.0
	arena.add_child(_embers)
	_ash = Vfx.emitter(70, 7.0, Vfx.tex("res://assets/vfx/smoke.png"), false)
	_ash.name = "FireAsh"
	_ash.local_coords = false
	_ash.position = arena.center + Vector2(0, -span * 0.4)
	_ash.visibility_rect = Rect2(-span - 200.0, -span - 200.0, span * 2.0 + 400.0, span * 2.0 + 500.0)
	_ash.z_as_relative = false
	_ash.z_index = 2
	var am := ParticleProcessMaterial.new()
	am.particle_flag_disable_z = true
	am.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	am.emission_box_extents = Vector3(span, span * 0.7, 0.0)
	am.direction = Vector3(0.4, 1, 0)
	am.spread = 30.0
	am.initial_velocity_min = 6.0
	am.initial_velocity_max = 16.0
	am.gravity = Vector3(3, 5, 0)
	am.angular_velocity_min = -40.0
	am.angular_velocity_max = 40.0
	am.scale_min = 0.04
	am.scale_max = 0.09
	am.color_ramp = Vfx.ramp(PackedColorArray([Color(0.6, 0.56, 0.54, 0.0), Color(0.62, 0.58, 0.56, 0.55), Color(0.5, 0.46, 0.45, 0.4),
		Color(0.4, 0.37, 0.36, 0.0)]), PackedFloat32Array([0.0, 0.15, 0.7, 1.0]))
	_ash.process_material = am
	_ash.use_fixed_seed = true
	_ash.seed = 59
	_ash.preprocess = 4.0
	arena.add_child(_ash)
	for g in _g_n:
		var s := Vfx.emitter(7, 2.4, Vfx.tex("res://assets/vfx/smoke.png"), false)
		s.name = "GeyserSteam%d" % g
		s.local_coords = false
		s.position = _g_pos[g] + Vector2(0, -14)
		s.visibility_rect = Rect2(-80, -200, 160, 230)
		s.z_as_relative = false
		s.z_index = 2
		var sm := ParticleProcessMaterial.new()
		sm.particle_flag_disable_z = true
		sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		sm.emission_sphere_radius = 5.0
		sm.direction = Vector3(0.1, -1, 0)
		sm.spread = 14.0
		sm.initial_velocity_min = 18.0
		sm.initial_velocity_max = 30.0
		sm.gravity = Vector3(5, -6, 0)
		sm.scale_min = 0.22
		sm.scale_max = 0.36
		var grow := Curve.new()
		grow.add_point(Vector2(0.0, 0.5))
		grow.add_point(Vector2(1.0, 1.8))
		var grow_tex := CurveTexture.new()
		grow_tex.curve = grow
		sm.scale_curve = grow_tex
		sm.color_ramp = Vfx.ramp(PackedColorArray([Color(0.95, 0.93, 0.9, 0.0), Color(0.95, 0.93, 0.9, 0.42), Color(0.86, 0.84, 0.82, 0.0)]),
			PackedFloat32Array([0.0, 0.2, 1.0]))
		s.process_material = sm
		s.use_fixed_seed = true
		s.seed = 60 + g
		s.preprocess = 2.0
		arena.add_child(s)
		_steam_pts.append(s)


func set_rage(on: bool) -> void:
	raging = on
	if on:
		# A próxima onda vem logo, já com os alvos da fúria; o próximo gêiser também.
		if _phase == CALM:
			_phase_left = minf(_phase_left, 1.0)
		_gy_left = minf(_gy_left, 1.0)
		if _embers != null:
			_embers.amount_ratio = 1.0
			_embers.speed_scale = 1.4


func stop() -> void:
	_on = false
	_level = 0.0
	_phase = CALM
	_on_lava = false
	_after_left = 0.0
	for g in _g_n:
		_g_warn[g] = 0.0
		if _g_block[g] != null and is_instance_valid(_g_block[g]):
			_g_block[g].set_charge(0.0)
	_upload()
	if _fx != null:
		_fx.queue_redraw()


# ---------------------------------------------------------------- consultas (checks e captura)

func level() -> float:
	return _level


func phase_name() -> String:
	return PHASES[_phase]


func target() -> float:
	return _target


func levels_now() -> PackedFloat32Array:
	return _rage_levels if raging else _levels


func calm_s() -> float:
	return _rage_calm if raging else _calm


func geyser_every() -> float:
	return _gy_rage_every if raging else _gy_every


func geyser_count() -> int:
	return _g_n


func geyser_at(g: int) -> Vector2:
	return _g_pos[g]


func geyser_warning(g: int) -> float:
	return _g_warn[g]


func cooling(g: int) -> float:
	return _g_cool[g]


func burning() -> bool:
	return _after_left > 0.0 or (_on_lava and exposure >= _expose)


func on_lava() -> bool:
	return _on_lava


## Altura da lava no ponto (mistura bilinear das alturas dos 4 tiles em volta; fora da grade: o teto).
func height_at(p: Vector2) -> float:
	var u := p / TILE - Vector2(_origin) - Vector2(0.5, 0.5)
	var x0 := floori(u.x)
	var y0 := floori(u.y)
	var fx := u.x - float(x0)
	var fy := u.y - float(y0)
	var a := _hh(x0, y0)
	var b := _hh(x0 + 1, y0)
	var c := _hh(x0, y0 + 1)
	var d := _hh(x0 + 1, y0 + 1)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


func _hh(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= _cols or y >= _rows:
		return _cap
	return _h[y * _cols + x]


## Altura do tile (coluna, linha da grade).
func tile_height(x: int, y: int) -> float:
	return _hh(x, y)


func tile_kind(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= _cols or y >= _rows:
		return K_PIECE
	return _kind[y * _cols + x]


## O ponto está na lava agora (altura abaixo do nível, fora da crosta esfriada por um gêiser)?
func lava_at(p: Vector2) -> bool:
	if _level <= 0.0:
		return false
	if height_at(p) >= _level:
		return false
	return not _cooled(p)


func _cooled(p: Vector2) -> bool:
	for g in _g_n:
		if _g_cool[g] > 0.0 and p.distance_squared_to(_g_pos[g]) < _cool_r * _cool_r:
			return true
	return false


## Fração dos tiles de chão andável do disco (chão, ilhas e pontes) que ficam secos com a lava no nível `lv`, e a maior
## distância andando (em tiles, 4 vizinhos) de um tile de chão até um seco com folga de 0,5. Só checks (aloca).
func safety(lv: float) -> Vector2:
	var open := arena.radius - ArenaGrid.RING - 12.0
	var walk := PackedByteArray()
	walk.resize(_cols * _rows)
	var dist := PackedInt32Array()
	dist.resize(_cols * _rows)
	dist.fill(-1)
	var queue := PackedInt32Array()
	var total := 0
	var dry := 0
	for i in _cols * _rows:
		var x := i % _cols
		var y := i / _cols
		var c := (Vector2(_origin + Vector2i(x, y)) + Vector2(0.5, 0.5)) * TILE
		if _kind[i] in [K_FLOOR, K_ISLE, K_BRIDGE] and c.distance_to(arena.center) < open:
			walk[i] = 1
			total += 1
			if _h[i] >= lv:
				dry += 1
			if _h[i] >= lv + 0.5:
				dist[i] = 0
				queue.append(i)
	var head := 0
	var far := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		far = maxi(far, dist[i])
		for o: int in [1, -1, _cols, -_cols]:
			var j := i + o
			if j < 0 or j >= _cols * _rows or walk[j] == 0 or dist[j] >= 0:
				continue
			if absi(o) == 1 and j / _cols != i / _cols:
				continue
			dist[j] = dist[i] + 1
			queue.append(j)
	for i in _cols * _rows:
		if walk[i] != 0 and dist[i] < 0:
			far = 999
	return Vector2(float(dry) / float(maxi(1, total)), float(far))


## Checks e captura: a próxima onda começa já (o aviso corre do começo), com o alvo `lv` (≤ 0: o da vez).
func force_wave(lv: float = -1.0) -> void:
	_begin_warn(lv)


## Checks e captura: põe a lava no nível `lv` agora, parada em cheia por `secs` s.
func set_level(lv: float, secs: float = 60.0) -> void:
	_level = lv
	_target = lv
	_peak = maxf(_peak, lv)
	_phase = HOLD
	_phase_left = secs
	_span = secs
	_upload()


## Checks e captura: o gêiser `g` começa a chiar já.
func force_geyser(g: int) -> void:
	if g >= 0 and g < _g_n:
		_g_warn[g] = 0.001
		_gy_left = geyser_every()


## Checks: lava no zero, sem queimadura e calendários adiados por `secs` s.
func quiet(secs: float) -> void:
	_level = 0.0
	_target = 0.0
	_phase = CALM
	_phase_left = secs
	_span = secs
	_gy_left = secs
	_on_lava = false
	exposure = 0.0
	_after_left = 0.0
	_tick_left = 0.0
	for g in _g_n:
		_g_warn[g] = 0.0
		_g_cool[g] = 0.0
		_g_steam[g] = -1.0
	_upload()


# ---------------------------------------------------------------- tique

func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	clock += delta
	_cycle(delta)
	_burn_player(delta)
	_burn_horde(delta)
	_geysers(delta)
	_upload()
	_fx.queue_redraw()


## Calendário da lava: calmo → aviso → subida → cheia → descida → calmo.
func _cycle(delta: float) -> void:
	_phase_left -= delta
	_recede += delta
	match _phase:
		CALM:
			if _phase_left <= 0.0:
				_begin_warn(-1.0)
		WARN:
			if _phase_left <= 0.0:
				_set_phase(RISE, _rage_rise if raging else _rise)
				waves += 1
				Sfx.at(_snd_sizzle, arena.center)
				if not _announced_lava:
					_announced_lava = true
					_announce("A lava sobe! Fuja para o basalto alto, as pontes ou o chão que não brilhou.", 2.8)
		RISE:
			_level = _target * clampf(1.0 - _phase_left / maxf(0.01, _span), 0.0, 1.0)
			if _phase_left <= 0.0:
				_level = _target
				_set_phase(HOLD, _rage_hold if raging else _hold)
		HOLD:
			if _phase_left <= 0.0:
				_set_phase(FALL, _fall)
		FALL:
			_level = _target * clampf(_phase_left / maxf(0.01, _span), 0.0, 1.0)
			if _phase_left <= 0.0:
				_level = 0.0
				_recede = 0.0
				_set_phase(CALM, calm_s())


func _set_phase(ph: int, secs: float) -> void:
	_phase = ph
	_phase_left = secs
	_span = maxf(0.01, secs)


func _begin_warn(lv: float) -> void:
	var list := levels_now()
	_target = lv if lv > 0.0 else list[_wave_i % list.size()]
	_wave_i += 1
	_peak = _target
	_level = 0.0
	_set_phase(WARN, _rage_warn if raging else _warn)
	Sfx.at(_snd_rumble, arena.center)
	Cam.rumble_in(get_tree(), 2.0, _span)


## Lava no jogador: exposição mínima, depois tiques pequenos sem a proteção do `hurt`; ao sair, a queimadura segue.
func _burn_player(delta: float) -> void:
	if _player == null or bool(_player.get("down")):
		_on_lava = false
		exposure = 0.0
		return
	if "species" in _player:
		var dex := int(_player.get("species"))
		if dex != _fire_dex:
			_fire_dex = dex
			_fire_player = (Stats.mon_of(dex).get("types", []) as Array).has("fire")
	var flying := bool(_player.get("hovers")) if "hovers" in _player else false
	_on_lava = not flying and lava_at(_player.global_position)
	if _on_lava:
		exposure = minf(exposure + delta, _expose)
		if exposure >= _expose:
			_tick_left -= delta
			if _tick_left <= 0.0:
				_tick_left = _tick
				lava_ticks += 1
				_player.call("hurt_area", _p_dmg * (_fire_k if _fire_player else 1.0), "Lava")
				_hit_fx(_player.global_position)
			if not _fire_player:
				_after_left = _after
				_after_tick_left = _after_tick
	else:
		exposure = maxf(0.0, exposure - delta * 2.0)
		_tick_left = 0.0
		if _after_left > 0.0:
			_after_left -= delta
			_after_tick_left -= delta
			if _after_tick_left <= 0.0:
				_after_tick_left = _after_tick
				burn_ticks += 1
				_player.call("hurt_area", _after_dmg, "Queimadura")
	if burning():
		_flame_left -= delta
		if _flame_left <= 0.0:
			_flame_left = FLAME_EVERY
			var p := _player.global_position
			Parts.burst(get_tree(), Parts.EMBER, p + Vector2(0, -4), 2, 60.0, -PI * 0.5, 0.9, Color(1.0, 0.62, 0.2), 3.0, 0.5)


func _hit_fx(p: Vector2) -> void:
	var tree := get_tree()
	Parts.burst(tree, Parts.EMBER, p - Vector2(0, 6), 5, 90.0, -PI * 0.5, 1.2, Color(1.0, 0.7, 0.25), 3.0, 0.6)
	Parts.burst(tree, Parts.DUST, p - Vector2(0, 10), 2, 30.0, -PI * 0.5, 0.8, Color(0.28, 0.24, 0.23), 6.0, 0.8)
	Fx.spawn(tree, Fx.V_SIZZLE, p - Vector2(0, 14), Vector2(24, 32), 0.4)


## Lava na horda: queimadura a cada `foe.every` s para quem está nela (a de Fogo é imune).
func _burn_horde(delta: float) -> void:
	_foe_left -= delta
	if _foe_left > 0.0 or _level <= 0.0:
		return
	_foe_left = _foe_every
	var h := Combat.horde()
	if h == null:
		return
	for i in h.count:
		if (h.flags[i] & (HordeSystem.FLAG_DEAD | HordeSystem.FLAG_HOVERS)) != 0:
			continue
		var sid := h.species[i]
		if h.species_type_a[sid] == _fire_type or h.species_type_b[sid] == _fire_type:
			continue
		if lava_at(h.pos[i]):
			h.ignite(i, _foe_burn)
			foe_burned += 1


## Gêiseres: de `every` em `every` s o mais perto do jogador chia e explode em vapor; a lava em volta esfria um tempo.
func _geysers(delta: float) -> void:
	if _g_n == 0:
		return
	for g in _g_n:
		if _g_cool[g] > 0.0:
			_g_cool[g] = maxf(0.0, _g_cool[g] - delta)
		if _g_steam[g] >= 0.0:
			_g_steam[g] += delta
			if _g_steam[g] > STEAM_S:
				_g_steam[g] = -1.0
		if _g_warn[g] > 0.0:
			_g_warn[g] += delta
			var b := _g_block[g]
			if b != null and is_instance_valid(b):
				b.set_charge(clampf(_g_warn[g] / maxf(0.01, _gy_warn), 0.0, 1.0))
			if _g_warn[g] >= _gy_warn:
				_g_warn[g] = 0.0
				if b != null and is_instance_valid(b):
					b.set_charge(0.0)
				_erupt(g)
	_gy_left -= delta
	if _gy_left > 0.0:
		return
	_gy_left = geyser_every()
	var best := 0
	if _player != null:
		var best_d := INF
		for g in _g_n:
			if _g_warn[g] > 0.0:
				continue
			var d := _player.global_position.distance_squared_to(_g_pos[g])
			if d < best_d:
				best_d = d
				best = g
	_g_warn[best] = 0.001
	Sfx.at(_snd_sizzle, _g_pos[best])


func _erupt(g: int) -> void:
	eruptions += 1
	var at := _g_pos[g]
	_g_steam[g] = 0.0
	_g_cool[g] = _cool_s
	var tree := get_tree()
	if _player != null and not bool(_player.get("down")) and _player.global_position.distance_squared_to(at) < _gy_r * _gy_r:
		geyser_hits += 1
		_player.call("hurt", _gy_dmg, "Gêiser")
	var h := Combat.horde()
	if h != null:
		for i in h.count:
			if (h.flags[i] & HordeSystem.FLAG_DEAD) == 0 and h.pos[i].distance_squared_to(at) < _gy_r * _gy_r:
				h.hurt(i, _gy_foe, "Gêiser")
	Parts.burst(tree, Parts.DUST, at - Vector2(0, 12), 16, 170.0, -PI * 0.5, 0.7, Color(0.95, 0.93, 0.9), 9.0, 1.1)
	Parts.burst(tree, Parts.DUST, at - Vector2(0, 4), 10, 120.0, -PI * 0.5, TAU, Color(0.86, 0.84, 0.82), 7.0, 0.8)
	Parts.burst(tree, Parts.DROP, at - Vector2(0, 30), 8, 150.0, -PI * 0.5, 1.2, Color(0.85, 0.92, 1.0), 3.0, 0.8, at.y + 6.0)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(_cool_r * 2.2, _cool_r * 1.1), 0.5, Fx.LIGHT_WHITE)
	Cam.kick_in(tree, 0.6)
	Sfx.at(_snd_steam, at)
	if not _announced_geyser:
		_announced_geyser = true
		_announce("Gêiser! O vapor fere de perto, mas esfria a lava em volta por um tempo.", 2.6)


func _announce(text: String, secs: float) -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("announce"):
		run.call("announce", text, secs, "boss")


# ---------------------------------------------------------------- desenho

## Estado do jogador: o anel da exposição no pé (enche antes do primeiro tique) e as chamas no pé enquanto queima.
func _draw_status() -> void:
	if _player == null or not is_instance_valid(_player) or bool(_player.get("down")):
		return
	var p := _player.global_position
	if _on_lava and exposure > 0.0 and exposure < _expose:
		var k := exposure / maxf(0.01, _expose)
		_fx.draw_arc(p + Vector2(0, 2), 15.0, -PI * 0.5, -PI * 0.5 + TAU * k, 20, Color(1.0, 0.55, 0.15, 0.9), 3.0)
	if not burning():
		return
	var heat := 1.0 if _on_lava else clampf(_after_left / maxf(0.01, _after), 0.0, 1.0)
	_fx.draw_set_transform(p + Vector2(0, 2), 0.0, Vector2(1.0, 0.42))
	_fx.draw_circle(Vector2.ZERO, 17.0, Color(1.0, 0.42, 0.1, 0.28 * heat))
	_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Línguas de fogo em volta do pé que tremem (pixel art: retângulos de 2 px).
	for j in 7:
		var ang := float(j) / 7.0 * TAU + clock * 1.3
		var base := p + Vector2(cos(ang) * 12.0, sin(ang) * 5.0 + 2.0)
		var tall := (8.0 + 6.0 * absf(sin(clock * 9.0 + float(j) * 1.7))) * heat
		var w := 4.0
		_fx.draw_rect(Rect2(base + Vector2(-w * 0.5, -tall), Vector2(w, tall)), Color(1.0, 0.45, 0.08, 0.75))
		_fx.draw_rect(Rect2(base + Vector2(-1.0, -tall * 0.6), Vector2(2.0, tall * 0.6)), Color(1.0, 0.9, 0.5, 0.85))


## Uniforms: nível, alvo, fase, a crosta do recuo, os gêiseres (aviso, vapor) e as crostas esfriadas.
func _upload() -> void:
	var warn_k := 0.0
	if _phase == WARN:
		warn_k = 1.0 - clampf(_phase_left / maxf(0.01, _span), 0.0, 1.0)
	var show_target := _target if _phase in [WARN, RISE, HOLD, FALL] else 0.0
	var recede_k := 1.0 - clampf(_recede / RECEDE_S, 0.0, 1.0) if _phase == CALM else (1.0 if _phase == FALL else 0.0)
	for g in MAX_GEYSERS:
		if g < _g_n:
			var w := clampf(_g_warn[g] / maxf(0.01, _gy_warn), 0.0, 1.0) if _g_warn[g] > 0.0 else 0.0
			_u_gys[g] = Vector4(_g_pos[g].x, _g_pos[g].y, w, _g_steam[g] / STEAM_S if _g_steam[g] >= 0.0 else -1.0)
			_u_cool[g] = Vector4(_g_pos[g].x, _g_pos[g].y, _cool_r, _g_cool[g] / maxf(0.01, _cool_s))
		else:
			_u_gys[g] = Vector4(0.0, 0.0, 0.0, -1.0)
			_u_cool[g] = Vector4(0.0, 0.0, 0.0, 0.0)
	for m: ShaderMaterial in [_mat, _air_mat, _haze_mat]:
		if m == null:
			continue
		m.set_shader_parameter("level", _level)
		m.set_shader_parameter("rage", 1.0 if raging else 0.0)
		m.set_shader_parameter("cools", _u_cool)
		m.set_shader_parameter("gys", _u_gys)
		m.set_shader_parameter("gy_n", _g_n)
	for m: ShaderMaterial in [_mat, _air_mat]:
		if m == null:
			continue
		m.set_shader_parameter("target", show_target)
		m.set_shader_parameter("warn_k", warn_k)
		m.set_shader_parameter("peak", _peak)
		m.set_shader_parameter("recede_k", recede_k)
		m.set_shader_parameter("gy_r", _gy_r)
