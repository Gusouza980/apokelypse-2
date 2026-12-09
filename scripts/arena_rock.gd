extends Node

## Mecânica de Pedra da arena do ginásio (Brock; plano docs/plans/2026-12-09-kanto.md, fatia K3). Carregada pela GymArena
## pelo id "rock" dos dados (data/gyms.json `arenas.rock`). Duas peças:
## - Pedregulhos em lote: arrays paralelos com capacidade fixa e swap-remove (CLAUDE.md 1.2), um _physics_process e dois
##   _draw (a sombra/aviso no chão e a pedra caindo no alto). A sombra cresce por `warn` s; a pedra cai nos últimos `fall`
##   s; no impacto fere o jogador a até `radius` px (uma vez) e deixa entulho só visual. Sorteios no Rng.elite.
## - Muros: cada grupo de letra do layout fecha e abre num ciclo (aviso no chão, sobe, fica, cai), pela GymArena.set_group;
##   a colisão é a ArenaGrid (tiles), sem física.
## Dano × `dmg_k` (dificuldade e ameaça do local). Com o ás em fúria, os pedregulhos vêm mais seguidos.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const PLAYER_R := 12.0
## Lado da imagem da pedra, em px de arte (2 px de mundo cada).
const ROCK_ART := Vector2i(22, 18)
## Altura (px de mundo) de onde a pedra começa a cair, nos últimos `fall` s.
const FALL_H := 360.0

var arena: GymArena
## Quantos pedregulhos caíram, quantos acertaram o jogador e quantos fechamentos de muro houve (checks).
var dropped := 0
var hits := 0
var closes := 0
var raging := false

var _on := true
var _player: Node2D
# Pedregulhos (vivos = os `count` primeiros).
var count := 0
var pos := PackedVector2Array()
var left := PackedFloat32Array()
var spin := PackedFloat32Array()
var _cap := 24
# Entulho (só visual).
var _rub_n := 0
var _rub_pos := PackedVector2Array()
var _rub_left := PackedFloat32Array()
var _every := 3.2
var _rage_every := 2.0
var _n := 3
var _lead := 0.45
var _spread_min := 90.0
var _warn := 1.25
var _fall := 0.42
var _radius := 46.0
var _dmg := 22.0
var _rubble_s := 1.6
var _next := 2.5
var _rock_type := -1
# Muros: um por grupo do layout que tem ciclo nos dados.
var _g_letter := PackedStringArray()
var _g_phase := PackedInt32Array() ## 0 aberto, 1 aviso, 2 de pé
var _g_left := PackedFloat32Array()
var _g_up := PackedFloat32Array() ## tempo de subida decorrido
var _g_closed := PackedFloat32Array()
var _g_open := PackedFloat32Array()
var _gate_warn := 1.2
var _rise := 0.35
var _floor: Node2D
var _sky: Node2D
var _tex: ImageTexture
var _shadow := PackedVector2Array()


func setup(a: GymArena, cfg: Dictionary, dmg_k: float) -> void:
	arena = a
	var bc: Dictionary = cfg["boulders"]
	_every = float(bc["every"])
	_rage_every = float(bc["rage_every"])
	_n = int(bc["n"])
	_lead = float(bc["lead"])
	_spread_min = float(bc["spread_min"])
	_warn = float(bc["warn"])
	_fall = float(bc["fall"])
	_radius = float(bc["radius"])
	_dmg = float(bc["dmg"]) * dmg_k
	_rubble_s = float(bc["rubble_s"])
	_cap = int(bc["max"])
	_next = _every * 0.8
	pos.resize(_cap)
	left.resize(_cap)
	spin.resize(_cap)
	_rub_pos.resize(_cap)
	_rub_left.resize(_cap)
	_gate_warn = float(cfg["warn"])
	_rise = float(cfg["rise"])
	for gd: Dictionary in cfg["gates"]:
		_g_letter.append(str(gd["group"]))
		_g_phase.append(0)
		_g_left.append(maxf(0.0, float(gd["first"]) - _gate_warn))
		_g_up.append(0.0)
		_g_closed.append(float(gd["closed"]))
		_g_open.append(float(gd["open"]))
	var journal := get_node_or_null("/root/Journal")
	if journal != null:
		_rock_type = (journal.get("types") as Array).find("rock")
	var pal: Array = (cfg.get("floor", {}) as Dictionary).get("boulder", ["#4a4135", "#6e6454", "#968a74", "#c2b69b"])
	_tex = ImageTexture.create_from_image(_paint_rock(pal))
	# Elipse da sombra (unitária), montada uma vez.
	for k in 20:
		var ang := TAU * float(k) / 20.0
		_shadow.append(Vector2(cos(ang), sin(ang) * 0.55))
	_floor = Node2D.new()
	_floor.name = "BoulderFloor"
	_floor.z_as_relative = false
	_floor.z_index = -2
	_floor.draw.connect(_draw_floor)
	arena.add_child(_floor)
	_sky = Node2D.new()
	_sky.name = "BoulderSky"
	_sky.z_as_relative = false
	_sky.z_index = 6
	_sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sky.draw.connect(_draw_sky)
	arena.add_child(_sky)


func set_rage(on: bool) -> void:
	raging = on
	_next = minf(_next, _rage_every)


func stop() -> void:
	_on = false
	count = 0
	_floor.queue_redraw()
	_sky.queue_redraw()


func _physics_process(delta: float) -> void:
	if not _on or arena == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	_gates(delta)
	_next -= delta
	if _next <= 0.0:
		_next = _rage_every if raging else _every
		_drop_wave()
	var i := count - 1
	while i >= 0:
		left[i] -= delta
		if left[i] <= 0.0:
			_land(i)
			_remove(i)
		i -= 1
	i = _rub_n - 1
	while i >= 0:
		_rub_left[i] -= delta
		if _rub_left[i] <= 0.0:
			var last := _rub_n - 1
			_rub_pos[i] = _rub_pos[last]
			_rub_left[i] = _rub_left[last]
			_rub_n = last
		i -= 1
	_floor.queue_redraw()
	_sky.queue_redraw()


## Uma leva: a primeira mira onde o jogador estará em `_lead` s, as outras caem soltas no disco.
func _drop_wave() -> void:
	var rng := Rng.elite
	for k in _n:
		var at := Vector2.ZERO
		if k == 0 and _player != null:
			var vel: Vector2 = _player.get("velocity") if "velocity" in _player else Vector2.ZERO
			at = _player.global_position + vel * _lead
			if ArenaGrid.blocks(at, 16.0):
				at = _player.global_position
		else:
			at = arena.random_floor_point(rng, 30.0)
			for _t in 4:
				if not _crowded(at):
					break
				at = arena.random_floor_point(rng, 30.0)
		drop(at)


func _crowded(at: Vector2) -> bool:
	var m2 := _spread_min * _spread_min
	for i in count:
		if pos[i].distance_squared_to(at) < m2:
			return true
	return false


## Um pedregulho em `at` (checks e leva). false sem vaga.
func drop(at: Vector2) -> bool:
	if count >= _cap:
		return false
	pos[count] = at
	left[count] = _warn
	spin[count] = Rng.elite.randf() * TAU
	count += 1
	dropped += 1
	return true


func _land(i: int) -> void:
	var at := pos[i]
	var tree := get_tree()
	Fx.spawn(tree, Fx.RK_CRATER, at, Vector2(_radius + 8.0, (_radius + 8.0) * 0.8) * 2.0, 1.0, 0.0)
	Fx.spawn(tree, Fx.RK_RING, at, Vector2(_radius + 12.0, (_radius + 12.0) * 0.8) * 2.0, 0.45)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 6), 4, 160.0, -PI * 0.5, 2.2, Color(0.57, 0.5, 0.4), 3.0, 0.55, at.y + 4.0)
	Parts.burst(tree, Parts.DUST, at, 2, 50.0, -PI * 0.5, 2.6, Color(0.83, 0.78, 0.66), 11.0, 0.55)
	Sfx.at(Sfx.LAND, at)
	if _rub_n < _cap:
		_rub_pos[_rub_n] = at
		_rub_left[_rub_n] = _rubble_s
		_rub_n += 1
	if _player == null or bool(_player.get("down")):
		return
	var near := _player.global_position.distance_squared_to(at)
	var reach := _radius + PLAYER_R
	if near < reach * reach:
		_player.call("hurt", _dmg, "Pedregulho", Stats.PHYSICAL, _rock_type)
		hits += 1
	# Tremor pela distância: forte perto, leve longe.
	Cam.kick_in(tree, 1.4 if near < 220.0 * 220.0 else 0.4)


func _remove(i: int) -> void:
	var last := count - 1
	count = last
	if i == last:
		return
	pos[i] = pos[last]
	left[i] = left[last]
	spin[i] = spin[last]


# ---------------------------------------------------------------- muros

func _gates(delta: float) -> void:
	for g in _g_letter.size():
		var letter := _g_letter[g]
		_g_left[g] -= delta
		match _g_phase[g]:
			0:
				if _g_left[g] <= 0.0:
					_g_phase[g] = 1
					_g_left[g] = _gate_warn
			1:
				arena.warn_group(letter, clampf(1.0 - _g_left[g] / _gate_warn, 0.01, 1.0))
				if _g_left[g] <= 0.0:
					arena.warn_group(letter, 0.0)
					arena.set_group(letter, true)
					closes += 1
					_g_phase[g] = 2
					_g_left[g] = _g_closed[g]
					_g_up[g] = 0.0
					_gate_dust(letter)
			2:
				if _g_up[g] < _rise:
					_g_up[g] += delta
					arena.rise_group(letter, _g_up[g] / _rise)
				if _g_left[g] <= 0.0:
					arena.set_group(letter, false)
					_gate_dust(letter)
					_g_phase[g] = 0
					_g_left[g] = maxf(0.0, _g_open[g] - _gate_warn)


func _gate_dust(letter: String) -> void:
	var tree := get_tree()
	Sfx.ui(Sfx.QUAKE)
	for b in arena.blocks:
		if not b.gate or b.letter != letter:
			continue
		var base := Vector2(b.tiles.position * 32)
		var size := Vector2(b.tiles.size * 32)
		var steps := int(maxf(size.x, size.y) / 48.0) + 1
		for k in steps:
			var u := (float(k) + 0.5) / float(steps)
			var at := base + (Vector2(size.x * u, size.y) if size.x >= size.y else Vector2(size.x * 0.5, size.y * u))
			Parts.burst(tree, Parts.DUST, at, 1, 40.0, -PI * 0.5, 2.4, Color(0.78, 0.72, 0.6), 12.0, 0.6)
			Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 4), 1, 110.0, -PI * 0.5, 2.0, Color(0.5, 0.45, 0.36), 2.0, 0.4, at.y + 3.0)
	Cam.kick_in(tree, 0.6)


## Grupo de muro de pé agora (checks).
func gate_closed(letter: String) -> bool:
	return ArenaGrid.group_closed(letter)


# ---------------------------------------------------------------- desenho

## Chão: entulho, e a sombra que cresce com um anel de aviso que fecha até o raio do impacto.
func _draw_floor() -> void:
	for i in _rub_n:
		var a := clampf(_rub_left[i] / _rubble_s, 0.0, 1.0)
		var at := _rub_pos[i]
		for k in 5:
			var off := Vector2(cos(float(k) * 2.4 + at.x), sin(float(k) * 1.7 + at.y) * 0.6) * (_radius * 0.45)
			_floor.draw_rect(Rect2((at + off).floor() - Vector2(3, 2), Vector2(6, 4)), Color(0.36, 0.31, 0.25, a))
			_floor.draw_rect(Rect2((at + off).floor() - Vector2(3, 2), Vector2(6, 2)), Color(0.62, 0.56, 0.46, a))
	for i in count:
		var u := clampf(1.0 - left[i] / _warn, 0.0, 1.0)
		var at := pos[i]
		var r := _radius * (0.35 + 0.65 * u)
		_floor.draw_set_transform(at, 0.0, Vector2(r, r))
		_floor.draw_colored_polygon(_shadow, Color(0.05, 0.03, 0.02, 0.22 + 0.4 * u))
		_floor.draw_set_transform(Vector2.ZERO)
		var ring := Color(1.0, 0.55, 0.3, 0.35 + 0.5 * u)
		_floor.draw_set_transform(at, 0.0, Vector2(1.0, 0.55))
		_floor.draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 28, ring, 3.0)
		_floor.draw_set_transform(Vector2.ZERO)


## Alto: a pedra cai nos últimos `_fall` s, girando, com um rastro de poeira.
func _draw_sky() -> void:
	if _tex == null:
		return
	var size := Vector2(ROCK_ART * 2) * 1.6
	for i in count:
		if left[i] > _fall:
			continue
		var u := 1.0 - left[i] / _fall
		var h := (1.0 - u * u) * FALL_H
		var at := pos[i] - Vector2(0, h + size.y * 0.45)
		_sky.draw_line(at - Vector2(0, 46), at - Vector2(0, 8), Color(0.85, 0.8, 0.68, 0.35), 6.0)
		_sky.draw_set_transform(at, spin[i] + u * 2.5, Vector2.ONE)
		_sky.draw_texture_rect(_tex, Rect2(-size * 0.5, size), false)
		_sky.draw_set_transform(Vector2.ZERO)


## Pedregulho em pixel art: bloco facetado com luz de cima-esquerda, racha e contorno.
func _paint_rock(pal: Array) -> Image:
	var img := Image.create(ROCK_ART.x, ROCK_ART.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cols: Array[Color] = []
	for c: Variant in pal:
		cols.append(Color(str(c)))
	var c0 := Vector2(ROCK_ART) * 0.5
	for y in ROCK_ART.y:
		for x in ROCK_ART.x:
			var n := (Vector2(x, y) + Vector2(0.5, 0.5) - c0) / (c0 - Vector2(1, 1))
			if n.length_squared() + (PmdHash.unit(x, y, 611) - 0.5) * 0.25 > 1.0:
				continue
			var lit := -n.x * 0.5 - n.y * 0.85
			var i := 3 if lit > 0.55 else (2 if lit > 0.0 else (1 if lit > -0.55 else 0))
			if x > y + 6:
				i = maxi(0, i - 1)
			img.set_pixel(x, y, cols[i])
	for k in 6:
		img.set_pixel(9 + (k & 1), 5 + k, cols[0])
	var ink := cols[0].darkened(0.55)
	var marks: Array[Vector2i] = []
	for y in ROCK_ART.y:
		for x in ROCK_ART.x:
			if img.get_pixel(x, y).a > 0.5:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < ROCK_ART.x and q.y < ROCK_ART.y and img.get_pixel(q.x, q.y).a > 0.5:
					marks.append(Vector2i(x, y))
					break
	for m in marks:
		img.set_pixel(m.x, m.y, ink)
	return img
