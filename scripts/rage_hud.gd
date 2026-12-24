class_name RageHud
extends CanvasLayer

## Painel do Lago da Fúria. No mapa: a régua com a água dentro, o nível de agora, até onde ela vai, quanto falta e o que fazer; ao
## lado, as três antenas (acesas, desligadas ou debaixo d'água) e o que elas valem. Na arena, só a régua e a contagem: a mesma
## leitura (`setup` recebe quem tem `tell`, `until_move`, `rising`, `level_k` e, no mapa, as antenas).

const INK := Color(0.035, 0.05, 0.075, 0.92)
const LINE := Color("5f7480")
const PAPER := Color("f0ece0")
const RED := Color("e8453c")
const WARN := Color("ffd35a")
const FOOT := Vector2(16, 66)
const BOX := Vector2(236, 132)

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


## 0 na baixa, 1 no alto da régua.
static func level_k(lv: float) -> float:
	return clampf(remap(lv, 0.22, 0.76, 0.0, 1.0), 0.0, 1.0)


func _draw_root() -> void:
	var beat := int(Time.get_ticks_msec() / 90)
	var tide := _w as RageTide
	var tell := float(_w.call("tell"))
	var rising := bool(_w.call("rising"))
	var until := float(_w.call("until_move"))
	var box := Rect2(FOOT.x, _root.size.y - FOOT.y - BOX.y, BOX.x, BOX.y)
	var hot := tell > 0.0 and beat % 6 < 4
	_root.draw_rect(box, INK)
	_root.draw_rect(box, (WARN if rising else PAPER) if hot else LINE, false, 3.0)
	_draw_gauge(Rect2(box.position + Vector2(12, 12), Vector2(56, 108)), beat, tell, rising)
	var x := box.position.x + 78.0
	var y := box.position.y
	var title := ""
	var sub := ""
	if tell <= 0.0:
		title = "MARÉ BAIXA" if rising else "MARÉ CHEIA"
		sub = "sobe em %d s" % ceili(until) if rising else "desce em %d s" % ceili(until)
	elif until > 0.0:
		title = "VAI SUBIR! %d" % ceili(until) if rising else "VAI BAIXAR %d" % ceili(until)
		sub = "saia das listras" if rising else "a areia vai abrir"
	else:
		title = "SUBINDO!" if rising else "BAIXANDO"
		sub = "ilha, margem ou cais" if rising else "vá às antenas" if tide != null and tide.antennas_left() > 0 else "os bancos abrem"
	_text(title, Vector2(x, y + 26), 17, WARN if tell > 0.0 and rising else Color.WHITE)
	_text(sub, Vector2(x, y + 45), 13, PAPER)
	if tide == null:
		_text("na baixa ele encalha" if rising == false else "na cheia, fuja da água", Vector2(x, y + 72), 12, Color("a9bcc2"))
		_text("acerte-o na areia", Vector2(x, y + 90), 12, Color("a9bcc2"))
		return
	for i in 3:
		_draw_antenna(tide, i, Rect2(x + i * 50.0, y + 56, 44, 44), beat)
	var n := RageTide.antennas_off.size()
	var foot := "sinal: horda furiosa" if tide.signal_on else "antenas em silêncio"
	if n > 0:
		foot = "Gyarados −%d%% de vida" % (n * int(float(tide._a["boss_k"]) * 100.0))
	_text(foot, Vector2(x, y + 119), 12, PAPER if n > 0 else RED)


func _draw_gauge(r: Rect2, beat: int, tell: float, rising: bool) -> void:
	_root.draw_rect(r.grow(2.0), Color("0a0d12"))
	_root.draw_rect(r, Color("2a211d"))
	var pole := Rect2(r.position + Vector2(20, 0), Vector2(18, r.size.y))
	_root.draw_rect(pole, Color("967f69"))
	for q in 9: # riscos da régua
		var yy := r.position.y + 6.0 + q * 12.0
		_root.draw_rect(Rect2(pole.position.x, yy, 18 if q % 4 == 0 else 9, 3), Color("3a2a24"))
	var k := level_k(RageLayout.level if _w is RageTide else float(_w.get("level")))
	var top := roundf(r.end.y - 8.0 - (r.size.y - 22.0) * k)
	_root.draw_rect(Rect2(r.position.x, top, r.size.x, r.end.y - top), Color(0.10, 0.27, 0.34, 0.86))
	for q in 7: # crista
		_root.draw_rect(Rect2(r.position.x + q * 8.0, top + (2.0 if (q + beat / 3) % 2 else 0.0), 8, 3), Color("ccdfe0"))
	if tell > 0.0: # até onde vai, e para que lado
		var goal := roundf(r.end.y - 8.0 - (r.size.y - 22.0) * level_k(float(_w.get("next_level"))))
		if beat % 4 < 3:
			_root.draw_rect(Rect2(r.position.x - 6, goal - 2, r.size.x + 12, 5), Color("0a0d12"))
			_root.draw_rect(Rect2(r.position.x - 4, goal - 1, r.size.x + 8, 3), WARN if rising else PAPER)
		var d := Vector2.UP if rising else Vector2.DOWN
		var mid := Vector2(r.get_center().x + 1, (top + goal) * 0.5)
		BurnedMarks.chevron(_root, mid + d * float(beat % 4) * 2.0, d, Color.WHITE, 9.0)


func _draw_antenna(tide: RageTide, i: int, box: Rect2, beat: int) -> void:
	var off := RageTide.antennas_off.has(i)
	var open := tide.reachable(i)
	_root.draw_rect(box, Color("161d26"))
	var big := i == _stamp and _stamp_t > 0.0 and beat % 4 < 2
	_root.draw_rect(box.grow(3.0 if big else 0.0), PAPER if off or big else (RED if tide.signal_on else LINE), false, 2.0)
	var c := Color("7d8a92") if off else PAPER
	var m := box.position + Vector2(22, 0)
	_root.draw_line(m + Vector2(0, 10), m + Vector2(-9, 36), c, 3.0)
	_root.draw_line(m + Vector2(0, 10), m + Vector2(9, 36), c, 3.0)
	_root.draw_line(m + Vector2(-6, 27), m + Vector2(6, 27), c, 2.0)
	if off: # riscada
		_root.draw_line(box.position + Vector2(7, 7), box.end - Vector2(7, 7), Color("0a0d12"), 9.0)
		_root.draw_line(box.position + Vector2(7, 7), box.end - Vector2(7, 7), PAPER, 4.0)
		return
	if tide.signal_on and beat % 8 < 5: # ondas do sinal
		for s: float in [-1.0, 1.0]:
			_root.draw_line(m + Vector2(s * 7, 5), m + Vector2(s * 10, 13), RED, 3.0)
			_root.draw_line(m + Vector2(s * 13, 3), m + Vector2(s * 17, 14), RED, 3.0)
	if not open: # debaixo d'água
		_root.draw_rect(Rect2(box.position + Vector2(2, 28), Vector2(40, 14)), Color(0.10, 0.27, 0.34, 0.9))
		for q in 5:
			_root.draw_rect(Rect2(box.position + Vector2(2 + q * 8, 26 + (q + beat / 3) % 2 * 2), Vector2(8, 3)), Color("ccdfe0"))
	elif tide.near_antenna == i:
		_root.draw_rect(Rect2(box.position + Vector2(3, 38), Vector2(38.0 * clampf(tide.hold[i] / float(tide._a["hold_s"]), 0.0, 1.0), 4)), Color.WHITE)


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	_root.draw_string_outline(_font, at.round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("0a0b10"))
	_root.draw_string(_font, at.round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
