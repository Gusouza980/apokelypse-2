extends Node

## Mecânica de Planta da arena do ginásio (Erika; plano docs/plans/2026-12-09-kanto.md, fatia K5c). Carregada pela
## GymArena pelo id "grass" dos dados (data/gyms.json `arenas.grass`). O jardim de Celadon: flores gigantes, canteiros e o
## lago com a ponte (peças do layout). Duas peças da mecânica, tudo em arrays paralelos (sem nó por nuvem ou trepadeira):
## - Pólen: as flores gigantes, em rodízio, puxam o ar (a flor brilha) e soltam uma nuvem que cresce, vaga com a brisa
##   (a direção gira devagar) puxada de leve para o jogador e some. Quem fica `expose` s no núcleo de uma nuvem fica
##   confuso: o jogador anda com o movimento invertido por `secs` s (aviso: anel de pólen que enche no pé antes, e o
##   símbolo de setas trocadas com o tempo que falta acima da cabeça), depois `grace` s sem pegar pólen; a horda leva a
##   confusão de sempre (HordeSystem.conf_add). Na fúria o ás também solta nuvens do corpo.
## - Trepadeiras: saem do canteiro mais perto do alvo e rastejam pelo chão até um círculo (o aviso: a linha da trepadeira
##   e o círculo tracejado com brotos que crescem); ao irromper, prendem quem está dentro: o jogador fere (× dificuldade e
##   ameaça) e fica preso (`daze`: não anda, os golpes seguem; `grace` s sem ser preso de novo), a horda leva Ancorado e
##   fica parada. A primeira de cada leva mira onde o jogador estará em `lead` s.
## Os Pokémon da líder são imunes às duas (não são consultados). Fúria do ás: nuvens maiores, mais rápidas e mais
## frequentes, trepadeiras mais frequentes, mais rápidas e mais largas.
## O desenho é o shader do chão da arena (shaders/gym_floor_grass.gdshader: lago, ponte, trepadeiras e a sombra das
## nuvens) e um quad no ar por cima de tudo (shaders/gym_air_grass.gdshader: as nuvens). Esta peça só atualiza os
## uniforms, uma vez por tique, e um nó único desenha o estado do jogador (VFX único, CLAUDE.md 1.1). Um _physics_process
## para tudo; zero alocação no laço (CLAUDE.md 1.4). Sorteios no Rng.elite (seed da run).

const Parts := preload("res://scripts/fx_particles.gd")
const Fx := preload("res://scripts/fire_fx.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const AIR_SHADER := preload("res://shaders/gym_air_grass.gdshader")
const TILE := 32.0
## Tamanho dos arrays do shader.
const MAX_CLOUDS := 12
const MAX_VINES := 8
const MAX_RINGS := 12
const MAX_ROWS := 32
const PLAYER_R := 12.0
const RETRY := 0.5 ## s até tentar de novo um sopro sem vaga
## Fases da trepadeira.
const CREEP := 0
const HOLD := 1
const RETRACT := 2

var arena: GymArena
var raging := false
var clock := 0.0
## Checks: sopros de pólen, nuvens agora, vezes que o jogador ficou confuso, exposição atual (s), confusões na horda,
## trepadeiras lançadas, vezes que prenderam o jogador, horda presa e nuvens do ás.
var puffs := 0
var confusions := 0
var exposure := 0.0
var foe_confused := 0
var vines_cast := 0
var roots := 0
var foe_rooted := 0
var ace_puffs := 0
var last_cloud := -1

var _on := true
var _player: Node2D
var _mat: ShaderMaterial
var _air: Polygon2D
var _air_mat: ShaderMaterial
var _hud: Node2D
var _announced := false
# Peças: índices em arena.blocks das flores (F) e dos canteiros (B), e o retângulo (mundo) de cada canteiro.
var _flowers := PackedInt32Array()
var _beds := PackedInt32Array()
var _bed_rect: Array[Rect2] = []
var _turn := 0
# Pólen (dos dados).
var _every := 4.2
var _rage_every := 2.6
var _rage_per := 2
var _inhale := 0.9
var _grow := 1.0
var _r := 74.0
var _rage_r := 92.0
var _drift := 26.0
var _rage_drift := 36.0
var _wind_turn := 0.12
var _steer := 0.35
var _life := 9.0
var _fade := 1.5
var _max := 8
var _rage_max := 12
var _ace_every := 5.0
var _core := 0.85
var _expose := 0.35
var _conf_s := 2.2
var _rage_conf_s := 2.6
var _conf_grace := 2.0
var _foe_stacks := 2
var _foe_every := 0.5
var _foe_root := 3
var _foe_stun := 1.2
# Nuvens: centro, raio cheio, idade, vida; quantas.
var _c_pos := PackedVector2Array()
var _c_r := PackedFloat32Array()
var _c_age := PackedFloat32Array()
var _c_life := PackedFloat32Array()
var _c_n := 0
# Sopro: tempo até o próximo, flores puxando o ar agora (índices em _flowers) e o tempo que falta.
var _puff_left := 2.0
var _in_f := PackedInt32Array()
var _in_n := 0
var _in_left := 0.0
var _ace_left := 0.0
# Trepadeiras (dos dados).
var _v_every := 4.6
var _v_rage_every := 3.0
var _v_n := 2
var _v_rage_n := 3
var _lead := 0.45
var _warn := 1.3
var _rage_warn := 1.05
var _vr := 56.0
var _rage_vr := 66.0
var _hold := 1.0
var _retract := 0.45
var _spread := 110.0
var _p_dmg := 10.0
var _p_root := 1.0
var _p_grace := 1.5
# Trepadeiras: alvo, origem (borda do canteiro), canteiro (índice em _beds), raio, fase, tempo que falta, tempo da fase.
var _v_at := PackedVector2Array()
var _v_from := PackedVector2Array()
var _v_bed := PackedInt32Array()
var _v_rad := PackedFloat32Array()
var _v_phase := PackedInt32Array()
var _v_left := PackedFloat32Array()
var _v_span := PackedFloat32Array()
var _vn := 0
var _vine_left := 4.0
# Jogador: carência da confusão e da prisão, tempo preso (para o desenho) e confusão da horda.
var _conf_grace_left := 0.0
var _root_grace_left := 0.0
var root_left := 0.0
var _foe_left := 0.0
var _fx_n := 0
# Sons.
var _snd_puff := -1
var _snd_vine := -1
# Uniforms (pré-alocados).
var _u_clouds := PackedVector4Array()
var _u_vines := PackedVector4Array()
var _u_src := PackedVector4Array()
var _u_beds := PackedFloat32Array()


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	var pc: Dictionary = cfg["pollen"]
	_every = float(pc["every"])
	_rage_every = float(pc["rage_every"])
	_rage_per = int(pc["rage_per"])
	_inhale = float(pc["inhale"])
	_grow = float(pc["grow"])
	_r = float(pc["r"])
	_rage_r = float(pc["rage_r"])
	_drift = float(pc["drift"])
	_rage_drift = float(pc["rage_drift"])
	_wind_turn = float(pc["wind_turn"])
	_steer = clampf(float(pc["steer"]), 0.0, 1.0)
	_life = float(pc["life"])
	_fade = float(pc["fade"])
	_max = mini(int(pc["max"]), MAX_CLOUDS)
	_rage_max = mini(int(pc["rage_max"]), MAX_CLOUDS)
	_ace_every = float(pc["ace_every"])
	_puff_left = float(pc["first"])
	var cf: Dictionary = cfg["confusion"]
	_core = float(cf["core"])
	_expose = float(cf["expose"])
	_conf_s = float(cf["secs"])
	_rage_conf_s = float(cf["rage_secs"])
	_conf_grace = float(cf["grace"])
	var fo: Dictionary = cfg["foe"]
	_foe_stacks = int(fo["stacks"])
	_foe_every = float(fo["every"])
	_foe_root = int(fo["root"])
	_foe_stun = float(fo["stun"])
	var vd: Dictionary = cfg["vines"]
	_v_every = float(vd["every"])
	_v_rage_every = float(vd["rage_every"])
	_v_n = int(vd["n"])
	_v_rage_n = int(vd["rage_n"])
	_lead = float(vd["lead"])
	_warn = float(vd["warn"])
	_rage_warn = float(vd["rage_warn"])
	_vr = float(vd["r"])
	_rage_vr = float(vd["rage_r"])
	_hold = float(vd["hold"])
	_retract = float(vd["retract"])
	_spread = float(vd["spread_min"])
	_vine_left = float(vd["first"])
	var vmax := mini(int(vd["max"]), MAX_VINES)
	var pl: Dictionary = cfg["player"]
	_p_dmg = float(pl["dmg"]) * dmg_k
	_p_root = float(pl["root"])
	_p_grace = float(pl["grace"])
	_c_pos.resize(MAX_CLOUDS)
	_c_r.resize(MAX_CLOUDS)
	_c_age.resize(MAX_CLOUDS)
	_c_life.resize(MAX_CLOUDS)
	_v_at.resize(vmax)
	_v_from.resize(vmax)
	_v_bed.resize(vmax)
	_v_rad.resize(vmax)
	_v_phase.resize(vmax)
	_v_left.resize(vmax)
	_v_span.resize(vmax)
	_u_clouds.resize(MAX_CLOUDS)
	_u_vines.resize(MAX_VINES)
	_u_src.resize(MAX_VINES)
	# Peças: flores (fonte do pólen) e canteiros (fonte das trepadeiras), pelo caractere do layout.
	for k in a.blocks.size():
		var b := a.blocks[k]
		var piece: Gyms.Piece = a.gym.pieces.get(b.piece) as Gyms.Piece if b.piece != "" else null
		if piece == null:
			continue
		if piece.style == "bloom":
			_flowers.append(k)
		elif piece.style == "bed":
			_beds.append(k)
			_bed_rect.append(Rect2(Vector2(b.tiles.position) * TILE, Vector2(b.tiles.size) * TILE))
	_in_f.resize(maxi(1, _flowers.size()))
	_snd_puff = Sfx.shot_id("aura", "grass")
	_snd_vine = Sfx.shot_id("melee", "grass")
	_mat = a.floor_material()
	if _mat != null:
		_floor_masks(cfg)
	_make_air(cfg)
	_make_hud(cfg)
	_upload()


## Máscaras do chão: o lago (linhas do layout como bits), a ponte, e as peças que ganham o anel de rastelo no cascalho.
func _floor_masks(cfg: Dictionary) -> void:
	var rows := PackedInt32Array()
	rows.resize(MAX_ROWS)
	rows.fill(0)
	var pond := ""
	for k: String in arena.gym.pieces.keys():
		if (arena.gym.pieces[k] as Gyms.Piece).style == "pond":
			pond += k
	for y in mini(arena.gym.layout.size(), MAX_ROWS):
		var line: String = arena.gym.layout[y]
		var bits := 0
		for x in mini(line.length(), 31):
			if pond.contains(line[x]):
				bits |= 1 << x
		rows[y] = bits
	_mat.set_shader_parameter("pond_rows", rows)
	_mat.set_shader_parameter("grid_origin", Vector2(ArenaGrid.origin) * TILE)
	_mat.set_shader_parameter("grid_size", Vector2i(ArenaGrid.cols, ArenaGrid.rows))
	var br: Array = cfg.get("bridge", [])
	if br.size() == 4:
		var p0 := arena.center + Vector2(float(br[0]) - 0.5, float(br[1]) - 0.5) * TILE
		var p1 := arena.center + Vector2(float(br[2]) + 0.5, float(br[3]) + 0.5) * TILE
		_mat.set_shader_parameter("bridge", Vector4(p0.x, p0.y, p1.x, p1.y))
	# Anéis do rastelo: em volta de cada peça (centro e meia-largura).
	var rings := PackedVector4Array()
	rings.resize(MAX_RINGS)
	var n := 0
	for b in arena.blocks:
		if n >= MAX_RINGS:
			break
		var r := Rect2(Vector2(b.tiles.position) * TILE, Vector2(b.tiles.size) * TILE)
		rings[n] = Vector4(r.get_center().x, r.get_center().y, r.size.x * 0.5, r.size.y * 0.5)
		n += 1
	_mat.set_shader_parameter("rings", rings)
	_mat.set_shader_parameter("ring_n", n)
	# Carpas: uma volta em cada metade do lago (centro de cada lado da ponte).
	var sum := [Vector2.ZERO, Vector2.ZERO]
	var cnt := [0, 0]
	for y in mini(arena.gym.layout.size(), MAX_ROWS):
		var line: String = arena.gym.layout[y]
		for x in line.length():
			if pond.contains(line[x]):
				var w := (Vector2(ArenaGrid.origin) + Vector2(x, y) + Vector2(0.5, 0.5)) * TILE
				var side := 0 if w.x < arena.center.x else 1
				sum[side] += w
				cnt[side] += 1
	var koi := PackedVector2Array()
	for side in 2:
		koi.append(sum[side] / float(cnt[side]) if cnt[side] > 0 else arena.center)
	_mat.set_shader_parameter("koi_at", koi)


func _make_air(cfg: Dictionary) -> void:
	_air = Polygon2D.new()
	_air.name = "PollenAir"
	var h := arena.radius + 120.0
	_air.polygon = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	_air.position = arena.center
	_air.z_as_relative = false
	_air.z_index = 2 # acima de quem anda (0 e 1), abaixo dos efeitos de golpe (3+)
	_air_mat = ShaderMaterial.new()
	_air_mat.shader = AIR_SHADER
	var fl: Dictionary = cfg.get("floor", {})
	var pol: Array = fl.get("pollen", ["#c9b347", "#f2dc62", "#fff6b8"])
	var cols := PackedVector3Array()
	for c: Variant in pol:
		var cc := Color(str(c))
		cols.append(Vector3(cc.r, cc.g, cc.b))
	_air_mat.set_shader_parameter("pollen", cols)
	_air.material = _air_mat
	arena.add_child(_air)


func _make_hud(cfg: Dictionary) -> void:
	_hud = Node2D.new()
	_hud.name = "PollenStatus"
	_hud.z_as_relative = false
	_hud.z_index = 6
	_hud.set_script(load("res://scripts/arena_grass_status.gd"))
	arena.add_child(_hud)
	var fl: Dictionary = cfg.get("floor", {})
	var pol: Array = fl.get("pollen", ["#c9b347", "#f2dc62", "#fff6b8"])
	var vine: Array = fl.get("vine", ["#1f4a1c", "#33702a", "#4f9a38", "#8fd060"])
	_hud.call("setup", self, Color(str(pol[1])), Color(str(pol[2])), Color(str(vine[1])), Color(str(vine[3])))


func set_rage(on: bool) -> void:
	raging = on
	if on:
		# O próximo sopro e a próxima leva de trepadeiras vêm logo.
		_puff_left = minf(_puff_left, 0.6)
		_vine_left = minf(_vine_left, 1.2)
		_ace_left = 1.5


func stop() -> void:
	_on = false
	for k in _flowers:
		arena.blocks[k].set_charge(0.0)
	for k in _beds:
		arena.blocks[k].set_charge(0.0)
	if _hud != null:
		_hud.visible = false


# ---------------------------------------------------------------- consultas (checks e captura)

func cloud_count() -> int:
	return _c_n


func cloud_pos(i: int) -> Vector2:
	return _c_pos[i]


## Raio do núcleo da nuvem `i` agora (cresce no começo, encolhe ao sumir).
func cloud_core(i: int) -> float:
	return _cloud_r(i) * _core


func vine_count() -> int:
	return _vn


func vine_at(i: int) -> Vector2:
	return _v_at[i]


func vine_from(i: int) -> Vector2:
	return _v_from[i]


func vine_phase(i: int) -> int:
	return _v_phase[i]


func vine_bed(i: int) -> int:
	return _beds[_v_bed[i]]


func vine_radius(i: int) -> float:
	return _v_rad[i]


## Exposição do jogador ao pólen (0..1; cheia confunde).
func exposure_k() -> float:
	return clampf(exposure / maxf(0.01, _expose), 0.0, 1.0)


## Tempo da confusão (com a fúria).
func conf_secs() -> float:
	return _rage_conf_s if raging else _conf_s


func flower_count() -> int:
	return _flowers.size()


func bed_count() -> int:
	return _beds.size()


## Tempos e tamanhos de agora (com a fúria).
func puff_every() -> float:
	return _rage_every if raging else _every


func cloud_radius() -> float:
	return _rage_r if raging else _r


func drift_speed() -> float:
	return _rage_drift if raging else _drift


func vine_every() -> float:
	return _v_rage_every if raging else _v_every


func vine_warn() -> float:
	return _rage_warn if raging else _warn


func vines_per_wave() -> int:
	return _v_rage_n if raging else _v_n


## Checks e captura: põe uma nuvem já crescida em `at` (vida inteira).
func force_cloud(at: Vector2) -> void:
	_add_cloud(at)
	if _c_n > 0:
		_c_age[_c_n - 1] = _grow


## Checks e captura: lança já uma trepadeira com alvo em `at` (sai do canteiro mais perto).
func force_vine(at: Vector2) -> void:
	_add_vine(at)


## Checks: apaga nuvens e trepadeiras e adia os calendários por `secs` s.
func quiet(secs: float) -> void:
	_c_n = 0
	_vn = 0
	_in_n = 0
	_puff_left = secs
	_vine_left = secs
	_ace_left = secs
	for k in _flowers:
		arena.blocks[k].set_charge(0.0)
	for k in _beds:
		arena.blocks[k].set_charge(0.0)
	_upload()


# ---------------------------------------------------------------- tique

func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	clock += delta
	_conf_grace_left = maxf(0.0, _conf_grace_left - delta)
	_root_grace_left = maxf(0.0, _root_grace_left - delta)
	root_left = maxf(0.0, root_left - delta)
	_puffing(delta)
	_ace_puff(delta)
	_clouds(delta)
	_vines(delta)
	_pollen_player(delta)
	_pollen_horde(delta)
	_upload()
	if _hud != null:
		_hud.call("track", _player)


## Calendário do pólen: em rodízio, as flores puxam o ar e depois sopram uma nuvem cada.
func _puffing(delta: float) -> void:
	if _flowers.is_empty():
		return
	if _in_n > 0:
		_in_left -= delta
		var v := clampf(1.0 - _in_left / maxf(0.01, _inhale), 0.0, 1.0)
		for k in _in_n:
			arena.blocks[_flowers[_in_f[k]]].set_charge(maxf(0.08, v))
		if _in_left > 0.0:
			return
		for k in _in_n:
			var b := arena.blocks[_flowers[_in_f[k]]]
			b.set_charge(0.0)
			# A nuvem nasce na frente da flor (do lado do centro), já no chão livre.
			var at := b.global_position - Vector2(0.0, float(b.tiles.size.y) * TILE * 0.5)
			at += (arena.center - at).normalized() * (float(b.tiles.size.x) * TILE * 0.5 + 18.0)
			_add_cloud(at)
			Parts.burst(get_tree(), Parts.MOTE, b.top_point(), 10, 90.0, -PI * 0.5, 2.2, Color(1.0, 0.92, 0.45), 3.0, 0.9)
			if k == 0:
				Sfx.at(_snd_puff, at)
		_in_n = 0
		return
	_puff_left -= delta
	if _puff_left > 0.0:
		return
	var per := _rage_per if raging else 1
	var cap := _rage_max if raging else _max
	if _c_n + per > cap:
		_puff_left = RETRY
		return
	_puff_left = puff_every()
	_in_n = mini(per, _flowers.size())
	for k in _in_n:
		_in_f[k] = (_turn + k * maxi(1, _flowers.size() / maxi(1, _in_n))) % _flowers.size()
	_turn += 1
	_in_left = _inhale


## Fúria: o ás solta uma nuvem do corpo de tempos em tempos.
func _ace_puff(delta: float) -> void:
	if not raging:
		return
	_ace_left -= delta
	if _ace_left > 0.0:
		return
	_ace_left = _ace_every
	var b := get_tree().get_first_node_in_group("gym_member") as Node2D
	if b == null or _c_n >= _rage_max:
		return
	_add_cloud(b.global_position)
	ace_puffs += 1
	Parts.burst(get_tree(), Parts.MOTE, b.global_position - Vector2(0, 24), 14, 120.0, -PI * 0.5, TAU, Color(1.0, 0.9, 0.4), 3.0, 0.9)


func _add_cloud(at: Vector2) -> void:
	if _c_n >= MAX_CLOUDS:
		return
	var i := _c_n
	_c_pos[i] = at
	_c_r[i] = cloud_radius()
	_c_age[i] = 0.0
	_c_life[i] = _life
	_c_n += 1
	puffs += 1
	last_cloud = i


## Raio da nuvem agora: cresce em `grow` s e encolhe nos últimos `fade` s.
func _cloud_r(i: int) -> float:
	var age := _c_age[i]
	var k := clampf(age / maxf(0.01, _grow), 0.0, 1.0)
	var left := _c_life[i] - age
	if left < _fade:
		k *= clampf(left / maxf(0.01, _fade), 0.0, 1.0)
	return _c_r[i] * (0.25 + 0.75 * k) if k > 0.0 else 0.0


## As nuvens vagam com a brisa (direção que gira devagar), puxadas de leve para o jogador, presas ao disco.
func _clouds(delta: float) -> void:
	var wind := Vector2.from_angle(clock * _wind_turn + 0.7)
	var speed := drift_speed()
	var open := arena.radius - ArenaGrid.RING
	var pp := _player.global_position if _player != null else arena.center
	var i := 0
	while i < _c_n:
		_c_age[i] += delta
		if _c_age[i] >= _c_life[i]:
			_c_n -= 1
			_c_pos[i] = _c_pos[_c_n]
			_c_r[i] = _c_r[_c_n]
			_c_age[i] = _c_age[_c_n]
			_c_life[i] = _c_life[_c_n]
			continue
		var p := _c_pos[i]
		var to := pp - p
		var dir := wind
		if to.length_squared() > 1.0:
			dir = wind.lerp(to.normalized(), _steer)
		var rel := p - arena.center
		var room := open - _c_r[i] * 0.45
		if rel.length_squared() > room * room:
			dir = dir.lerp(-rel.normalized(), 0.8) # a borda devolve a nuvem para dentro
		_c_pos[i] = p + dir.normalized() * speed * delta
		i += 1


## Pólen no jogador: a exposição sobe enquanto ele está no núcleo de uma nuvem e cai fora dela; cheia, confunde.
func _pollen_player(delta: float) -> void:
	if _player == null or bool(_player.get("down")):
		exposure = 0.0
		return
	if _conf_grace_left > 0.0 or float(_player.get("conf_t")) > 0.0:
		exposure = 0.0
		return
	var p := _player.global_position
	var inside := false
	for i in _c_n:
		var cr := cloud_core(i)
		if cr > 0.0 and p.distance_squared_to(_c_pos[i]) < cr * cr:
			inside = true
			break
	if not inside:
		exposure = maxf(0.0, exposure - delta * 2.0)
		return
	exposure += delta
	if exposure < _expose:
		return
	exposure = 0.0
	var secs := _rage_conf_s if raging else _conf_s
	_player.call("confuse", secs)
	_conf_grace_left = secs + _conf_grace
	confusions += 1
	var tree := get_tree()
	Parts.burst(tree, Parts.MOTE, p - Vector2(0, 20), 16, 110.0, -PI * 0.5, TAU, Color(1.0, 0.93, 0.5), 3.0, 0.8)
	Fx.spawn(tree, Fx.P_DAZE, p - Vector2(0, 36), Vector2(34, 14), 0.6)
	Sfx.at(_snd_puff, p)
	if not _announced:
		_announced = true
		var run := tree.get_first_node_in_group("run")
		if run != null and run.has_method("announce"):
			run.call("announce", "Pólen! Os comandos ficam invertidos por um instante.", 2.4, "boss")


## Pólen na horda: confusão de sempre a cada `foe.every` s para quem está no núcleo de uma nuvem.
func _pollen_horde(delta: float) -> void:
	_foe_left -= delta
	if _foe_left > 0.0 or _c_n == 0:
		return
	_foe_left = _foe_every
	var h := Combat.horde()
	if h == null:
		return
	for i in h.count:
		if (h.flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		var q := h.pos[i]
		for c in _c_n:
			var cr := cloud_core(c)
			if cr > 0.0 and q.distance_squared_to(_c_pos[c]) < cr * cr:
				h.conf_add(i, _foe_stacks, 0.0)
				foe_confused += 1
				break


## Calendário e fases das trepadeiras.
func _vines(delta: float) -> void:
	if not _beds.is_empty():
		_vine_left -= delta
		if _vine_left <= 0.0:
			_vine_left = vine_every()
			_wave()
	for k in _beds.size():
		if _bed_idle(k):
			arena.blocks[_beds[k]].set_charge(0.0)
	var i := 0
	while i < _vn:
		_v_left[i] -= delta
		if _v_phase[i] == CREEP:
			var bed := arena.blocks[_beds[_v_bed[i]]]
			bed.set_charge(maxf(bed.charge, clampf(1.0 - _v_left[i] / maxf(0.01, _v_span[i]), 0.1, 1.0)))
		if _v_left[i] > 0.0:
			i += 1
			continue
		match _v_phase[i]:
			CREEP:
				_burst(i)
				_v_phase[i] = HOLD
				_v_left[i] = _hold
				_v_span[i] = _hold
				i += 1
			HOLD:
				_v_phase[i] = RETRACT
				_v_left[i] = _retract
				_v_span[i] = _retract
				i += 1
			_:
				_vn -= 1
				_v_at[i] = _v_at[_vn]
				_v_from[i] = _v_from[_vn]
				_v_bed[i] = _v_bed[_vn]
				_v_rad[i] = _v_rad[_vn]
				_v_phase[i] = _v_phase[_vn]
				_v_left[i] = _v_left[_vn]
				_v_span[i] = _v_span[_vn]


## O canteiro `k` não tem trepadeira rastejando agora.
func _bed_idle(k: int) -> bool:
	for i in _vn:
		if _v_bed[i] == k and _v_phase[i] == CREEP:
			return false
	return true


## Uma leva: a primeira mira onde o jogador estará em `lead` s; as outras sorteadas no disco, longe umas das outras.
func _wave() -> void:
	var n := vines_per_wave()
	var first_at := arena.center
	if _player != null:
		var v: Vector2 = _player.get("velocity") if "velocity" in _player else Vector2.ZERO
		first_at = _player.global_position + v * _lead
	_add_vine(first_at)
	var rng := Rng.elite
	for _k in n - 1:
		var best := arena.random_floor_point(rng, 40.0)
		for _t in 6:
			if _far_from_vines(best):
				break
			best = arena.random_floor_point(rng, 40.0)
		_add_vine(best)


func _far_from_vines(p: Vector2) -> bool:
	for i in _vn:
		if p.distance_squared_to(_v_at[i]) < _spread * _spread:
			return false
	return true


## Trepadeira com alvo em `at` (posto no chão livre do disco), saindo do canteiro mais perto.
func _add_vine(at: Vector2) -> void:
	if _vn >= _v_at.size() or _beds.is_empty():
		return
	var open := arena.radius - ArenaGrid.RING - 30.0
	var rel := at - arena.center
	if rel.length_squared() > open * open:
		at = arena.center + rel.normalized() * open
	if ArenaGrid.blocks(at, 10.0):
		at = ArenaGrid.nearest_free(at, 10.0, 4)
	var best := 0
	var best_d := INF
	for k in _beds.size():
		var d := _bed_rect[k].get_center().distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = k
	var r := _bed_rect[best]
	var c := r.get_center()
	var dir := at - c
	# Sai da borda do canteiro no lado do alvo.
	var edge := c + Vector2(clampf(dir.x, -r.size.x * 0.5, r.size.x * 0.5), clampf(dir.y, -r.size.y * 0.5, r.size.y * 0.5))
	var i := _vn
	_v_at[i] = at
	_v_from[i] = edge
	_v_bed[i] = best
	_v_rad[i] = _rage_vr if raging else _vr
	_v_phase[i] = CREEP
	_v_left[i] = vine_warn()
	_v_span[i] = _v_left[i]
	_vn += 1
	vines_cast += 1


## A trepadeira irrompe: prende o jogador e a horda no círculo. Os Pokémon da líder não são consultados.
func _burst(i: int) -> void:
	var at := _v_at[i]
	var r := _v_rad[i]
	var tree := get_tree()
	_fx_n += 1
	for k in 5:
		var ang := TAU * float(k) / 5.0 + PmdHash.unit(_fx_n, k, 811) * 0.8
		var tip := at + Vector2.from_angle(ang) * r * 0.75
		var root_p := at + Vector2.from_angle(ang + 2.4) * r * 0.3
		Fx.spawn(tree, Fx.G_VINE, (root_p + tip) * 0.5 - Vector2(0, 10), Vector2(root_p.distance_to(tip) + 18.0, 16.0), 0.5, 1.0 if k % 2 == 0 else -1.0, (tip - root_p).angle())
	Parts.burst(tree, Parts.LEAF, at, 8, 120.0, -PI * 0.5, 2.4, Color(0.45, 0.78, 0.32), 6.0, 0.9)
	Parts.burst(tree, Parts.DUST, at, 4, 60.0, -PI * 0.5, TAU, Color(0.55, 0.45, 0.3), 12.0, 0.5)
	Sfx.at(_snd_vine, at)
	if _player != null and not bool(_player.get("down")) and _root_grace_left <= 0.0:
		var reach := r + PLAYER_R * 0.5
		if _player.global_position.distance_squared_to(at) < reach * reach:
			roots += 1
			root_left = _p_root
			_root_grace_left = _p_root + _p_grace
			_player.call("hurt", _p_dmg, "Trepadeira")
			_player.call("daze", _p_root)
			Cam.kick_in(tree, 0.9)
	var h := Combat.horde()
	if h == null:
		return
	for k in h.count:
		if (h.flags[k] & HordeSystem.FLAG_DEAD) != 0:
			continue
		if h.pos[k].distance_squared_to(at) < r * r:
			h.root_add(k, _foe_root)
			h.stun_for(k, _foe_stun)
			foe_rooted += 1


## Uniforms: nuvens (centro, raio agora, opacidade), trepadeiras (alvo, raio, estado: 0..1 rastejando, 1..2 presa,
## 2..3 recolhendo) e a origem de cada uma; a fúria.
func _upload() -> void:
	for i in MAX_CLOUDS:
		if i < _c_n:
			var age := _c_age[i]
			var a := clampf(age / maxf(0.01, _grow), 0.0, 1.0) * clampf((_c_life[i] - age) / maxf(0.01, _fade), 0.0, 1.0)
			_u_clouds[i] = Vector4(_c_pos[i].x, _c_pos[i].y, _cloud_r(i), a)
		else:
			_u_clouds[i] = Vector4(0.0, 0.0, 0.0, 0.0)
	for i in MAX_VINES:
		if i < _vn:
			var u := clampf(1.0 - _v_left[i] / maxf(0.01, _v_span[i]), 0.0, 0.999)
			_u_vines[i] = Vector4(_v_at[i].x, _v_at[i].y, _v_rad[i], float(_v_phase[i]) + u)
			_u_src[i] = Vector4(_v_from[i].x, _v_from[i].y, 0.0, 0.0)
		else:
			_u_vines[i] = Vector4(0.0, 0.0, 0.0, -1.0)
	if _mat != null:
		_mat.set_shader_parameter("clouds", _u_clouds)
		_mat.set_shader_parameter("cloud_n", _c_n)
		_mat.set_shader_parameter("vines", _u_vines)
		_mat.set_shader_parameter("vine_src", _u_src)
		_mat.set_shader_parameter("vine_n", _vn)
	if _air_mat != null:
		_air_mat.set_shader_parameter("clouds", _u_clouds)
		_air_mat.set_shader_parameter("cloud_n", _c_n)
		_air_mat.set_shader_parameter("rage", 1.0 if raging else 0.0)
