class_name BurnedArenaArt
extends Node2D

## O lugar da última luta da Torre Queimada: o Topo sem Teto (plano docs/plans/2026-12-24-johto.md, "J6 (entrada e arena)").
## Filho da GymArena, criado pela mecânica (arena_burned.gd), que segue dona das regras; o BurnedMoves segue dono dos golpes.
## Daqui sai tudo o que é lugar, e cada besta tem o seu:
## - as rampas e o estado do piso (shaders/burned_floor.gdshader; o disco pintado em índices por tools/paint_burned_arena.py):
##   Raikou, madeira molhada e as cicatrizes do raio; Entei, carvão seco e brasa nas juntas; Suicune, luar e poças que são espelho;
## - o ar (um `_draw`, z 5): a chuva que cai (Raikou), a cinza e as fagulhas que sobem (Entei) e a chuva parada no ar (Suicune);
## - os tocos das colunas de fora, em volta do disco, de pé no telhado de baixo (sprites no mundo, na ordem de profundidade;
##   sem colisão: ficam além de onde o corpo chega);
## - o relâmpago do Raikou: um raio desenhado fora do disco e a beira clareando só na cunha dele, em três degraus de 0,12 s,
##   com o trovão meio segundo depois. Nunca a tela inteira;
## - a fase final (`set_rage`, em degraus): as cicatrizes acendem e a chuva engrossa; a brasa toma as juntas e o telhado de
##   baixo; as poças congelam e as gotas viram cristais; e a coroa de cada besta no alto das vigas de pé.
## A entrada (intro_burned.gd) começa na chuva (`stage`) e leva `drops`, `fall`, `ash` e os uniforms até o estado da besta;
## `settle` cai nele de uma vez (pulo). Nada aqui tem colisão nem lê entrada. Anima em passos.

const RIM := preload("res://assets/arena/burned/rim.png")
const FLOOR := preload("res://assets/arena/burned/floor.png")
const DETAIL := preload("res://assets/arena/burned/detail.png")
const MOVES := preload("res://assets/arena/burned/moves.png")
const THUNDER := preload("res://assets/audio/zapdos/thunder_far.wav")
const POST_CELL := Vector2(40, 96)
const POST_FOOT := Vector2(20, 84)
const POST_TOP: Array[float] = [150.0, 104.0, 46.0, 70.0] ## px de mundo do pé ao alto de cada toco
const CAP_CELL := Vector2(16, 24)
const POSTS := 22
const POST_R := 808.0
const BEAM_TOP := 184.0 ## px de mundo do pé da viga de pé ao alto dela
const DROPS := 120
const FLAKES := 56
const BOX := Vector2(1408, 832) ## caixa das gotas, em volta da câmera
const RAIN_V := Vector2(-170, 880)
const STEPS := 12.0
const FURY_S := 1.6
const WOOD: Array = [
	["161a26", "232a3a", "333d50", "465368", "5d6c80", "7c8b9a"],
	["1c1614", "2c2220", "40322c", "58463c", "73604f", "93806a"],
	["18222c", "263643", "374c5b", "4d6675", "688391", "8aa3ac"]]
const JOIST: Array = [
	["0c0e16", "151925", "202737", "2e3749", "3f4b5e", "566376"],
	["120d0c", "1e1614", "2c211d", "3d2f28", "524137", "6c5848"],
	["0e161e", "17232d", "22333f", "314753", "445d6a", "5b7783"]]
const STONE: Array = [
	["1a1d2a", "2b3142", "414a5c", "5c6677", "7d8793", "a3acb0"],
	["211a19", "352a27", "4d3f39", "685850", "87776b", "a8998a"],
	["1b2530", "2d3c4a", "445866", "607785", "829aa4", "a9bec2"]]
const ASH: Array = [
	["2c303c", "414756", "5a606e", "767c86", "9a9ea2", "b9bbb8"],
	["4a4441", "68605b", "8a827a", "aba398", "c9c2b4", "e2dccd"],
	["42505a", "5f707a", "80939b", "a4b5ba", "c4d2d3", "e3ecea"]]
const HOT: Array = [
	["7a5a10", "c79a22", "ffe25a", "fff7c8"],
	["6b2414", "a83a18", "e0702a", "ffb04a"],
	["2f6f8f", "5fb0cf", "b4e4ee", "f2fbfc"]]
const WATER: Array = [
	["0f1626", "263c5e", "5d7896", "9fb8cc"],
	["14161c", "262a33", "5a5f68", "8a8f95"],
	["0e1a30", "1d4a5c", "a6d4e2", "f0fbff"]]
const ROOF: Array = [
	["0b0f1a", "131b2a", "1e2b3e", "2d3f55", "425a70"],
	["0f0c0e", "1b1517", "2a2022", "3d2f2f", "554340"],
	["0b121c", "13212e", "1d3444", "2b4a5c", "416a7c"]]
const NIGHT: Array = [
	["080a12", "0d111c", "151b2a"],
	["0a0809", "120d0e", "1c1414"],
	["070b14", "0b1320", "101d2e"]]
const RAIN := Color(0.56, 0.66, 0.76, 0.62)
const DROP := Color("a6d4e2")
const GLINT := Color("f0fbff")
const FLAKE := Color("9a938a")
const EMBER: Array[Color] = [Color("c2401a"), Color("ed7324"), Color("ffb347")]

var kind := 0
var staged := false ## a entrada manda no ar e nos uniforms
var drops := 1.0 ## quanta gota no ar (0 a 1,6)
var fall := 1.0 ## quanto ela cai (0: parada no ar)
var ash := 0.0 ## cinza e fagulha que sobem
var bolts := 0 ## relâmpagos da luta (checks)
var fury := 0.0

var _arena: GymArena
var _mech: Node
var _mat: ShaderMaterial
var _air: Node2D
var _ground: Node2D
var _posts: Array[Sprite2D] = []
var _post_kind := PackedByteArray()
var _seed := PackedVector2Array()
var _drift := Vector2.ZERO
var _rise := 0.0
var _clock := 0.0
var _beat := -1
var _fury_goal := 0.0
var _fury_sent := -1.0
var _rng := RandomNumberGenerator.new()
var _bolt_in := 7.0
var _bolt_t := -1.0
var _bolt_at := Vector2.ZERO
var _bolt_a := 0.0
var _thunder_in := -1.0
var _sound: AudioStreamPlayer


func setup(mech: Node, arena: GymArena) -> void:
	_mech = mech
	_arena = arena
	kind = int(mech.get("kind"))
	name = "BurnedArenaArt"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 2706 + kind
	_mat = arena.floor_material()
	_mat.set_shader_parameter("floor_tex", FLOOR)
	_mat.set_shader_parameter("detail_tex", DETAIL)
	_mat.set_shader_parameter("kind", kind)
	for pair: Array in [["wood", WOOD], ["joist", JOIST], ["stone", STONE], ["ash", ASH], ["hot", HOT], ["water", WATER], ["roof", ROOF], ["night", NIGHT]]:
		_mat.set_shader_parameter(str(pair[0]), _ramp((pair[1] as Array)[kind]))
	_ground = Node2D.new()
	_ground.name = "Ground"
	_ground.z_as_relative = false
	_ground.z_index = -3 # em cima do piso (que vem antes na árvore), embaixo dos avisos
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	_air = Node2D.new()
	_air.name = "Air"
	_air.z_as_relative = false
	_air.z_index = 5
	_air.draw.connect(_draw_air)
	add_child(_air)
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"Sfx"
	_sound.stream = THUNDER
	_sound.volume_db = -11.0
	add_child(_sound)
	for i in DROPS:
		_seed.append(Vector2(_rng.randf() * BOX.x, _rng.randf() * BOX.y))
	for i in POSTS:
		var a := TAU * (float(i) + 0.5 + (_rng.randf() - 0.5) * 0.5) / float(POSTS)
		var d := Vector2.from_angle(a)
		# Ao norte, as colunas altas contra a noite; ao sul, só tocos, que não escondem quem luta na beira.
		var k := (0 if i % 3 != 1 else 1) if d.y < -0.25 else ((1 if i % 2 == 0 else 3) if d.y < 0.3 else (2 if i % 3 != 0 else 3))
		var s := Sprite2D.new()
		s.name = "BurnedRim%d" % i
		s.texture = RIM
		s.region_enabled = true
		s.region_rect = Rect2(Vector2(k * POST_CELL.x, 0), POST_CELL)
		s.centered = false
		s.offset = -POST_FOOT
		s.scale = Vector2(2, 2)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = ((arena.center + d * (POST_R + _rng.randf() * 22.0)) * 0.5).round() * 2.0
		_posts.append(s)
		_post_kind.append(k)
	settle()
	_dress.call_deferred()


func _dress() -> void:
	var world := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	for s in _posts:
		if world != null and s.get_parent() == null:
			world.add_child(s)


func _exit_tree() -> void:
	for s in _posts:
		if is_instance_valid(s):
			s.queue_free()


static func _ramp(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for hex: String in list:
		var c := Color(hex)
		out.append(Vector3(c.r, c.g, c.b))
	return out


func param(key: String, value: Variant) -> void:
	_mat.set_shader_parameter(key, value)


## O estado de antes da entrada: a chuva da torre, o piso ainda sem a marca da besta.
func stage() -> void:
	staged = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	drops = 1.0
	fall = 1.0
	ash = 0.0
	param("fx", 0.0)
	param("fx_r", 0.0)
	param("glow", 0.0)
	param("still", 0.0)
	param("flash", 0.0)


## O estado da luta, de uma vez (fim da entrada, pulo, ou arena sem entrada).
func settle() -> void:
	staged = false
	process_mode = Node.PROCESS_MODE_INHERIT
	drops = [1.0, 0.0, 0.85][kind]
	fall = [1.0, 1.0, 0.0][kind]
	ash = [0.0, 1.0, 0.0][kind]
	param("fx", 1.0)
	param("fx_at", _arena.center)
	param("fx_r", 4000.0)
	param("glow", 0.0)
	param("still", 1.0 if kind == 2 else 0.0)
	param("flash", 0.0)
	_bolt_t = -1.0
	_bolt_in = 7.0


## Empurra as gotas do ar (o vento norte da entrada do Suicune).
func nudge(by: Vector2) -> void:
	_drift += by


func set_rage(on: bool) -> void:
	_fury_goal = 1.0 if on else 0.0


## Um relâmpago no rumo `a` (rad), fora do disco. A entrada também usa.
func strike(a: float, thunder := true) -> void:
	_bolt_a = a
	_bolt_at = _arena.center + Vector2.from_angle(a) * (_arena.radius + 96.0)
	_bolt_t = 0.36
	bolts += 1
	param("flash_a", a)
	_thunder_in = 0.5 if thunder else -1.0


func _process(delta: float) -> void:
	_clock += delta
	_drift += RAIN_V * fall * delta * (1.25 if kind == 0 and fury > 0.5 else 1.0)
	if kind == 2 and not staged:
		_drift += Vector2(34, 18) * fury * delta # os cristais vão com o vento norte
	_rise += delta
	fury = move_toward(fury, _fury_goal, delta / FURY_S)
	var sent := floorf(fury * 6.0) / 6.0
	if sent != _fury_sent:
		_fury_sent = sent
		param("fury", sent)
	if _bolt_t >= 0.0:
		_bolt_t -= delta
		param("flash", 1.0 if _bolt_t > 0.24 else (0.6 if _bolt_t > 0.12 else (0.3 if _bolt_t > 0.0 else 0.0)))
	if _thunder_in >= 0.0:
		_thunder_in -= delta
		if _thunder_in < 0.0:
			_sound.pitch_scale = 0.85 + _rng.randf() * 0.3
			_sound.play()
	if kind == 0 and not staged and bool(_mech.call("playing")):
		_bolt_in -= delta
		if _bolt_in <= 0.0:
			_bolt_in = _rng.randf_range(5.0, 8.0) if fury > 0.5 else _rng.randf_range(9.0, 15.0)
			var off := _eye() - _arena.center
			strike((off.angle() if off.length() > 220.0 else _rng.randf() * TAU) + _rng.randf_range(-0.5, 0.5))
	var beat := int(_clock * STEPS)
	if beat != _beat or fall > 0.0:
		_beat = beat
		_air.queue_redraw()
		_ground.queue_redraw()
		_see_through()


func _eye() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	return cam.get_screen_center_position() if cam != null else _arena.center


## Quem luta na beira sul aparece através do toco que estiver na frente.
func _see_through() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for i in _posts.size():
		var s := _posts[i]
		var behind := false
		if player != null and s.position.y > _arena.center.y:
			var off := player.global_position - s.position
			behind = absf(off.x) < 30.0 and off.y < 2.0 and off.y > -POST_TOP[_post_kind[i]] - 20.0
		s.self_modulate.a = 0.45 if behind else 1.0


# ---------------------------------------------------------------- no chão

## Os respingos da chuva que cai no disco.
func _draw_ground() -> void:
	if fall < 0.5 or drops <= 0.0:
		return
	var eye := _eye()
	var o := _ground.global_position
	var n := int(26.0 * drops)
	var step := int(_clock * STEPS)
	for i in n:
		var age := (step + i * 5) % 6
		if age > 2:
			continue
		var born := (step + i * 5) / 6
		var h := hash(Vector2i(i, born))
		var p := eye + Vector2(float(h % 1300) - 650.0, float((h >> 11) % 720) - 360.0)
		if p.distance_squared_to(_arena.center) > pow(_arena.radius - 30.0, 2.0):
			continue
		p = (p * 0.5).round() * 2.0 - o
		var w := 2.0 + 2.0 * float(age)
		_ground.draw_rect(Rect2(p + Vector2(-w - 2.0, -float(age) * 2.0), Vector2(2, 2)), RAIN)
		_ground.draw_rect(Rect2(p + Vector2(w, -float(age) * 2.0), Vector2(2, 2)), RAIN)
		if age == 0:
			_ground.draw_rect(Rect2(p + Vector2(-2, -4), Vector2(4, 2)), Color(RAIN, 0.9))


# ---------------------------------------------------------------- no ar

func _draw_air() -> void:
	var eye := _eye()
	var o := _air.global_position
	var corner := eye - BOX * 0.5
	var step := int(_clock * STEPS)
	var n := mini(DROPS, int(float(DROPS) * drops / 1.6 * (1.6 if kind == 0 and fury > 0.5 else 1.0)))
	var frozen := kind == 2 and not staged and fury > 0.5
	var long := 4.0 + roundf(5.0 * fall) * 2.0
	for i in n:
		var rel := (_seed[i] + _drift - corner).posmodv(BOX)
		var p := ((corner + rel) * 0.5).round() * 2.0 - o
		if fall > 0.05: # caindo: risco inclinado, em três pedaços
			var k := 0.0
			while k < long:
				_air.draw_rect(Rect2(p + Vector2(roundf(k * RAIN_V.x / RAIN_V.y * 0.5) * 2.0, k), Vector2(2, minf(4.0, long - k))), RAIN)
				k += 4.0
		elif frozen: # cristal
			_air.draw_rect(Rect2(p + Vector2(-2, 0), Vector2(6, 2)), GLINT)
			_air.draw_rect(Rect2(p + Vector2(0, -2), Vector2(2, 6)), GLINT)
		else: # parada no ar: a gota, com o brilho que troca de lugar
			_air.draw_rect(Rect2(p + Vector2(0, -2), Vector2(2, 2)), Color(DROP, 0.7))
			_air.draw_rect(Rect2(p + Vector2(-2, 0), Vector2(4, 4)), DROP)
			_air.draw_rect(Rect2(p + Vector2(-2 if (step / 6 + i) % 5 != 0 else 0, 0), Vector2(2, 2)), GLINT)
	# Cinza e fagulha que sobem do carvão.
	var m := int(float(FLAKES) * ash * (1.0 if fury > 0.5 else 0.6))
	for i in m:
		var base := _seed[i] + Vector2(roundf(sin(_rise * 1.3 + float(i)) * 3.0) * 2.0, -_rise * (26.0 + float(i % 5) * 9.0))
		var rel := (base - corner).posmodv(BOX)
		var p := ((corner + rel) * 0.5).round() * 2.0 - o
		if i % 4 == 0 or (fury > 0.5 and i % 2 == 0):
			_air.draw_rect(Rect2(p, Vector2(2, 2)), EMBER[(step / 3 + i) % 3])
		else:
			_air.draw_rect(Rect2(p, Vector2(2, 2)), FLAKE)
	# O relâmpago: três quadros do raio do Raikou, de pé fora do disco.
	if _bolt_t > 0.0:
		var f := 2 - clampi(int(_bolt_t / 0.12), 0, 2)
		var at := (_bolt_at * 0.5).round() * 2.0 - o
		_air.draw_texture_rect_region(MOVES, Rect2(at - Vector2(64, 236), Vector2(128, 256)), Rect2(f * 64, 0, 64, 128))
		_air.draw_texture_rect_region(MOVES, Rect2(at - Vector2(64, 236 + 232), Vector2(128, 236)), Rect2(((f + 1) % 3) * 64, 0, 64, 118))
	# A coroa da fase final no alto das vigas de pé e das colunas altas.
	if fury > 0.5:
		var beams := _mech.get("beams") as BurnedBeams
		var src := Rect2(Vector2(float(step / 2 % 3) * CAP_CELL.x, POST_CELL.y + float(kind) * CAP_CELL.y), CAP_CELL)
		for i in beams.size():
			if beams.state[i] == BurnedBeams.STAND:
				_air.draw_texture_rect_region(RIM, Rect2(beams.foot[i] - o + Vector2(-16, -BEAM_TOP - 44.0), CAP_CELL * 2.0), src)
		for i in _posts.size():
			if _post_kind[i] == 0:
				_air.draw_texture_rect_region(RIM, Rect2(_posts[i].position - o + Vector2(-16, -POST_TOP[0] - 40.0), CAP_CELL * 2.0), src)
