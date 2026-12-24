class_name CianwoodArenaArt
extends Node2D

## Em volta e por cima da luta do Chuck (J8), filho da GymArena e criado pela mecânica (arena_cianwood.gd), de quem só lê o estado: o
## dojo do lado de fora, a crista da água, as setas das margens, o anel da alavanca, os quadros dos postes e a água em volta de quem nada.

const WAVE := preload("res://assets/maps/cianwood_wave.png")
const OUT := 58.0
const NORTH: Array[int] = [CianwoodArt.Piece.PINE, CianwoodArt.Piece.ROCK, CianwoodArt.Piece.BAMBOO, CianwoodArt.Piece.SACKS, CianwoodArt.Piece.STONE, CianwoodArt.Piece.GONG,
	CianwoodArt.Piece.STONE, CianwoodArt.Piece.DUMMIES, CianwoodArt.Piece.BAMBOO_B, CianwoodArt.Piece.ROCK_FIST, CianwoodArt.Piece.PINE]
const INK := Color("181620")
const LIT := Color("fff2b4")
const COLD := Color("9ce0dc")
const SPLASH_S := 0.5

var _mech: Node
var _arena: GymArena
var _low: Node2D
var _blocks: Array[ArenaBlock] = []
var _clock := 0.0
var _splash := Vector2.ZERO
var _splash_t := 1.0e9


func begin(mechanic: Node, a: GymArena) -> void:
	_mech = mechanic
	_arena = a
	name = "CianwoodArenaArt"
	z_as_relative = false
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_low = Node2D.new()
	_low.z_as_relative = false
	_low.z_index = -3
	_low.draw.connect(_draw_low)
	add_child(_low)
	var mat := a.floor_material()
	mat.set_shader_parameter("art", preload("res://assets/arena/cianwood/crest.png"))
	mat.set_shader_parameter("cian_house", CianwoodArt.HOUSE)
	mat.set_shader_parameter("bed_half", float((mechanic.get("_c") as Dictionary)["bed_half"]))
	for p in mechanic.get("post_at") as PackedVector2Array:
		for b in a.blocks:
			if b.style == "cianwoodpost" and b.position.distance_squared_to(p + Vector2(0, 32)) < 16.0:
				_blocks.append(b)
	for k in NORTH.size():
		var ang := PI + (k + 0.5) * PI / NORTH.size()
		if absf(absf(cos(ang)) * a.radius - 224.0) < 90.0:
			continue # as bocas dos leitos ficam livres
		var s := Sprite2D.new()
		s.texture = CianwoodArt.ART
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.region_enabled = true
		s.region_rect = CianwoodArt.region(NORTH[k])
		s.centered = false
		s.offset = -CianwoodArt.FOOT
		s.scale = Vector2(2, 2)
		s.position = ((a.center + Vector2.from_angle(ang) * (a.radius + OUT)) * 0.5).round() * 2.0
		s.z_as_relative = false
		s.z_index = -2
		add_child(s)


func splash(at: Vector2) -> void:
	_splash = at.round()
	_splash_t = 0.0


func _process(delta: float) -> void:
	if _mech == null:
		return
	_clock += delta
	_splash_t += delta
	var bed: PackedInt32Array = _mech.get("post_bed")
	var phase: PackedInt32Array = _mech.get("phase")
	for i in _blocks.size():
		var live: bool = _mech.call("ready_post", i)
		_blocks[i].set_frame(0 if live else (1 if phase[bed[i]] != 0 else 2))
	queue_redraw()
	_low.queue_redraw()


func _draw() -> void:
	if _mech == null:
		return
	var phase: PackedInt32Array = _mech.get("phase")
	var front: PackedFloat32Array = _mech.get("front")
	for b in 2:
		var x: float = _mech.call("bed_x", b)
		if phase[b] == 1:
			_banks(x)
		elif phase[b] == 2 and front[b] < _arena.radius * 2.0 - 40.0:
			var f := int(_clock * 11.0) & 3
			draw_texture_rect_region(WAVE, Rect2(Vector2(x - 90, _arena.center.y - _arena.radius + front[b] - 82).round(), Vector2(180, 96)), Rect2(f * 96, 0, 96, 48))
	var swims := int(_mech.get("dive")) == 2
	if swims or bool(_mech.get("armored")):
		# A água na cintura dele: a onda que abre para os lados.
		var body := _mech.get("_body") as Node2D
		if is_instance_valid(body):
			var at := body.global_position.round()
			var f := int(_clock * 8.0) & 3
			draw_texture_rect_region(WAVE, Rect2(at + Vector2(-62, -20), Vector2(124, 48)), Rect2(f * 96, 24, 96, 24))
	if swims:
		for i in _blocks.size(): # a alavanca que o encalha
			if _mech.call("ready_post", i) and (_mech.get("post_bed") as PackedInt32Array)[i] == int(_mech.get("dive_bed")):
				var hop := 6.0 if int(_clock * 6.0) % 2 == 0 else 0.0
				_arrow((_mech.get("post_at") as PackedVector2Array)[i] - Vector2(0, 118 + hop), Vector2.DOWN, true, 1.6)
	if _splash_t < SPLASH_S:
		var f := mini(2, int(_splash_t / SPLASH_S * 3.0))
		draw_texture_rect_region(CianwoodArt.BITS, Rect2(_splash - Vector2(64, 112), Vector2(128, 128)), Rect2(96 + f * 32, 0, 32, 32))


func _banks(x: float) -> void:
	var run := fmod(_clock * 9.0, 4.0)
	var side := float((_mech.get("_c") as Dictionary)["bed_half"]) + 18.0
	for k in 16:
		var y := _arena.center.y - _arena.radius + 60.0 + k * 76.0
		var lit := absf(fposmod(k * 1.2 - run, 4.0) - 2.0) < 0.8
		_arrow(Vector2(x - side, y), Vector2.DOWN, lit)
		_arrow(Vector2(x + side, y), Vector2.DOWN, lit)


func _arrow(p: Vector2, d: Vector2, lit: bool, k := 1.0) -> void:
	p = p.round()
	var n := Vector2(-d.y, d.x)
	var size := (1.0 if lit else 0.72) * k
	for pass_ in 2:
		var grow := 5.0 if pass_ == 0 else 0.0
		var c := INK if pass_ == 0 else (LIT if lit else COLD)
		for e in range(-4, 5):
			var q := (p + (n * e * 3.0 - d * absf(e) * 3.0) * size).round()
			draw_rect(Rect2(q - Vector2(grow, grow) * 0.5 - Vector2(2, 2), Vector2(5 + grow, 5 + grow) * k), c)


func _draw_low() -> void:
	var lever := int(_mech.get("lever"))
	if lever < 0:
		return
	var at := (_mech.get("post_at") as PackedVector2Array)[lever] + Vector2(0, 18)
	var hold := float(_mech.get("hold"))
	for k in 20:
		var q := (at + Vector2.from_angle(-PI * 0.5 + (k + 0.5) * TAU / 20.0) * Vector2(66, 36)).round()
		var on := (k + 0.5) / 20.0 < hold
		_low.draw_rect(Rect2(q - Vector2(5, 4), Vector2(10, 8)), INK)
		_low.draw_rect(Rect2(q - Vector2(3, 2), Vector2(6, 4)), LIT if on else Color("5c98bc"))
