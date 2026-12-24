class_name EcruteakArenaArt
extends Node2D

## Em volta e por baixo da luta do Morty (J7), filho da GymArena e criado pela mecânica (arena_ecruteak.gd), de quem só lê o estado: o
## cenário do lado de fora da ribalta e, no Mergulho na Sombra, a sombra do Gengar no piso e o limite da luz que ela não cruza.

const OUT := 60.0
## Bicos das velas do castiçal da arena, em px de mundo a partir do pé (assets/arena/ecruteak/post.png).
const WICKS: Array[Vector2] = [Vector2(0, -134), Vector2(-30, -116), Vector2(30, -116)]
const NORTH: Array[int] = [EcruteakArt.Piece.TREE, EcruteakArt.Piece.SCREEN_A, EcruteakArt.Piece.TAIKO, EcruteakArt.Piece.WAVE, EcruteakArt.Piece.MOON,
	EcruteakArt.Piece.WAVE, EcruteakArt.Piece.DRUMS, EcruteakArt.Piece.SCREEN_B, EcruteakArt.Piece.TREE]
const INK := Color("0d0818")
const RIM := Color("9a82dc")
const EYE := Color("ff4a56")
const CREAM := Color("fff0b0")

var _mech: Node
var _arena: GymArena
var _clock := 0.0


func begin(mechanic: Node, a: GymArena) -> void:
	_mech = mechanic
	_arena = a
	name = "EcruteakArenaArt"
	z_as_relative = false
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := a.floor_material()
	mat.set_shader_parameter("art", preload("res://assets/arena/ecruteak/crest.png"))
	mat.set_shader_parameter("ecru_house", EcruteakArt.HOUSE)
	for k in NORTH.size():
		var ang := PI + (k + 0.5) * PI / NORTH.size()
		var s := Sprite2D.new()
		s.texture = EcruteakArt.ART
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.region_enabled = true
		s.region_rect = EcruteakArt.region(NORTH[k])
		s.centered = false
		s.offset = -EcruteakArt.FOOT
		s.scale = Vector2(2, 2)
		s.position = ((a.center + Vector2.from_angle(ang) * (a.radius + OUT)) * 0.5).round() * 2.0
		s.z_as_relative = false
		s.z_index = -2
		add_child(s)


func _process(delta: float) -> void:
	if _mech == null:
		return
	_clock += delta
	if int(_mech.get("dive")) != 0 or _shown:
		queue_redraw()


var _shown := false


func _draw() -> void:
	var dive := int(_mech.get("dive")) if _mech != null else 0
	_shown = dive != 0
	if not _shown:
		return
	# A luz como abrigo: um cordão tracejado em volta de cada vela acesa.
	var burn: PackedFloat32Array = _mech.get("burn")
	var post: PackedVector2Array = _mech.get("post_at")
	var safe := float((_mech.get("_c") as Dictionary)["dive"]["safe_r"])
	var beat := floorf(_clock * 8.0)
	for i in burn.size():
		if burn[i] <= 0.0:
			continue
		for k in 28:
			if k % 2 == 0:
				var a := k * TAU / 28.0 + beat * 0.012
				_line(post[i] + Vector2.from_angle(a) * safe, post[i] + Vector2.from_angle(a + 0.16) * safe)
	var at := ((_mech.get("shade") as Vector2) * 0.5).round() * 2.0
	var k := 1.0 if dive > 1 else clampf(1.0 - float(_mech.get("dive_t")) / 0.9, 0.2, 1.0)
	var w := 52.0 * k
	var h := 30.0 * k
	# Poça de linhas de 4 px com a beira que ondula e as orelhas do Gengar.
	for pass_: int in 2:
		var g := 6.0 if pass_ == 0 else 0.0
		var c := RIM if pass_ == 0 else INK
		var y := -h - g
		while y <= h + g:
			var half := sqrt(maxf(0.0, 1.0 - pow(y / (h + g), 2.0))) * (w + g) + sin(y * 0.3 + _clock * 7.0) * 4.0
			half = roundf(half * 0.5) * 2.0
			if half > 2.0:
				draw_rect(Rect2(at.x - half, at.y + roundf(y * 0.5) * 2.0, half * 2.0, 4), c)
			y += 4.0
		for s: float in [-1.0, 1.0]:
			for j in 6:
				var n := (6.0 - j) * 3.0 * k + g * 0.5
				draw_rect(Rect2(at.x + s * (30.0 + j * 4.0) * k - n, at.y - h * 0.75 - j * 5.0 * k - g * 0.5, n * 2.0, 6), c)
	if k < 0.6:
		return
	# Olhos e sorriso, virados para quem olha.
	for s: float in [-1.0, 1.0]:
		for j in 4:
			draw_rect(Rect2(at.x + s * 18.0 - 10.0 + (j * 3.0 if s < 0.0 else 0.0), at.y - 14.0 + j * 3.0, 20.0 - j * 3.0, 4), EYE)
		draw_rect(Rect2(at.x + s * 15.0 - 2.0, at.y - 10.0, 4, 6), Color.WHITE)
	for j in 9:
		var x := (j - 4) * 7.0
		var y := at.y + 14.0 - absf(x) * 0.22
		draw_rect(Rect2(at.x + x - 3.0, y, 6, 8 if j % 2 == 0 else 6), CREAM)


func _line(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, Color("100d20"), 8.0)
	draw_line(a, b, CREAM, 4.0)
