extends HudPiece

## Dicas de teclas do começo da run (HUD da run, plano 2026-12-03-hud-da-run): keycaps como as do rodapé do
## menu de pausa, logo acima do dock, nos primeiros SHOW_FOR s; somem num esmaecer de FADE s.

const SHOW_FOR := 14.0 ## como a dica antiga (hud_paint: some aos 14 s)
const FADE := 1.0
const ABOVE_DOCK := 44.0 ## da base da tela até a linha das teclas, acima das plaquinhas do dock
const KEYS: Array[Dictionary] = [
	{"keys": ["W", "A", "S", "D"], "text": "ANDAR"},
	{"keys": ["Q"], "text": "MIRA"},
	{"keys": ["ESC"], "text": "PAUSA"},
]

var _width := 0.0
var _alpha := -1.0


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	_width = _layout(false)
	offset_left = -roundf(_width * 0.5)
	offset_right = offset_left + _width
	var dock_top := 10.0 + preload("res://scripts/hud_dock.gd").HEIGHT
	offset_bottom = -dock_top - ABOVE_DOCK + 22.0
	offset_top = offset_bottom - 22.0


func tick(_delta: float) -> void:
	var r: Node = hud.run
	var t := float(r.get("time")) if r else 0.0
	var a := clampf((SHOW_FOR - t) / FADE, 0.0, 1.0)
	# Só com a partida correndo: não briga com as teclas da subida de nível nem do menu de pausa.
	if r == null or str(r.get("state")) != "playing":
		a = 0.0
	if a != _alpha:
		_alpha = a
		modulate.a = a
		visible = a > 0.0


func _draw() -> void:
	HudKit.paint(_paint)


func _paint() -> void:
	_layout(true)


## Mede (draw = false) ou desenha a linha de teclas; devolve a largura.
func _layout(draw: bool) -> float:
	var x := 0.0
	for i in KEYS.size():
		var spec: Dictionary = KEYS[i]
		if i > 0:
			x += 18.0
		for key: String in spec["keys"]:
			if draw:
				x += HudKit.keycap(self, Vector2(x, 0), key, 10) + 2.0
			else:
				x += maxf(20.0, HudKit.text_width(UiStyle.bold, key, 10) + HudKit.PX * 6.0) + 2.0
		x += 4.0
		var label := str(spec["text"])
		if draw:
			HudKit.text(self, UiStyle.bold, Vector2(x, 15.0), label, 10, UiStyle.TEXT, 0, 4)
		x += HudKit.text_width(UiStyle.bold, label, 10)
	return x
