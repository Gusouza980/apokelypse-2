extends Node

## Mecânica da arena do Moltres, final da Estrada Vitória (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.4; números em
## data/legend_finales.json `arenas.pyre`). Regra: o fogo consome a arena, e a cinza mostra onde é seguro pisar.
## O chão é uma grade de células de CELL px: aviso → fogo (fere) → cinza. Cinza não pega fogo: segura o próximo incêndio e
## some depois dele. Golpes com `cast: "arena"` do kit chegam por `cast_move`:
## - wildfire: `n` trilhas em leque a partir do Moltres, que acendem de perto para longe;
## - columns: `n` colunas de lava sobem em sequência, perto do jogador, e ficam `life` s; encostar queima;
## - heat-gale: o vento das asas empurra o jogador para a coluna mais perto por `act` s;
## - inferno: a arena inteira queima; só a cinza abriga (se não há nenhuma perto, um punhado cai antes);
## - sunfall: o sol desce no centro; só a sombra de uma coluna, do lado de fora, abriga.
## O voo rasante (investida) deixa uma trilha de fogo por onde passa; depois dele as asas se apagam (Exposto, `recover` do kit).
## Renascimento: na primeira queda ele vira brasa por `ember_s` s com `reborn_k` da vida. O dano na brasa conta: o que
## sobrar é a vida com que ele volta; zerar a brasa vence.
## O chão, o fogo, a cinza, as colunas, a sombra delas, a brasa e o desfecho são do PyreArenaArt (`art`; S4f), que só lê o
## estado daqui; o desenho dos GOLPES e os sinais do corpo dele são do PyreMovesArt (`moves`; S4g).
## A entrada (intro_pyre.gd) escreve em `warn`, `fire` e `ash` com a árvore parada e apaga tudo com `floor_clear`.

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const CELL := 64.0
const PLAYER_R := 12.0
const FIRE := Color("ff7a2a")

var arena: GymArena
var side := 0
var origin := Vector2.ZERO
var warn := PackedFloat32Array() ## s até pegar fogo
var fire := PackedFloat32Array() ## s de fogo que faltam
var ash := PackedFloat32Array() ## s de cinza que faltam
var open := PackedByteArray() ## 1: célula dentro do disco
var columns: Array[String] = []
var col_box: Array[Rect2] = []
var col_warn := PackedFloat32Array()
var col_left := PackedFloat32Array() ## > 0: de pé
var ember := 0.0 ## s de brasa que faltam
var reborn := false
var gale_t := 0.0
var gale_warn := 0.0
var gale_dir := Vector2.ZERO
var inferno_t := 0.0
var sun_t := 0.0
## Checks.
var infernos := 0
var suns := 0
var sheltered := 0
var player_hits := 0
var pushed_px := 0.0

var _ash_s := 14.0
var _burn_s := 2.6
var _fire_dmg := 12.0
var _col_dmg := 18.0
var _col_pad := 10.0
var _raze_warn := 0.35
var _shadow_w := 88.0
var _shadow_len := 200.0
var _patch_r := 320.0
var _ember_s := 6.0
var _reborn_k := 0.2
var _type := -1
var _body: Node2D
var _brain: GymMon
var _player: Node2D
var _map: Node
var _on := true
var _col_life := 18.0
var _col_hit := 0.0
var _gale_push := 95.0
var _inferno_dmg := 0.0
var _sun_dmg := 0.0
var _speed0 := 0.0
var art: PyreArenaArt
var moves: PyreMovesArt ## desenho dos golpes


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	_ash_s = float(cfg["ash_s"])
	_burn_s = float(cfg["burn_s"])
	_fire_dmg = float(cfg["fire_dmg"]) * dmg_k
	_col_dmg = float(cfg["col_dmg"]) * dmg_k
	_col_pad = float(cfg["col_pad"])
	_raze_warn = float(cfg["raze_warn"])
	_shadow_w = float(cfg["shadow_w"])
	_shadow_len = float(cfg["shadow_len"])
	_patch_r = float(cfg["patch_r"])
	_ember_s = float(cfg["ember_s"])
	_reborn_k = float(cfg["reborn_k"])
	_type = (get_node("/root/Journal").get("types") as Array).find("fire")
	side = ceili(a.radius / CELL) * 2
	origin = a.center - Vector2.ONE * float(side) * 0.5 * CELL
	warn.resize(side * side)
	fire.resize(side * side)
	ash.resize(side * side)
	open.resize(side * side)
	var lim := a.radius - ArenaGrid.RING
	for j in side * side:
		open[j] = 1 if cell_at(j).distance_to(a.center) < lim else 0
	var defs: Dictionary = cfg["walls"]
	for letter: String in defs:
		columns.append(letter)
		var w: Array = defs[letter]
		col_box.append(Rect2(a.center - Vector2(16, 16) + Vector2(float(w[0]), float(w[1])) * 32.0, Vector2(float(w[2]), float(w[3])) * 32.0))
	col_warn.resize(columns.size())
	col_left.resize(columns.size())
	art = PyreArenaArt.new()
	a.add_child(art)
	art.setup(self, a)
	moves = PyreMovesArt.new()
	a.add_child(moves)
	moves.setup(self, a)


## Apaga aviso, fogo e cinza (a entrada, que mostra a regra sem a mecânica andar).
func floor_clear() -> void:
	warn.fill(0.0)
	fire.fill(0.0)
	ash.fill(0.0)


func cell_at(j: int) -> Vector2:
	return origin + Vector2(float(j % side) + 0.5, float(j / side) + 0.5) * CELL


func cell_of(p: Vector2) -> int:
	var x := floori((p.x - origin.x) / CELL)
	var y := floori((p.y - origin.y) / CELL)
	return y * side + x if x >= 0 and y >= 0 and x < side and y < side else -1


func burning(p: Vector2) -> bool:
	var j := cell_of(p)
	return j >= 0 and fire[j] > 0.0


func ashen(p: Vector2) -> bool:
	var j := cell_of(p)
	return j >= 0 and ash[j] > 0.0


## Marca a célula para pegar fogo em `secs` s. A cinza segura: a célula não acende.
func ignite(j: int, secs: float) -> void:
	if j < 0 or open[j] == 0 or ash[j] > 0.0 or fire[j] > 0.0 or warn[j] > 0.0:
		return
	warn[j] = maxf(secs, 0.01)


func up_count() -> int:
	var n := 0
	for i in columns.size():
		if col_left[i] > 0.0:
			n += 1
	return n


func set_rage(_on_now: bool) -> void:
	pass


## Golpe grande em aviso: os outros grandes do kit esperam (GymMon._league_busy).
func busy() -> bool:
	return inferno_t > 0.0 or sun_t > 0.0


func stop() -> void:
	_on = false
	warn.fill(0.0)
	fire.fill(0.0)
	gale_t = 0.0
	gale_warn = 0.0
	inferno_t = 0.0
	sun_t = 0.0
	ember = 0.0
	for i in columns.size():
		_drop(i)
	moves.clear()


# ---------------------------------------------------------------- golpes do kit

func cast_move(mv: Gyms.Move, body: Node2D, tele: float, dmg: float, _ty: int) -> float:
	_body = body
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return -1.0
	var p := _player.global_position
	match mv.id:
		"wildfire":
			_fire_dmg = dmg
			var from := body.global_position
			var aim := (p - from).angle()
			for k in maxi(1, mv.n):
				var dir := Vector2.from_angle(aim + (float(k) - float(mv.n - 1) * 0.5) * mv.spread)
				_trail(from, dir, mv.len, mv.width, tele, mv.speed)
			moves.wildfire(from, aim, mv, tele)
			return tele + mv.act
		"columns":
			return _raise(mv, tele, dmg)
		"heat-gale":
			var i := _column_near(p)
			gale_dir = (col_box[i].get_center() - p).normalized() if i >= 0 else (p - body.global_position).normalized()
			if gale_dir == Vector2.ZERO:
				gale_dir = Vector2.DOWN
			gale_warn = tele
			gale_t = mv.act
			_gale_push = mv.push
			moves.gale(i, tele)
			return tele + mv.act
		"inferno":
			inferno_t = tele
			_inferno_dmg = dmg
			_ash_patch(p)
			moves.inferno(tele)
			Sfx.ui(Sfx.BOSS)
			return tele + mv.act
		"sunfall":
			sun_t = tele
			_sun_dmg = dmg
			_need_columns(tele)
			moves.sunfall(tele)
			Sfx.ui(Sfx.BOSS)
			return tele + mv.act
	push_error("arena_pyre: golpe desconhecido %s" % mv.id)
	return -1.0


func _trail(from: Vector2, dir: Vector2, reach: float, width: float, tele: float, speed: float) -> void:
	for j in side * side:
		var to := cell_at(j) - from
		var along := to.dot(dir)
		if along > 0.0 and along < reach and absf(to.cross(dir)) < width * 0.5:
			ignite(j, tele + along / maxf(speed, 1.0))


## Sem cinza que dure até o fim do aviso por perto: um punhado de 3 × 3 cai a meio caminho do centro.
func _ash_patch(p: Vector2) -> void:
	for j in side * side:
		if ash[j] > 0.0 and cell_at(j).distance_to(p) < _patch_r:
			return
	var to := arena.center - p
	var at := p + (to.normalized() if to.length() > 1.0 else Vector2.RIGHT) * _patch_r * 0.6
	for y in range(-1, 2):
		for x in range(-1, 2):
			var j := cell_of(at + Vector2(x, y) * CELL)
			if j >= 0 and open[j] == 1:
				warn[j] = 0.0
				fire[j] = 0.0
				ash[j] = _ash_s


# ---------------------------------------------------------------- colunas

func _column_near(p: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in columns.size():
		var d := col_box[i].get_center().distance_squared_to(p)
		if col_left[i] > 0.0 and d < best_d:
			best_d = d
			best = i
	return best


## Colunas ainda no chão, da mais perto do jogador para a mais longe (nunca embaixo dele nem do Moltres).
func _free_columns() -> Array[int]:
	var p := _player.global_position
	var out: Array[int] = []
	for i in columns.size():
		if col_left[i] <= 0.0 and col_warn[i] <= 0.0 and not col_box[i].grow(30.0).has_point(_body.global_position):
			out.append(i)
	out.sort_custom(func(a: int, b: int) -> bool:
		return col_box[a].get_center().distance_squared_to(p) < col_box[b].get_center().distance_squared_to(p))
	return out


func _raise(mv: Gyms.Move, tele: float, dmg: float) -> float:
	var order := _free_columns()
	if order.is_empty():
		return -1.0
	_col_life = mv.life
	_col_hit = dmg
	var n := mini(mv.n, order.size())
	for k in n:
		col_warn[order[k]] = tele + mv.beat * float(k)
		moves.call_column(order[k], col_warn[order[k]], k)
	return tele + mv.beat * float(n - 1)


## O sol precisa de sombra: garante duas colunas de pé até o fim do aviso.
func _need_columns(tele: float) -> void:
	var order := _free_columns()
	var have := 0
	for i in columns.size():
		if col_left[i] > 0.0:
			col_left[i] = maxf(col_left[i], tele + 1.0)
			have += 1
	for k in mini(maxi(0, 2 - have), order.size()):
		col_warn[order[k]] = tele * 0.35
		moves.call_column(order[k], col_warn[order[k]], k + 1)


func _rise(i: int) -> void:
	col_left[i] = _col_life
	if sun_t > 0.0:
		col_left[i] = maxf(_col_life, sun_t + 1.0)
	if col_box[i].grow(PLAYER_R + 8.0).has_point(_player.global_position):
		_hit(maxf(_col_hit, _col_dmg))
	arena.warn_group(columns[i], 0.0)
	arena.set_group(columns[i], true)
	arena.rise_group(columns[i], 1.0)
	Sfx.at(Sfx.LAND, col_box[i].get_center())
	Cam.kick_in(get_tree(), 1.0)
	Parts.burst(get_tree(), Parts.EMBER, col_box[i].get_center(), 14, 190.0, -PI * 0.5, 1.6, FIRE, 4.0, 0.7)


func _drop(i: int) -> void:
	col_warn[i] = 0.0
	arena.warn_group(columns[i], 0.0)
	if col_left[i] > 0.0:
		arena.set_group(columns[i], false)
	col_left[i] = 0.0


## Coluna que faz sombra em `p`: o sol está no centro, e a sombra corre para fora (−1: nenhuma).
func shelter_of(p: Vector2) -> int:
	for i in columns.size():
		if col_left[i] <= 0.0:
			continue
		var c := col_box[i].get_center()
		var out := (c - arena.center).normalized()
		var to := p - c
		var along := to.dot(out)
		if along > 0.0 and along < 32.0 + _shadow_len and absf(to.cross(out)) < _shadow_w * 0.5:
			return i
	return -1


# ---------------------------------------------------------------- tique

func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return
	if _body == null or not is_instance_valid(_body):
		_body = get_tree().get_first_node_in_group("gym_member") as Node2D
	if _body != null and _brain == null:
		_brain = _body.get_node_or_null("Gym") as GymMon
		_body.set("on_lethal", _fall_to_ember)
	var p := _player.global_position
	for j in side * side:
		if warn[j] > 0.0:
			warn[j] -= delta
			if warn[j] <= 0.0:
				fire[j] = _burn_s
		elif fire[j] > 0.0:
			fire[j] -= delta
			if fire[j] <= 0.0:
				ash[j] = _ash_s
		elif ash[j] > 0.0 and inferno_t <= 0.0: # no aviso do Incêndio a cinza não some
			ash[j] -= delta
	if burning(p):
		_hit(_fire_dmg)
	if _brain != null and is_instance_valid(_brain) and _brain._dash_phase == 2:
		ignite(cell_of(_body.global_position), _raze_warn)
	for i in columns.size():
		if col_warn[i] > 0.0:
			col_warn[i] -= delta
			arena.warn_group(columns[i], clampf(1.0 - col_warn[i], 0.05, 1.0))
			if col_warn[i] <= 0.0:
				_rise(i)
		elif col_left[i] > 0.0:
			col_left[i] -= delta
			if col_left[i] <= 0.0:
				arena.set_group(columns[i], false)
			elif col_box[i].grow(PLAYER_R + _col_pad).has_point(p) and sun_t <= 0.0:
				_hit(_col_dmg)
	_gale_tick(delta)
	if inferno_t > 0.0:
		inferno_t -= delta
		if inferno_t <= 0.0:
			_inferno(p)
	if sun_t > 0.0:
		sun_t -= delta
		if sun_t <= 0.0:
			_sun(p)
	if ember > 0.0:
		_ember_tick(delta)
	moves.step(delta)


func _gale_tick(delta: float) -> void:
	if gale_warn > 0.0:
		gale_warn -= delta
		return
	if gale_t <= 0.0:
		return
	gale_t -= delta
	if bool(_player.get("down")):
		return
	if _map == null:
		_map = get_tree().get_first_node_in_group("clearing_map")
	var from := _player.global_position
	var to := from + gale_dir * _gale_push * delta
	if _map != null:
		to = _map.call("push_out", to, PLAYER_R)
	pushed_px += to.distance_to(from)
	_player.global_position = to


func _inferno(p: Vector2) -> void:
	infernos += 1
	if ashen(p):
		sheltered += 1
	else:
		_hit(_inferno_dmg)
	# O incêndio leva a cinza que abrigou, e a volta dela; o resto da arena não vira cinza (ficaria tudo seguro).
	for j in side * side:
		if ash[j] > 0.0 and cell_at(j).distance_to(p) < CELL * 2.5:
			ash[j] = 0.0
	Cam.kick_in(get_tree(), 3.0)
	Sfx.ui(Sfx.BREAK)


func _sun(p: Vector2) -> void:
	suns += 1
	var i := shelter_of(p)
	if i >= 0:
		sheltered += 1
		_drop(i) # a coluna que abrigou racha
	else:
		_hit(_sun_dmg)
	Cam.kick_in(get_tree(), 4.0)
	Sfx.ui(Sfx.BREAK)


func _hit(dmg: float) -> void:
	player_hits += 1
	_player.call("hurt", dmg, "Moltres", Stats.SPECIAL, _type, -1, Balance.boss_true_frac)


# ---------------------------------------------------------------- renascimento

## Chamado pelo WildEnemy quando a vida zera. true: não morreu, virou brasa (só na primeira vez).
func _fall_to_ember() -> bool:
	if reborn or not _on:
		return false
	reborn = true
	ember = _ember_s
	_body.set("hp", float(_body.get("max_hp")) * _reborn_k)
	_speed0 = float(_body.get("speed"))
	_body.set("speed", 0.0)
	_brain.halt()
	_brain.set_physics_process(false)
	inferno_t = 0.0
	sun_t = 0.0
	gale_t = 0.0
	gale_warn = 0.0
	warn.fill(0.0)
	moves.clear()
	var run := get_tree().get_first_node_in_group("run")
	if run != null:
		run.call("announce", "O Moltres virou brasa! Apague antes que renasça", 3.2, "boss")
	Sfx.ui(Sfx.BOSS_DOWN)
	Cam.kick_in(get_tree(), 3.0)
	return true


func _ember_tick(delta: float) -> void:
	if _body == null or not is_instance_valid(_body):
		ember = 0.0
		return
	_body.set("hold_t", 0.2)
	ember -= delta
	if ember > 0.0:
		return
	_body.set("speed", _speed0)
	_body.set("hold_t", 0.0)
	_brain.set_physics_process(true)
	_brain.fury_now()
	var run := get_tree().get_first_node_in_group("run")
	if run != null:
		run.call("announce", "O Moltres renasceu das cinzas!", 2.6, "boss")
	Parts.burst(get_tree(), Parts.EMBER, _body.global_position, 26, 280.0, -PI * 0.5, TAU, FIRE, 5.0, 0.9)
	Sfx.ui(Sfx.LEGEND)
	Cam.kick_in(get_tree(), 3.0)

