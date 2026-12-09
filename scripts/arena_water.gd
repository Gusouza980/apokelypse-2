extends Node

## Mecânica de Água da arena do ginásio (Misty; plano docs/plans/2026-12-09-kanto.md, fatia K5). Carregada pela GymArena
## pelo id "water" dos dados (data/gyms.json `arenas.water`). Três peças, todas em arrays (sem nó por poça ou faixa):
## - Maré: um nível de 0 (vazante) a 1 (cheia) que sobe e desce em ciclo (mais rápido com o ás em fúria).
## - Poças: a piscina do meio (sempre com água) e poças que enchem quando o nível passa do limiar de cada uma e crescem
##   até o raio máximo na cheia. Quem está na água anda mais devagar: o jogador pelo `wade` (quem voa por cima não sente),
##   a horda pelo slow_add de sempre; os Pokémon do líder, de Água, não (fator `boss` 0 nos dados).
## - Correnteza: faixas retas (horizontais ou verticais) que avisam (setas apagadas que piscam), correm (setas que andam,
##   espuma) e param, num ciclo por faixa; enquanto correm empurram o jogador e a horda no sentido da faixa (o jogador pelo
##   push_out do mapa, que respeita pilares e o anel). Os Pokémon do líder nadam contra ela.
## O desenho é o shader do chão da arena (shaders/gym_floor_water.gdshader): esta peça só atualiza os uniforms dele, uma
## vez por tique. Um _physics_process para tudo; zero alocação no laço (CLAUDE.md 1.4).

const Parts := preload("res://scripts/fx_particles.gd")
const Fx := preload("res://scripts/fire_fx.gd")
const TILE := 32.0
## Tamanho dos arrays do shader (poças e faixas).
const MAX_PUDDLES := 12
const MAX_LANES := 4
const PLAYER_R := 12.0
const FOE_R := 10.0
const RIPPLE_EVERY := 0.32 ## s entre um círculo d'água e outro no pé de quem anda na água
const SPRAY_EVERY := 0.09 ## s entre um borrifo e outro numa faixa que corre

var arena: GymArena
var raging := false
## Nível da maré (0 vazante, 1 cheia) e quantas cheias já passaram.
var level := 0.0
var floods := 0
## Checks: segundos do jogador na água, px que a correnteza o levou, quantas vezes uma faixa começou a correr e quantas
## vezes a horda levou lentidão da água.
var wet_s := 0.0
var pushed_px := 0.0
var surges := 0
var foe_slowed := 0

var _on := true
var _player: Node2D
var _map: Node
var _mat: ShaderMaterial
var _phase := 0.0 ## posição no ciclo da maré (0..1)
var _period := 14.0
var _rage_period := 9.0
var _pool := Rect2()
# Poças: centro (mundo), raio máximo, limiar do nível e raio agora.
var _p_at := PackedVector2Array()
var _p_max := PackedFloat32Array()
var _p_from := PackedFloat32Array()
var _p_r := PackedFloat32Array()
var _edge := 10.0
# Lentidão.
var _slow_player := 0.6
var _slow_foe := 0.4
var _slow_boss := 0.0
var _hold := 0.25
# Faixas: sentido, deslocamento do centro pela normal (px), fase (0 parada, 1 aviso, 2 correndo), tempo que falta, tempos.
var _l_dir := PackedVector2Array()
var _l_off := PackedFloat32Array()
var _l_phase := PackedInt32Array()
var _l_left := PackedFloat32Array()
var _l_on := PackedFloat32Array()
var _l_rest := PackedFloat32Array()
var _half := 44.0
var _warn := 1.6
var _push := 115.0
var _rage_push := 160.0
var _gap_k := 0.6
# Uniforms (pré-alocados, reaproveitados a cada tique).
var _u_puds := PackedVector4Array()
var _u_lanes := PackedVector4Array()
var _u_state := PackedFloat32Array()
# Efeitos.
var _ripple_t := 0.0
var _spray_t := 0.0
var _fx_n := 0
var _was_wet := false


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	var tide: Dictionary = cfg["tide"]
	_period = float(tide["period"])
	_rage_period = float(tide["rage_period"])
	var half: Array = (cfg["pool"] as Dictionary)["half"]
	var hs := Vector2(float(half[0]), float(half[1])) * TILE
	_pool = Rect2(a.center - hs, hs * 2.0)
	_edge = float(cfg.get("edge", 10.0))
	for pd: Dictionary in cfg["puddles"]:
		if _p_at.size() >= MAX_PUDDLES:
			break
		var at: Array = pd["at"]
		_p_at.append(a.center + Vector2(float(at[0]), float(at[1])) * TILE)
		_p_max.append(float(pd["r"]))
		_p_from.append(clampf(float(pd["from"]), 0.0, 0.95))
		_p_r.append(0.0)
	var sl: Dictionary = cfg["slow"]
	_slow_player = float(sl["player"])
	_slow_foe = float(sl["foe"])
	_slow_boss = float(sl["boss"])
	_hold = float(sl["hold"])
	var cur: Dictionary = cfg["current"]
	_warn = float(cur["warn"])
	_push = float(cur["push"])
	_rage_push = float(cur["rage_push"])
	_half = float(cur["half"])
	_gap_k = float(cur["rage_gap_k"])
	for ld: Dictionary in cur["lanes"]:
		if _l_dir.size() >= MAX_LANES:
			break
		var sign := 1.0 if float(ld["dir"]) >= 0.0 else -1.0
		var horizontal := str(ld["axis"]) == "h"
		var dir := Vector2(sign, 0.0) if horizontal else Vector2(0.0, sign)
		var line := Vector2(0.0, float(ld["at"]) * TILE) if horizontal else Vector2(float(ld["at"]) * TILE, 0.0)
		_l_dir.append(dir)
		_l_off.append(line.dot(_normal(dir)))
		_l_phase.append(0)
		_l_left.append(maxf(0.0, float(ld["first"]) - _warn))
		_l_on.append(float(ld["on"]))
		_l_rest.append(float(ld["off"]))
	_u_puds.resize(MAX_PUDDLES)
	_u_lanes.resize(MAX_LANES)
	_u_state.resize(MAX_LANES)
	_mat = a.floor_material()
	if _mat != null:
		_mat.set_shader_parameter("pool_rect", Vector4(_pool.position.x, _pool.position.y, _pool.end.x, _pool.end.y))
		_mat.set_shader_parameter("pud_n", _p_at.size())
		_mat.set_shader_parameter("lane_n", _l_dir.size())
		_mat.set_shader_parameter("edge", _edge)
	_tide(0.0)
	_upload()


func set_rage(on: bool) -> void:
	raging = on
	if on:
		# As faixas paradas voltam mais cedo.
		for k in _l_phase.size():
			if _l_phase[k] == 0:
				_l_left[k] = minf(_l_left[k], _l_rest[k] * _gap_k * 0.5)


func stop() -> void:
	_on = false


static func _normal(dir: Vector2) -> Vector2:
	return Vector2(-dir.y, dir.x)


## Ponto com água agora: a piscina ou uma poça.
func water_at(p: Vector2) -> bool:
	if _pool.has_point(p):
		return true
	for k in _p_at.size():
		var r := _p_r[k]
		if r > 0.0 and p.distance_squared_to(_p_at[k]) < r * r:
			return true
	return false


## Empurrão da correnteza em `p` (px/s): a soma das faixas que correm e passam por ali.
func push_at(p: Vector2) -> Vector2:
	var out := Vector2.ZERO
	var rel := p - arena.center
	var force := _rage_push if raging else _push
	for k in _l_dir.size():
		if _l_phase[k] != 2:
			continue
		var dir := _l_dir[k]
		if absf(rel.dot(_normal(dir)) - _l_off[k]) < _half:
			out += dir * force
	return out


## Faixa `k` correndo agora (checks).
func lane_running(k: int) -> bool:
	return k >= 0 and k < _l_phase.size() and _l_phase[k] == 2


## Ponto no meio da faixa `k` (checks e captura): `along` px do centro, no sentido da faixa.
func lane_point(k: int, along: float) -> Vector2:
	var dir := _l_dir[k]
	return arena.center + _normal(dir) * _l_off[k] + dir * along


## Raio da poça `k` agora (checks).
func puddle_r(k: int) -> float:
	return _p_r[k]


func puddle_at(k: int) -> Vector2:
	return _p_at[k]


func pool_rect() -> Rect2:
	return _pool


## Checks: põe a maré num nível (0..1) e já recalcula as poças.
func force_level(v: float) -> void:
	_phase = acos(clampf(1.0 - 2.0 * v, -1.0, 1.0)) / TAU
	_tide(0.0)
	_upload()


## Checks: faz a faixa `k` correr já por `secs` s.
func force_lane(k: int, secs: float) -> void:
	_l_phase[k] = 2
	_l_left[k] = secs
	surges += 1


func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		_map = get_tree().get_first_node_in_group("clearing_map")
	_tide(delta)
	_lanes(delta)
	_bodies(delta)
	_upload()


## Maré: o nível segue um cosseno no ciclo (começa na vazante); cada poça enche acima do limiar dela.
func _tide(delta: float) -> void:
	_phase += delta / (_rage_period if raging else _period)
	if _phase >= 1.0:
		_phase -= 1.0
	var was := level
	level = 0.5 - 0.5 * cos(TAU * _phase)
	if was < 0.98 and level >= 0.98:
		floods += 1
	for k in _p_at.size():
		var f := _p_from[k]
		_p_r[k] = _p_max[k] * clampf((level - f) / (1.0 - f), 0.0, 1.0)


func _lanes(delta: float) -> void:
	for k in _l_phase.size():
		_l_left[k] -= delta
		if _l_left[k] > 0.0:
			if _l_phase[k] == 2:
				_spray(k, delta)
			continue
		match _l_phase[k]:
			0:
				_l_phase[k] = 1
				_l_left[k] = _warn
			1:
				_l_phase[k] = 2
				_l_left[k] = _l_on[k]
				surges += 1
				Sfx.at(Sfx.shot_id("aura", "water"), lane_point(k, 0.0))
			_:
				_l_phase[k] = 0
				_l_left[k] = maxf(0.0, _l_rest[k] * (_gap_k if raging else 1.0) - _warn)


## Jogador e horda: lentidão na água e empurrão da correnteza. Os Pokémon do líder só levam a lentidão `boss` (0 nos dados).
func _bodies(delta: float) -> void:
	if _player != null and not bool(_player.get("down")):
		var p := _player.global_position
		var wet := water_at(p) and not bool(_player.get("hovers"))
		if wet:
			_player.call("wade", _slow_player, _hold)
			wet_s += delta
			_wade_fx(p, delta)
		elif _was_wet:
			_ripple_t = 0.0
		_was_wet = wet
		var v := push_at(p)
		if v != Vector2.ZERO:
			var to := p + v * delta
			if _map != null:
				to = _map.call("push_out", to, PLAYER_R)
			pushed_px += to.distance_to(p)
			_player.global_position = to
	var h := Combat.horde()
	if h != null:
		for i in h.count:
			if (h.flags[i] & HordeSystem.FLAG_DEAD) != 0:
				continue
			var q := h.pos[i]
			if water_at(q):
				h.slow_add(i, _slow_foe, _hold)
				foe_slowed += 1
			var f := push_at(q)
			if f != Vector2.ZERO:
				var nq := q + f * delta
				if not ArenaGrid.blocks(nq, FOE_R):
					h.pos[i] = nq
	if _slow_boss > 0.0:
		var b := get_tree().get_first_node_in_group("gym_member") as Node2D
		if b != null and water_at(b.global_position):
			b.call("slow_add", _slow_boss, _hold)


## Círculos d'água no pé de quem anda na água e um respingo ao entrar.
func _wade_fx(p: Vector2, delta: float) -> void:
	var tree := get_tree()
	if not _was_wet:
		Parts.burst(tree, Parts.DROP, p, 5, 120.0, -PI * 0.5, 1.6, Color(0.8, 0.93, 1.0), 2.5, 0.45, p.y + 4.0)
	_ripple_t -= delta
	if _ripple_t <= 0.0:
		_ripple_t = RIPPLE_EVERY
		Fx.spawn(tree, Fx.W_RIPPLE, p + Vector2(0, 2), Vector2(44, 22), 0.6)


## Borrifos soltos ao longo de uma faixa que corre (posição por hash: não gasta o RNG da run).
func _spray(k: int, delta: float) -> void:
	_spray_t -= delta
	if _spray_t > 0.0:
		return
	_spray_t = SPRAY_EVERY
	_fx_n += 1
	var open := arena.radius - ArenaGrid.RING - 20.0
	var along := (PmdHash.unit(_fx_n, k, 731) * 2.0 - 1.0) * open
	var side := (PmdHash.unit(_fx_n, k, 732) * 2.0 - 1.0) * _half * 0.8
	var at := lane_point(k, along) + _normal(_l_dir[k]) * side
	if at.distance_squared_to(arena.center) > open * open:
		return
	Parts.burst(get_tree(), Parts.DROP, at, 2, 140.0, _l_dir[k].angle(), 0.5, Color(0.86, 0.96, 1.0), 2.0, 0.35, at.y + 6.0)


## Uniforms do chão: poças (centro, raio agora, raio máximo), faixas (sentido, deslocamento, meia-largura) e o estado de
## cada faixa (0 parada; 0..1 aviso; 1..2 correndo, pelo tempo que já correu), nível da maré e fúria.
func _upload() -> void:
	if _mat == null:
		return
	for k in _p_at.size():
		var c := _p_at[k]
		_u_puds[k] = Vector4(c.x, c.y, _p_r[k], _p_max[k])
	for k in _l_dir.size():
		var d := _l_dir[k]
		_u_lanes[k] = Vector4(d.x, d.y, _l_off[k], _half)
		match _l_phase[k]:
			1:
				_u_state[k] = clampf(1.0 - _l_left[k] / _warn, 0.01, 1.0)
			2:
				_u_state[k] = 1.0 + clampf(1.0 - _l_left[k] / maxf(0.01, _l_on[k]), 0.0, 1.0)
			_:
				_u_state[k] = 0.0
	_mat.set_shader_parameter("puds", _u_puds)
	_mat.set_shader_parameter("lanes", _u_lanes)
	_mat.set_shader_parameter("lane_state", _u_state)
	_mat.set_shader_parameter("tide", level)
	_mat.set_shader_parameter("lane_k", (_rage_push if raging else _push) / maxf(1.0, _push))
