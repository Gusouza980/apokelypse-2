extends Node

## Mecânica de Veneno da arena do ginásio (Koga; plano docs/plans/2026-12-09-kanto.md, fatia K5d). Carregada pela GymArena
## pelo id "poison" dos dados (data/gyms.json `arenas.poison`). O dojo ninja de Fuchsia: biombos laqueados, barris de veneno
## e poças tóxicas (peças do layout). Duas peças da mecânica:
## - Gás: os barris, em rodízio, chiam (a tampa pula e o barril brilha: o aviso) e soltam uma nuvem pesada que cresce e fica
##   parada. Quem fica `expose` s no núcleo perde vida a cada `tick` s enquanto fica nele e a visão se fecha em volta dele
##   (um círculo de `vision` px; o resto escurece). A horda no núcleo leva veneno (HordeSystem.poison_add). Na fúria, cada
##   leva também faz uma poça ferver e soltar gás.
## - Fumaça (ninja): de tempos em tempos o Pokémon do líder se prepara (a fumaça junta em volta dele, fica parado), some
##   numa bomba de fumaça e volta num círculo em volta do jogador junto com clones de fumaça, todos à mesma distância. Os
##   clones andam como ele, repetem os golpes dele (GymMon.mimic, dano × `dmg_k`), são alvos comuns (a mira automática pode
##   escolhê-los) e somem com qualquer golpe. O verdadeiro é o de cores cheias e com a barra de vida; o clone é fumaça
##   translúcida, sem barra (shaders/gym_smoke_clone.gdshader).
## Os Pokémon do líder são imunes ao gás (não são consultados). Fúria do ás: gás mais frequente, maior e das poças também;
## bombas de fumaça mais frequentes, com mais um clone, que dura mais.
## O desenho é o shader do chão da arena (shaders/gym_floor_poison.gdshader: tatames, poças, sombra do gás e das bombas) e
## um quad no ar (shaders/gym_air_poison.gdshader: o gás, a fumaça e a visão fechada). Esta peça só atualiza os uniforms,
## uma vez por tique; um nó de desenho segue o jogador (anel da exposição e bolhas do veneno). Gás e bombas em arrays
## paralelos com swap-remove; os clones são até 4 nós criados uma vez. Um _physics_process para tudo; zero alocação no laço
## (CLAUDE.md 1.4). Sorteios no Rng.elite (seed da run).

const Parts := preload("res://scripts/fx_particles.gd")
const Fx := preload("res://scripts/fire_fx.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Wild := preload("res://scripts/wild_enemy.gd")
const CloneScript := preload("res://scripts/arena_poison_clone.gd")
const AIR_SHADER := preload("res://shaders/gym_air_poison.gdshader")
const CLONE_SHADER := preload("res://shaders/gym_smoke_clone.gdshader")
const TILE := 32.0
## Tamanho dos arrays do shader e do pool de clones.
const MAX_GAS := 10
const MAX_PUFFS := 8
const MAX_CLONES := 4
const MAX_ROWS := 32
const MAX_SPILLS := 8
const RETRY := 0.5 ## s até tentar de novo uma leva de gás sem vaga ou uma bomba que não pôde sair
const PUFF_S := 0.9 ## vida do estouro de fumaça
const POP_S := 0.35 ## o clone se desfaz
const APPEAR_S := 0.4 ## o clone aparece de baixo para cima
const MUZZLE := 14.0 ## de onde saem os tiros (como o GymMon)

var arena: GymArena
var raging := false
var clock := 0.0
## Checks: levas de gás, nuvens soltas, tiques de gás no jogador, exposição atual (s), horda envenenada, visão fechada (0..1),
## bombas de fumaça, clones criados, clones desfeitos por golpe e por tempo, leques repetidos pelos clones.
var vents := 0
var clouds_made := 0
var gas_ticks := 0
var exposure := 0.0
var foe_poisoned := 0
var blind_k := 0.0
var bombs := 0
var clones_made := 0
var clone_pops := 0
var clone_fades := 0
var mimics := 0
var pool_vents := 0

var _on := true
var _player: Node2D
var _mat: ShaderMaterial
var _air: Polygon2D
var _air_mat: ShaderMaterial
var _hud: Node2D
var _mark: Node2D ## a sombra do verdadeiro enquanto há clones (o clone não tem sombra)
var _announced_gas := false
var _announced_clone := false
# Peças: índices em arena.blocks dos barris, o centro das poças (um por lado) e o turno do rodízio.
var _barrels := PackedInt32Array()
var _pools := PackedVector2Array()
var _turn := 0
var _pool_turn := 0
# Gás (dos dados).
var _every := 4.2
var _rage_every := 2.8
var _rage_per := 2
var _hiss := 1.0
var _grow := 1.4
var _r0 := 36.0
var _r := 82.0
var _rage_r := 98.0
var _life := 10.0
var _fade := 1.6
var _max := 6
var _rage_max := 9
var _core := 0.85
var _expose := 0.4
var _tick := 0.7
var _p_dmg := 6.0
var _vision := 150.0
var _blind_in := 0.5
var _blind_out := 0.8
var _foe_poison := 2
var _foe_every := 0.5
# Nuvens: centro, raio cheio, idade, vida; quantas.
var _g_pos := PackedVector2Array()
var _g_r := PackedFloat32Array()
var _g_age := PackedFloat32Array()
var _g_life := PackedFloat32Array()
var _g_n := 0
# Leva: tempo até a próxima, barris chiando (índices em _barrels) e o tempo que falta.
var _gas_left := 3.0
var _hs_b := PackedInt32Array()
var _hs_n := 0
var _hs_left := 0.0
var _hs_pool := -1
var _tox_left := 0.0
var _foe_left := 0.0
# Fumaça (dos dados).
var _sm_every := 9.0
var _sm_rage_every := 6.0
var _sm_warn := 0.7
var _sm_n := 2
var _sm_rage_n := 3
var _ring := 230.0
var _keep := 110.0
var _speed_k := 0.9
var _dmg_k := 0.5
var _cl_life := 7.0
var _cl_rage_life := 8.5
var _sm_left := 6.0
var _sm_phase := 0 ## 0 parado, 1 juntando a fumaça
var _sm_warn_left := 0.0
# Bombas de fumaça: centro, raio, idade, vida, se é o juntar (1) ou o estouro (0).
var _p_pos := PackedVector2Array()
var _p_r := PackedFloat32Array()
var _p_age := PackedFloat32Array()
var _p_gather := PackedByteArray()
var _p_n := 0
# Clones: nós (criados uma vez), ligado, idade, vida, desfazendo (s que faltam; 0 = não).
var _cl: Array[Node2D] = []
var _cl_mat: Array[ShaderMaterial] = []
var _cl_on := PackedByteArray()
var _cl_age := PackedFloat32Array()
var _cl_span := PackedFloat32Array()
var _cl_pop := PackedFloat32Array()
var _cl_color := Color(0.74, 0.62, 0.86)
# O Pokémon do líder em campo e o cérebro dele.
var _body: Node2D
var _brain: GymMon
var _body_sprite: Sprite2D
# Sons.
var _snd_gas := -1
var _snd_smoke := -1
# Uniforms (pré-alocados).
var _u_gas := PackedVector4Array()
var _u_puffs := PackedVector4Array()


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	var gc: Dictionary = cfg["gas"]
	_every = float(gc["every"])
	_rage_every = float(gc["rage_every"])
	_rage_per = int(gc["rage_per"])
	_hiss = float(gc["hiss"])
	_grow = float(gc["grow"])
	_r0 = float(gc["r0"])
	_r = float(gc["r"])
	_rage_r = float(gc["rage_r"])
	_life = float(gc["life"])
	_fade = float(gc["fade"])
	_max = mini(int(gc["max"]), MAX_GAS)
	_rage_max = mini(int(gc["rage_max"]), MAX_GAS)
	_gas_left = float(gc["first"])
	var tx: Dictionary = cfg["toxic"]
	_core = float(tx["core"])
	_expose = float(tx["expose"])
	_tick = float(tx["tick"])
	_p_dmg = float(tx["dmg"]) * dmg_k
	_vision = float(tx["vision"])
	_blind_in = float(tx["blind_in"])
	_blind_out = float(tx["blind_out"])
	var fo: Dictionary = cfg["foe"]
	_foe_poison = int(fo["poison"])
	_foe_every = float(fo["every"])
	var sm: Dictionary = cfg["smoke"]
	_sm_every = float(sm["every"])
	_sm_rage_every = float(sm["rage_every"])
	_sm_left = float(sm["first"])
	_sm_warn = float(sm["warn"])
	_sm_n = mini(int(sm["n"]), MAX_CLONES)
	_sm_rage_n = mini(int(sm["rage_n"]), MAX_CLONES)
	_ring = float(sm["ring"])
	_keep = float(sm["keep"])
	_speed_k = float(sm["speed_k"])
	_dmg_k = float(sm["dmg_k"])
	_cl_life = float(sm["life"])
	_cl_rage_life = float(sm["rage_life"])
	_g_pos.resize(MAX_GAS)
	_g_r.resize(MAX_GAS)
	_g_age.resize(MAX_GAS)
	_g_life.resize(MAX_GAS)
	_p_pos.resize(MAX_PUFFS)
	_p_r.resize(MAX_PUFFS)
	_p_age.resize(MAX_PUFFS)
	_p_gather.resize(MAX_PUFFS)
	_u_gas.resize(MAX_GAS)
	_u_puffs.resize(MAX_PUFFS)
	_cl_on.resize(MAX_CLONES)
	_cl_on.fill(0)
	_cl_age.resize(MAX_CLONES)
	_cl_span.resize(MAX_CLONES)
	_cl_pop.resize(MAX_CLONES)
	_cl_pop.fill(0.0)
	# Peças: barris (fonte do gás) pelo estilo; poças pelo caractere do layout (o centro de cada lado).
	for k in a.blocks.size():
		var b := a.blocks[k]
		var piece: Gyms.Piece = a.gym.pieces.get(b.piece) as Gyms.Piece if b.piece != "" else null
		if piece != null and piece.style == "barrel":
			_barrels.append(k)
	_hs_b.resize(maxi(1, _barrels.size()))
	_find_pools()
	var fl: Dictionary = cfg.get("floor", {})
	var sm_cols: Array = fl.get("smoke", ["#3b3548", "#6f6884", "#bdb5cf"])
	_cl_color = Color(str(sm_cols[2])).lerp(Color(str((fl.get("gas", ["", "", "#b483d8"]) as Array)[2])), 0.4)
	_snd_gas = Sfx.shot_id("aura", "poison")
	_snd_smoke = Sfx.shot_id("melee", "dark")
	_mat = a.floor_material()
	if _mat != null:
		_floor_masks()
		_mat.set_shader_parameter("core", _core)
	_make_air(fl)
	_make_clones(fl)
	_make_hud()
	_mark = Node2D.new()
	_mark.name = "RealShadow"
	_mark.z_as_relative = false
	_mark.z_index = -1 # acima do chão da arena (-3) e do aviso (-2), abaixo de quem anda
	_mark.visible = false
	_mark.draw.connect(_draw_mark)
	arena.add_child(_mark)
	_upload()


## Máscara das poças (linhas do layout como bits), o canto da grade e as manchas em volta dos barris.
func _floor_masks() -> void:
	var rows := PackedInt32Array()
	rows.resize(MAX_ROWS)
	rows.fill(0)
	var ooze := _ooze_chars()
	for y in mini(arena.gym.layout.size(), MAX_ROWS):
		var line: String = arena.gym.layout[y]
		var bits := 0
		for x in mini(line.length(), 31):
			if ooze.contains(line[x]):
				bits |= 1 << x
		rows[y] = bits
	_mat.set_shader_parameter("pool_rows", rows)
	_mat.set_shader_parameter("grid_origin", Vector2(ArenaGrid.origin) * TILE)
	_mat.set_shader_parameter("grid_size", Vector2i(ArenaGrid.cols, ArenaGrid.rows))
	var spills := PackedVector2Array()
	spills.resize(MAX_SPILLS)
	var n := 0
	for k in _barrels:
		if n >= MAX_SPILLS:
			break
		var b := arena.blocks[k]
		spills[n] = (Vector2(b.tiles.position) + Vector2(b.tiles.size) * 0.5) * TILE
		n += 1
	_mat.set_shader_parameter("spills", spills)
	_mat.set_shader_parameter("spill_n", n)


func _ooze_chars() -> String:
	var out := ""
	for k: String in arena.gym.pieces.keys():
		if (arena.gym.pieces[k] as Gyms.Piece).style == "ooze":
			out += k
	return out


## O centro das poças, um por lado do disco (oeste e leste).
func _find_pools() -> void:
	var ooze := _ooze_chars()
	var sum := [Vector2.ZERO, Vector2.ZERO]
	var cnt := [0, 0]
	for y in arena.gym.layout.size():
		var line: String = arena.gym.layout[y]
		for x in line.length():
			if ooze.contains(line[x]):
				var w := (Vector2(ArenaGrid.origin) + Vector2(x, y) + Vector2(0.5, 0.5)) * TILE
				var side := 0 if w.x < arena.center.x else 1
				sum[side] += w
				cnt[side] += 1
	for side in 2:
		if cnt[side] > 0:
			_pools.append(sum[side] / float(cnt[side]))


func _make_air(fl: Dictionary) -> void:
	_air = Polygon2D.new()
	_air.name = "GasAir"
	var h := arena.radius + 640.0 # a visão fechada cobre também as copas de fora, até a borda da tela
	_air.polygon = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	_air.position = arena.center
	_air.z_as_relative = false
	_air.z_index = 2 # acima de quem anda (0 e 1), abaixo dos efeitos de golpe (3+)
	_air_mat = ShaderMaterial.new()
	_air_mat.shader = AIR_SHADER
	_air_mat.set_shader_parameter("gas", _vec3s(fl.get("gas", ["#3d2350", "#77469c", "#b483d8", "#e6cdf7"])))
	_air_mat.set_shader_parameter("smoke", _vec3s(fl.get("smoke", ["#3b3548", "#6f6884", "#bdb5cf"])))
	var sl := Color(str(fl.get("slime", "#a8e04a")))
	_air_mat.set_shader_parameter("slime", Vector3(sl.r, sl.g, sl.b))
	_air_mat.set_shader_parameter("vision", _vision)
	_air.material = _air_mat
	arena.add_child(_air)


func _vec3s(list: Variant) -> PackedVector3Array:
	var out := PackedVector3Array()
	for c: Variant in list:
		var cc := Color(str(c))
		out.append(Vector3(cc.r, cc.g, cc.b))
	return out


## Os clones: até MAX_CLONES nós criados uma vez, desligados (fora do Combat) até a bomba de fumaça.
func _make_clones(fl: Dictionary) -> void:
	var world := arena.get_tree().get_first_node_in_group("world") if arena.is_inside_tree() else null
	var host: Node = world if world != null else arena
	var sm := _vec3s(fl.get("smoke", ["#3b3548", "#6f6884", "#bdb5cf"]))
	var gs: Array = fl.get("gas", ["", "", "#b483d8"])
	var tint := Color(str(gs[2]))
	for k in MAX_CLONES:
		var c := Node2D.new()
		c.set_script(CloneScript)
		c.name = "SmokeClone%d" % k
		c.set("slot", k)
		c.set("mech", self)
		c.visible = false
		c.z_index = 1
		var mat := ShaderMaterial.new()
		mat.shader = CLONE_SHADER
		mat.set_shader_parameter("smoke", sm)
		mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		mat.set_shader_parameter("seed", float(k) * 7.0)
		(c.get("sprite") as Sprite2D).material = mat
		host.add_child(c)
		_cl.append(c)
		_cl_mat.append(mat)


func _make_hud() -> void:
	_hud = Node2D.new()
	_hud.name = "GasStatus"
	_hud.z_as_relative = false
	_hud.z_index = 6
	_hud.draw.connect(_draw_status)
	arena.add_child(_hud)


func set_rage(on: bool) -> void:
	raging = on
	if on:
		# A próxima leva de gás e a próxima bomba vêm logo.
		_gas_left = minf(_gas_left, 0.6)
		if _sm_phase == 0:
			_sm_left = minf(_sm_left, 1.5)


func stop() -> void:
	_on = false
	for k in _barrels:
		arena.blocks[k].set_charge(0.0)
	for k in MAX_CLONES:
		_clone_off(k)
	if _hud != null:
		_hud.visible = false
	if _mark != null:
		_mark.visible = false


func _exit_tree() -> void:
	# Os clones moram no mundo: saem junto com a arena.
	for k in _cl.size():
		if is_instance_valid(_cl[k]):
			_clone_off(k)
			_cl[k].queue_free()


# ---------------------------------------------------------------- consultas (checks e captura)

func gas_count() -> int:
	return _g_n


func gas_pos(i: int) -> Vector2:
	return _g_pos[i]


## Raio da nuvem `i` agora (cresce do r0 ao raio cheio e encolhe ao sumir).
func gas_radius(i: int) -> float:
	return _gas_r(i)


func gas_core(i: int) -> float:
	return _gas_r(i) * _core


func barrel_count() -> int:
	return _barrels.size()


func pool_count() -> int:
	return _pools.size()


func pool_at(i: int) -> Vector2:
	return _pools[i]


## Exposição do jogador ao gás (0..1; cheia começa a ferir).
func exposure_k() -> float:
	return clampf(exposure / maxf(0.01, _expose), 0.0, 1.0)


func gas_every() -> float:
	return _rage_every if raging else _every


func gas_full_radius() -> float:
	return _rage_r if raging else _r


func gas_per_wave() -> int:
	return _rage_per if raging else 1


func smoke_every() -> float:
	return _sm_rage_every if raging else _sm_every


func clones_per_bomb() -> int:
	return _sm_rage_n if raging else _sm_n


func clone_life() -> float:
	return _cl_rage_life if raging else _cl_life


func clone_count() -> int:
	var n := 0
	for k in MAX_CLONES:
		if _cl_on[k] != 0 and _cl_pop[k] <= 0.0:
			n += 1
	return n


## O clone ativo `k` (ou null).
func clone_node(k: int) -> Node2D:
	return _cl[k] if k < _cl.size() and _cl_on[k] != 0 and _cl_pop[k] <= 0.0 else null


func smoke_phase() -> int:
	return _sm_phase


func blind() -> float:
	return blind_k


## Checks e captura: põe uma nuvem já crescida em `at` (vida inteira).
func force_gas(at: Vector2) -> void:
	_add_gas(at)
	if _g_n > 0:
		_g_age[_g_n - 1] = _grow


## Checks e captura: a bomba de fumaça começa já (o aviso corre do começo).
func force_bomb() -> void:
	_sm_left = 0.0


## Checks: apaga o gás, as bombas e os clones e adia os calendários por `secs` s.
func quiet(secs: float) -> void:
	_g_n = 0
	_p_n = 0
	_hs_n = 0
	_hs_pool = -1
	_gas_left = secs
	_sm_left = secs
	_sm_phase = 0
	for k in _barrels:
		arena.blocks[k].set_charge(0.0)
	for k in MAX_CLONES:
		_clone_off(k)
	_upload()


# ---------------------------------------------------------------- tique

func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	clock += delta
	_track_body()
	_venting(delta)
	_gas(delta)
	_gas_player(delta)
	_gas_horde(delta)
	_smoke(delta)
	_puffs_tick(delta)
	_clones(delta)
	_upload()
	if _mark != null:
		_mark.visible = _body != null and clone_count() > 0
		if _mark.visible:
			_mark.global_position = _body.global_position
	if _hud != null and _player != null:
		_hud.global_position = _player.global_position
		_hud.queue_redraw()


## O Pokémon do líder em campo: quando troca, os clones do anterior somem e o cérebro novo passa a avisar os ataques.
func _track_body() -> void:
	if _body != null and is_instance_valid(_body) and _body.is_inside_tree() and float(_body.get("hp")) > 0.0:
		return
	var had := _body != null
	_body = get_tree().get_first_node_in_group("gym_member") as Node2D
	_brain = null
	_body_sprite = null
	if had:
		for k in MAX_CLONES:
			if _cl_on[k] != 0:
				_pop(k, false)
		_sm_phase = 0
	if _body == null:
		return
	_brain = _body.get_node_or_null("Gym") as GymMon
	_body_sprite = _body.get_node_or_null("Sprite") as Sprite2D
	if _brain != null and not _brain.attacked.is_connected(_on_attacked):
		_brain.attacked.connect(_on_attacked)


## Calendário do gás: em rodízio, os barris chiam e depois soltam uma nuvem cada (na fúria, uma poça também).
func _venting(delta: float) -> void:
	if _barrels.is_empty():
		return
	if _hs_n > 0:
		_hs_left -= delta
		var v := clampf(1.0 - _hs_left / maxf(0.01, _hiss), 0.0, 1.0)
		for k in _hs_n:
			arena.blocks[_barrels[_hs_b[k]]].set_charge(maxf(0.08, v))
		if _hs_left > 0.0:
			if _hs_pool >= 0 and int(clock * 10.0) % 3 == 0:
				Parts.burst(get_tree(), Parts.BUBBLE, _pools[_hs_pool], 1, 30.0, -PI * 0.5, 1.6, Color(0.72, 0.42, 0.95), 4.0, 0.6)
			return
		var tree := get_tree()
		for k in _hs_n:
			var b := arena.blocks[_barrels[_hs_b[k]]]
			b.set_charge(0.0)
			# A nuvem nasce na frente do barril (do lado do centro).
			var at := b.global_position - Vector2(0.0, float(b.tiles.size.y) * TILE * 0.5)
			at += (arena.center - at).normalized() * (float(b.tiles.size.x) * TILE * 0.5 + 20.0)
			_add_gas(at)
			Fx.spawn(tree, Fx.VE_GAS, b.top_point(), Vector2(70.0, 60.0), 1.0, 0.0, 0.0, b.top_point() - Vector2(0.0, 20.0))
			Parts.burst(tree, Parts.BUBBLE, b.top_point(), 8, 70.0, -PI * 0.5, 1.4, Color(0.7, 0.9, 0.35), 4.0, 0.7)
			if k == 0:
				Sfx.at(_snd_gas, at)
		if _hs_pool >= 0:
			_add_gas(_pools[_hs_pool])
			pool_vents += 1
			Fx.spawn(tree, Fx.VE_GAS, _pools[_hs_pool], Vector2(90.0, 70.0), 1.0, 0.0, 0.0, _pools[_hs_pool] - Vector2(0.0, 24.0))
		_hs_n = 0
		_hs_pool = -1
		vents += 1
		return
	_gas_left -= delta
	if _gas_left > 0.0:
		return
	var per := gas_per_wave()
	var extra := 1 if raging and not _pools.is_empty() else 0
	var cap := _rage_max if raging else _max
	if _g_n + per + extra > cap:
		_gas_left = RETRY
		return
	_gas_left = gas_every()
	_hs_n = mini(per, _barrels.size())
	for k in _hs_n:
		_hs_b[k] = (_turn + k * maxi(1, _barrels.size() / maxi(1, _hs_n))) % _barrels.size()
	_turn += 1
	_hs_left = _hiss
	if extra > 0:
		_hs_pool = _pool_turn % _pools.size()
		_pool_turn += 1


func _add_gas(at: Vector2) -> void:
	if _g_n >= MAX_GAS:
		return
	var i := _g_n
	_g_pos[i] = at
	_g_r[i] = gas_full_radius()
	_g_age[i] = 0.0
	_g_life[i] = _life
	_g_n += 1
	clouds_made += 1


## Raio da nuvem agora: do r0 ao cheio em `grow` s; encolhe um pouco nos últimos `fade` s.
func _gas_r(i: int) -> float:
	var age := _g_age[i]
	var k := clampf(age / maxf(0.01, _grow), 0.0, 1.0)
	k = 1.0 - (1.0 - k) * (1.0 - k)
	var r := lerpf(minf(_r0, _g_r[i]), _g_r[i], k)
	var left := _g_life[i] - age
	if left < _fade:
		r *= 0.7 + 0.3 * clampf(left / maxf(0.01, _fade), 0.0, 1.0)
	return r


## O gás é pesado: não vaga, só cresce e some.
func _gas(delta: float) -> void:
	var i := 0
	while i < _g_n:
		_g_age[i] += delta
		if _g_age[i] >= _g_life[i]:
			_g_n -= 1
			_g_pos[i] = _g_pos[_g_n]
			_g_r[i] = _g_r[_g_n]
			_g_age[i] = _g_age[_g_n]
			_g_life[i] = _g_life[_g_n]
			continue
		i += 1


## No núcleo do gás (só enquanto a nuvem está forte: fora dos últimos `fade` s).
func _in_core(p: Vector2) -> bool:
	for i in _g_n:
		if _g_life[i] - _g_age[i] < _fade * 0.5:
			continue
		var cr := gas_core(i)
		if p.distance_squared_to(_g_pos[i]) < cr * cr:
			return true
	return false


## Gás no jogador: a exposição sobe no núcleo; cheia, fere a cada `tick` s e fecha a visão; fora, abre devagar.
func _gas_player(delta: float) -> void:
	var poisoned := false
	if _player != null and not bool(_player.get("down")):
		if _in_core(_player.global_position):
			exposure = minf(exposure + delta, _expose)
			if exposure >= _expose:
				poisoned = true
				_tox_left -= delta
				if _tox_left <= 0.0:
					_tox_left = _tick
					_gas_hit()
		else:
			exposure = maxf(0.0, exposure - delta * 2.0)
			_tox_left = 0.0
	else:
		exposure = 0.0
	if poisoned:
		blind_k = minf(1.0, blind_k + delta / maxf(0.01, _blind_in))
	else:
		blind_k = maxf(0.0, blind_k - delta / maxf(0.01, _blind_out))


func _gas_hit() -> void:
	gas_ticks += 1
	var p := _player.global_position
	_player.call("hurt", _p_dmg, "Gás venenoso")
	var tree := get_tree()
	Parts.burst(tree, Parts.BUBBLE, p - Vector2(0, 18), 5, 50.0, -PI * 0.5, 1.4, Color(0.72, 0.42, 0.95), 4.0, 0.7)
	Fx.spawn(tree, Fx.V_SIZZLE, p - Vector2(0, 16), Vector2(24, 32), 0.5)
	if not _announced_gas:
		_announced_gas = true
		var run := tree.get_first_node_in_group("run")
		if run != null and run.has_method("announce"):
			run.call("announce", "Gás venenoso! Dentro da nuvem você perde vida e a visão se fecha.", 2.6, "boss")


## Gás na horda: veneno a cada `foe.every` s para quem está no núcleo.
func _gas_horde(delta: float) -> void:
	_foe_left -= delta
	if _foe_left > 0.0 or _g_n == 0:
		return
	_foe_left = _foe_every
	var h := Combat.horde()
	if h == null:
		return
	for i in h.count:
		if (h.flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		if _in_core(h.pos[i]):
			h.poison_add(i, _foe_poison)
			foe_poisoned += 1


# ---------------------------------------------------------------- fumaça

## Calendário da bomba de fumaça: junta a fumaça (aviso, parado), some e volta com os clones em volta do jogador.
func _smoke(delta: float) -> void:
	if _body == null or _player == null:
		return
	if _sm_phase == 1:
		_sm_warn_left -= delta
		_body.set("hold_t", maxf(float(_body.get("hold_t")), 0.1))
		if _sm_warn_left <= 0.0:
			_sm_phase = 0
			_bomb()
		return
	_sm_left -= delta
	if _sm_left > 0.0:
		return
	# Não interrompe a investida.
	if _brain != null and _brain.get("_dash_phase") != 0:
		_sm_left = RETRY
		return
	_sm_left = smoke_every()
	_sm_phase = 1
	_sm_warn_left = _sm_warn
	_add_puff(_body.global_position, 70.0, true)
	Sfx.at(_snd_smoke, _body.global_position)


## A bomba: o verdadeiro e os clones aparecem em volta do jogador, à mesma distância, com o lugar do verdadeiro sorteado.
func _bomb() -> void:
	bombs += 1
	for k in MAX_CLONES:
		if _cl_on[k] != 0:
			_pop(k, false)
	var tree := get_tree()
	var from := _body.global_position
	_add_puff(from, 80.0, false)
	Parts.burst(tree, Parts.DUST, from, 10, 160.0, -PI * 0.5, TAU, Color(0.55, 0.5, 0.62), 16.0, 0.7)
	Cam.kick_in(tree, 0.8)
	var n := clones_per_bomb()
	var total := n + 1
	var rng := Rng.elite
	var base := rng.randf() * TAU
	var real := rng.randi() % total
	var pp := _player.global_position
	var made := 0
	for k in total:
		var at := _spot(pp + Vector2.from_angle(base + TAU * float(k) / float(total)) * _ring)
		_add_puff(at, 60.0, false)
		if k == real:
			_body.global_position = at
			_body.set("hold_t", 0.25)
		elif made < n:
			_clone_on(made, at)
			made += 1
	Sfx.at(_snd_smoke, pp)
	if not _announced_clone:
		_announced_clone = true
		var run := tree.get_first_node_in_group("run")
		if run != null and run.has_method("announce"):
			run.call("announce", "Clones de fumaça! O verdadeiro tem a barra de vida; um golpe desfaz o clone.", 2.8, "boss")


## Ponto de chão livre dentro do disco para o verdadeiro ou um clone.
func _spot(at: Vector2) -> Vector2:
	var open := arena.radius - ArenaGrid.RING - 40.0
	var rel := at - arena.center
	if rel.length_squared() > open * open:
		at = arena.center + rel.normalized() * open
	if ArenaGrid.blocks(at, 18.0):
		at = ArenaGrid.nearest_free(at, 18.0, 6)
	return at


func _add_puff(at: Vector2, r: float, gather: bool) -> void:
	if _p_n >= MAX_PUFFS:
		return
	_p_pos[_p_n] = at
	_p_r[_p_n] = r
	_p_age[_p_n] = 0.0
	_p_gather[_p_n] = 1 if gather else 0
	_p_n += 1


func _puffs_tick(delta: float) -> void:
	var i := 0
	while i < _p_n:
		_p_age[i] += delta
		var span := _sm_warn if _p_gather[i] != 0 else PUFF_S
		if _p_age[i] >= span:
			_p_n -= 1
			_p_pos[i] = _p_pos[_p_n]
			_p_r[i] = _p_r[_p_n]
			_p_age[i] = _p_age[_p_n]
			_p_gather[i] = _p_gather[_p_n]
			continue
		i += 1


func _clone_on(k: int, at: Vector2) -> void:
	var c := _cl[k]
	c.global_position = at
	c.visible = true
	c.set("hp", 1.0)
	c.set("radius", float(_body.get("radius")) if _body != null else 20.0)
	_cl_on[k] = 1
	_cl_age[k] = 0.0
	_cl_span[k] = clone_life()
	_cl_pop[k] = 0.0
	_copy_frame(k)
	Combat.register(c)
	clones_made += 1


## Desfaz o clone `k`: `hit` = um golpe o desfez (senão, o tempo dele acabou ou o dono saiu).
func pop_clone(k: int, hit: bool) -> void:
	_pop(k, hit)


func _pop(k: int, hit: bool) -> void:
	if k < 0 or k >= MAX_CLONES or _cl_on[k] == 0 or _cl_pop[k] > 0.0:
		return
	_cl_pop[k] = POP_S
	Combat.unregister(_cl[k])
	var at := _cl[k].global_position
	_add_puff(at, 46.0, false)
	if hit:
		clone_pops += 1
		Parts.burst(get_tree(), Parts.DUST, at - Vector2(0, 14), 6, 120.0, -PI * 0.5, TAU, Color(0.62, 0.56, 0.72), 12.0, 0.5)
		Sfx.at(_snd_smoke, at)
	else:
		clone_fades += 1


func _clone_off(k: int) -> void:
	if k >= _cl.size() or not is_instance_valid(_cl[k]):
		return
	if _cl_on[k] != 0 and _cl_pop[k] <= 0.0:
		Combat.unregister(_cl[k])
	_cl_on[k] = 0
	_cl_pop[k] = 0.0
	_cl[k].visible = false


## Os clones andam até o jogador (param a `keep` px), copiam o quadro do verdadeiro e somem com o tempo.
func _clones(delta: float) -> void:
	var pp := _player.global_position if _player != null else arena.center
	var spd := float(_body.get("speed")) * _speed_k if _body != null else 0.0
	for k in MAX_CLONES:
		if _cl_on[k] == 0:
			continue
		var c := _cl[k]
		if _cl_pop[k] > 0.0:
			_cl_pop[k] -= delta
			_cl_mat[k].set_shader_parameter("fade", clampf(_cl_pop[k] / POP_S, 0.0, 1.0))
			if _cl_pop[k] <= 0.0:
				_clone_off(k)
			continue
		_cl_age[k] += delta
		if _cl_age[k] >= _cl_span[k] or _body == null:
			_pop(k, false)
			continue
		var to := pp - c.global_position
		if to.length_squared() > _keep * _keep and _body != null and float(_body.get("hold_t")) <= 0.0:
			c.global_position += Wild.free_step(c.global_position, to.normalized(), spd, false, delta)
		_cl_mat[k].set_shader_parameter("fade", clampf(_cl_age[k] / APPEAR_S, 0.0, 1.0))
		_copy_frame(k)
		# Fiapos de fumaça que sobem do clone, de vez em quando.
		if (int(clock * 60.0) + k * 17) % 40 == 0:
			Parts.burst(get_tree(), Parts.DUST, c.global_position - Vector2(0, 30), 1, 26.0, -PI * 0.5, 0.8, Color(0.6, 0.55, 0.7, 0.8), 9.0, 0.7)


## O clone mostra o mesmo quadro da folha do verdadeiro (pose, direção, escala).
func _copy_frame(k: int) -> void:
	if _body_sprite == null or not is_instance_valid(_body_sprite):
		return
	var s := _cl[k].get("sprite") as Sprite2D
	s.texture = _body_sprite.texture
	s.region_enabled = _body_sprite.region_enabled
	s.region_rect = _body_sprite.region_rect
	s.centered = _body_sprite.centered
	s.position = _body_sprite.position
	s.scale = _body_sprite.scale
	s.rotation = _body_sprite.rotation
	s.flip_h = _body_sprite.flip_h
	s.offset = _body_sprite.offset
	var rr := _body_sprite.region_rect
	_cl_mat[k].set_shader_parameter("frame_rect", Vector4(rr.position.x, rr.position.y, rr.size.x, rr.size.y))


## O verdadeiro atacou: cada clone ativo repete o leque de onde está.
func _on_attacked(a: Gyms.Move) -> void:
	if _brain == null or a.pattern == "dash":
		return
	for k in MAX_CLONES:
		if _cl_on[k] == 0 or _cl_pop[k] > 0.0:
			continue
		_brain.mimic(_cl[k].global_position - Vector2(0.0, MUZZLE), a, _dmg_k, _cl_color)
		mimics += 1


# ---------------------------------------------------------------- desenho

## Estado do jogador (segue o jogador): o anel da exposição que enche no pé e as bolhas do veneno acima da cabeça.
func _draw_status() -> void:
	var e := exposure_k()
	if e > 0.0:
		var col := Color(0.72, 0.45, 0.95, 0.85)
		_hud.draw_arc(Vector2(0, 2), 15.0, -PI * 0.5, -PI * 0.5 + TAU * e, 24, col, 3.0)
		_hud.draw_arc(Vector2(0, 2), 15.0, 0.0, TAU, 24, Color(0.2, 0.08, 0.25, 0.35), 1.0)
	if blind_k > 0.05:
		var t := clock
		for k in 3:
			var ph := fmod(t * 1.4 + float(k) * 0.33, 1.0)
			var at := Vector2(-8.0 + 8.0 * float(k), -40.0 - 14.0 * ph)
			_hud.draw_circle(at, 2.0 + ph * 2.0, Color(0.7, 0.9, 0.35, blind_k * (1.0 - ph)))
			_hud.draw_arc(at, 2.0 + ph * 2.0, 0.0, TAU, 10, Color(0.25, 0.08, 0.3, blind_k * (1.0 - ph)), 1.0)


## A sombra cheia do verdadeiro e um anel fino roxo no chão (o clone de fumaça não projeta sombra).
func _draw_mark() -> void:
	var r := float(_body.get("radius")) if _body != null and is_instance_valid(_body) else 24.0
	var pts := PackedVector2Array()
	for k in 20:
		var a := TAU * float(k) / 20.0
		pts.append(Vector2(cos(a) * r * 1.05, sin(a) * r * 0.42 + 2.0))
	_mark.draw_colored_polygon(pts, Color(0.04, 0.02, 0.06, 0.55))
	pts.append(pts[0])
	_mark.draw_polyline(pts, Color(0.75, 0.5, 1.0, 0.55), 2.0)


## Uniforms: gás (centro, raio agora, opacidade), bombas (centro, raio, estado: 0..1 estouro, 1..2 juntando), visão.
func _upload() -> void:
	for i in MAX_GAS:
		if i < _g_n:
			var age := _g_age[i]
			var a := clampf(age / maxf(0.01, _grow * 0.5), 0.0, 1.0) * clampf((_g_life[i] - age) / maxf(0.01, _fade), 0.0, 1.0)
			_u_gas[i] = Vector4(_g_pos[i].x, _g_pos[i].y, _gas_r(i), a)
		else:
			_u_gas[i] = Vector4(0.0, 0.0, 0.0, 0.0)
	for i in MAX_PUFFS:
		if i < _p_n:
			var span := _sm_warn if _p_gather[i] != 0 else PUFF_S
			var u := clampf(_p_age[i] / maxf(0.01, span), 0.0, 0.999)
			_u_puffs[i] = Vector4(_p_pos[i].x, _p_pos[i].y, _p_r[i], u + (1.0 if _p_gather[i] != 0 else 0.0))
		else:
			_u_puffs[i] = Vector4(0.0, 0.0, 0.0, 0.0)
	if _mat != null:
		_mat.set_shader_parameter("gas_c", _u_gas)
		_mat.set_shader_parameter("gas_n", _g_n)
		_mat.set_shader_parameter("puffs", _u_puffs)
		_mat.set_shader_parameter("puff_n", _p_n)
	if _air_mat != null:
		_air_mat.set_shader_parameter("gas_c", _u_gas)
		_air_mat.set_shader_parameter("gas_n", _g_n)
		_air_mat.set_shader_parameter("puffs", _u_puffs)
		_air_mat.set_shader_parameter("puff_n", _p_n)
		_air_mat.set_shader_parameter("blind", blind_k)
		_air_mat.set_shader_parameter("eye", _player.global_position if _player != null else arena.center)
		_air_mat.set_shader_parameter("rage", 1.0 if raging else 0.0)
