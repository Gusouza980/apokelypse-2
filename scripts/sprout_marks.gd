class_name SproutMarks
extends FallMarks

## Avisos no chão da Torre Sprout (um nó só): pegadas onde dá para se firmar, o rastro das peças pesadas e quem despenca nos
## rombos. Só desenho.

const SEE := 520.0
const PRINT: Array[Color] = [Color("2a160c"), Color("f4d488"), Color("fff6cf")]
const LANE: Array[Color] = [Color("2a0c0a"), Color("e0482c"), Color("ffb060")]
## Pegada de 6 × 9 px de arte.
const SOLE: Array[String] = [".####.", "######", "######", ".####.", "..##..", "..##..", ".####.", ".####.", "..##.."]
const FIXED: Array[int] = [SproutArt.Piece.BEAM, SproutArt.Piece.BEAM_VINE, SproutArt.Piece.ANDON, SproutArt.Piece.MONK]

var _sway: SproutSway


func setup(sway: SproutSway) -> void:
	_sway = sway


func _busy() -> bool:
	return _sway.phase != SproutSway.CALM


func _draw() -> void:
	if _sway.phase == SproutSway.WARN or _sway.phase == SproutSway.TILT:
		_draw_tells()
	super()


func _draw_tells() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var p := player.global_position
	var d := _sway.dir
	var beat := int(Time.get_ticks_msec() / 160) % 2
	for spot in SproutArt.PLACED:
		if not FIXED.has(spot.z) or absf(spot.x - p.x) > SEE or absf(spot.y - p.y) > SEE * 0.7:
			continue
		feet(self, ((Vector2(spot.x, spot.y - 6) - d * 44.0) * 0.5).round() * 2.0, 1 + beat)
	if _sway.phase == SproutSway.WARN:
		for piece in _sway.loose:
			if absf(piece.position.x - p.x) < SEE and absf(piece.position.y - p.y) < SEE * 0.7:
				_draw_lane(piece.position, d)


static func feet(on: CanvasItem, at: Vector2, tone: int) -> void:
	for side in 2:
		var o := at + Vector2(-14 + side * 16, -8 + side * 2)
		for j in SOLE.size():
			for i in 6:
				if SOLE[j][i] == "#":
					on.draw_rect(Rect2(o + Vector2(i, j) * 2.0 + Vector2(2, 2), Vector2(2, 2)), Color(PRINT[0], 0.6))
		for j in SOLE.size():
			var row := SOLE[j]
			on.draw_rect(Rect2(o + Vector2(row.find("#"), j) * 2.0, Vector2(row.count("#") * 2, 2)), PRINT[tone])


## Setas raspadas na madeira à frente da peça que vai deslizar.
func _draw_lane(from: Vector2, d: Vector2) -> void:
	var run := int(Time.get_ticks_msec() / 90) % 5
	for k in 5:
		var c := from + d * (44.0 + k * 34.0)
		if _sway.cell(c) != 1:
			return
		chevron(self, c, d, k == run)


static func chevron(on: CanvasItem, c: Vector2, d: Vector2, lit: bool) -> void:
	var n := Vector2(-d.y, d.x)
	for e in range(-6, 7):
		var q := ((c + n * e * 3.0 - d * absf(e) * 2.6) * 0.5).round() * 2.0
		on.draw_rect(Rect2(q + Vector2(-2, 0), Vector2(6, 6)), Color(LANE[0], 0.55))
	for e in range(-6, 7):
		var q := ((c + n * e * 3.0 - d * absf(e) * 2.6) * 0.5).round() * 2.0
		on.draw_rect(Rect2(q, Vector2(4, 4)), LANE[2 if lit else 1])
