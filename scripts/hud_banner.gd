extends HudPiece

## Aviso da run (HUD da run, plano 2026-12-03-hud-da-run): uma plaquinha de madeira com fitas nas pontas, acima
## do meio da tela, que abre (desdobra na vertical, com um pequeno passo além) ao chegar e fecha ao sair.
## O texto vem de SliceHud.show_banner(texto, tom): "Maré de Pokémon!", "Mewtwo apareceu!", a fenda e o lendário.
## Uma quebra de linha separa o título da linha de baixo. O tom muda a cor do título e das fitas.

const AT := 0.3 ## altura do centro da placa, em fração da tela (como o aviso antigo)
const IN_TIME := 0.24
const OUT_TIME := 0.2
const TONE := {
	"": Color("ffe27a"), "tide": Color("ffae5a"), "boss": Color("e0b8ff"), "rift": Color("d9c2ff"), "shiny": Color("bdf2ff"),
}
const RIBBON := {
	"": Color("b8862a"), "tide": Color("c0581f"), "boss": Color("7a3fa8"), "rift": Color("5a2f9a"), "shiny": Color("3a9cc8"),
}
## Tom "shiny" (plano shinies, S7): no lugar dos losangos, estrelinhas douradas de 4 pontas que piscam, e cintilas em volta da placa.
const SHINY_GOLD := Color("ffd86a")
const SHINY_TWINKLE := 3.2 ## batidas por segundo do piscar
## Cintilas em volta da placa: posição em fração do retângulo (x, y) e fase.
const SHINY_SPOTS: Array[Vector3] = [Vector3(0.08, -0.12, 0.0), Vector3(0.93, 1.1, 1.7), Vector3(0.62, -0.16, 3.1),
	Vector3(0.3, 1.14, 4.4), Vector3(1.03, 0.2, 2.3)]

var _target := ""
var _title := ""
var _sub := ""
var _tone := ""
var _phase := "" ## "", "in", "hold", "out"
var _t := 0.0
var _w := 0.0
var _h := 0.0
var _clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Título que está na tela ("" sem aviso), para os checks.
func shown_title() -> String:
	return _title if _phase == "in" or _phase == "hold" else ""


func tick(delta: float) -> void:
	var want := str(hud.banner_text)
	if want != _target:
		_target = want
		if want == "":
			if _phase == "in" or _phase == "hold":
				_phase = "out"
				_t = 0.0
		else:
			var cut := want.find("\n")
			_title = want if cut < 0 else want.substr(0, cut)
			_sub = "" if cut < 0 else want.substr(cut + 1)
			_tone = str(hud.banner_tone) if TONE.has(str(hud.banner_tone)) else ""
			_w = maxf(HudKit.text_width(UiStyle.bold, _title, 20) + 88.0, HudKit.text_width(UiStyle.regular, _sub, 10) + 56.0)
			_w = ceilf(_w / HudKit.PX) * HudKit.PX
			_h = 46.0 if _sub == "" else 62.0
			_phase = "in"
			_t = 0.0
		queue_redraw()
	if _tone == "shiny" and _phase != "":
		_clock += delta
		queue_redraw()
	if _phase == "in" or _phase == "out":
		_t += delta
		var dur := IN_TIME if _phase == "in" else OUT_TIME
		if _t >= dur:
			_phase = "hold" if _phase == "in" else ""
		queue_redraw()


func _draw() -> void:
	if _phase == "":
		return
	HudKit.paint(_paint)


## Uma passada (HudKit.pass_id): formas, contornos ou textos.
func _paint() -> void:
	var open := 1.0
	if _phase == "in":
		var u := clampf(_t / IN_TIME, 0.0, 1.0)
		open = u / 0.6 * 1.1 if u < 0.6 else lerpf(1.1, 1.0, (u - 0.6) / 0.4)
	elif _phase == "out":
		open = 1.0 - clampf(_t / OUT_TIME, 0.0, 1.0)
	if open <= 0.01:
		return
	var center := Vector2(roundf(size.x * 0.5), roundf(size.y * AT))
	# Na Liga a arena inteira fica visível. Deixa livre a entrada do adversário no norte.
	var fit := 1.0
	if hud.finale_up and hud.run != null and hud.run.get("league_stage") != null and int(hud.run.get("league_stage")) >= 0:
		var margin := 0.5 * (size.x - size.y * 0.69)
		if margin > 240.0:
			fit = minf(0.86, (margin - 20.0) / (_w + 44.0))
			center = Vector2(roundf(margin * 0.5), roundf(size.y * 0.36))
	draw_set_transform(center, 0.0, Vector2(fit, fit * open))
	var tone: Color = TONE[_tone]
	var r := Rect2(-_w * 0.5, -_h * 0.5, _w, _h)
	var ty := r.position.y + 30.0
	if HudKit.shapes():
		var ribbon: Color = RIBBON[_tone]
		_ribbon(r, -1.0, ribbon)
		_ribbon(r, 1.0, ribbon)
	HudKit.plate(self, r)
	if HudKit.shapes():
		var half := HudKit.text_width(UiStyle.bold, _title, 20) * 0.5
		if _tone == "shiny":
			_star(Vector2(-(half + 18.0), ty - 8.0), 7.0 + 1.5 * sin(_clock * SHINY_TWINKLE))
			_star(Vector2(half + 18.0, ty - 8.0), 7.0 + 1.5 * sin(_clock * SHINY_TWINKLE + PI))
			for spot in SHINY_SPOTS:
				var k := maxf(0.0, sin(_clock * SHINY_TWINKLE * 0.7 + spot.z))
				if k > 0.15:
					_star(r.position + r.size * Vector2(spot.x, spot.y), 5.0 * k, false)
		else:
			_diamond(Vector2(-(half + 16.0), ty - 8.0), tone)
			_diamond(Vector2(half + 16.0, ty - 8.0), tone)
	HudKit.text(self, UiStyle.bold, Vector2(0, ty), _title, 20, tone, 1, 4)
	if _sub != "":
		HudKit.text(self, UiStyle.regular, Vector2(0, ty + 18.0), _sub, 10, UiStyle.TEXT, 1, 0)
	draw_set_transform(Vector2.ZERO)


## Losango de enfeite ao lado do título.
func _diamond(d: Vector2, tone: Color) -> void:
	draw_rect(Rect2(d - Vector2(HudKit.PX * 1.5, HudKit.PX * 1.5), Vector2(HudKit.PX * 3.0, HudKit.PX * 3.0)), HudKit.INK)
	draw_rect(Rect2(d - Vector2(HudKit.PX * 0.5, HudKit.PX * 0.5), Vector2(HudKit.PX, HudKit.PX)), tone)


## Estrelinha de 4 pontas (tom "shiny"): contorno de tinta, ouro e miolo claro. `ink` = false só o brilho (cintila solta).
func _star(o: Vector2, r: float, ink := true) -> void:
	if ink:
		_star_poly(o, r + HudKit.PX, HudKit.INK)
	_star_poly(o, r, SHINY_GOLD)
	_star_poly(o, r * 0.45, Color(1.0, 0.98, 0.88))


func _star_poly(o: Vector2, r: float, col: Color) -> void:
	var w := r * 0.3
	draw_colored_polygon(PackedVector2Array([o + Vector2(0, -r), o + Vector2(w, -w), o + Vector2(r, 0), o + Vector2(w, w),
		o + Vector2(0, r), o + Vector2(-w, w), o + Vector2(-r, 0), o + Vector2(-w, -w)]), col)


## Fita presa atrás da ponta da placa, com o corte em V.
func _ribbon(r: Rect2, side: float, col: Color) -> void:
	var edge := r.end.x - 6.0 if side > 0.0 else r.position.x + 6.0
	var tip := edge + side * 26.0
	var top := r.position.y + 10.0
	var bot := r.end.y - 10.0
	var pts := PackedVector2Array([
		Vector2(edge, top), Vector2(tip, top), Vector2(tip - side * 8.0, (top + bot) * 0.5),
		Vector2(tip, bot), Vector2(edge, bot)])
	draw_colored_polygon(_grow(pts, side), HudKit.INK)
	draw_colored_polygon(pts, col)
	draw_rect(Rect2(minf(edge, tip), top, absf(tip - edge), HudKit.PX), col.lightened(0.3))


## Contorno de tinta da fita: o mesmo desenho 2 px maior.
func _grow(pts: PackedVector2Array, side: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := HudKit.PX
	out.append(pts[0] + Vector2(0, -p))
	out.append(pts[1] + Vector2(side * p, -p))
	out.append(pts[2] + Vector2(-side * p, 0))
	out.append(pts[3] + Vector2(side * p, p))
	out.append(pts[4] + Vector2(0, p))
	return out
