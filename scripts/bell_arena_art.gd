class_name BellArenaArt
extends Node2D

## O lugar da luta com o Ho-Oh: o Terraço das Sete Cores, o alto da Torre Sino (plano docs/plans/2026-12-24-johto.md, "J13 (entrada e
## arena)"). Filho da GymArena, criado pela mecânica (arena_bell.gd), que segue dona das regras; o BellMoves segue dono dos golpes.
## Daqui sai tudo o que é lugar:
## - o piso (shaders/bell_floor.gdshader): sete anéis de laje, cada um de uma cor do arco-íris em pedra tingida e fosca, em volta do
##   sol de bronze; o meio-fio, a testa de laca ao sul, o telhado de baixo e o mar de nuvens do fim da tarde;
## - os seis sinos nos estrados de laca (assets/arena/bell/plinth.png, do tamanho da colisão) e o sol de bronze do meio;
## - em volta do disco, de pé no telhado de baixo (sprites no mundo, na ordem de profundidade; além de onde o corpo chega, sem colisão;
##   quem luta atrás aparece através): balaústres com sininho de vento, as peças do mirante e, ao norte, os três Grandes Sinos da
##   torre. Os que o jogador acordou no mapa (BellSong.woken) estão dourados e respondem a cada sino tocado; os outros, parados e cinzentos;
## - longe, a noroeste, a Torre Queimada saindo das nuvens;
## - o ar (um `_draw`, z 5): folhas de bordo e de ginkgo que caem devagar, e correm quando o vento passa;
## - a fase final (`set_rage`, em sete degraus): os filetes acendem um a um do meio para fora, a cor da pedra sobe um tom, o sol de bronze
##   vira ouro, o vento não para, sobem contas de luz das sete cores, o sol se põe nas nuvens e o arco-íris passa a rodear a torre.
##   Na vitória ela recua.
## A entrada (intro_bell.gd) começa com a pedra sem cor (`stage`) e leva `calm`, `lit`, os sinos e o vento; `settle` cai no estado da
## luta de uma vez (pulo). Nada aqui tem colisão nem lê entrada. Anima em passos. Nada disto é regra.

const PLINTH := preload("res://assets/arena/bell/plinth.png") ## tools/paint_bell_top.py
const TOP := preload("res://assets/arena/bell/top.png")
const WIND := preload("res://assets/audio/ambient/tower_wind.wav")
const PLINTH_AT := Vector2(8, 4) ## px de arte do canto da base na folha
const POST_CELL := Vector2(32, 64)
const POST_FOOT := Vector2(16, 56)
const R_TOWER := Rect2(128, 0, 96, 112)
const R_WING := Rect2(0, 64, 32, 32) ## 4 quadros
const R_LEAF := Rect2(0, 96, 8, 8) ## 4 de bordo, 4 de ginkgo
const R_SPARK := Rect2(0, 104, 8, 8) ## 4 tamanhos
const R_BIRD := Rect2(64, 96, 24, 16) ## 2 quadros
const R_BEAST := Rect2(0, 112, 16, 12) ## 3 bestas × 2 quadros
const R_MEDAL := Rect2(0, 128, 64, 64) ## apagado, aceso
const FAR_AT := Vector2(-600, -1012) ## canto da Torre Queimada, a partir do centro
const FAR_WINDOWS: Array[Vector2] = [Vector2(34, 58), Vector2(50, 82), Vector2(58, 34)] ## px de arte: raio, brasa, cristal
const RIM := 18
const RIM_R := 836.0
const GREAT_SLOT := 12 ## os Grandes Sinos ocupam três lugares seguidos, ao norte
const LEAVES := 44
const MOTES := 20
const BOX := Vector2(1408, 832) ## caixa das folhas, em volta da câmera
const STEPS := 12.0
const FURY_S := 1.6
const SEVEN: Array[Color] = [Color("f0566e"), Color("f7924a"), Color("f9d55a"), Color("7fd06f"), Color("58c8d8"), Color("6f8cf0"), Color("b67be8")]
const ASLEEP := Color(0.50, 0.55, 0.62)

static var _kept: Array = [] ## o que o aquecimento segura na memória até a luta

var staged := false ## a entrada manda no piso, nos sinos e no vento
var wind := 0.0 ## 0 calmo, 1 rajada (a entrada e a fase final seguram)
var medal_lit := false
var fury := 0.0
var greats := 0 ## Grandes Sinos acordados (BellSong.woken, lido na montagem)

var _arena: GymArena
var _mech: Node
var _mat: ShaderMaterial
var _tall: Array[Sprite2D] = []
var _half := PackedFloat32Array() ## meia largura de cada peça, para quem passa atrás
var _bells: Array[Sprite2D] = []
var _posts: Array[Sprite2D] = []
var _great: Array[Sprite2D] = []
var _great_t := PackedFloat32Array([0.0, 0.0, 0.0]) ## s de balanço que ainda restam
var _self_t := PackedFloat32Array() ## idem, dos seis sinos, quando tocam sozinhos (entrada)
var _flat: Node2D
var _air: Node2D
var _far: Sprite2D
var _seed := PackedVector2Array()
var _drift := Vector2.ZERO
var _rise := 0.0
var _clock := 0.0
var _beat := -1
var _fury_goal := 0.0
var _fury_sent := -1.0
var _flat_key := -1
var _rng := RandomNumberGenerator.new()
var _gust_in := 5.0
var _gust := 0.0
var _sound: AudioStreamPlayer


## Aquecimento, na abertura do mapa (BellSong._build): o que a chegada ao terraço teria de ler e compilar no corte para a entrada fica
## pronto aqui, onde uma travada não aparece. O shader do piso (um polígono de 2 px embaixo do terreno), as famílias de shader dos
## perigos comuns do chefe (GymHazards, que compilavam ~180 ms no quadro em que ele nascia), as folhas do Ho-Oh e das bestas, a da arena e o
## script da entrada com os sons dela. `layer`: onde pôr o ponto de tela do aquecimento dos perigos.
static func warm(world: Node2D, layer: CanvasLayer) -> void:
	var boss := Gyms.legend_of(BellLayout.SITE).team[0]
	var shader := load("res://shaders/bell_floor.gdshader") as Shader
	_kept = [shader, load("res://scripts/intro_bell.gd"), TOP, PLINTH]
	for anim: String in ["Idle", "Walk", "Shoot", "Charge"]:
		_kept.append(load("res://assets/pokemon/%d/%s.png" % [boss.dex, anim]))
	for dex: int in [243, 244, 245]: # as bestas da Cinza Sagrada (arena_bell.gd BEASTS)
		for anim: String in ["Idle", "Walk"]:
			_kept.append(load("res://assets/pokemon/%d/%s.png" % [dex, anim]))
	var dot := Polygon2D.new()
	dot.name = "BellWarm"
	dot.polygon = PackedVector2Array([Vector2.ZERO, Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)])
	var mat := ShaderMaterial.new()
	mat.shader = shader
	dot.material = mat
	dot.z_as_relative = false
	dot.z_index = -6 # embaixo do terreno
	var cam := world.get_viewport().get_camera_2d()
	dot.position = cam.get_screen_center_position() if cam != null else Vector2.ZERO
	world.add_child(dot)
	var art := LegendHazardArt.new()
	art.set_elite_stage(0)
	var pad := Control.new()
	pad.name = "BellWarmPad"
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(pad)
	art.prewarm(pad, GymMon.kit_families(boss, GymMon.leader_stage(boss)))
	_kept.append(art)
	world.get_tree().create_timer(1.0).timeout.connect(func() -> void:
		_kept.erase(art)
		for n: Node in [dot, pad]:
			if is_instance_valid(n):
				n.queue_free())


func setup(mech: Node, arena: GymArena) -> void:
	_mech = mech
	_arena = arena
	name = "BellArenaArt"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 2713
	_mat = arena.floor_material()
	greats = clampi(BellSong.woken, 0, 3)
	var chime: BellChime = mech.get("chime")
	for i in chime.size():
		_bells.append(_stand(BellArt.ART, BellArt.region(BellArt.bell_piece(chime.kind[i])), BellArt.FOOT, chime.foot[i], 58.0))
	_self_t.resize(chime.size())
	chime.rang.connect(_on_rang)
	for i in RIM:
		var a := TAU * (float(i) + 0.5) / float(RIM)
		var d := Vector2.from_angle(a)
		var at := arena.center + d * (RIM_R + (26.0 if d.y > 0.35 else 0.0))
		if i >= GREAT_SLOT and i < GREAT_SLOT + 3: # os três Grandes Sinos, ao norte
			var g := _stand(BellArt.ART, BellArt.region(BellArt.Piece.GREAT), BellArt.FOOT, arena.center + d * (RIM_R - 6.0), 96.0)
			g.self_modulate = Color.WHITE if _great.size() < greats else ASLEEP
			_great.append(g)
		elif d.y > 0.35: # ao sul só o que é baixo, para não tapar quem luta na beira
			if i % 2 == 0:
				_stand(TOP, Rect2(Vector2(3.0 * POST_CELL.x, 0), POST_CELL), POST_FOOT, at, 22.0)
			else:
				_stand(BellArt.ART, BellArt.region(BellArt.Piece.VASE), BellArt.FOOT, at, 40.0)
		elif i % 2 == 1:
			_posts.append(_stand(TOP, Rect2(Vector2.ZERO, POST_CELL), POST_FOOT, at, 22.0))
		else:
			var k: int = [BellArt.Piece.STATUE, BellArt.Piece.FINIAL, BellArt.Piece.LANTERN][(i / 2) % 3]
			_stand(BellArt.ART, BellArt.region(k), BellArt.FOOT, at, 58.0)
	_far = Sprite2D.new()
	_far.name = "FarTower"
	_far.texture = TOP
	_far.region_enabled = true
	_far.region_rect = R_TOWER
	_far.centered = false
	_far.scale = Vector2(2, 2)
	_far.position = arena.center + FAR_AT
	_far.z_as_relative = false
	_far.z_index = -3
	add_child(_far)
	_flat = Node2D.new()
	_flat.name = "Flat"
	_flat.z_as_relative = false
	_flat.z_index = -3 # em cima do piso (que vem antes na árvore), embaixo dos avisos
	_flat.draw.connect(_draw_flat)
	add_child(_flat)
	_air = Node2D.new()
	_air.name = "Air"
	_air.z_as_relative = false
	_air.z_index = 5
	_air.draw.connect(_draw_air)
	add_child(_air)
	for i in LEAVES + MOTES:
		_seed.append(Vector2(_rng.randf() * BOX.x, _rng.randf() * BOX.y))
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"Sfx"
	var loop := WIND.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * float(loop.mix_rate))
	_sound.stream = loop
	_sound.volume_db = -22.0
	_sound.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sound)
	_sound.play.call_deferred()
	settle()
	_dress.call_deferred()


func _stand(tex: Texture2D, region: Rect2, foot: Vector2, at: Vector2, half: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "BellProp%d" % _tall.size()
	s.texture = tex
	s.region_enabled = true
	s.region_rect = region
	s.centered = false
	s.offset = -foot
	s.scale = Vector2(2, 2)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = (at * 0.5).round() * 2.0
	_tall.append(s)
	_half.append(half)
	return s


func _dress() -> void:
	var world := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	for s in _tall:
		if world != null and s.get_parent() == null:
			world.add_child(s)


func _exit_tree() -> void:
	for s in _tall:
		if is_instance_valid(s):
			s.queue_free()


func param(key: String, value: Variant) -> void:
	_mat.set_shader_parameter(key, value)


## O estado de antes da entrada: a pedra sem cor, os sinos parados, o ar quieto.
func stage() -> void:
	staged = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	wind = 0.0
	medal_lit = false
	param("calm", 1.0)
	param("lit", 0.0)
	param("fury", 0.0)
	_fury_sent = -1.0


## O estado da luta, de uma vez (fim da entrada, pulo, ou arena sem entrada).
func settle() -> void:
	staged = false
	process_mode = Node.PROCESS_MODE_INHERIT
	wind = 0.0
	medal_lit = false
	_self_t.fill(0.0)
	param("calm", 0.0)
	_fury_sent = -1.0
	_send_fury()


## Gancho da fase final: chega (e recua) em sete degraus.
func set_rage(on: bool) -> void:
	_fury_goal = 1.0 if on else 0.0


## Um dos seis sinos toca sozinho (entrada): balança `secs` s e solta folhas.
func self_ring(i: int, secs: float) -> void:
	_self_t[i] = secs


## O Grande Sino `i` (0 a 2) balança; só os acordados.
func toll(i: int, secs: float) -> bool:
	if i >= greats:
		return false
	_great_t[i] = secs
	return true


func great_at(i: int) -> Vector2:
	return _great[i].position


func _on_rang(_i: int, _step: int, _fire: bool) -> void:
	for k in greats: # os Grandes Sinos acordados respondem
		_great_t[k] = maxf(_great_t[k], 0.7 + 0.15 * float(k))


func _send_fury() -> void:
	var sent := floorf(fury * 7.0 + 0.001) / 7.0
	if is_equal_approx(sent, _fury_sent):
		return
	_fury_sent = sent
	param("fury", sent)
	if not staged:
		param("lit", sent * 7.0)
	if _far != null:
		_far.self_modulate = Color.WHITE.lerp(Color(0.42, 0.42, 0.62), sent)
	_flat.queue_redraw()


func _draw_flat() -> void:
	for b in _arena.blocks:
		_flat.draw_texture_rect_region(PLINTH, Rect2(Vector2(b.tiles.position) * GymArena.TILE - PLINTH_AT * 2.0, PLINTH.get_size() * 2.0), Rect2(Vector2.ZERO, PLINTH.get_size()))
	if float(_mech.get("road_k")) < 1.0: # no Caminho do Arco-Íris o miolo queima: o sol de bronze some debaixo do fogo
		var lit := medal_lit or _fury_sent >= 1.0 / 7.0
		_flat.draw_texture_rect_region(TOP, Rect2(_arena.center - R_MEDAL.size, R_MEDAL.size * 2.0), Rect2(R_MEDAL.position + Vector2(R_MEDAL.size.x if lit else 0.0, 0), R_MEDAL.size))


## O balanço dos sinos, o vento, o piso do Caminho do Arco-Íris e quem está atrás de uma peça.
func _process(delta: float) -> void:
	_clock += delta
	fury = move_toward(fury, _fury_goal, delta / FURY_S)
	_send_fury()
	# Vento: rajadas raras; na fase final não para.
	if not staged:
		_gust_in -= delta
		if _gust_in <= 0.0:
			_gust_in = _rng.randf_range(7.0, 11.0)
			_gust = 1.8
		_gust = maxf(0.0, _gust - delta)
		wind = 1.0 if _gust > 0.0 or _fury_sent > 0.5 else 0.0
	_sound.volume_db = move_toward(_sound.volume_db, -13.0 if wind > 0.5 else -22.0, delta * 9.0)
	_drift += Vector2(-34.0 - 250.0 * wind, 46.0 + 30.0 * wind) * delta
	_rise += delta * 60.0
	var road_k := float(_mech.get("road_k"))
	param("road", Vector4(float(_mech.get("road_a")), float(_mech.get("width")) * 0.5, road_k, 65.0))
	var key := (2 if road_k >= 1.0 else 0) + (1 if medal_lit else 0)
	if key != _flat_key:
		_flat_key = key
		_flat.queue_redraw()
	var beat := int(_clock * STEPS)
	if beat == _beat:
		return
	_beat = beat
	var chime: BellChime = _mech.get("chime")
	for i in _bells.size():
		var k := BellArt.bell_piece(chime.kind[i])
		var s := _bells[i]
		_self_t[i] = maxf(0.0, _self_t[i] - 1.0 / STEPS)
		if chime.state[i] == BellChime.SWING or chime.push[i] > 0.0 or _self_t[i] > 0.0:
			k += [1, 0, 2, 0][beat % 4]
		s.region_rect = BellArt.region(k)
		s.self_modulate = Color(0.62, 0.62, 0.68) if chime.state[i] == BellChime.REST else Color.WHITE
	for i in _great.size():
		_great_t[i] = maxf(0.0, _great_t[i] - 1.0 / STEPS)
		_great[i].region_rect = BellArt.region(BellArt.Piece.GREAT + ([1, 0, 2, 0][(beat / 2) % 4] if _great_t[i] > 0.0 else 0))
	for i in _posts.size(): # os sininhos de vento
		var f: int = [1, 0, 2, 0][(beat / 2 + i) % 4] if wind > 0.5 else (1 if (beat / 9 + i) % 5 == 0 else 0)
		_posts[i].region_rect = Rect2(Vector2(float(f) * POST_CELL.x, 0), POST_CELL)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var boss: Vector2 = _mech.get("body_at")
	for i in _tall.size():
		var s := _tall[i]
		s.self_modulate.a = 0.45 if (player != null and _behind(player.global_position, s, _half[i])) or _behind(boss, s, _half[i]) else 1.0
	_air.queue_redraw()


func _behind(p: Vector2, s: Sprite2D, half: float) -> bool:
	var off := p - s.position
	return absf(off.x) < half and off.y < 2.0 and off.y > -120.0


## Folhas no ar, em volta da câmera; na fase final, também as contas de luz que sobem do piso.
func _draw_air() -> void:
	var cam := get_viewport().get_camera_2d()
	var eye := cam.get_screen_center_position() if cam != null else _arena.center
	var o := eye - BOX * 0.5 - _air.global_position
	var n := LEAVES if wind > 0.5 else LEAVES * 3 / 5
	for i in n:
		var sway := float([0, 2, 4, 2][(_beat / 2 + i) % 4]) * (1.0 - wind)
		var p := Vector2(fposmod(_seed[i].x + _drift.x * (0.7 + 0.05 * float(i % 7)) + sway, BOX.x), fposmod(_seed[i].y + _drift.y * (0.75 + 0.06 * float(i % 5)), BOX.y)) + o
		var f := (_beat / (2 if wind > 0.5 else 3) + i) % 4 + (4 if i % 3 == 0 else 0)
		_air.draw_texture_rect_region(TOP, Rect2((p * 0.5).round() * 2.0, R_LEAF.size * 2.0), Rect2(R_LEAF.position + Vector2(float(f) * R_LEAF.size.x, 0), R_LEAF.size))
	if _fury_sent <= 0.0:
		return
	for i in int(float(MOTES) * _fury_sent):
		var s := _seed[LEAVES + i]
		var up := fposmod(s.y - _rise * (0.8 + 0.07 * float(i % 5)), BOX.y)
		if (_beat + i) % 5 == 0:
			continue
		var p := Vector2(s.x, up) + o
		var big := (_beat / 3 + i) % 3 == 0
		_air.draw_rect(Rect2((p * 0.5).round() * 2.0, Vector2(4, 4) if big else Vector2(2, 2)), SEVEN[i % 7])
