extends Node

## Mecânica da arena do Articuno, final das Ilhas Espuma (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.3; números
## em data/legend_finales.json `arenas.frost`). Regra: o gelo dele cria e fecha caminhos, e só a água aberta abriga.
## A arena é uma grade de células de 64 px: chão, gelo (escorrega) e poça (água; congela e degela). Golpes `cast: "arena"`:
## - frost-gale: rajada em faixa rumo ao jogador; o que ela cobre vira gelo por `life` s e as poças dela fecham. Muralha no
##   caminho segura a rajada (abriga quem está atrás) e quebra;
## - glacier: sobem `n` muralhas (grupos A..), por `life` s; o Articuno que bate numa delas cai (Exposto);
## - whiteout: nevasca branca até o fim da luta; só se vê perto do jogador e do Articuno;
## - absolute-zero: congela a arena toda; escapa quem está a até `width` px de água aberta. Ela congela em seguida, e
##   sempre resta outra aberta.
## Cada canal represado no mapa tira uma zona de gelo daqui (`zone_on`).
## O chão, as poças, o gelo, as muralhas, a neve e as pegadas são do FrostArenaArt (`art`; S3f), que só lê o estado daqui.
## O desenho dos GOLPES daqui (rajada, junta das muralhas, nevasca, Zero Absoluto) é do FrostMovesArt (`moves`; S3g), que
## também só lê. A entrada (intro_frost.gd) usa `show_gale`, `show_freeze`, `show_zero` e `ice_copy`/`ice_paste`, com a árvore
## parada: nada fere e o estado volta ao que era.

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const CELL := 64.0
const PLAYER_R := 12.0
const FOREVER := 1.0e9


## Luz da nevasca presa ao Articuno.
class Lamp extends Node2D:
	var light_r := 110.0
	var light_tone := 1.0


var arena: GymArena
var side := 0 ## células por lado
var origin := Vector2.ZERO
var pool := PackedByteArray() ## 1: célula de poça
var ice := PackedFloat32Array() ## s de gelo que faltam (na poça: congelada)
var pool_at := PackedVector2Array() ## centro de cada poça
var pool_r := PackedFloat32Array()
var walls: Array[String] = []
var wall_left := PackedFloat32Array() ## > 0: de pé
var wall_warn := PackedFloat32Array()
var wall_box: Array[Rect2] = []
var white := false
var art: FrostArenaArt
var moves: FrostMovesArt ## desenho dos golpes
var zone_on := PackedByteArray([0, 0, 0]) ## 1: o canal N corre até aqui e a zona dele é gelo
var zone_cell := PackedByteArray() ## zona + 1 de cada célula (0: fora das zonas); a entrada mostra a água antes do gelo
## Checks.
var gales := 0
var knocks := 0
var zeros := 0
var sheltered := 0
var player_hits := 0

var _slip_s := 0.35
var _knock_s := 3.0
var _knock_pad := 18.0
var _thaw_s := 26.0
var _wade_k := 0.6
var _white_dark := 0.8
var _white_light := 230.0
var _type := -1
var _body: Node2D
var _player: Node2D
var _on := true
var _lamp: Lamp
var _gale_t := 0.0
var _gale_from := Vector2.ZERO
var _gale_dir := Vector2.RIGHT
var _gale_len := 0.0
var _gale_w := 0.0
var _gale_life := 0.0
var _gale_dmg := 0.0
var _gale_wall := -1
var _wall_life := 20.0
var _zero_t := 0.0
var _zero_reach := 80.0
var _zero_dmg := 0.0
var _white_t := 0.0


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_slip_s = float(cfg["slip_s"])
	_knock_s = float(cfg["knock_s"])
	_knock_pad = float(cfg["knock_pad"])
	_thaw_s = float(cfg["thaw_s"])
	_wade_k = float(cfg["wade_k"])
	_white_dark = float(cfg["white_dark"])
	_white_light = float(cfg["white_light_r"])
	_type = (get_node("/root/Journal").get("types") as Array).find("ice")
	side = ceili(a.radius / CELL) * 2
	origin = a.center - Vector2.ONE * float(side) * 0.5 * CELL
	pool.resize(side * side)
	ice.resize(side * side)
	zone_cell.resize(side * side)
	for p: Array in cfg["pools"]:
		pool_at.append(a.center + Vector2(float(p[0]), float(p[1])) * 32.0)
		pool_r.append(float(p[2]) * 32.0)
	var tide := get_tree().get_first_node_in_group("seafoam_tide")
	var zones: Array = cfg["ice_zones"]
	for k in mini(3, zones.size()):
		zone_on[k] = 0 if tide != null and bool(tide.call("dammed", k)) else 1
	for j in side * side:
		var c := cell_at(j)
		for k in pool_at.size():
			if c.distance_squared_to(pool_at[k]) < pool_r[k] * pool_r[k]:
				pool[j] = 1
		for k in zones.size():
			if tide != null and bool(tide.call("dammed", k)):
				continue
			var z: Array = zones[k]
			if pool[j] == 0 and c.distance_to(a.center + Vector2(float(z[0]), float(z[1])) * 32.0) < float(z[2]) * 32.0:
				ice[j] = FOREVER
				zone_cell[j] = k + 1
	var defs: Dictionary = cfg["walls"]
	for letter: String in defs:
		walls.append(letter)
		var w: Array = defs[letter]
		wall_box.append(Rect2(a.center - Vector2(16, 16) + Vector2(float(w[0]), float(w[1])) * 32.0, Vector2(float(w[2]), float(w[3])) * 32.0))
	wall_left.resize(walls.size())
	wall_warn.resize(walls.size())
	_lamp = Lamp.new()
	a.add_child(_lamp)
	art = FrostArenaArt.new()
	a.add_child(art)
	art.setup(self, a)
	a.own_warn = true # a junta que avisa é do FrostMovesArt
	moves = FrostMovesArt.new()
	a.add_child(moves)
	moves.setup(self, a)


func cell_at(j: int) -> Vector2:
	return origin + Vector2(float(j % side) + 0.5, float(j / side) + 0.5) * CELL


func cell_of(p: Vector2) -> int:
	var x := floori((p.x - origin.x) / CELL)
	var y := floori((p.y - origin.y) / CELL)
	return y * side + x if x >= 0 and y >= 0 and x < side and y < side else -1


func icy(p: Vector2) -> bool:
	var j := cell_of(p)
	return j >= 0 and ice[j] > 0.0


func wet(p: Vector2) -> bool:
	var j := cell_of(p)
	return j >= 0 and pool[j] == 1 and ice[j] <= 0.0


## Poça `k` com água aberta?
func pool_open(k: int) -> bool:
	return not icy(pool_at[k])


func open_pools() -> int:
	var n := 0
	for k in pool_at.size():
		if pool_open(k):
			n += 1
	return n


## Congela (`secs` > 0) ou abre a poça `k`.
func freeze_pool(k: int, secs: float) -> void:
	for j in side * side:
		if pool[j] == 1 and cell_at(j).distance_squared_to(pool_at[k]) < pool_r[k] * pool_r[k]:
			ice[j] = secs


## Poça aberta que abriga `p` (−1: nenhuma).
func shelter_of(p: Vector2) -> int:
	for k in pool_at.size():
		var lim := pool_r[k] + _zero_reach
		if pool_open(k) and p.distance_squared_to(pool_at[k]) < lim * lim:
			return k
	return -1


func set_rage(_on_now: bool) -> void:
	pass


func busy() -> bool:
	return _zero_t > 0.0


func stop() -> void:
	_on = false
	_gale_t = 0.0
	_zero_t = 0.0
	_white_t = 0.0
	moves.clear()
	for i in walls.size():
		_drop(i, false)
	_whiteout(false)


# ---------------------------------------------------------------- golpes do kit

func cast_move(mv: Gyms.Move, body: Node2D, tele: float, dmg: float, _ty: int) -> float:
	_body = body
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return -1.0
	match mv.id:
		"frost-gale":
			_gale_t = tele
			moves.gale_tele = tele
			_gale_from = body.global_position
			_gale_dir = (_player.global_position - _gale_from).normalized()
			if _gale_dir == Vector2.ZERO:
				_gale_dir = Vector2.DOWN
			_gale_w = mv.width
			_gale_life = mv.life
			_gale_dmg = dmg
			_gale_len = mv.len
			_gale_wall = _wall_on(_gale_from, _gale_dir, mv.len)
			Sfx.at(Sfx.shot_id("beam", "ice"), _gale_from)
			return tele + mv.act
		"glacier":
			return _raise(mv, tele)
		"whiteout":
			_white_t = tele
			moves.white_tele = tele
			Sfx.ui(Sfx.BREAK)
			return tele
		"absolute-zero":
			_zero_t = tele
			moves.zero_tele = tele
			_zero_reach = mv.width
			_zero_dmg = dmg
			if open_pools() == 0:
				freeze_pool(_far_pool(_player.global_position, -1), 0.0)
			Sfx.ui(Sfx.BOSS)
			return tele + mv.act
	push_error("arena_frost: golpe desconhecido %s" % mv.id)
	return -1.0


# ---------------------------------------------------------------- entrada (árvore parada; nada fere)

## Faixa da rajada em aviso, com o desenho de golpes daqui (`warn` s que faltam; 0 apaga). `wall` >= 0: para nela.
func show_gale(from: Vector2, dir: Vector2, reach: float, width: float, warn: float) -> void:
	_gale_from = from
	_gale_dir = dir
	_gale_len = reach
	_gale_w = width
	if _gale_t <= 0.0 and warn > 0.0:
		moves.gale_tele = warn
	_gale_t = warn
	moves.stage(true)


## O gelo que a faixa mostrada deixa (sem dano, sem fechar poça).
func show_freeze(secs: float) -> void:
	for j in side * side:
		if pool[j] == 0 and in_gale(cell_at(j), 12.0):
			ice[j] = maxf(ice[j], secs)
	moves.gust()


## Zero Absoluto em aviso (0 apaga): o abrigo de cada poça aberta e a geada em volta.
func show_zero(warn: float, reach: float) -> void:
	if _zero_t <= 0.0 and warn > 0.0:
		moves.zero_tele = warn
	_zero_t = warn
	_zero_reach = reach


func ice_copy() -> PackedFloat32Array:
	return ice.duplicate()


func ice_paste(saved: PackedFloat32Array) -> void:
	ice = saved.duplicate()
	moves.stage(false)


## Primeira muralha de pé no caminho; encurta a faixa até ela. −1: nenhuma.
func _wall_on(from: Vector2, dir: Vector2, reach: float) -> int:
	var d := 24.0
	while d < reach:
		var p := from + dir * d
		for i in walls.size():
			if wall_left[i] > 0.0 and wall_box[i].has_point(p):
				_gale_len = d
				return i
		d += 16.0
	return -1


func in_gale(p: Vector2, pad: float) -> bool:
	var to := p - _gale_from
	var along := to.dot(_gale_dir)
	return along > -pad and along < _gale_len + pad and absf(to.cross(_gale_dir)) < _gale_w * 0.5 + pad


func _gale() -> void:
	gales += 1
	moves.gust()
	# As poças primeiro: a tocada fecha inteira, a outra (ou a última aberta no Zero Absoluto) fica toda água.
	for k in pool_at.size():
		if pool_open(k) and in_gale(pool_at[k], pool_r[k] * 0.5) and not (busy() and open_pools() <= 1):
			freeze_pool(k, _thaw_s)
	for j in side * side:
		if (pool[j] == 0 or ice[j] > 0.0) and in_gale(cell_at(j), 12.0):
			ice[j] = maxf(ice[j], _gale_life)
	if in_gale(_player.global_position, PLAYER_R):
		_hit(_gale_dmg)
	if _gale_wall >= 0 and wall_left[_gale_wall] > 0.0:
		_drop(_gale_wall, true)
	Cam.kick_in(get_tree(), 1.0)


## Sobem as `n` muralhas mais longe do corpo do jogador que ainda não estão de pé.
func _raise(mv: Gyms.Move, tele: float) -> float:
	var p := _player.global_position
	var order: Array[int] = []
	for i in walls.size():
		if wall_left[i] <= 0.0 and not wall_box[i].grow(40.0).has_point(p) and not wall_box[i].grow(60.0).has_point(_body.global_position):
			order.append(i)
	if order.is_empty():
		return -1.0
	order.sort_custom(func(a: int, b: int) -> bool:
		return wall_box[a].get_center().distance_squared_to(p) < wall_box[b].get_center().distance_squared_to(p))
	_wall_life = mv.life
	moves.wall_tele = tele
	for k in mini(mv.n, order.size()):
		wall_warn[order[k]] = tele
		arena.warn_group(walls[order[k]], 1.0)
	return tele


func _drop(i: int, broken: bool) -> void:
	wall_warn[i] = 0.0
	arena.warn_group(walls[i], 0.0)
	if wall_left[i] <= 0.0:
		return
	wall_left[i] = 0.0
	arena.set_group(walls[i], false)
	if broken:
		Parts.burst(get_tree(), Parts.DEBRIS, wall_box[i].get_center(), 18, 240.0, -PI * 0.5, TAU, Color("bfeeff"), 4.0, 0.8)
		Sfx.at(Sfx.BREAK, wall_box[i].get_center())


## O corpo do Articuno bateu numa muralha? Ela quebra e ele cai: devolve os s de Exposto (0 = não).
func strike_pillar(at: Vector2, r: float, _landed: bool) -> float:
	for i in walls.size():
		if wall_left[i] <= 0.0:
			continue
		var q := at.clamp(wall_box[i].position, wall_box[i].end)
		if q.distance_to(at) > r + _knock_pad:
			continue
		knocks += 1
		moves.knock(q)
		_drop(i, true)
		return _knock_s
	return 0.0


## Quanto o corpo corre de `from` até bater numa muralha de pé (a conta de `strike_pillar`); 0 = nada no caminho.
func lane_stop(from: Vector2, dir: Vector2, reach: float, r: float) -> float:
	var d := 8.0
	while d < reach:
		var p := from + dir * d
		for i in walls.size():
			if wall_left[i] > 0.0 and p.distance_to(p.clamp(wall_box[i].position, wall_box[i].end)) <= r + _knock_pad:
				return d
		d += 8.0
	return 0.0


# ---------------------------------------------------------------- tique

func _physics_process(delta: float) -> void:
	if moves != null:
		moves.step(delta)
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return
	for j in ice.size():
		if ice[j] > 0.0 and ice[j] < FOREVER * 0.5:
			ice[j] -= delta
	_feet()
	for i in walls.size():
		if wall_warn[i] > 0.0:
			wall_warn[i] -= delta
			if wall_warn[i] <= 0.0:
				arena.warn_group(walls[i], 0.0)
				wall_left[i] = _wall_life
				arena.set_group(walls[i], true)
				arena.rise_group(walls[i], 1.0)
				Sfx.at(Sfx.LAND, wall_box[i].get_center())
		elif wall_left[i] > 0.0:
			if wall_left[i] - delta <= 0.0:
				_drop(i, false)
			else:
				wall_left[i] -= delta
	if _gale_t > 0.0:
		_gale_t -= delta
		if _gale_t <= 0.0:
			_gale()
	if _zero_t > 0.0:
		_zero_t -= delta
		if _zero_t <= 0.0:
			_zero(_player.global_position)
	if _white_t > 0.0:
		_white_t -= delta
		if _white_t <= 0.0:
			_whiteout(true)
	if _body != null and is_instance_valid(_body):
		_lamp.global_position = _body.global_position - Vector2(0, 24)


## Chão sob o jogador: gelo escorrega, água atrasa. No ar não sente.
func _feet() -> void:
	var types := _player.call("types_now") as Array
	if MapFx.is_airborne(int(_player.get("species")), types):
		return
	var p := _player.global_position
	if icy(p):
		if not types.has("ice"):
			_player.call("ground_slip", _slip_s)
	elif wet(p) and not types.has("water"):
		_player.call("wade", _wade_k, 0.1)


func _zero(p: Vector2) -> void:
	zeros += 1
	moves.zero_hit()
	var safe := shelter_of(p)
	if safe >= 0:
		sheltered += 1
		if open_pools() <= 1:
			freeze_pool(_far_pool(p, safe), 0.0)
		freeze_pool(safe, _thaw_s)
	else:
		_hit(_zero_dmg)
	Cam.kick_in(get_tree(), 3.0)
	Sfx.ui(Sfx.BREAK)


func _far_pool(p: Vector2, but: int) -> int:
	var best := 0
	var best_d := -1.0
	for k in pool_at.size():
		var d := p.distance_squared_to(pool_at[k])
		if k != but and d > best_d:
			best_d = d
			best = k
	return best


func _hit(dmg: float) -> void:
	player_hits += 1
	_player.call("hurt", dmg, "Articuno", Stats.SPECIAL, _type, -1, Balance.boss_true_frac)


func _whiteout(on: bool) -> void:
	if on != white:
		moves.storm(on)
	white = on
	var air := get_tree().get_first_node_in_group("atmosphere") if is_inside_tree() else null
	if air != null:
		air.set("dark_goal", _white_dark if on else -1.0)
		air.set("player_light", _white_light if on else 0.0)
		air.call("dark_tint", FrostArenaArt.FOG if on else Color(0, 0, 0, 0))
	if on and not _lamp.is_in_group("site_light"):
		_lamp.add_to_group("site_light")
	elif not on and _lamp != null and _lamp.is_in_group("site_light"):
		_lamp.remove_from_group("site_light")


func _exit_tree() -> void:
	if get_tree() != null and white:
		_whiteout(false)

