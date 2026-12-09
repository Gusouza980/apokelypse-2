extends Node

## Mecânica Elétrica da arena do ginásio (Lt. Surge; plano docs/plans/2026-12-09-kanto.md, fatia K5b). Carregada pela
## GymArena pelo id "electric" dos dados (data/gyms.json `arenas.electric`). Uma grade de placas no chão (9 × 9 de 3 tiles,
## sem as que caem fora do anel ou sob uma bobina/transformador), tudo em arrays paralelos (sem nó por placa):
## - Alimentação: as peças da arena (ArenaBlock pelo caractere do layout) energizam as ondas: as bobinas de Tesla (leste e
##   oeste) as de colunas, os transformadores (norte e sul) as de linhas, todos o xadrez. Antes da onda, a peça do lado em
##   que ela começa brilha e solta raios por `feed` s (o aviso de onde a onda vai sair).
## - Ondas: cada onda acende grupos de placas um depois do outro, pelo padrão da vez: `cols` (colunas), `rows` (linhas) ou
##   `checker` (xadrez: uma cor e depois a outra); o sentido alterna a cada onda. Cada placa passa por carregando →
##   carregada → descarga → brilho que apaga → parada (telegrafado no chão por cor e brilho).
## - Descarga: no tique em que a placa descarrega, quem está em cima leva o choque: o jogador fere (× dificuldade e
##   ameaça) e fica atordoado (`daze`: não anda), a horda fere e fica paralisada; os Pokémon do líder são imunes (não são
##   consultados).
## - Fúria do ás: carga e passo mais curtos, menos folga entre ondas e a lista de padrões da fúria (xadrez entra).
## O desenho é o shader do chão da arena (shaders/gym_floor_electric.gdshader): esta peça só atualiza os uniforms dele, uma
## vez por tique. Um _physics_process para tudo; zero alocação no laço (CLAUDE.md 1.4). Sem sorteio (determinístico).

const Parts := preload("res://scripts/fx_particles.gd")
const Fx := preload("res://scripts/fire_fx.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const TILE := 32.0
## Tamanho do array do shader (vec4[21] = 84 placas): grade de até 9 × 9.
const MAX_GRID := 9
const SLOTS := 21
## Estados de uma placa (-1 = sem placa).
const NONE := -1
const IDLE := 0
const CHARGE := 1
const HELD := 2
const ZAP := 3
const GLOW := 4
const DAZE_SPARK := 0.14 ## s entre uma faísca e outra no jogador atordoado
const FEED_ARC := 0.09 ## s entre um raio e outro da peça que alimenta a onda

var arena: GymArena
var raging := false
## Checks: ondas começadas, descargas de placa, choques no jogador e na horda, o padrão da onda atual e o relógio.
var waves := 0
var zaps := 0
var player_hits := 0
var foe_hits := 0
var pattern := ""
var clock := 0.0

var _on := true
var _player: Node2D
var _mat: ShaderMaterial
var _n := 9
var _size := 96.0
var _origin := Vector2.ZERO
# Placas (índice = linha × _n + coluna): estado, tempo que falta no estado, espera até começar a carregar (< 0: fora da
# onda), descarregou neste tique e o relógio da última descarga (checks: ordem).
var _state := PackedInt32Array()
var _left := PackedFloat32Array()
var _wait := PackedFloat32Array()
var _fresh := PackedByteArray()
var _zap_at := PackedFloat32Array()
var _busy := 0
var _u := PackedVector4Array()
# Tempos (dos dados).
var _charge := 1.1
var _hold := 0.4
var _zap := 0.3
var _glow := 0.5
var _step := 0.5
var _checker_step := 1.5
var _gap := 2.2
var _charge_k := 0.7
var _step_k := 0.6
var _gap_k := 0.45
var _patterns := PackedStringArray()
var _rage_patterns := PackedStringArray()
# Choque.
var _p_dmg := 18.0
var _p_daze := 0.6
var _f_dmg := 60.0
var _f_stun := 0.8
# Calendário das ondas.
var _wave_left := 4.0
var _wave_i := 0
var _rage_i := 0
var _spark_t := 0.0
# Alimentação: peças (índices em arena.blocks) que alimentam colunas e linhas, as que alimentam a onda de agora e o tempo
# de energização que falta.
var _cols_key := "T"
var _rows_key := "G"
var _feed := 0.7
var _feed_ix := PackedInt32Array()
var _feed_n := 0
var _feed_left := 0.0
var _arc_t := 0.0
var _arc_n := 0
## Checks: quantas ondas tiveram peça alimentando e a última ("cols-" = colunas a partir do oeste, "rows+" = do sul).
var feeds := 0
var last_feed := ""


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	var pc: Dictionary = cfg["plates"]
	_n = mini(int(pc["grid"]), MAX_GRID)
	_size = float(pc["size"]) * TILE
	var margin := float(pc["margin"])
	var skip_solid := int(pc["skip_solid"])
	var fd: Dictionary = cfg["feeders"]
	_cols_key = str(fd["cols"])
	_rows_key = str(fd["rows"])
	_feed = float(fd["feed"])
	_feed_ix.resize(a.blocks.size())
	_charge = float(cfg["charge"])
	_hold = float(cfg["hold"])
	_zap = float(cfg["zap"])
	_glow = float(cfg["glow"])
	_step = float(cfg["step"])
	_checker_step = float(cfg["checker_step"])
	_gap = float(cfg["gap"])
	_wave_left = float(cfg["first"])
	for p: Variant in cfg["patterns"]:
		_patterns.append(str(p))
	var rg: Dictionary = cfg["rage"]
	_charge_k = float(rg["charge_k"])
	_step_k = float(rg["step_k"])
	_gap_k = float(rg["gap_k"])
	for p: Variant in rg["patterns"]:
		_rage_patterns.append(str(p))
	var pl: Dictionary = cfg["player"]
	_p_dmg = float(pl["dmg"]) * dmg_k
	_p_daze = float(pl["daze"])
	var fo: Dictionary = cfg["foe"]
	_f_dmg = float(fo["dmg"])
	_f_stun = float(fo["stun"])
	# A grade, centrada no centro da arena (a placa do meio sobre o tile do centro).
	_origin = a.center - Vector2.ONE * _size * float(_n) * 0.5
	var open := a.radius - ArenaGrid.RING - margin
	var total := _n * _n
	_state.resize(total)
	_left.resize(total)
	_wait.resize(total)
	_fresh.resize(total)
	_zap_at.resize(total)
	_left.fill(0.0)
	_wait.fill(-1.0)
	_fresh.fill(0)
	_zap_at.fill(-1.0)
	for i in total:
		var r := Rect2(_origin + Vector2(i % _n, i / _n) * _size, Vector2(_size, _size))
		var near := Vector2(clampf(a.center.x, r.position.x, r.end.x), clampf(a.center.y, r.position.y, r.end.y))
		var inside := near.distance_squared_to(a.center) < open * open
		_state[i] = IDLE if inside and _solid_tiles(r) < skip_solid else NONE
	_u.resize(SLOTS)
	_mat = a.floor_material()
	if _mat != null:
		_mat.set_shader_parameter("grid_origin", _origin)
		_mat.set_shader_parameter("plate_size", _size)
		_mat.set_shader_parameter("grid_n", _n)
	_upload()


## Tiles de peça fixa dentro do retângulo da placa.
func _solid_tiles(r: Rect2) -> int:
	var k := 0
	var t0 := Vector2i(floori(r.position.x / TILE + 0.5), floori(r.position.y / TILE + 0.5))
	var side := int(roundf(r.size.x / TILE))
	for y in side:
		for x in side:
			if ArenaGrid.tile_solid(t0.x + x, t0.y + y):
				k += 1
	return k


func set_rage(on: bool) -> void:
	raging = on
	if on:
		# A próxima onda vem logo, já no padrão da fúria.
		_rage_i = 0
		_wave_left = minf(_wave_left, _gap * _gap_k)


func stop() -> void:
	_on = false
	_light(0.0)


# ---------------------------------------------------------------- consultas (mecânica, checks e captura)

func plate_count() -> int:
	var k := 0
	for s in _state:
		if s != NONE:
			k += 1
	return k


func grid() -> int:
	return _n


## Placa sob o ponto `p` (-1: fora da grade ou sem placa ali).
func plate_at(p: Vector2) -> int:
	var q := (p - _origin) / _size
	var c := floori(q.x)
	var r := floori(q.y)
	if c < 0 or r < 0 or c >= _n or r >= _n:
		return -1
	var i := r * _n + c
	return i if _state[i] != NONE else -1


func plate_center(i: int) -> Vector2:
	return _origin + (Vector2(i % _n, i / _n) + Vector2(0.5, 0.5)) * _size


func plate_state(i: int) -> int:
	return _state[i]


## Relógio da última descarga da placa `i` (-1: nunca).
func zapped_at(i: int) -> float:
	return _zap_at[i]


## Tempos de agora (com a fúria): carga, passo entre grupos e passo do xadrez.
func charge_time() -> float:
	return _charge * (_charge_k if raging else 1.0)


func step_time() -> float:
	return _step * (_step_k if raging else 1.0)


func checker_time() -> float:
	return _checker_step * (_step_k if raging else 1.0)


## Checks e captura: começa já uma onda do padrão `kind` (sentido invertido com `rev`), apagando a que estava.
func force_wave(kind: String, rev: bool) -> void:
	for i in _state.size():
		if _state[i] != NONE:
			_state[i] = IDLE
			_left[i] = 0.0
			_wait[i] = -1.0
	_busy = 0
	_start_wave(kind, rev)


# ---------------------------------------------------------------- tique

func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	clock += delta
	if _busy == 0:
		_wave_left -= delta
		if _wave_left <= 0.0:
			var list := _rage_patterns if raging and not _rage_patterns.is_empty() else _patterns
			var k := _rage_i if raging else _wave_i
			_start_wave(list[k % list.size()], (k / list.size() + k) % 2 == 1)
			if raging:
				_rage_i += 1
	if _feed_left > 0.0:
		_feeding(delta)
	var fresh := _plates(delta)
	if fresh > 0:
		_discharge()
	_daze_fx(delta)
	_upload()


## Arma a onda: cada placa ganha a espera do grupo dela no padrão.
func _start_wave(kind: String, rev: bool) -> void:
	pattern = kind
	waves += 1
	_wave_i += 1
	_pick_feeders(kind, rev)
	var gap := checker_time() if kind == "checker" else step_time()
	for i in _state.size():
		if _state[i] == NONE:
			continue
		var c := i % _n
		var r := i / _n
		var g := 0
		match kind:
			"rows":
				g = (_n - 1 - r) if rev else r
			"checker":
				g = ((c + r) & 1) ^ (1 if rev else 0)
			_:
				g = (_n - 1 - c) if rev else c
		_wait[i] = _feed + float(g) * gap
		_busy += 1
	_wave_left = _gap * (_gap_k if raging else 1.0)


## Avança as placas; devolve quantas descarregaram neste tique (marcadas em _fresh).
func _plates(delta: float) -> int:
	var fresh := 0
	var charge := charge_time()
	for i in _state.size():
		var s := _state[i]
		if s == NONE:
			continue
		if _wait[i] >= 0.0:
			_wait[i] -= delta
			if _wait[i] <= 0.0:
				_wait[i] = -1.0
				_state[i] = CHARGE
				_left[i] = charge
			continue
		if s == IDLE:
			continue
		_left[i] -= delta
		if _left[i] > 0.0:
			continue
		match s:
			CHARGE:
				_state[i] = HELD
				_left[i] = _hold
			HELD:
				_state[i] = ZAP
				_left[i] = _zap
				_fresh[i] = 1
				_zap_at[i] = clock
				zaps += 1
				fresh += 1
			ZAP:
				_state[i] = GLOW
				_left[i] = _glow
			_:
				_state[i] = IDLE
				_left[i] = 0.0
				_busy -= 1
				if _busy == 0:
					_light(0.0)
	return fresh


## Peças que alimentam a onda: colunas = bobinas do lado em que a varredura começa (oeste sem `rev`), linhas =
## transformadores do lado dela (norte sem `rev`), xadrez = todas.
func _pick_feeders(kind: String, rev: bool) -> void:
	_light(0.0)
	_feed_n = 0
	var blocks := arena.blocks
	for k in blocks.size():
		var b := blocks[k]
		var rel := b.global_position - arena.center
		var ok := false
		match kind:
			"cols":
				ok = b.piece == _cols_key and ((rel.x > 0.0) == rev)
			"rows":
				# O pé do bloco fica na borda de baixo: o do norte tem o pé acima do centro.
				ok = b.piece == _rows_key and ((rel.y > 0.0) == rev)
			_:
				ok = b.piece == _cols_key or b.piece == _rows_key
		if ok:
			_feed_ix[_feed_n] = k
			_feed_n += 1
	if _feed_n > 0:
		feeds += 1
		last_feed = "%s%s" % [kind, "+" if rev else "-"]
	_feed_left = _feed


## Energização antes da onda: a peça acende aos poucos e solta raios para a placa mais perto.
func _feeding(delta: float) -> void:
	_feed_left -= delta
	var v := clampf(1.0 - _feed_left / maxf(0.01, _feed), 0.0, 1.0)
	_light(maxf(v, 0.05))
	_arc_t -= delta
	if _arc_t > 0.0 or _feed_n == 0:
		return
	_arc_t = FEED_ARC
	_arc_n += 1
	var b := arena.blocks[_feed_ix[_arc_n % _feed_n]]
	var from := b.top_point()
	var foot := b.global_position + (arena.center - b.global_position).normalized() * (_size * 0.7)
	var to := foot + Vector2(PmdHash.unit(_arc_n, 3, 761) - 0.5, PmdHash.unit(_arc_n, 4, 762) - 0.5) * _size * 0.8
	Fx.spawn(get_tree(), Fx.E_STRIKE, (from + to) * 0.5, Vector2(from.distance_to(to) + 30.0, 50.0), 0.16, 1.0, (to - from).angle())
	if _arc_n % 3 == 0:
		Fx.spawn(get_tree(), Fx.L_FLASH, from, Vector2(64, 64), 0.16, Fx.LIGHT_ELECTRIC)


## Acende (v > 0) ou apaga as peças que alimentam a onda de agora.
func _light(v: float) -> void:
	if arena == null:
		return
	for k in _feed_n:
		arena.blocks[_feed_ix[k]].set_charge(v)


## Choque das placas que acabaram de descarregar: jogador, horda e os efeitos. Os Pokémon do líder não são consultados.
func _discharge() -> void:
	var tree := get_tree()
	var sound := true
	for i in _fresh.size():
		if _fresh[i] == 0:
			continue
		var at := plate_center(i)
		Fx.spawn(tree, Fx.L_GROUND, at, Vector2(_size, _size * 0.6) * 1.1, 0.3, Fx.LIGHT_ELECTRIC)
		if sound:
			Sfx.at(Sfx.shot_id("chain", "electric"), at)
			sound = false
	if _player != null and not bool(_player.get("down")):
		var pi := plate_at(_player.global_position)
		if pi >= 0 and _fresh[pi] != 0:
			_shock_player(pi)
	var h := Combat.horde()
	if h != null:
		for i in range(h.count - 1, -1, -1):
			if (h.flags[i] & HordeSystem.FLAG_DEAD) != 0:
				continue
			var k := plate_at(h.pos[i])
			if k < 0 or _fresh[k] == 0:
				continue
			foe_hits += 1
			h.stun_for(i, _f_stun)
			h.hurt(i, _f_dmg, "Placa elétrica")
	_fresh.fill(0)


func _shock_player(i: int) -> void:
	player_hits += 1
	var p := _player.global_position
	_player.call("hurt", _p_dmg, "Placa elétrica")
	_player.call("daze", _p_daze)
	var tree := get_tree()
	var from := plate_center(i) + Vector2(_size * 0.42, -_size * 0.42)
	Fx.spawn(tree, Fx.E_STRIKE, (from + p) * 0.5, Vector2(from.distance_to(p) + 40.0, 60.0), 0.26, 1.0, (p - from).angle())
	Fx.spawn(tree, Fx.E_SPARK, p - Vector2(0, 12), Vector2(44, 44), 0.3)
	Fx.spawn(tree, Fx.L_FLASH, p - Vector2(0, 12), Vector2(70, 70), 0.2, Fx.LIGHT_ELECTRIC)
	Fx.spawn(tree, Fx.NE_STUN, p - Vector2(0, 26), Vector2(40, 40), _p_daze)
	Cam.kick_in(tree, 1.0)


## Faíscas no jogador enquanto está atordoado.
func _daze_fx(delta: float) -> void:
	if _player == null or float(_player.get("daze_t")) <= 0.0:
		_spark_t = 0.0
		return
	_spark_t -= delta
	if _spark_t > 0.0:
		return
	_spark_t = DAZE_SPARK
	var p := _player.global_position - Vector2(0, 14)
	Parts.burst(get_tree(), Parts.SPARK, p, 3, 150.0, -PI * 0.5, TAU, Color(1.0, 0.93, 0.45), 2.0, 0.22)


## Estado de cada placa no shader: -1 sem placa; 0 parada; 1..2 carregando; 2..3 carregada; 3..4 descarga; 4..5 brilho.
func _enc(i: int) -> float:
	if i >= _state.size():
		return -1.0
	var s := _state[i]
	match s:
		NONE:
			return -1.0
		CHARGE:
			return 1.0 + clampf(1.0 - _left[i] / maxf(0.01, charge_time()), 0.0, 0.999)
		HELD:
			return 2.0 + clampf(1.0 - _left[i] / maxf(0.01, _hold), 0.0, 0.999)
		ZAP:
			return 3.0 + clampf(1.0 - _left[i] / maxf(0.01, _zap), 0.0, 0.999)
		GLOW:
			return 4.0 + clampf(1.0 - _left[i] / maxf(0.01, _glow), 0.0, 0.999)
	return 0.0


func _upload() -> void:
	if _mat == null:
		return
	for k in SLOTS:
		_u[k] = Vector4(_enc(k * 4), _enc(k * 4 + 1), _enc(k * 4 + 2), _enc(k * 4 + 3))
	_mat.set_shader_parameter("pstate", _u)
