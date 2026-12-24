class_name BurnedHud
extends CanvasLayer

## Painel da Torre Queimada. Antes da caçada, perto de uma viga (e até a primeira queda dela), dois quadros ensinam: EMPURRE e
## ESMAGA. Na caçada, a planta do salão em miniatura: a rota, os quatro portais (abertos ou com a viga), a besta com o símbolo dela
## e o jogador, quantas vigas faltam, o tempo e as três marcas. Na arena do final, só o quadro da viga e as marcas ganhas.

const INK := Color(0.035, 0.04, 0.065, 0.9)
const LINE := Color("6b7682")
const PAPER := Color("f2efe6")
const FOOT := Vector2(16, 66)
const MAP := Vector2(228, 196)
const K := 0.076 ## px do painel por px de mundo
const TEACH := 260.0

var _w: Node
var _root: Control
var _font: Font
var _stamp := -1
var _stamp_t := 0.0


func setup(owner_: Node) -> void:
	_w = owner_
	layer = 9
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.draw.connect(_draw_root)
	add_child(_root)
	_font = ThemeDB.fallback_font


func stamp(k: int) -> void:
	_stamp = k
	_stamp_t = 1.6


func _process(delta: float) -> void:
	_stamp_t = maxf(0.0, _stamp_t - delta)
	_root.visible = bool(_w.call("playing"))
	if _root.visible:
		_root.queue_redraw()


func _draw_root() -> void:
	var beat := int(Time.get_ticks_msec() / 90)
	var foot := _root.size.y - FOOT.y
	var hunt := _w as BurnedHunt
	if hunt != null and hunt.phase != BurnedHunt.CALM:
		_draw_map(hunt, foot, beat)
		return
	if hunt == null:
		foot = _draw_marks(Vector2(FOOT.x, foot), BurnedHunt.marks_won, beat)
	if _teaching():
		_draw_teach(foot, beat, hunt == null)


func _teaching() -> bool:
	var beams := _w.get("beams") as BurnedBeams
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if beams == null or player == null:
		return false
	for i in beams.size():
		if beams.state[i] <= BurnedBeams.FALL and beams.foot[i].distance_squared_to(player.global_position) < TEACH * TEACH:
			return true
	return false


func _draw_teach(foot: float, beat: int, arena: bool) -> void:
	for k in 2:
		var box := Rect2(FOOT.x + k * 146.0, foot - 104.0, 140, 104)
		_root.draw_rect(box, INK)
		_root.draw_rect(box, PAPER if k == 0 else LINE, false, 3.0)
		var o := box.position + Vector2(38, 8)
		if k == 0: # corpo contra o poste de corda clara
			_post(o + Vector2(38, 0), 0)
			_root.draw_rect(Rect2(o + Vector2(4 + (beat / 2 % 3) * 4, 30), Vector2(16, 16)), Color("ff9a4a"))
			BurnedMarks.chevron(_root, o + Vector2(32 + (beat / 2 % 3) * 2, 38), Vector2.RIGHT, Color.WHITE, 7.0)
		else:
			_post(o + Vector2(-12, 34), 1)
			for q in 3:
				BurnedMarks.chevron(_root, o + Vector2(4 + 26 * q, 14), Vector2.DOWN, Color.WHITE if (beat / 2 + q) % 3 == 0 else LINE, 7.0)
		_text("EMPURRE A VIGA" if k == 0 else ("CAI NA FAIXA"), Vector2(box.get_center().x, box.position.y + 78), 14, Color.WHITE)
		_text("ande contra ela" if k == 0 else ("prende a besta" if arena else "esmaga e fecha"), Vector2(box.get_center().x, box.position.y + 95), 11, Color("c8cdd0"))


## Mini viga: de pé (0) ou deitada (1).
func _post(at: Vector2, way: int) -> void:
	var size := Vector2(14, 56) if way == 0 else Vector2(88, 14)
	_root.draw_rect(Rect2(at - Vector2(2, 2), size + Vector2(4, 4)), Color("0a0b10"))
	_root.draw_rect(Rect2(at, size), Color("46505b"))
	if way == 0:
		_root.draw_rect(Rect2(at + Vector2(-3, 18), Vector2(20, 5)), PAPER)
		for x: float in [0.0, 10.0]:
			_root.draw_rect(Rect2(at + Vector2(x, 23), Vector2(4, 9)), PAPER)
	else:
		for x: float in [8.0, 42.0, 74.0]:
			_root.draw_rect(Rect2(at + Vector2(x, 0), Vector2(4, 14)), Color("9c5033"))


## As três marcas: cheias as ganhas, apagadas as que faltam. Devolve o alto da faixa.
func _draw_marks(at: Vector2, won: Array[int], beat: int) -> float:
	var size := 44.0
	for k in 3:
		var box := Rect2(at.x + k * (size + 6.0), at.y - size, size, size)
		var on := won.has(k)
		_root.draw_rect(box, INK)
		_root.draw_rect(box, BurnedBeast.TINT[k] if on else LINE, false, 3.0 if on else 2.0)
		var px := 4.0
		if on and k == _stamp and _stamp_t > 0.0:
			px = 4.0 + roundf(_stamp_t * 4.0)
		BurnedMarks.icon(_root, k, box.get_center(), px if on else 3.0, BurnedBeast.TINT[k] if on else Color("3c444f"))
		if on and k == _stamp and _stamp_t > 0.0 and beat % 4 < 2:
			_root.draw_rect(box.grow(4.0), Color.WHITE, false, 3.0)
	return at.y - size - 10.0


func _draw_map(h: BurnedHunt, foot: float, beat: int) -> void:
	var top := _draw_marks(Vector2(FOOT.x + 40.0, foot), BurnedHunt.marks_won, beat)
	var live := is_instance_valid(h.beast) and h.beast.busy()
	if not live:
		if h.phase == BurnedHunt.OVER:
			_line(top, "NO FIM: %s" % BurnedBeast.NAMES[h.champion()].to_upper(), "é a besta que sobrou" if BurnedHunt.marks_won.size() < 3 else "a última marcada volta", h.champion())
		elif h.phase == BurnedHunt.GAP:
			_line(top, "ELAS CORREM EM VOLTA", "duas vigas fecham a rota", h.turns[0] if not h.turns.is_empty() else -1)
		return
	var box := Rect2(FOOT.x, top - MAP.y, MAP.x, MAP.y)
	var kind := h.beast.kind
	_root.draw_rect(box, INK)
	_root.draw_rect(box, BurnedBeast.TINT[kind], false, 3.0)
	_text("ENCURRALE %s" % BurnedBeast.NAMES[kind].to_upper(), Vector2(box.get_center().x, box.position.y + 18), 14, Color.WHITE)
	var mid := box.position + Vector2(MAP.x * 0.5, 101)
	for w in BurnedLayout.WALLS:
		if w.position.y < 100:
			_root.draw_rect(Rect2(mid + Vector2(w.position) * 32.0 * K, Vector2(w.size) * 32.0 * K), Color("59646f"))
	var n := 64
	for i in n:
		if i % 2 == 0:
			var p := mid + BurnedLayout.ring_at(BurnedLayout.ring_len() * float(i) / float(n)) * K
			_root.draw_rect(Rect2((p - Vector2(1, 1)).round(), Vector2(3, 3)), Color("8f99a3"))
	var down := 0
	for g in 4:
		var a := BurnedLayout.strip(g)
		var r := Rect2(mid + a.position * K, a.size * K)
		if BurnedLayout.shut[g] == 1:
			down += 1
			_root.draw_rect(r.grow(3.0), Color("0a0b10"))
			_root.draw_rect(r.grow(1.0), PAPER)
			var u := clampf(h.beams.left[g] / 15.0, 0.0, 1.0) # quanto a viga ainda dura
			if u < 0.3 and beat % 4 < 2:
				_root.draw_rect(r.grow(1.0), Color("9c5033"))
		elif h.beams.state[g] <= BurnedBeams.FALL:
			_root.draw_rect(r.grow(1.0 if beat % 6 < 3 else 3.0), Color("ffd35a"), false, 2.0)
	var bp := (mid + h.beast.position * K).round()
	BurnedMarks.icon(_root, kind, bp, 2.0, BurnedBeast.TINT[kind])
	var d := BurnedLayout.ring_dir(h.beast.s) * h.beast.way
	BurnedMarks.chevron(_root, bp + d * 17.0, d, Color.WHITE, 5.0)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and not h.below:
		var pp := (mid + player.global_position * K).round()
		_root.draw_rect(Rect2(pp - Vector2(5, 5), Vector2(10, 10)), Color("0a0b10"))
		_root.draw_rect(Rect2(pp - Vector2(3, 3), Vector2(6, 6)), Color("ff9a4a"))
	_text("suba: a caçada é no salão" if h.below else ("falta 1 viga!" if down == 1 else ("rota fechada!" if down > 1 else "faltam 2 vigas")), Vector2(box.get_center().x, box.end.y - 13), 12, Color("ffd35a") if down == 1 else PAPER)
	var k := clampf(h.left / float(h._c["hunt"]["run_s"]), 0.0, 1.0)
	_root.draw_rect(Rect2(box.position.x + 6, box.end.y - 8, roundf((box.size.x - 12) * k), 4), Color.WHITE if k < 0.25 and beat % 4 < 2 else BurnedBeast.TINT[kind])


func _line(foot: float, title: String, sub: String, kind: int) -> void:
	var box := Rect2(FOOT.x, foot - 48, MAP.x, 48)
	_root.draw_rect(box, INK)
	_root.draw_rect(box, LINE, false, 2.0)
	if kind >= 0:
		BurnedMarks.icon(_root, kind, box.position + Vector2(24, 24), 3.0, BurnedBeast.TINT[kind])
	_text(title, Vector2(box.get_center().x + 18, box.position.y + 20), 13, Color.WHITE)
	_text(sub, Vector2(box.get_center().x + 18, box.position.y + 37), 11, Color("c8cdd0"))


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_root.draw_string_outline(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("0a0b10"))
	_root.draw_string(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
