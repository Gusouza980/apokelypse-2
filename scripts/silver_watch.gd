class_name SilverWatch
extends Node2D

## O Red e o Pikachu dele na ponta norte do cume, durante a luta (Monte Prateado, J15). Ele olha e não diz nada: só um balão de
## reticências quando um dos dele cai. O Pikachu fica ao pé dele até ser a vez dele. Peça única, fora do disco: ninguém a alcança.

const RED := preload("res://assets/arena/silver/red.png")
const CELL := Vector2(24, 32)
const PIKACHU := 25
const SPOT := Vector2(0, -676) ## a partir do centro da arena
const MATE := Vector2(48, 8)

var look := 1 ## 0 de costas, 1 de frente
var bubble := 0.0 ## s de balão que faltam
var with_mate := true
var _m: Node
var _mate: PmdSprite
var _clock := 0.0
var _was := -1


func setup(mech: Node) -> void:
	_m = mech
	name = "SilverWatch"
	position = (mech.get("arena") as GymArena).center + SPOT
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 1
	_mate = PmdSprite.new()
	_mate.name = "Mate"
	add_child(_mate)
	_mate.use_line(PIKACHU, SiteEvent.book(PIKACHU))
	_mate.art_mul = 1.1
	_mate.loop("Idle", 1.0)
	_mate.facing = 0
	_mate.position += MATE


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_clock += delta
	bubble = maxf(0.0, bubble - delta)
	_mate.advance(delta)
	_mate.set_pose(MATE, Vector2.ONE)
	var member := int(_m.get("member"))
	if member != _was:
		_was = member
		if member > 0:
			bubble = 2.2
	_mate.visible = with_mate and member < 5
	queue_redraw()


func _draw() -> void:
	SilverMarks.cast_shadow(self, Vector2(2, 0), Vector2(26, 9), 0.45)
	if _mate.visible:
		SilverMarks.cast_shadow(self, MATE + Vector2(2, 0), Vector2(20, 7), 0.45)
	var wind := int(_clock * 3.0) % 3 == 0
	var f := (1 if wind else 0) if look == 0 else 4 if fposmod(_clock, 3.4) < 0.14 else 3 if wind else 2
	draw_texture_rect_region(RED, Rect2(-CELL.x, -CELL.y * 2.0 + 4.0, CELL.x * 2.0, CELL.y * 2.0), Rect2(f * CELL.x, 0, CELL.x, CELL.y))
	if bubble > 0.0:
		dots(self, Vector2(0, -92), int(_clock * 6.0))


## Balão de reticências: os seis pontos acendem um a um.
static func dots(on: CanvasItem, c: Vector2, beat: int) -> void:
	on.draw_rect(Rect2(c - Vector2(46, 18), Vector2(92, 32)), Color("1a1428"))
	on.draw_rect(Rect2(c - Vector2(50, 14), Vector2(100, 24)), Color("1a1428"))
	on.draw_rect(Rect2(c - Vector2(44, 14), Vector2(88, 24)), Color("fffaf0"))
	for k in 3: # bico
		on.draw_rect(Rect2(c + Vector2(-8 + 2 * k, 14 + 4 * k), Vector2(16 - 4 * k, 4)), Color("1a1428"))
		on.draw_rect(Rect2(c + Vector2(-4 + 2 * k, 10 + 4 * k), Vector2(maxi(2, 8 - 4 * k), 4)), Color("fffaf0"))
	for k in 6:
		var up := 2.0 if beat % 8 == k else 0.0
		on.draw_rect(Rect2(c + Vector2(-36 + 13 * k, -4.0 - up), Vector2(6, 6)), Color("1a1428") if beat % 14 >= k else Color("d8ccd0"))
