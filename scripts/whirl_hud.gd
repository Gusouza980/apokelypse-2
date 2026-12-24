class_name WhirlHud
extends CanvasLayer

## Painel das Ilhas Redemoinho. No mapa: as sete grutas, cada uma com o seu emblema, as ligações dos redemoinhos de agora (setas), a
## gruta em que se está, a pena e quanto falta para a troca. Na arena, a mesma leitura com os quatro redemoinhos dela (`setup` recebe
## quem tem `playing`, `power`, `until_swap`, `to`).

const INK := Color(0.035, 0.03, 0.08, 0.92)
const LINE := Color("6f66a0")
const PAPER := Color("f1ecdf")
const WARN := Color("ffd35a")
const FOOT := Vector2(16, 66)
const BOX := Vector2(236, 176)
## Lugar de cada gruta no painel, a partir do canto da caixa.
const NODES: Array[Vector2] = [Vector2(38, 46), Vector2(98, 26), Vector2(158, 46), Vector2(158, 98), Vector2(98, 118), Vector2(38, 98), Vector2(98, 72)]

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
	_stamp_t = 1.8


func _process(delta: float) -> void:
	_stamp_t = maxf(0.0, _stamp_t - delta)
	_root.visible = bool(_w.call("playing"))
	if _root.visible:
		_root.queue_redraw()


func _draw_root() -> void:
	var beat := int(Time.get_ticks_msec() / 90)
	if _w is WhirlTide:
		_draw_map(_w as WhirlTide, beat)
	else:
		_draw_arena(beat)


func _draw_map(tide: WhirlTide, beat: int) -> void:
	var box := Rect2(FOOT.x, _root.size.y - FOOT.y - BOX.y, BOX.x, BOX.y)
	var until := tide.until_swap()
	var soon := until < 6.0 or tide.flood_warn > 0.0
	_root.draw_rect(box, INK)
	_root.draw_rect(box, WARN if soon and beat % 6 < 4 else LINE, false, 3.0)
	var o := box.position
	# Galerias a pé: traço apagado; o raio alagado fica riscado de água.
	for k in 6:
		var wet := (tide.dry_mask >> k) & 1 == 1
		_root.draw_line(o + NODES[6], o + NODES[k], Color("2f7f9c") if wet else Color("39335c"), 7.0 if wet else 5.0)
	for l in WhirlLayout.LINKS:
		_root.draw_line(o + NODES[l.x], o + NODES[l.y], Color("39335c"), 5.0)
	# Redemoinhos: setas na cor do destino.
	var on := tide.live()
	for k in 7:
		var j := tide.to[k]
		var a := o + NODES[k]
		var b := o + NODES[j]
		var d := (b - a).normalized()
		var side := Vector2(-d.y, d.x) * (4.0 if tide.storm else 0.0)
		var c: Color = WhirlArt.HUES[j] if on else Color("77718f")
		if k == 6 and tide.feather < 0:
			c.a = 0.45
		_root.draw_line(a + d * 15.0 + side, b - d * 17.0 + side, INK, 6.0)
		_root.draw_line(a + d * 15.0 + side, b - d * 17.0 + side, c, 2.0)
		if on:
			var run := fposmod(float(beat) * 0.07 + float(k) * 0.3, 1.0)
			var q := (a + d * 15.0 + side).lerp(b - d * 17.0 + side, run)
			_root.draw_colored_polygon(PackedVector2Array([q + d * 6.0, q - d * 3.0 + Vector2(-d.y, d.x) * 5.0, q - d * 3.0 - Vector2(-d.y, d.x) * 5.0]), c)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var here := WhirlLayout.room(player.global_position) if player != null else 6
	for k in 7:
		var at := o + NODES[k]
		var me := k == here
		_root.draw_rect(Rect2(at - Vector2(13, 13), Vector2(26, 26)), Color("19152e"))
		_root.draw_rect(Rect2(at - Vector2(13, 13), Vector2(26, 26)), Color.WHITE if me and beat % 8 < 6 else LINE, false, 3.0 if me else 1.0)
		WhirlArt.emblem(_root, k, at, 2.0, WhirlArt.HUES[k])
		if tide.feather >= 0 and tide.feather_at == k:
			feather_icon(_root, at + Vector2(13, -13 - (2 if beat % 8 < 4 else 0)), tide.feather, 2.0)
	for k in 3: # as penas
		var at := o + Vector2(208, 32 + k * 32)
		var got := WhirlTide.feathers.has(k)
		var big := k == _stamp and _stamp_t > 0.0 and beat % 4 < 2
		_root.draw_rect(Rect2(at - Vector2(14, 14), Vector2(28, 28)).grow(2.0 if big else 0.0), PAPER if got else Color("39335c"), false, 2.0)
		feather_icon(_root, at, k if got else -1, 2.0)
	var title := ""
	var sub := ""
	if tide.storm:
		title = "SEMPRE ADIANTE"
		sub = "galeria alaga em %d s" % ceili(tide.flood_left) if tide.flood_warn > 0.0 else "a corrente leva para fora"
	elif until < 6.0:
		title = "VÃO TROCAR! %d" % ceili(until)
		sub = "parados, não levam" if not on else "perdendo força"
	else:
		title = "trocam em %d s" % ceili(until)
		sub = "siga a pena" if tide.feather >= 0 else "%d de 3 penas" % WhirlTide.feathers.size()
	_text(title, o + Vector2(12, 151), 15, WARN if soon else Color.WHITE)
	_text(sub, o + Vector2(12, 168), 12, PAPER)


func _draw_arena(beat: int) -> void:
	var size := Vector2(236, 92)
	var box := Rect2(FOOT.x, _root.size.y - FOOT.y - size.y, size.x, size.y)
	var until := float(_w.call("until_swap"))
	var on := float(_w.call("power")) > 0.0
	_root.draw_rect(box, INK)
	_root.draw_rect(box, WARN if until < 5.0 and beat % 6 < 4 else LINE, false, 3.0)
	_text("símbolo igual: mesma água" if on else "TROCANDO DE PAR", box.position + Vector2(12, 24), 14, Color.WHITE if on else WARN)
	_text("Aeroblasto no redemoinho volta nele", box.position + Vector2(12, 42), 11, PAPER)
	var wait: PackedFloat32Array = _w.get("feather_t")
	for k in 3:
		var at := box.position + Vector2(30 + k * 70, 68)
		var there := int(_w.get("feather")) == k
		_root.draw_rect(Rect2(at - Vector2(15, 14), Vector2(30, 28)), WARN if there and beat % 6 < 4 else Color("39335c"), false, 2.0)
		feather_icon(_root, at, k if there else -1, 2.0)
		_text("vá!" if there else "%d s" % ceili(wait[k]), at + Vector2(18, 5), 11, PAPER)


## Pena de 9 × 11 com o sinal da ave (raio, floco, chama); k < 0: apagada.
static func feather_icon(on: CanvasItem, at: Vector2, k: int, px: float) -> void:
	const ROWS: Array[String] = ["......##.", ".....####", "....####.", "...##.##.", "..##.###.", "..#.###..", ".##.##...", ".#.##....", ".##......", "#........", "#........"]
	var c := Color("5a5280") if k < 0 else WhirlTide.FEATHER_HUES[k]
	var o := (at - Vector2(9, 11) * px * 0.5).round()
	for pass_ in 2:
		for y in ROWS.size():
			for x in 9:
				if ROWS[y][x] == "#":
					var r := Rect2(o + Vector2(x, y) * px, Vector2(px, px))
					on.draw_rect(r.grow(1.5) if pass_ == 0 else r, Color(0.03, 0.03, 0.07) if pass_ == 0 else (c if (x + y) % 3 else c.lightened(0.45)))


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	_root.draw_string_outline(_font, at.round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("0a0b10"))
	_root.draw_string(_font, at.round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
