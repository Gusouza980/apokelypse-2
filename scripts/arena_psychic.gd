extends Node

## Mecânica Psíquica da arena do ginásio (Sabrina; plano docs/plans/2026-12-09-kanto.md, fatia K5e). Carregada pela GymArena
## pelo id "psychic" dos dados (data/gyms.json `arenas.psychic`). O salão de meditação de Saffron: estantes, cristais e as
## estátuas da colher (peças do layout), portais desenhados no piso e objetos da sala que levitam. Três peças da mecânica:
## - Portais (Teleporte): pares de portais da mesma cor. O jogador que pisa no miolo de um sai pelo outro do par, na mesma
##   direção em que andava (depois fica `grace` s sem portal); os tiros dos inimigos (EnemyShots, em lote) que entram num
##   portal saem pelo par, com a mesma velocidade. De `shift` em `shift` s os pares trocam (as cores mudam): os portais se
##   fecham por `warn` s piscando a cor nova e reabrem com o par novo (rodízio de todos os pares possíveis).
## - Salto do Pokémon do líder: de tempos em tempos o Pokémon para, o portal mais perto do jogador (a pelo menos `min` px
##   dele) acende com um anel que se fecha (o aviso) e o Pokémon some e reaparece nele.
## - Telecinese: os objetos da sala (cadeiras, livros, vasos, relógios; `objects` nos dados) flutuam no lugar. De tempos em
##   tempos um (dois na fúria) sobe, gira e brilha, e uma linha rosa no chão mostra para onde vai voar (segue o jogador e
##   trava `lock` s antes); então voa reto, fere quem acertar (com um tranco curto, Charmander.daze) e se quebra no
##   primeiro obstáculo; volta a se montar no lugar dele depois de `back` s.
## Os Pokémon do líder são imunes aos objetos. Fúria do ás: os pares trocam mais rápido, o salto vem mais vezes e voam mais
## objetos, mais rápido.
## O desenho é o shader do chão da arena (shaders/gym_floor_psychic.gdshader: piso, mandala, portais e as marcas dos
## objetos) e um quad no ar (shaders/gym_air_psychic.gdshader: névoa rosada, fachos dos portais, o anel do salto); esta
## peça só atualiza os uniforms, uma vez por tique. Os objetos (até 12, peças únicas) e as linhas de aviso são dois nós de
## desenho com um atlas pintado uma vez. Estado em arrays paralelos; um _physics_process para tudo; zero alocação no laço
## (CLAUDE.md 1.4). Sorteios no Rng.elite (seed da run).

const Parts := preload("res://scripts/fx_particles.gd")
const Fx := preload("res://scripts/fire_fx.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const AIR_SHADER := preload("res://shaders/gym_air_psychic.gdshader")
const TILE := 32.0
const PX := 2
const MAX_PORTALS := 6
const MAX_OBJ := 12
const RETRY := 0.5 ## s até tentar de novo um salto ou uma leva que não pôde sair
const OPEN_S := 0.35 ## o portal reabre
const APPEAR_S := 0.6 ## o objeto se monta de novo
const LANE_STEP := 12.0 ## passo do traçado da linha de aviso (px)
const HOVER := 10.0 ## altura do objeto parado (px)
const PLAYER_R := 12.0
const KINDS: Array[String] = ["chair", "books", "vase", "clock"]
enum { REST, LIFT, FLY, GONE }

var arena: GymArena
var raging := false
var clock := 0.0
## Checks: o jogador passou por portal, tiros desviados, trocas de par, saltos do Pokémon, objetos levantados, lançados,
## que acertaram o jogador e que se quebraram.
var warps := 0
var shots_warped := 0
var shifts := 0
var blinks := 0
var lifts := 0
var throws := 0
var object_hits := 0
var crashes := 0

var _on := true
var _player: Node2D
var _mat: ShaderMaterial
var _air: Polygon2D
var _air_mat: ShaderMaterial
var _lanes: Node2D
var _objs: Node2D
var _atlas: ImageTexture
var _announced_portal := false
var _announced_tk := false
var _announced_blink := false
# Portais (dos dados): centro, par atual, cor (índice do par).
var _pp := PackedVector2Array()
var _partner := PackedInt32Array()
var _color := PackedInt32Array()
var _next_color := PackedInt32Array()
var _next_partner := PackedInt32Array()
var _n := 0
var _round := 0
var _pr := 30.0
var _core := 0.72
var _shift := 11.0
var _rage_shift := 7.0
var _warn := 1.4
var _grace := 0.9
var _exit := 14.0
var _shift_left := 11.0
var _open_k := 1.0
var _grace_left := 0.0
# Salto do Pokémon do líder.
var _bl_every := 7.0
var _bl_rage_every := 4.5
var _bl_warn := 0.8
var _bl_min := 150.0
var _bl_left := 5.0
var _bl_to := -1
var _bl_warn_left := 0.0
# Telecinese (dos dados).
var _tk_every := 3.6
var _tk_rage_every := 2.4
var _tk_n := 1
var _tk_rage_n := 2
var _tk_left := 3.0
var _lift := 1.1
var _rage_lift := 0.9
var _lock := 0.35
var _rise := 30.0
var _speed := 560.0
var _rage_speed := 660.0
var _range := 640.0
var _or := 16.0
var _p_dmg := 16.0
var _daze := 0.3
var _back := 5.0
var _min := 100.0
var _reach := 520.0
# Objetos: lugar de repouso, tipo, estado, tempo do estado, posição no chão, altura, direção do voo, ponta da linha,
# caminho voado, giro e quanto tempo levou o levantar (para o desenho).
var _o_rest := PackedVector2Array()
var _o_kind := PackedInt32Array()
var _o_state := PackedInt32Array()
var _o_t := PackedFloat32Array()
var _o_pos := PackedVector2Array()
var _o_h := PackedFloat32Array()
var _o_dir := PackedVector2Array()
var _o_end := PackedVector2Array()
var _o_went := PackedFloat32Array()
var _o_spin := PackedFloat32Array()
var _o_span := PackedFloat32Array()
var _o_n := 0
# O Pokémon do líder em campo.
var _body: Node2D
var _brain: GymMon
# Cores (dos dados).
var _pcol := PackedColorArray()
var _lane_col := Color(1.0, 0.56, 0.82)
var _aura := Color(1.0, 0.84, 0.94)
# Sons.
var _snd_warp := -1
var _snd_throw := -1
var _snd_crash := -1
# Uniforms (pré-alocados).
var _u_portals := PackedVector4Array()
var _u_open := PackedFloat32Array()
var _u_rests := PackedVector4Array()


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	var pc: Dictionary = cfg["portals"]
	_pr = float(pc["r"])
	_core = float(pc["core"])
	_shift = float(pc["shift"])
	_rage_shift = float(pc["rage_shift"])
	_warn = float(pc["warn"])
	_grace = float(pc["grace"])
	_exit = float(pc["exit"])
	_shift_left = float(pc["first"])
	for at: Variant in pc["at"]:
		if _pp.size() >= MAX_PORTALS:
			break
		_pp.append(a.center + Vector2(float(at[0]), float(at[1])) * TILE)
	_n = _pp.size() - (_pp.size() % 2)
	_partner.resize(MAX_PORTALS)
	_partner.fill(0)
	_color.resize(MAX_PORTALS)
	_color.fill(0)
	_next_color.resize(MAX_PORTALS)
	_next_color.fill(0)
	_next_partner.resize(MAX_PORTALS)
	_next_partner.fill(0)
	_pair(_round, _partner, _color)
	var bl: Dictionary = cfg["blink"]
	_bl_every = float(bl["every"])
	_bl_rage_every = float(bl["rage_every"])
	_bl_warn = float(bl["warn"])
	_bl_min = float(bl["min"])
	_bl_left = float(bl["first"])
	var tk: Dictionary = cfg["telekinesis"]
	_tk_every = float(tk["every"])
	_tk_rage_every = float(tk["rage_every"])
	_tk_n = int(tk["n"])
	_tk_rage_n = int(tk["rage_n"])
	_tk_left = float(tk["first"])
	_lift = float(tk["lift"])
	_rage_lift = float(tk["rage_lift"])
	_lock = float(tk["lock"])
	_rise = float(tk["rise"])
	_speed = float(tk["speed"])
	_rage_speed = float(tk["rage_speed"])
	_range = float(tk["range"])
	_or = float(tk["r"])
	_p_dmg = float(tk["dmg"]) * dmg_k
	_daze = float(tk["daze"])
	_back = float(tk["back"])
	_min = float(tk["min"])
	_reach = float(tk["reach"])
	for od: Dictionary in cfg["objects"]:
		if _o_n >= MAX_OBJ:
			break
		_o_rest.append(a.center + Vector2(float(od["at"][0]), float(od["at"][1])) * TILE)
		_o_kind.append(maxi(0, KINDS.find(str(od["kind"]))))
		_o_n += 1
	_o_state.resize(_o_n)
	_o_state.fill(REST)
	_o_t.resize(_o_n)
	_o_t.fill(0.0)
	_o_pos = _o_rest.duplicate()
	_o_h.resize(_o_n)
	_o_h.fill(HOVER)
	_o_dir.resize(_o_n)
	_o_end.resize(_o_n)
	_o_went.resize(_o_n)
	_o_went.fill(0.0)
	_o_spin.resize(_o_n)
	for k in _o_n:
		_o_spin[k] = (PmdHash.unit(k, 3, 1701) - 0.5) * 0.5
	_o_span.resize(_o_n)
	_o_span.fill(1.0)
	var fl: Dictionary = cfg.get("floor", {})
	for c: Variant in fl.get("portal", ["#ff5fb8", "#5fe0ff", "#c18cff"]):
		_pcol.append(Color(str(c)))
	_lane_col = Color(str(fl.get("lane", "#ff8fd0")))
	_aura = Color(str(fl.get("aura", "#ffd6f0")))
	_snd_warp = Sfx.shot_id("buff", "psychic")
	_snd_throw = Sfx.shot_id("projectile", "psychic")
	_snd_crash = Sfx.shot_id("melee", "normal")
	_u_portals.resize(MAX_PORTALS)
	_u_open.resize(MAX_PORTALS)
	_u_rests.resize(MAX_OBJ)
	_mat = a.floor_material()
	_make_air(fl)
	_atlas = ImageTexture.create_from_image(_paint_atlas((fl.get("block", []) as Array)))
	_lanes = _make_layer("TelekinesisLanes", -1, _draw_lanes)
	_objs = _make_layer("TelekinesisObjects", 2, _draw_objects)
	_objs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_upload()


## Pares da rodada `r` (método do círculo: o portal 0 fica, os outros giram) e a cor de cada portal (índice do par).
func _pair(r: int, partner: PackedInt32Array, color: PackedInt32Array) -> void:
	if _n < 2:
		return
	# Lista da rodada: L(0) = 0 e L(j) = 1 + (j − 1 + r) mod (n − 1); os pares são L(k) e L(n − 1 − k).
	var m := _n - 1
	for k in _n / 2:
		var a := 0 if k == 0 else 1 + (k - 1 + r) % m
		var j := _n - 1 - k
		var b := 1 + (j - 1 + r) % m
		partner[a] = b
		partner[b] = a
		color[a] = k
		color[b] = k


func _make_air(fl: Dictionary) -> void:
	_air = Polygon2D.new()
	_air.name = "PsychicAir"
	var h := arena.radius + 160.0
	_air.polygon = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	_air.position = arena.center
	_air.z_as_relative = false
	_air.z_index = 2 # acima de quem anda (0 e 1), abaixo dos efeitos de golpe (3+)
	_air_mat = ShaderMaterial.new()
	_air_mat.shader = AIR_SHADER
	_air_mat.set_shader_parameter("center", arena.center)
	_air_mat.set_shader_parameter("radius", arena.radius)
	_air_mat.set_shader_parameter("pcol", _vec3s(fl.get("portal", ["#ff5fb8", "#5fe0ff", "#c18cff"])))
	var mist := Color(str(fl.get("mist", "#f2a6d8")))
	_air_mat.set_shader_parameter("mist", Vector3(mist.r, mist.g, mist.b))
	_air_mat.set_shader_parameter("aura", Vector3(_aura.r, _aura.g, _aura.b))
	_air.material = _air_mat
	arena.add_child(_air)


func _make_layer(nm: String, z: int, fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = nm
	n.z_as_relative = false
	n.z_index = z
	n.draw.connect(fn)
	arena.add_child(n)
	return n


func _vec3s(list: Variant) -> PackedVector3Array:
	var out := PackedVector3Array()
	for c: Variant in list:
		var cc := Color(str(c))
		out.append(Vector3(cc.r, cc.g, cc.b))
	return out


func set_rage(on: bool) -> void:
	raging = on
	if on:
		# A próxima troca, o próximo salto e a próxima leva vêm logo.
		_shift_left = minf(_shift_left, _warn + 1.0)
		if _bl_to < 0:
			_bl_left = minf(_bl_left, 1.5)
		_tk_left = minf(_tk_left, 0.6)


func stop() -> void:
	_on = false
	_bl_to = -1
	for k in _o_n:
		if _o_state[k] == LIFT or _o_state[k] == FLY:
			_crash(k)
	if _lanes != null:
		_lanes.queue_redraw()


# ---------------------------------------------------------------- consultas (checks e captura)

func portal_count() -> int:
	return _n


func portal_at(i: int) -> Vector2:
	return _pp[i]


func partner_of(i: int) -> int:
	return _partner[i]


func color_of(i: int) -> int:
	return _color[i]


## Portais abertos (fora do aviso da troca).
func portals_open() -> bool:
	return _shift_left > _warn


func shift_every() -> float:
	return _rage_shift if raging else _shift


func blink_every() -> float:
	return _bl_rage_every if raging else _bl_every


func blink_target() -> int:
	return _bl_to


func throws_per_wave() -> int:
	return _tk_rage_n if raging else _tk_n


func tk_every() -> float:
	return _tk_rage_every if raging else _tk_every


func throw_speed() -> float:
	return _rage_speed if raging else _speed


func object_count() -> int:
	return _o_n


func object_state(k: int) -> int:
	return _o_state[k]


func object_pos(k: int) -> Vector2:
	return _o_pos[k]


func object_rest(k: int) -> Vector2:
	return _o_rest[k]


func object_kind(k: int) -> String:
	return KINDS[_o_kind[k]]


## Ponta da linha de aviso do objeto `k` (onde ele vai parar se não acertar ninguém).
func object_lane_end(k: int) -> Vector2:
	return _o_end[k]


## Checks e captura: levanta já o objeto `k` (o aviso corre do começo).
func force_lift(k: int) -> void:
	if k >= 0 and k < _o_n and _o_state[k] == REST:
		_lift_obj(k)


## Checks e captura: a troca de pares começa já (o aviso corre do começo).
func force_shift() -> void:
	_shift_left = _warn


## Checks e captura: o salto começa já.
func force_blink() -> void:
	_bl_left = 0.0


## Checks: devolve os objetos ao lugar, abre os portais e adia os calendários por `secs` s.
func quiet(secs: float) -> void:
	for k in _o_n:
		_o_state[k] = REST
		_o_t[k] = 0.0
		_o_pos[k] = _o_rest[k]
		_o_h[k] = HOVER
	_shift_left = maxf(secs, _warn + 0.01)
	_open_k = 1.0
	_tk_left = secs
	_bl_left = secs
	_bl_to = -1
	_grace_left = 0.0
	_upload()


# ---------------------------------------------------------------- tique

func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	clock += delta
	_track_body()
	_shifting(delta)
	_portal_player(delta)
	_portal_shots()
	_blink(delta)
	_telekinesis(delta)
	_objects(delta)
	_upload()
	_lanes.queue_redraw()
	_objs.queue_redraw()


func _track_body() -> void:
	if _body != null and is_instance_valid(_body) and _body.is_inside_tree() and float(_body.get("hp")) > 0.0:
		return
	_body = get_tree().get_first_node_in_group("gym_member") as Node2D
	_brain = _body.get_node_or_null("Gym") as GymMon if _body != null else null
	_bl_to = -1


## Calendário da troca de pares: `warn` s antes, os portais fecham e piscam a cor nova; depois reabrem com o par novo.
func _shifting(delta: float) -> void:
	if _n < 4:
		return
	var was_open := _shift_left > _warn
	_shift_left -= delta
	if was_open and _shift_left <= _warn:
		_pair(_round + 1, _next_partner, _next_color)
		Sfx.at(_snd_warp, arena.center)
	if _shift_left > 0.0:
		if _shift_left <= _warn:
			_open_k = clampf(_shift_left / maxf(0.01, _warn) - 0.15, 0.0, 1.0)
		else:
			_open_k = minf(1.0, _open_k + delta / OPEN_S)
		return
	_round += 1
	_pair(_round, _partner, _color)
	shifts += 1
	_shift_left = shift_every()
	_open_k = 0.0
	var tree := get_tree()
	for i in _n:
		Parts.burst(tree, Parts.MOTE, _pp[i], 6, 90.0, -PI * 0.5, TAU, _pcol[_color[i] % _pcol.size()], 3.0, 0.6)
	if not _announced_portal and shifts == 1:
		_announced_portal = true
		_announce("Os portais trocaram de par: siga a cor nova.", 2.4)


## O jogador no miolo de um portal aberto sai pelo par, na mesma direção em que andava.
func _portal_player(delta: float) -> void:
	_grace_left -= delta
	if _player == null or _grace_left > 0.0 or not portals_open() or bool(_player.get("down")):
		return
	var p := _player.global_position
	var cr := _pr * _core
	for i in _n:
		if p.distance_squared_to(_pp[i]) >= cr * cr:
			continue
		var j := _partner[i]
		var v: Vector2 = _player.get("velocity") if "velocity" in _player else Vector2.ZERO
		var dir := v.normalized() if v.length_squared() > 1.0 else (arena.center - _pp[j]).normalized()
		var to := _spot(_pp[j] + dir * (_pr + _exit), 14.0)
		_warp_fx(_pp[i], _pp[j], _color[i])
		_player.global_position = to
		_grace_left = _grace
		warps += 1
		if not _announced_portal:
			_announced_portal = true
			_announce("Portal! Ele leva você ao outro da mesma cor; os tiros também passam.", 2.6)
		return


## Tiros dos inimigos que entram no miolo de um portal saem pelo par, com a mesma velocidade.
func _portal_shots() -> void:
	if not portals_open():
		return
	var h := Combat.horde()
	if h == null or h.shots == null or h.shots.count == 0:
		return
	var shots: EnemyShots = h.shots
	var pos := shots.pos
	var vel := shots.vel
	var cr := _pr * _core
	var cr2 := cr * cr
	for k in shots.count:
		var sp := pos[k]
		for i in _n:
			var to := _pp[i] - sp
			if to.length_squared() >= cr2 or vel[k].dot(to) <= 0.0:
				continue
			pos[k] = _pp[_partner[i]] + vel[k].normalized() * (cr + 3.0)
			shots_warped += 1
			break


## Ponto livre dentro do disco para o jogador ou o Pokémon (perto de `at`).
func _spot(at: Vector2, reach: float) -> Vector2:
	var open := arena.radius - ArenaGrid.RING - reach - 6.0
	var rel := at - arena.center
	if rel.length_squared() > open * open:
		at = arena.center + rel.normalized() * open
	if ArenaGrid.blocks(at, reach):
		at = ArenaGrid.nearest_free(at, reach, 6)
	return at


func _warp_fx(from: Vector2, to: Vector2, c: int) -> void:
	var tree := get_tree()
	var col := _pcol[c % _pcol.size()]
	Fx.spawn(tree, Fx.P_BLINK, from - Vector2(0, 18), Vector2(32, 54), 0.3)
	Fx.spawn(tree, Fx.P_BLINK, to - Vector2(0, 18), Vector2(32, 54), 0.35)
	Parts.burst(tree, Parts.MOTE, to, 10, 120.0, -PI * 0.5, TAU, col, 3.0, 0.6)
	Sfx.at(_snd_warp, to)


# ---------------------------------------------------------------- salto do Pokémon do líder

## Calendário do salto: o Pokémon para, o portal mais perto do jogador (a pelo menos `min` px) acende e ele aparece nele.
func _blink(delta: float) -> void:
	if _body == null or _player == null or _n == 0:
		return
	if _bl_to >= 0:
		_bl_warn_left -= delta
		_body.set("hold_t", maxf(float(_body.get("hold_t")), 0.1))
		if _bl_warn_left <= 0.0:
			var from := _body.global_position
			var at := _spot(_pp[_bl_to], 18.0)
			_body.global_position = at
			_body.set("hold_t", 0.25)
			_warp_fx(from, at, _color[_bl_to])
			Cam.kick_in(get_tree(), 0.5)
			blinks += 1
			_bl_to = -1
			if not _announced_blink:
				_announced_blink = true
				_announce("Teleporte! O portal que acende é onde o Pokémon vai aparecer.", 2.6)
		return
	_bl_left -= delta
	if _bl_left > 0.0:
		return
	# Não interrompe a investida.
	if _brain != null and _brain.get("_dash_phase") != 0:
		_bl_left = RETRY
		return
	var pp := _player.global_position
	var best := -1
	var best_d := INF
	for i in _n:
		var d := pp.distance_squared_to(_pp[i])
		if d < _bl_min * _bl_min or _body.global_position.distance_squared_to(_pp[i]) < 60.0 * 60.0:
			continue
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		_bl_left = RETRY
		return
	_bl_left = blink_every()
	_bl_to = best
	_bl_warn_left = _bl_warn
	Fx.spawn(get_tree(), Fx.P_BLINK, _body.global_position - Vector2(0, 20), Vector2(40, 64), _bl_warn)


# ---------------------------------------------------------------- telecinese

## Calendário: de `every` em `every` s levanta `n` objetos parados (sorteados entre os que estão ao alcance do jogador e
## não colados nele).
func _telekinesis(delta: float) -> void:
	if _player == null or _o_n == 0:
		return
	_tk_left -= delta
	if _tk_left > 0.0:
		return
	_tk_left = tk_every()
	var pp := _player.global_position
	var want := throws_per_wave()
	var rng := Rng.elite
	for _w in want:
		var pick := -1
		var seen := 0
		for k in _o_n:
			if _o_state[k] != REST:
				continue
			var d := _o_rest[k].distance_squared_to(pp)
			if d < _min * _min or d > _reach * _reach:
				continue
			seen += 1
			# Sorteio de reservatório: cada candidato com a mesma chance, sem lista.
			if rng.randi() % seen == 0:
				pick = k
		if pick < 0:
			if want == 1:
				_tk_left = RETRY
			break
		_lift_obj(pick)


func _lift_obj(k: int) -> void:
	_o_state[k] = LIFT
	_o_span[k] = _rage_lift if raging else _lift
	_o_t[k] = _o_span[k]
	_o_went[k] = 0.0
	lifts += 1
	_aim(k)
	Parts.burst(get_tree(), Parts.MOTE, _o_rest[k], 8, 60.0, -PI * 0.5, 1.2, _aura, 3.0, 0.7)
	if not _announced_tk:
		_announced_tk = true
		_announce("Telecinese! O objeto que brilha voa pela linha rosa do chão.", 2.6)


## Mira do objeto `k` no jogador e a ponta da linha (o primeiro obstáculo ou o alcance).
func _aim(k: int) -> void:
	var from := _o_pos[k]
	var to := _player.global_position if _player != null else arena.center
	var d := to - from
	_o_dir[k] = d.normalized() if d.length_squared() > 1.0 else Vector2.DOWN
	_o_end[k] = _march(from, _o_dir[k])


func _march(from: Vector2, dir: Vector2) -> Vector2:
	var open := arena.radius - ArenaGrid.RING - 6.0
	var p := from
	var went := 0.0
	while went < _range:
		var q := p + dir * LANE_STEP
		if ArenaGrid.shot_solid_at(q) or q.distance_squared_to(arena.center) > open * open:
			return p
		p = q
		went += LANE_STEP
	return p


func _objects(delta: float) -> void:
	for k in _o_n:
		match _o_state[k]:
			REST:
				_o_h[k] = HOVER + 3.0 * sin(clock * 1.6 + float(k) * 1.3)
				_o_t[k] = maxf(0.0, _o_t[k] - delta)
			LIFT:
				_o_t[k] -= delta
				var u := 1.0 - clampf(_o_t[k] / maxf(0.01, _o_span[k]), 0.0, 1.0)
				_o_h[k] = HOVER + _rise * (1.0 - (1.0 - u) * (1.0 - u))
				_o_spin[k] += delta * (1.0 + 9.0 * u)
				# A linha segue o jogador até `lock` s antes do lançamento, depois trava.
				if _o_t[k] > _lock:
					_aim(k)
				if _o_t[k] <= 0.0:
					_o_state[k] = FLY
					throws += 1
					Sfx.at(_snd_throw, _o_pos[k])
			FLY:
				_fly(k, delta)
			GONE:
				_o_t[k] -= delta
				if _o_t[k] <= 0.0:
					_o_state[k] = REST
					_o_pos[k] = _o_rest[k]
					_o_t[k] = APPEAR_S # aparece de novo, montando-se
					Parts.burst(get_tree(), Parts.MOTE, _o_rest[k], 6, 50.0, -PI * 0.5, TAU, _aura, 3.0, 0.6)


func _fly(k: int, delta: float) -> void:
	var spd := throw_speed()
	var step := spd * delta
	var to := _o_pos[k] + _o_dir[k] * step
	_o_went[k] += step
	_o_spin[k] += delta * 14.0
	var open := arena.radius - ArenaGrid.RING - 6.0
	if _player != null and not bool(_player.get("down")):
		var reach := _or + PLAYER_R
		if _seg_hit(_o_pos[k], to, _player.global_position, reach):
			object_hits += 1
			_player.call("hurt", _p_dmg, "Telecinese")
			if _player.has_method("daze"):
				_player.call("daze", _daze)
			Cam.kick_in(get_tree(), 0.9)
			_o_pos[k] = _player.global_position - _o_dir[k] * reach
			_crash(k)
			return
	if ArenaGrid.shot_solid_at(to) or to.distance_squared_to(arena.center) > open * open or _o_went[k] >= _range:
		_crash(k)
		return
	_o_pos[k] = to


## O segmento `a`→`b` passa a menos de `r` de `c`?
func _seg_hit(a: Vector2, b: Vector2, c: Vector2, r: float) -> bool:
	var ab := b - a
	var l2 := ab.length_squared()
	var u := clampf((c - a).dot(ab) / l2, 0.0, 1.0) if l2 > 0.0 else 0.0
	return (a + ab * u).distance_squared_to(c) < r * r


func _crash(k: int) -> void:
	_o_state[k] = GONE
	_o_t[k] = _back
	crashes += 1
	var at := _o_pos[k] - Vector2(0.0, _o_h[k])
	var tree := get_tree()
	if tree == null:
		return
	Fx.spawn(tree, Fx.P_SNAP, at, Vector2(56, 56), 0.3)
	var kind := _o_kind[k]
	var chip := Color(0.55, 0.36, 0.24) if kind == 0 else (Color(0.95, 0.92, 0.84) if kind == 1 else (Color(0.62, 0.78, 0.95) if kind == 2 else Color(0.82, 0.66, 0.32)))
	Parts.burst(tree, Parts.DEBRIS if kind != 1 else Parts.FEATHER, at, 10, 170.0, -PI * 0.5, TAU, chip, 4.0, 0.7, _o_pos[k].y + 4.0)
	Parts.burst(tree, Parts.MOTE, at, 6, 80.0, -PI * 0.5, TAU, _aura, 3.0, 0.5)
	Sfx.at(_snd_crash, at)


func _announce(text: String, secs: float) -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("announce"):
		run.call("announce", text, secs, "boss")


# ---------------------------------------------------------------- desenho

## Linhas de aviso no chão (tracejado rosa que corre para a ponta, com a seta) e a sombra dos objetos.
func _draw_lanes() -> void:
	for k in _o_n:
		var st := _o_state[k]
		if st == GONE:
			continue
		var fade := 1.0 - clampf(_o_t[k] / APPEAR_S, 0.0, 1.0) if st == REST else 1.0
		var sh := clampf(1.0 - _o_h[k] / 80.0, 0.35, 1.0)
		_lanes.draw_set_transform(_o_pos[k] + Vector2(0, 2), 0.0, Vector2(1.0, 0.45))
		_lanes.draw_circle(Vector2.ZERO, 13.0 * sh, Color(0.04, 0.01, 0.06, 0.42 * sh * fade))
		_lanes.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if st != LIFT:
			continue
		var u := 1.0 - clampf(_o_t[k] / maxf(0.01, _o_span[k]), 0.0, 1.0)
		var locked := _o_t[k] <= _lock
		var a := _o_pos[k]
		var b := _o_end[k]
		var len := a.distance_to(b)
		var dir := _o_dir[k]
		var side := Vector2(-dir.y, dir.x)
		var col := Color(_lane_col, minf(1.0, (0.45 + 0.4 * u) * (1.25 if locked else 1.0)))
		_lanes.draw_line(a, b, Color(_lane_col, 0.14 + 0.16 * u), 2.0 * _or)
		_lanes.draw_line(a, b, Color(1.0, 1.0, 1.0, 0.1 + 0.15 * u), 2.0)
		# Traços que correm na direção do voo (mais depressa quando trava).
		var ph := fmod(clock * (90.0 if locked else 40.0), 24.0)
		var s := ph
		while s < len:
			var e := minf(len, s + 12.0)
			_lanes.draw_line(a + dir * s, a + dir * e, col, 3.0)
			s += 24.0
		# Seta na ponta.
		_lanes.draw_line(b, b - dir * 14.0 + side * 9.0, col, 3.0)
		_lanes.draw_line(b, b - dir * 14.0 - side * 9.0, col, 3.0)
		if locked:
			_lanes.draw_arc(b, 10.0 + 4.0 * sin(clock * 20.0), 0.0, TAU, 16, Color(1.0, 1.0, 1.0, 0.5), 2.0)


## Os objetos: brilho rosa em volta (forte ao levantar), contorno de luz (a telecinese segurando o objeto), rastro no voo e o
## desenho do atlas girando.
func _draw_objects() -> void:
	var size := Vector2(40, 40)
	for k in _o_n:
		var st := _o_state[k]
		if st == GONE:
			continue
		var at := _o_pos[k] - Vector2(0.0, _o_h[k] + 14.0)
		var appear := 1.0 - clampf(_o_t[k] / APPEAR_S, 0.0, 1.0) if st == REST else 1.0
		var glow := 0.3 + 0.1 * sin(clock * 2.0 + float(k))
		if st == LIFT:
			var u := 1.0 - clampf(_o_t[k] / maxf(0.01, _o_span[k]), 0.0, 1.0)
			glow = 0.6 + 0.4 * u
			# Faíscas que orbitam o objeto levantado.
			for j in 5:
				var ang := clock * 5.0 + float(j) * TAU / 5.0
				var o := Vector2(cos(ang) * 26.0, sin(ang) * 11.0)
				_objs.draw_rect(Rect2(at + o - Vector2(2, 2), Vector2(4, 4)), Color(_aura, 0.9))
		elif st == FLY:
			glow = 1.0
			for j in 3:
				var back := at - _o_dir[k] * float(j + 1) * 16.0
				_objs.draw_circle(back, 15.0 - float(j) * 3.5, Color(_lane_col, 0.34 - float(j) * 0.1))
		_objs.draw_circle(at, 28.0, Color(_lane_col, 0.16 * glow * appear))
		_objs.draw_circle(at, 19.0, Color(_aura, 0.22 * glow * appear))
		var spin := _o_spin[k] if st != REST else _o_spin[k] * 0.3 + 0.08 * sin(clock * 1.1 + float(k))
		var src := Rect2(float(_o_kind[k] * 16), 0.0, 16.0, 16.0)
		var box := Rect2(-size * 0.5, size)
		_objs.draw_set_transform(at, spin, Vector2.ONE)
		# Contorno de luz: o desenho 4 vezes, deslocado, na cor da aura (fraco parado, forte segurado pela mente).
		var rim := Color(_aura.r * 1.2, _aura.g * 0.8, _aura.b * 1.1, (0.35 + 0.6 * (glow - 0.3) / 0.7) * appear)
		for o: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
			_objs.draw_texture_rect_region(_atlas, Rect2(box.position + o, size), src, rim)
		_objs.draw_texture_rect_region(_atlas, box, src, Color(1.0, 1.0, 1.0, appear))
		_objs.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Uniforms: portais (centro, raio, cor do par, cor que vem), abertura, o portal do salto e as marcas dos objetos no chão.
func _upload() -> void:
	var warn_u := 0.0
	if _shift_left <= _warn:
		warn_u = 1.0 - clampf(_shift_left / maxf(0.01, _warn), 0.0, 1.0)
	for i in MAX_PORTALS:
		if i < _n:
			var nc := _next_color[i] if warn_u > 0.0 else _color[i]
			_u_portals[i] = Vector4(_pp[i].x, _pp[i].y, float(_color[i]), float(nc))
			_u_open[i] = _open_k
		else:
			_u_portals[i] = Vector4(0.0, 0.0, -1.0, -1.0)
			_u_open[i] = 0.0
	for k in MAX_OBJ:
		if k < _o_n:
			var lit := 0.0
			if _o_state[k] == LIFT:
				lit = 1.0 - clampf(_o_t[k] / maxf(0.01, _o_span[k]), 0.0, 1.0)
			elif _o_state[k] == FLY or _o_state[k] == GONE:
				lit = -1.0
			_u_rests[k] = Vector4(_o_rest[k].x, _o_rest[k].y, lit, 1.0)
		else:
			_u_rests[k] = Vector4(0.0, 0.0, 0.0, 0.0)
	var mark := Vector3(0.0, 0.0, -1.0)
	if _bl_to >= 0:
		mark = Vector3(_pp[_bl_to].x, _pp[_bl_to].y, 1.0 - clampf(_bl_warn_left / maxf(0.01, _bl_warn), 0.0, 1.0))
	for m: ShaderMaterial in [_mat, _air_mat]:
		if m == null:
			continue
		m.set_shader_parameter("portals", _u_portals)
		m.set_shader_parameter("popen", _u_open)
		m.set_shader_parameter("portal_n", _n)
		m.set_shader_parameter("portal_r", _pr)
		m.set_shader_parameter("shift_warn", warn_u)
		m.set_shader_parameter("mark", mark)
		m.set_shader_parameter("rage", 1.0 if raging else 0.0)
	if _mat != null:
		_mat.set_shader_parameter("rests", _u_rests)
		_mat.set_shader_parameter("rest_n", _o_n)


# ---------------------------------------------------------------- atlas dos objetos (pixel art pintada uma vez)

## 4 células de 16 × 16 px de arte: cadeira, pilha de livros, vaso e relógio de mesa. `pal` = `block` do chão da arena
## (madeira escura, madeira, madeira clara, dourado, 3 capas de livro, cristal, cristal claro, mármore, mármore escuro).
func _paint_atlas(pal_raw: Array) -> Image:
	var pal := PackedColorArray()
	for c: Variant in pal_raw:
		pal.append(Color(str(c)))
	var defaults := ["#2a1a24", "#4a2e3c", "#6e4658", "#d9b25a", "#c0486e", "#4f6fc0", "#5aa38a", "#ff9ad5", "#ffe2f4", "#e6dff0", "#9f93b5"]
	while pal.size() < defaults.size():
		pal.append(Color(defaults[pal.size()]))
	var img := Image.create(16 * KINDS.size(), 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_paint_chair(img, 0, pal)
	_paint_books(img, 16, pal)
	_paint_vase(img, 32, pal)
	_paint_clock(img, 48, pal)
	_outline(img, Color("#0b0712"))
	return img


func _px(img: Image, ox: int, x: int, y: int, c: Color) -> void:
	if x >= 0 and x < 16 and y >= 0 and y < 16:
		img.set_pixel(ox + x, y, c)


## Cadeira de madeira clara com o encosto alto entalhado (o medalhão dourado) e o assento de veludo rosa.
func _paint_chair(img: Image, ox: int, pal: PackedColorArray) -> void:
	var wl := pal[2].lightened(0.25)
	for y in range(1, 9):
		_px(img, ox, 4, y, wl)
		_px(img, ox, 11, y, pal[2])
		for x in range(5, 11):
			if y == 1 or y == 2:
				_px(img, ox, x, y, wl if y == 1 else pal[2])
			elif x == 7 or x == 8:
				_px(img, ox, x, y, pal[2] if y % 2 == 0 else wl)
	_px(img, ox, 7, 4, pal[3])
	_px(img, ox, 8, 4, pal[3].lightened(0.3))
	_px(img, ox, 7, 5, pal[3])
	_px(img, ox, 8, 5, pal[3])
	for x in range(3, 13):
		_px(img, ox, x, 9, pal[7] if x < 10 else pal[7].darkened(0.2))
		_px(img, ox, x, 10, pal[7].darkened(0.4))
		_px(img, ox, x, 11, pal[2])
	_px(img, ox, 5, 9, pal[8])
	_px(img, ox, 6, 9, pal[8])
	for y in range(12, 16):
		_px(img, ox, 4, y, wl)
		_px(img, ox, 11, y, pal[2])
		if y >= 13:
			_px(img, ox, 6, y, pal[1])
			_px(img, ox, 9, y, pal[1])


## Pilha de três livros de capas coloridas com as páginas claras e a fita dourada.
func _paint_books(img: Image, ox: int, pal: PackedColorArray) -> void:
	var rows := [[2, 13, 4, 7, pal[4]], [3, 14, 8, 10, pal[5]], [1, 12, 11, 14, pal[6]]]
	for r: Array in rows:
		var c: Color = r[4]
		for y in range(int(r[2]), int(r[3])):
			for x in range(int(r[0]), int(r[1])):
				var cc := c
				if x == int(r[1]) - 1 or x == int(r[1]) - 2:
					cc = Color("#f2ead8") if y != int(r[2]) else c # páginas
				elif y == int(r[2]):
					cc = c.lightened(0.25)
				elif x == int(r[0]):
					cc = c.darkened(0.3)
				_px(img, ox, x, y, cc)
		_px(img, ox, int(r[0]) + 2, int(r[2]) + 1, pal[3])
	_px(img, ox, 6, 1, pal[3])
	_px(img, ox, 6, 2, pal[3])
	_px(img, ox, 6, 3, pal[3])


## Vaso de porcelana branca com a faixa e a flor de lótus em rosa.
func _paint_vase(img: Image, ox: int, pal: PackedColorArray) -> void:
	for y in range(2, 16):
		var half := 2.0
		if y >= 5:
			half = 2.0 + 4.2 * sin(clampf(float(y - 4) / 11.0, 0.0, 1.0) * PI * 0.92)
		if y == 2:
			half = 3.0
		for x in range(0, 16):
			var dx := float(x) + 0.5 - 8.0
			if absf(dx) > half:
				continue
			var u := dx / maxf(1.0, half)
			var c: Color = pal[9] if u < 0.35 else pal[10]
			if u < -0.55:
				c = Color(1, 1, 1)
			if y == 9 or y == 10:
				c = pal[7] if u < 0.4 else pal[7].darkened(0.3)
			if y == 15:
				c = pal[10].darkened(0.3)
			_px(img, ox, x, y, c)
	_px(img, ox, 8, 9, pal[8])
	_px(img, ox, 7, 10, pal[3])
	_px(img, ox, 9, 10, pal[3])


## Relógio de mesa de madeira com o mostrador claro, os ponteiros e o pêndulo dourado.
func _paint_clock(img: Image, ox: int, pal: PackedColorArray) -> void:
	var wl := pal[2].lightened(0.25)
	for y in range(1, 16):
		for x in range(3, 13):
			var c: Color = wl if x < 5 else (pal[2] if x < 11 else pal[1])
			if y <= 2 and (x < 4 or x > 11):
				continue
			if y == 1:
				c = pal[3]
			_px(img, ox, x, y, c)
	for y in range(3, 9):
		for x in range(4, 12):
			if Vector2(x, y).distance_to(Vector2(7.5, 5.5)) < 3.2:
				_px(img, ox, x, y, pal[9])
	_px(img, ox, 7, 4, pal[0])
	_px(img, ox, 7, 5, pal[0])
	_px(img, ox, 8, 5, pal[0])
	for y in range(10, 14):
		_px(img, ox, 8, y, pal[3])
	_px(img, ox, 7, 14, pal[3])
	_px(img, ox, 8, 14, pal[3].lightened(0.3))
	_px(img, ox, 9, 14, pal[3])


func _outline(img: Image, ink: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var marks: Array[Vector2i] = []
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				# Sem vazar de uma célula para a outra.
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and q.x / 16 == x / 16 and img.get_pixel(q.x, q.y).a > 0.5:
					marks.append(Vector2i(x, y))
					break
	for m in marks:
		img.set_pixel(m.x, m.y, ink)
