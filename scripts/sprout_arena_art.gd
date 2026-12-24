class_name SproutArenaArt
extends Node2D

## Desenho da arena do Ancião Li (Torre Sprout, J1). Filho da GymArena, criado pela mecânica (arena_sprout.gd), de quem só lê o
## estado: os sinos e lanternas da varanda (os do lado da queda tocam), as pegadas de quem pode se firmar, a pista e o corpo dos
## sinos pendurados e o quadro dos postes. Nada aqui tem colisão.

const RIM := 12
const STEPS := 12.0
const ROPE: Array[Color] = [Color("3a2a1c"), Color("cfa862")]

var mech: Node
var _arena: GymArena
var _blocks: Array[ArenaBlock] = []
var _rim: Array[Sprite2D] = []
var _marks: Node2D
var _bells: Array[Node2D] = []
var _clock := 0.0
var _beat := -1


func setup(mechanic: Node, a: GymArena) -> void:
	mech = mechanic
	_arena = a
	name = "SproutArenaArt"
	a.floor_material().set_shader_parameter("art", preload("res://assets/arena/sprout/crest.png"))
	for p in mech.get("post_at") as PackedVector2Array:
		for b in a.blocks:
			if b.style == "sproutpost" and b.position.distance_squared_to(p + Vector2(0, 32)) < 16.0:
				_blocks.append(b)
	for k in RIM * 2:
		var ang := TAU * (float(k) + 0.5) / float(RIM * 2)
		var s := Sprite2D.new()
		s.texture = SproutArt.ART
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.region_enabled = true
		s.region_rect = SproutArt.region(SproutArt.Piece.BELL if k % 2 == 0 else SproutArt.Piece.ANDON)
		s.centered = false
		s.offset = -SproutArt.FOOT
		s.scale = Vector2(2, 2)
		s.position = ((a.center + Vector2(cos(ang), sin(ang)) * (a.radius + 44.0) + Vector2(0, 14)) * 0.5).round() * 2.0
		s.z_as_relative = false
		s.z_index = 2 if sin(ang) > 0.0 else -2 # quem anda fica sempre ao norte das do sul
		add_child(s)
		_rim.append(s)
	_marks = Node2D.new()
	_marks.z_as_relative = false
	_marks.z_index = -2
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	var world := get_tree().get_first_node_in_group("world")
	for k in 3:
		var b := Node2D.new()
		b.name = "SproutBell%d" % k
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.visible = false
		b.draw.connect(_draw_bell.bind(k))
		world.add_child(b)
		_bells.append(b)


func _exit_tree() -> void:
	for b in _bells:
		if is_instance_valid(b):
			b.queue_free()


func _process(delta: float) -> void:
	if mech == null:
		return
	_clock += delta
	var at: PackedVector2Array = mech.get("bell_at")
	for k in _bells.size():
		_bells[k].visible = k < at.size()
		if k < at.size():
			_bells[k].position = (at[k] * 0.5).round() * 2.0
			_bells[k].queue_redraw()
	_marks.queue_redraw()
	var beat := int(_clock * STEPS)
	if beat == _beat:
		return
	_beat = beat
	var phase := int(mech.get("phase"))
	var d: Vector2 = mech.get("dir")
	for k in range(0, _rim.size(), 2):
		var rings := phase in [SproutSway.WARN, SproutSway.TILT] and (_rim[k].position - _arena.center).normalized().dot(d) > 0.6
		var frame: int = [SproutArt.Piece.BELL_L, SproutArt.Piece.BELL, SproutArt.Piece.BELL_R, SproutArt.Piece.BELL][beat % 4] if rings else SproutArt.Piece.BELL
		_rim[k].region_rect = SproutArt.region(frame)
	var rest: PackedFloat32Array = mech.get("post_rest")
	for i in _blocks.size():
		_blocks[i].set_frame(1 if rest[i] > 0.0 else 0)


## Sombra no pé, a corda esticada enquanto desce ou sobe, e o sino.
func _draw_bell(k: int) -> void:
	var zs: PackedFloat32Array = mech.get("bell_z")
	if k >= zs.size():
		return
	var up := roundf(zs[k] * 0.5) * 2.0
	var on := _bells[k]
	if up > 0.0:
		on.draw_rect(Rect2(-3, -up - 1200.0, 6, 1200.0 - 50.0), ROPE[0])
		on.draw_rect(Rect2(-1, -up - 1200.0, 2, 1200.0 - 50.0), ROPE[1])
	var tremble := 2.0 if up <= 0.0 and int(mech.get("phase")) == SproutSway.WARN and _beat % 2 == 0 else 0.0
	on.draw_texture_rect_region(SproutArt.ART, Rect2(-SproutArt.FOOT * 2.0 + Vector2(tremble, -up), SproutArt.CELL * 2.0), SproutArt.region(SproutArt.Piece.BELL_LOOSE))


func _draw_marks() -> void:
	var phase := int(mech.get("phase"))
	if phase != SproutSway.WARN and phase != SproutSway.TILT:
		return
	var d: Vector2 = mech.get("dir")
	for p in mech.get("post_at") as PackedVector2Array:
		SproutMarks.feet(_marks, ((p - d * 58.0) * 0.5).round() * 2.0, 1 + (_beat / 2) % 2)
	var from: PackedVector2Array = mech.get("bell_from")
	var at: PackedVector2Array = mech.get("bell_at")
	var zs: PackedFloat32Array = mech.get("bell_z")
	var done: PackedByteArray = mech.get("bell_done")
	for i in from.size():
		if zs[i] > 0.0: # sombra de quem desce
			var r := roundf(lerpf(30.0, 10.0, zs[i] / 420.0) * 0.5) * 2.0
			for y in range(-int(r * 0.4), int(r * 0.4) + 1, 2):
				var w := roundf(r * sqrt(maxf(0.0, 1.0 - pow(float(y) / (r * 0.42), 2.0))) * 0.5) * 2.0
				_marks.draw_rect(Rect2(from[i] + Vector2(-w, y), Vector2(w * 2.0, 2)), Color(0.05, 0.02, 0.03, 0.6))
		if done[i] != 0:
			continue
		var run := int(_clock * 14.0) % 6
		var gone := (at[i] - from[i]).dot(d)
		for k in 40:
			var far := 46.0 + k * 34.0
			var c := from[i] + d * far
			if c.distance_to(_arena.center) > _arena.radius - 50.0 or ArenaGrid.blocks(c, 14.0):
				break
			if far > gone + 30.0:
				SproutMarks.chevron(_marks, c, d, k % 6 == run)
