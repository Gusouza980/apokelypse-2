extends Node

## Mecânica de Terra da arena do ginásio (Giovanni; plano docs/plans/2026-12-09-kanto.md, fatia K5g). Carregada pela
## GymArena pelo id "ground" dos dados (data/gyms.json `arenas.ground`). O salão secreto do chefe em Viridian, meio
## escavado: granito polido e aço com o emblema R no meio, o tapete vermelho, terra batida e terra solta das escavações,
## escavadeiras, cofres, caixotes e andaimes, lâmpadas penduradas que balançam. Três peças da mecânica:
## - Terremoto: num calendário fixo, a terra solta de uma zona (duas, opostas, com o ás em fúria) avisa — poeira cai do teto
##   sobre ela, a terra racha e o contorno pisca, as lâmpadas balançam mais e a câmera treme — e desaba num fosso por uns
##   segundos; depois o entulho enche o fosso e o chão volta. As zonas são grupos da ArenaGrid (`dynamic` nos dados): o fosso
##   aberto bloqueia o corpo e o caminho e o tiro passa por cima. O check confere que nenhuma combinação de zonas prende o
##   jogador (o chão andável segue ligado) e que o fosso nunca cobre mais que uma fração pequena do salão.
## - Queda: quem está com o pé na zona quando ela desaba cai: leva um golpe (com a proteção de sempre), fica tonto (`daze`)
##   e é cuspido para o chão livre mais perto (o `_evict` da GymArena). Quem voa não cai; a horda leva dano grande.
## - Dugtrio cava: o Pokémon da lista `burrow.dex` some no chão (sem alvo, sem toque e sem atirar) e sai no buraco mais perto
##   do jogador que esteja longe o bastante dele; o buraco avisa (racha, pula terra, anel tracejado) antes. Ao sair fere quem
##   está perto e solta um anel de tiros.
## Fúria do ás: duas zonas por tremor, calendário mais curto, lâmpadas na luz vermelha de emergência.
## O desenho é o shader do chão (shaders/gym_floor_ground.gdshader) e um quad no ar (shaders/gym_air_ground.gdshader:
## lâmpadas, cones de luz e poeira); o tipo de cada tile vai uma vez para uma textura pequena e por tique só sobem uns
## uniforms. Poeira na luz e a cortina de poeira do aviso são GPUParticles2D (peças únicas). Estado em arrays paralelos; um
## _physics_process; zero alocação no laço (CLAUDE.md 1.4). Sem sorteio: o calendário é fixo e o buraco é o mais perto.

const Parts := preload("res://scripts/fx_particles.gd")
const Vfx := preload("res://scripts/fire_vfx.gd")
const Rock := preload("res://scripts/rock_fx.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const AIR_SHADER := preload("res://shaders/gym_air_ground.gdshader")
const TILE := 32.0
const MAX_ZONES := 8
const MAX_LAMPS := 8
const MAX_HOLES := 12
## Tipo do tile na textura (canal R): chão, tapete, buraco do Dugtrio, terra solta (zona; o canal G guarda a zona + 1),
## peça sólida, peça baixa.
enum { K_FLOOR, K_CARPET, K_HOLE, K_ZONE, K_PIECE, K_LOW }
enum { CALM, WARN, OPEN, REFILL }
const PHASES: Array[String] = ["calm", "warn", "open", "refill"]
enum { B_IDLE, B_DIVE, B_UNDER }
const COLLAPSE_S := 0.35 ## o fosso termina de abrir em tanto (só desenho; o bloqueio é na hora)
const TREMOR_FADE := 1.4 ## s em que o tremor das lâmpadas volta ao normal depois do desabamento
const RETRY := 0.4

var arena: GymArena
var raging := false
var clock := 0.0
## Checks: tremores, quedas do jogador, horda que caiu, mergulhos e saídas do Dugtrio, acertos da saída no jogador.
var quakes := 0
var falls := 0
var foe_falls := 0
var dives := 0
var emerges := 0
var emerge_hits := 0

var _on := true
var _player: Node2D
var _mat: ShaderMaterial
var _air: Polygon2D
var _air_mat: ShaderMaterial
var _motes: GPUParticles2D
var _curtain: GPUParticles2D
var _map_tex: ImageTexture
var _announced_quake := false
var _announced_fall := false
var _announced_burrow := false
var _dmg_k := 1.0
# Grade (cópia da ArenaGrid na montagem).
var _origin := Vector2i.ZERO
var _cols := 0
var _rows := 0
var _kind := PackedByteArray()
var _zone_of := PackedInt32Array() ## zona de cada tile (−1 = nenhuma)
# Zonas: caractere (grupo da ArenaGrid), centro, fase (0 parada, 1 aviso, 2 aberta, 3 enchendo), s na fase, idade aberta.
var _z_char := PackedStringArray()
var _z_center := PackedVector2Array()
var _z_tiles := PackedInt32Array()
var _z_phase := PackedInt32Array()
var _z_t := PackedFloat32Array()
var _z_n := 0
# Calendário (dos dados).
var _first := 5.0
var _calm := 5.5
var _rage_calm := 3.2
var _warn := 1.7
var _rage_warn := 1.4
var _open := 6.0
var _rage_open := 6.5
var _refill := 1.2
var _shake := 2.4
var _waves: Array[PackedInt32Array] = []
var _rage_waves: Array[PackedInt32Array] = []
var _phase := CALM
var _phase_left := 5.0
var _span := 1.0
var _cur := PackedInt32Array() ## zonas do tremor da vez
var _wave_i := 0
var _rage_i := 0
var _tremor := 0.0
var _after_quake := 99.0
# Queda (dos dados).
var _fall_dmg := 18.0
var _fall_daze := 0.7
var _foe_dmg := 80.0
# Buracos e o Dugtrio.
var _holes := PackedVector2Array()
var _b_dex := PackedInt32Array()
var _b_first := 4.5
var _b_every := 7.5
var _b_rage_every := 5.0
var _b_dive := 0.45
var _b_warn := 1.1
var _b_min := 120.0
var _b_r := 54.0
var _b_dmg := 20.0
var _b_ring := 12
var _b_ring_dmg := 11.0
var _b_phase := B_IDLE
var _b_left := 4.5
var _b_to := -1
var _b_from := Vector2.ZERO
var _b_total := 1.0
var _body: Node2D
var _brain: GymMon
var _digger := false
# Lâmpadas (só desenho: o shader calcula o balanço; aqui só os dados).
var _lamp_k := 2.6
# Sons.
var _snd_rumble := -1
var _snd_crash := -1
var _snd_dig := -1
# Uniforms (pré-alocados).
var _u_zones := PackedVector4Array()
var _mats: Array[ShaderMaterial] = [] ## chão e ar (montado uma vez; o tique só percorre)
var _u_centers := PackedVector2Array()


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	_dmg_k = dmg_k
	var qk: Dictionary = cfg["quake"]
	_first = float(qk["first"])
	_calm = float(qk["calm"])
	_rage_calm = float(qk["rage_calm"])
	_warn = float(qk["warn"])
	_rage_warn = float(qk["rage_warn"])
	_open = float(qk["open"])
	_rage_open = float(qk["rage_open"])
	_refill = float(qk["refill"])
	_shake = float(qk["shake"])
	_phase = CALM
	_phase_left = _first
	_span = _first
	var fl: Dictionary = cfg["fall"]
	_fall_dmg = float(fl["dmg"]) * dmg_k
	_fall_daze = float(fl["daze"])
	_foe_dmg = float(fl["foe_dmg"])
	var bw: Dictionary = cfg["burrow"]
	for d: Variant in bw["dex"]:
		_b_dex.append(int(d))
	_b_first = float(bw["first"])
	_b_every = float(bw["every"])
	_b_rage_every = float(bw["rage_every"])
	_b_dive = float(bw["dive"])
	_b_warn = float(bw["warn"])
	_b_min = float(bw["min"])
	_b_r = float(bw["r"])
	_b_dmg = float(bw["dmg"]) * dmg_k
	_b_ring = int(bw["ring"])
	_b_ring_dmg = float(bw["ring_dmg"])
	_b_left = _b_first
	_build_grid(a)
	_waves = _wave_list(qk["waves"])
	_rage_waves = _wave_list(qk["rage_waves"])
	_u_zones.resize(MAX_ZONES)
	_u_centers.resize(MAX_ZONES)
	_snd_rumble = Sfx.shot_id("quake", "ground")
	_snd_crash = Sfx.shot_id("nova", "rock")
	_snd_dig = Sfx.shot_id("melee", "ground")
	var lp: Dictionary = cfg["lamps"]
	_lamp_k = float(lp["quake_k"])
	var lamps := PackedVector2Array()
	for at: Variant in lp["at"]:
		if lamps.size() < MAX_LAMPS:
			lamps.append(a.center + Vector2(float(at[0]), float(at[1])) * TILE)
	var flc: Dictionary = cfg.get("floor", {})
	_mat = a.floor_material()
	_map_tex = ImageTexture.create_from_image(_map_image())
	_air = _quad("GroundAir", AIR_SHADER)
	_air_mat = _air.material as ShaderMaterial
	var holes_u := PackedVector2Array()
	holes_u.resize(MAX_HOLES)
	for i in mini(_holes.size(), MAX_HOLES):
		holes_u[i] = _holes[i]
	for m: ShaderMaterial in [_mat, _air_mat]:
		if m != null:
			_mats.append(m)
	for m in _mats:
		m.set_shader_parameter("ground_map", _map_tex)
		m.set_shader_parameter("grid_origin", Vector2(_origin) * TILE)
		m.set_shader_parameter("grid_size", Vector2i(_cols, _rows))
		m.set_shader_parameter("center", a.center)
		m.set_shader_parameter("radius", a.radius)
		m.set_shader_parameter("lamps", _lamps_u(lamps))
		m.set_shader_parameter("lamp_n", lamps.size())
		m.set_shader_parameter("swing", float(lp["swing"]))
		m.set_shader_parameter("period", float(lp["period"]))
		m.set_shader_parameter("light_r", float(lp["light_r"]))
		m.set_shader_parameter("lamp_col", _vec3(str(flc.get("lamp", "#ffd99a"))))
		m.set_shader_parameter("alarm_col", _vec3(str(flc.get("alarm", "#ff3326"))))
		m.set_shader_parameter("holes", holes_u)
		m.set_shader_parameter("hole_n", mini(_holes.size(), MAX_HOLES))
	var dust: Dictionary = cfg["dust"]
	_make_particles(int(dust["motes"]), int(dust["fall"]), flc)
	_upload()


func _vec3(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r, c.g, c.b)


func _lamps_u(list: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(MAX_LAMPS)
	for i in list.size():
		out[i] = list[i]
	return out


## Ondas de zonas dos dados (lista de listas de caracteres) em índices de zona.
func _wave_list(list: Variant) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for w: Variant in list:
		var ids := PackedInt32Array()
		for ch: Variant in w:
			var z := _z_char.find(str(ch))
			if z >= 0:
				ids.append(z)
		if not ids.is_empty():
			out.append(ids)
	return out


## Tipos dos tiles a partir da ArenaGrid montada (zonas pelos grupos `dynamic` da arena, tapete e buracos pelas marcas).
func _build_grid(a: GymArena) -> void:
	_origin = ArenaGrid.origin
	_cols = ArenaGrid.cols
	_rows = ArenaGrid.rows
	var n := _cols * _rows
	_kind.resize(n)
	_zone_of.resize(n)
	_zone_of.fill(-1)
	var dyn := a.gym.dynamic_chars() if a.gym != null else ""
	var carpet := -1
	var hole := -1
	for k: String in a.gym.pieces.keys():
		var st := (a.gym.pieces[k] as Gyms.Piece).style
		if st == "carpet":
			carpet = k.unicode_at(0)
		elif st == "burrow":
			hole = k.unicode_at(0)
	# Zonas na ordem em que aparecem no layout (de cima para baixo), uma por caractere `dynamic`.
	var sums := PackedVector2Array()
	for i in n:
		var ch := int(ArenaGrid.cell_char[i])
		var x := i % _cols
		var y := i / _cols
		var c := (Vector2(_origin + Vector2i(x, y)) + Vector2(0.5, 0.5)) * TILE
		if ch != 0 and dyn.contains(char(ch)):
			var z := _z_char.find(char(ch))
			if z < 0 and _z_char.size() < MAX_ZONES:
				_z_char.append(char(ch))
				sums.append(Vector2.ZERO)
				_z_tiles.append(0)
				z = _z_char.size() - 1
			if z >= 0:
				_zone_of[i] = z
				sums[z] += c
				_z_tiles[z] += 1
				_kind[i] = K_ZONE
				continue
		if ch == carpet and carpet >= 0:
			_kind[i] = K_CARPET
		elif ch == hole and hole >= 0:
			_kind[i] = K_HOLE
			_holes.append(c)
		elif ArenaGrid.solid[i] != 0:
			_kind[i] = K_LOW if ArenaGrid.low[i] != 0 else K_PIECE
		else:
			_kind[i] = K_FLOOR
	_z_n = _z_char.size()
	for z in _z_n:
		_z_center.append(sums[z] / float(maxi(1, _z_tiles[z])))
	_z_phase.resize(_z_n)
	_z_phase.fill(0)
	_z_t.resize(_z_n)
	_z_t.fill(0.0)


func _map_image() -> Image:
	var img := Image.create(_cols, _rows, false, Image.FORMAT_RGBA8)
	for y in _rows:
		for x in _cols:
			var i := y * _cols + x
			img.set_pixel(x, y, Color(float(_kind[i]) / 255.0, float(_zone_of[i] + 1) / 255.0, 0.0, 1.0))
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


## Poeira que flutua na luz das lâmpadas (o salão inteiro) e a cortina de poeira que cai do teto sobre a zona do aviso.
func _make_particles(motes: int, fall: int, flc: Dictionary) -> void:
	var span := arena.radius
	var lamp := Color(str(flc.get("lamp", "#ffd99a")))
	_motes = Vfx.emitter(maxi(1, motes), 6.0, Vfx.tex("res://assets/vfx/smoke.png"), false)
	_motes.name = "GroundMotes"
	_motes.local_coords = false
	_motes.position = arena.center
	_motes.visibility_rect = Rect2(-span - 80.0, -span - 80.0, span * 2.0 + 160.0, span * 2.0 + 160.0)
	_motes.z_as_relative = false
	_motes.z_index = 2
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(span * 0.9, span * 0.9, 0.0)
	m.direction = Vector3(1, 0.3, 0)
	m.spread = 180.0
	m.initial_velocity_min = 2.0
	m.initial_velocity_max = 9.0
	m.gravity = Vector3(1.5, 2.0, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 3.0
	m.turbulence_noise_scale = 4.0
	m.turbulence_influence_min = 0.04
	m.turbulence_influence_max = 0.12
	m.scale_min = 0.025
	m.scale_max = 0.05
	var mote := lamp.lerp(Color(0.78, 0.7, 0.58), 0.6)
	m.color_ramp = Vfx.ramp(PackedColorArray([Color(mote, 0.0), Color(mote, 0.32), Color(mote, 0.22), Color(mote, 0.0)]),
		PackedFloat32Array([0.0, 0.2, 0.7, 1.0]))
	_motes.process_material = m
	_motes.use_fixed_seed = true
	_motes.seed = 71
	_motes.preprocess = 4.0
	arena.add_child(_motes)
	_curtain = Vfx.emitter(maxi(1, fall), 1.6, Vfx.tex("res://assets/vfx/smoke.png"), false)
	_curtain.name = "GroundDustFall"
	_curtain.local_coords = false
	_curtain.position = arena.center
	_curtain.visibility_rect = Rect2(-200, -260, 400, 420)
	_curtain.z_as_relative = false
	_curtain.z_index = 2
	_curtain.emitting = false
	var c := ParticleProcessMaterial.new()
	c.particle_flag_disable_z = true
	c.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(70.0, 50.0, 0.0)
	c.direction = Vector3(0, 1, 0)
	c.spread = 8.0
	c.initial_velocity_min = 60.0
	c.initial_velocity_max = 120.0
	c.gravity = Vector3(0, 140, 0)
	c.scale_min = 0.05
	c.scale_max = 0.16
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.6))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	c.scale_curve = grow_tex
	c.color_ramp = Vfx.ramp(PackedColorArray([Color(0.75, 0.66, 0.52, 0.0), Color(0.78, 0.7, 0.56, 0.7), Color(0.6, 0.52, 0.42, 0.35),
		Color(0.5, 0.44, 0.36, 0.0)]), PackedFloat32Array([0.0, 0.15, 0.7, 1.0]))
	_curtain.process_material = c
	_curtain.use_fixed_seed = true
	_curtain.seed = 72
	arena.add_child(_curtain)


func set_rage(on: bool) -> void:
	raging = on
	if on:
		# O próximo tremor vem logo, já com as duas zonas; o Dugtrio (se estiver em campo) também cava mais.
		if _phase == CALM:
			_phase_left = minf(_phase_left, 1.0)
		if _motes != null:
			_motes.speed_scale = 1.5


func stop() -> void:
	_on = false
	for z in _z_n:
		if _z_phase[z] >= 2:
			arena.set_group(_z_char[z], false)
		_z_phase[z] = 0
		_z_t[z] = 0.0
	_phase = CALM
	_cur.clear()
	_tremor = 0.0
	_surface()
	if _curtain != null:
		_curtain.emitting = false
	_upload()


# ---------------------------------------------------------------- consultas (checks e captura)

func phase_name() -> String:
	return PHASES[_phase]


func zone_count() -> int:
	return _z_n


func zone_char(z: int) -> String:
	return _z_char[z]


func zone_center(z: int) -> Vector2:
	return _z_center[z]


func zone_tiles(z: int) -> int:
	return _z_tiles[z]


## A zona está desabada (o fosso aberto ou enchendo: bloqueia)?
func zone_open(z: int) -> bool:
	return z >= 0 and z < _z_n and _z_phase[z] >= 2


## Zona do tile no ponto (−1 = nenhuma).
func zone_at(p: Vector2) -> int:
	var x := floori(p.x / TILE) - _origin.x
	var y := floori(p.y / TILE) - _origin.y
	if x < 0 or y < 0 or x >= _cols or y >= _rows:
		return -1
	return _zone_of[y * _cols + x]


func current() -> PackedInt32Array:
	return _cur


func waves_now() -> Array[PackedInt32Array]:
	return _rage_waves if raging else _waves


func calm_s() -> float:
	return _rage_calm if raging else _calm


func burrow_every() -> float:
	return _b_rage_every if raging else _b_every


func hole_count() -> int:
	return _holes.size()


func hole_at(i: int) -> Vector2:
	return _holes[i]


func burrow_phase() -> int:
	return _b_phase


func burrow_target() -> int:
	return _b_to


func tile_kind(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= _cols or y >= _rows:
		return K_PIECE
	return _kind[y * _cols + x]


## Com as zonas `zs` desabadas: fração do chão andável do disco que vira fosso e se o resto segue ligado (4 vizinhos; sem
## bolsões). Só checks (aloca).
func safety(zs: PackedInt32Array) -> Vector2:
	var open := arena.radius - ArenaGrid.RING - 12.0
	var walk := PackedByteArray()
	walk.resize(_cols * _rows)
	var total := 0
	var pit := 0
	var first := -1
	for i in _cols * _rows:
		var x := i % _cols
		var y := i / _cols
		var c := (Vector2(_origin + Vector2i(x, y)) + Vector2(0.5, 0.5)) * TILE
		if _kind[i] in [K_PIECE, K_LOW] or c.distance_to(arena.center) >= open:
			continue
		total += 1
		if _zone_of[i] >= 0 and zs.has(_zone_of[i]):
			pit += 1
			continue
		walk[i] = 1
		if first < 0:
			first = i
	var seen := PackedByteArray()
	seen.resize(_cols * _rows)
	var queue := PackedInt32Array()
	var reached := 0
	if first >= 0:
		queue.append(first)
		seen[first] = 1
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		reached += 1
		for o: int in [1, -1, _cols, -_cols]:
			var j := i + o
			if j < 0 or j >= _cols * _rows or walk[j] == 0 or seen[j] != 0:
				continue
			if absi(o) == 1 and j / _cols != i / _cols:
				continue
			seen[j] = 1
			queue.append(j)
	return Vector2(float(pit) / float(maxi(1, total)), 0.0 if reached == total - pit else 1.0)


## Checks e captura: o próximo tremor começa já (o aviso corre do começo) nas zonas `zs` (vazio: as da vez).
func force_quake(zs: PackedInt32Array = PackedInt32Array()) -> void:
	_begin_warn(zs)


## Checks e captura: o Dugtrio em campo começa a cavar já.
func force_burrow() -> void:
	_b_left = 0.0


## Checks: fossos fechados, calendários adiados por `secs` s (o Dugtrio volta à superfície).
func quiet(secs: float) -> void:
	for z in _z_n:
		if _z_phase[z] >= 2:
			arena.set_group(_z_char[z], false)
		_z_phase[z] = 0
		_z_t[z] = 0.0
	_cur.clear()
	_phase = CALM
	_phase_left = secs
	_span = secs
	_tremor = 0.0
	_b_left = secs
	_surface()
	if _curtain != null:
		_curtain.emitting = false
	_upload()


# ---------------------------------------------------------------- tique

func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	clock += delta
	_cycle(delta)
	_track_body()
	_burrow(delta)
	_upload()


## Calendário dos tremores: calmo → aviso → fosso aberto → enchendo → calmo.
func _cycle(delta: float) -> void:
	_phase_left -= delta
	_after_quake += delta
	for k in _cur.size():
		_z_t[_cur[k]] += delta
	match _phase:
		CALM:
			_tremor = maxf(0.0, 1.0 - _after_quake / TREMOR_FADE)
			if _phase_left <= 0.0:
				_begin_warn(PackedInt32Array())
		WARN:
			_tremor = clampf(1.0 - _phase_left / maxf(0.01, _span), 0.0, 1.0)
			if _phase_left <= 0.0:
				_collapse()
		OPEN:
			_tremor = maxf(0.0, 1.0 - _after_quake / TREMOR_FADE)
			if _phase_left <= 0.0:
				_set_phase(REFILL, _refill)
				for k in _cur.size():
					_z_phase[_cur[k]] = 3
					_z_t[_cur[k]] = 0.0
				Sfx.at(_snd_crash, _z_center[_cur[0]] if not _cur.is_empty() else arena.center)
		REFILL:
			_tremor = 0.0
			if _phase_left <= 0.0:
				for k in _cur.size():
					var z := _cur[k]
					_z_phase[z] = 0
					_z_t[z] = 0.0
					arena.set_group(_z_char[z], false)
					Parts.burst(get_tree(), Parts.DUST, _z_center[z], 4, 50.0, -PI * 0.5, TAU, Color(0.55, 0.46, 0.36), 14.0, 0.7)
				_cur.clear()
				_set_phase(CALM, calm_s())


func _set_phase(ph: int, secs: float) -> void:
	_phase = ph
	_phase_left = secs
	_span = maxf(0.01, secs)


func _begin_warn(zs: PackedInt32Array) -> void:
	if _z_n == 0:
		return
	# Fossos que ainda estejam abertos (um tremor forçado no meio de outro) voltam a ser chão antes.
	for k in _cur.size():
		if _z_phase[_cur[k]] >= 2:
			arena.set_group(_z_char[_cur[k]], false)
		_z_phase[_cur[k]] = 0
	if zs.is_empty():
		var list := waves_now()
		if raging:
			_cur = list[_rage_i % list.size()].duplicate()
			_rage_i += 1
		else:
			_cur = list[_wave_i % list.size()].duplicate()
			_wave_i += 1
	else:
		_cur = zs.duplicate()
	for k in _cur.size():
		_z_phase[_cur[k]] = 1
		_z_t[_cur[k]] = 0.0
	_set_phase(WARN, _rage_warn if raging else _warn)
	Sfx.at(_snd_rumble, arena.center)
	Cam.rumble_in(get_tree(), 1.6 + 0.6 * float(_cur.size()), _span)
	# A cortina de poeira cai do teto sobre a (primeira) zona do aviso.
	if _curtain != null:
		_curtain.global_position = _z_center[_cur[0]]
		_curtain.emitting = true
		_curtain.amount_ratio = 1.0


## O chão desaba: quem está na zona cai, a zona vira fosso (grupo fechado: o `_evict` da arena cospe quem estava em cima).
func _collapse() -> void:
	quakes += 1
	_after_quake = 0.0
	var tree := get_tree()
	var fell := false
	if _player != null and not bool(_player.get("down")):
		var flying := bool(_player.get("hovers")) if "hovers" in _player else false
		var z := zone_at(_player.global_position)
		fell = not flying and z >= 0 and _cur.has(z)
	# A horda na zona leva o dano da queda (sem nó por inimigo; arrays da horda).
	var h := Combat.horde()
	if h != null:
		for i in h.count:
			if (h.flags[i] & (HordeSystem.FLAG_DEAD | HordeSystem.FLAG_HOVERS)) != 0:
				continue
			var z := zone_at(h.pos[i])
			if z >= 0 and _cur.has(z):
				foe_falls += 1
				h.hurt(i, _foe_dmg, "Fosso")
	for k in _cur.size():
		var z := _cur[k]
		_z_phase[z] = 2
		_z_t[z] = 0.0
		arena.set_group(_z_char[z], true)
		var at := _z_center[z]
		# Poeira e torrões saltam da borda inteira do fosso (quatro pontos em volta e o meio).
		for k2 in 5:
			var off := Vector2.ZERO if k2 == 0 else Vector2.from_angle(float(k2) * TAU / 4.0 + 0.6) * 44.0
			Parts.burst(tree, Parts.DUST, at + off, 3, 90.0, -PI * 0.5, TAU, Color(0.6, 0.52, 0.41), 16.0, 1.0)
			Parts.burst(tree, Parts.DEBRIS, at + off - Vector2(0, 6), 3, 170.0, -PI * 0.5, 2.4, Color(0.36, 0.28, 0.2), 3.0, 0.6, at.y + off.y + 8.0)
		Sfx.at(_snd_crash, at)
	Cam.kick_in(tree, _shake)
	_set_phase(OPEN, _rage_open if raging else _open)
	if _curtain != null:
		_curtain.emitting = false
	if fell:
		falls += 1
		var p := _player.global_position
		_player.call("hurt", _fall_dmg, "Fosso")
		if _player.has_method("daze"):
			_player.call("daze", _fall_daze)
		Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 8), 8, 160.0, -PI * 0.5, 1.6, Color(0.42, 0.33, 0.24), 3.0, 0.6, p.y + 6.0)
		Parts.burst(tree, Parts.DUST, p, 5, 70.0, -PI * 0.5, TAU, Color(0.66, 0.57, 0.45), 14.0, 0.8)
		if not _announced_fall:
			_announced_fall = true
			_announce("Você caiu no fosso! Fique fora da terra solta quando ela rachar.", 2.6)
	if not _announced_quake:
		_announced_quake = true
		_announce("Terremoto! A terra solta desaba em fosso; a poeira e as rachaduras avisam antes.", 2.8)


# ---------------------------------------------------------------- o Dugtrio cava

func _track_body() -> void:
	if _body != null and is_instance_valid(_body) and _body.is_inside_tree() and float(_body.get("hp")) > 0.0:
		return
	if _b_phase != B_IDLE:
		_b_phase = B_IDLE
		_b_to = -1
	_body = get_tree().get_first_node_in_group("gym_member") as Node2D
	_brain = _body.get_node_or_null("Gym") as GymMon if _body != null else null
	_digger = _body != null and "dex" in _body and _b_dex.has(int(_body.get("dex")))
	_b_left = _b_first


## Calendário do Dugtrio: parado, some no chão; o buraco mais perto do jogador (longe o bastante) avisa; ele sai ali.
func _burrow(delta: float) -> void:
	if not _digger or _body == null or _player == null or _holes.is_empty():
		return
	match _b_phase:
		B_IDLE:
			_b_left -= delta
			if _b_left > 0.0:
				return
			if _brain != null and _brain.dashing():
				_b_left = RETRY
				return
			var to := _pick_hole()
			if to < 0:
				_b_left = RETRY
				return
			_b_to = to
			_b_from = _body.global_position
			_b_phase = B_DIVE
			_b_left = _b_dive
			_b_total = _b_dive + _b_warn
			dives += 1
			_body.set("hold_t", _b_dive + 0.2)
			if _brain != null:
				_brain.set_physics_process(false)
			Parts.burst(get_tree(), Parts.DEBRIS, _b_from - Vector2(0, 6), 6, 130.0, -PI * 0.5, 2.4, Color(0.42, 0.33, 0.24), 3.0, 0.5, _b_from.y + 6.0)
			Parts.burst(get_tree(), Parts.DUST, _b_from, 4, 60.0, -PI * 0.5, TAU, Color(0.6, 0.51, 0.4), 14.0, 0.7)
			Sfx.at(_snd_dig, _b_from)
		B_DIVE:
			_b_left -= delta
			_body.set("hold_t", maxf(float(_body.get("hold_t")), 0.15))
			if _b_left <= 0.0:
				_body.visible = false
				_b_phase = B_UNDER
				_b_left = _b_warn
				if not _announced_burrow:
					_announced_burrow = true
					_announce("O Dugtrio cavou! O buraco que racha é de onde ele vai sair.", 2.6)
		B_UNDER:
			_b_left -= delta
			_body.set("hold_t", 0.15)
			if _b_left <= 0.0:
				_emerge()


## O buraco mais perto do jogador que esteja a pelo menos `min` px dele e fora de fosso (−1 se nenhum).
func _pick_hole() -> int:
	var pp := _player.global_position
	var best := -1
	var best_d := INF
	for i in _holes.size():
		var d := pp.distance_squared_to(_holes[i])
		if d < _b_min * _b_min or zone_open(zone_at(_holes[i])):
			continue
		if d < best_d:
			best_d = d
			best = i
	return best


func _emerge() -> void:
	var at := _holes[_b_to]
	if ArenaGrid.blocks(at, 14.0):
		at = ArenaGrid.nearest_free(at, 14.0)
	_body.global_position = at
	_surface()
	_body.set("hold_t", 0.35)
	emerges += 1
	var tree := get_tree()
	if not bool(_player.get("down")) and _player.global_position.distance_squared_to(at) < _b_r * _b_r:
		emerge_hits += 1
		_player.call("hurt", _b_dmg, "Escavar")
	if _brain != null:
		_brain.ring_at(at - Vector2(0, 10), _b_ring, _b_ring_dmg)
	Rock.slide_land(tree, at, _b_r * 0.7)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 8), 8, 190.0, -PI * 0.5, 2.0, Color(0.42, 0.33, 0.24), 3.0, 0.6, at.y + 6.0)
	Sfx.at(_snd_crash, at)
	_b_phase = B_IDLE
	_b_to = -1
	_b_left = burrow_every()


## Põe o Pokémon que cavou de volta à superfície (visível, atacando).
func _surface() -> void:
	if _body != null and is_instance_valid(_body):
		_body.visible = true
	if _brain != null and is_instance_valid(_brain):
		_brain.set_physics_process(true)
	if _b_phase != B_IDLE:
		_b_phase = B_IDLE
		_b_to = -1


func _announce(text: String, secs: float) -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("announce"):
		run.call("announce", text, secs, "boss")


# ---------------------------------------------------------------- desenho

## Uniforms: por zona (aviso 0..1, abertura 0..1, enchimento 0..1, idade), o tremor das lâmpadas, o buraco do Dugtrio e a fúria.
func _upload() -> void:
	for z in MAX_ZONES:
		if z < _z_n:
			var ph := _z_phase[z]
			var t := _z_t[z]
			var w := clampf(t / maxf(0.01, _span), 0.0, 1.0) if ph == 1 else 0.0
			var o := clampf(t / COLLAPSE_S, 0.0, 1.0) if ph == 2 else (1.0 if ph == 3 else 0.0)
			var f := clampf(t / maxf(0.01, _refill), 0.0, 1.0) if ph == 3 else 0.0
			_u_zones[z] = Vector4(w, o, f, t)
			_u_centers[z] = _z_center[z]
		else:
			_u_zones[z] = Vector4.ZERO
			_u_centers[z] = Vector2.ZERO
	var bur := Vector4(0.0, 0.0, 0.0, 0.0)
	if _b_to >= 0 and _b_phase != B_IDLE:
		var hp := _holes[_b_to]
		var done := (_b_dive - _b_left) if _b_phase == B_DIVE else (_b_dive + _b_warn - _b_left)
		bur = Vector4(hp.x, hp.y, clampf(done / maxf(0.01, _b_total), 0.0, 1.0), _b_r)
	for m in _mats:
		m.set_shader_parameter("zones", _u_zones)
		m.set_shader_parameter("zone_c", _u_centers)
		m.set_shader_parameter("zone_n", _z_n)
		m.set_shader_parameter("tremor", _tremor * _lamp_k)
		m.set_shader_parameter("burrow", bur)
		m.set_shader_parameter("rage", 1.0 if raging else 0.0)
