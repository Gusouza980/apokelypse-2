extends Node2D

## Marcador do companheiro em campo (plano companheiros-captura, T5; web: run-ally.js drawPartnerRing/drawPartnerMark),
## em pixel art na grade de HudKit.PX: um anel verde pulsando no chão, sob o sprite (o jogador reconhece o seu
## companheiro no meio da horda), uma setinha verde balançando sobre a cabeça e, quando o modo muda, uma plaquinha com
## o ícone e o nome do modo que sobe, fica ~1,5 s e some. Filho do RunAlly (um por companheiro, no máximo 2); o anel é
## um nó interno com z relativo abaixo do sprite. Redesenha só quando o degrau da animação muda; sem alocar por quadro.

const PX := HudKit.PX
## Anel do chão: raio horizontal (px de mundo), achatamento, pontos e período do pulso (s).
const RING_RX := 18.0
const RING_FLAT := 0.42
const RING_DOTS := 28
const RING_PERIOD := 2.4
## Setinha: quanto acima da cabeça (px) e período do balanço (s).
const ARROW_UP := 8.0
const BOB_PERIOD := 1.6
## Plaquinha do modo: quanto acima da cabeça e quanto sobe ao entrar.
const BADGE_UP := 22.0
const BADGE_RISE := 8.0

var _ally: Node2D
var _sprite: Node2D
var _ring: Ring
var _marker := Color("7dffb0")
var _t := 0.0
var _ended := false
var _head := 40.0
var _bob := 0
var _pulse := 0
# Plaquinha do modo.
var _flash := 0.0 ## tempo que falta (s)
var _flash_time := 1.5
var _fade_in := 0.12
var _fade_out := 0.35
var _mode := 0
var _mode_label := ""
var _mode_color := Color.WHITE
var _mode_icon: Texture2D
var _badge_w := 0.0
var _cfg: Dictionary = {}


func bind(ally: Node2D, sprite: Node2D) -> void:
	add_to_group("field_marker") # some no fim da run (RunDirector.hide_for_end)
	_ally = ally
	_sprite = sprite
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cfg = AllyRoll.data().get("hud", {})
	_marker = Color(str(_cfg.get("marker", "#7dffb0")))
	_flash_time = float(_cfg.get("mode_flash", 1.5))
	_fade_in = float(_cfg.get("fade_in", 0.12))
	_fade_out = float(_cfg.get("fade_out", 0.35))
	_t = float(int(ally.get("slot_index"))) * 1.7
	_ring = Ring.new()
	_ring.view = self
	_ring.z_index = -4 # relativo: 3 − 4 = −1, junto da sombra, sob o sprite
	_ring.name = "Anel"
	add_child(_ring)
	# Segue com a árvore pausada só para sumir junto do sprite (a cena de evolução esconde o companheiro).
	process_mode = Node.PROCESS_MODE_ALWAYS


## O RunAlly avisa que o modo mudou: mostra a plaquinha do modo novo.
func mode_changed(mode: int) -> void:
	_mode = mode
	_mode_label = RunAlly.MODE_NAMES[mode].to_upper()
	var colors: Array = _cfg.get("mode_colors", [])
	var icons: Array = _cfg.get("mode_icons", [])
	_mode_color = Color(str(colors[mode])) if mode < colors.size() else Color.WHITE
	_mode_icon = UiIcons.stat_icon(str(icons[mode])) if mode < icons.size() else null
	_badge_w = roundf((24.0 + PX * 2.0 + HudKit.text_width(UiStyle.bold, _mode_label, 10) + PX * 8.0) / PX) * PX
	_flash = _flash_time
	queue_redraw()


## Plaquinha do modo à mostra (para checks e capturas).
## Fim de run (RunDirector.hide_for_end): o marcador some de vez (a cena só sai trocando de cena).
func hide_for_end() -> void:
	_ended = true
	visible = false


func badge_visible() -> bool:
	return _flash > 0.0


func _process(delta: float) -> void:
	if _ally == null or _ended:
		return
	var on := _sprite == null or _sprite.visible
	if visible != on:
		visible = on
	if not on or get_tree().paused:
		return
	_t += delta
	var dirty := false
	if _sprite:
		var head := maxf(24.0, -_sprite.position.y * 0.92)
		if absf(head - _head) >= PX * 0.5:
			_head = head
			dirty = true
	var bob := roundi(sin(_t * TAU / BOB_PERIOD) * 1.5)
	var pulse := roundi((0.5 + 0.5 * sin(_t * TAU / RING_PERIOD)) * 4.0)
	if bob != _bob:
		_bob = bob
		dirty = true
	if pulse != _pulse:
		_pulse = pulse
		_ring.queue_redraw()
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	_draw_arrow()
	if _flash > 0.0:
		_draw_badge()


## Setinha verde de 3 linhas de px de arte com contorno de tinta, balançando acima da cabeça.
func _draw_arrow() -> void:
	var tip := _snap(Vector2(0.0, -_head - ARROW_UP + float(_bob) * PX))
	for row in 3:
		var w := float(row * 2 + 1) * PX
		draw_rect(Rect2(tip.x + PX * 0.5 - w * 0.5 - PX, tip.y - float(row) * PX - PX, w + PX * 2.0, PX * 2.0), HudKit.INK)
	for row in 3:
		var w := float(row * 2 + 1) * PX
		draw_rect(Rect2(tip.x + PX * 0.5 - w * 0.5, tip.y - float(row) * PX, w, PX), _marker if row > 0 else _marker.darkened(0.35))


## Plaquinha do modo: entra subindo, segura, some no fim.
func _draw_badge() -> void:
	var age := _flash_time - _flash
	var a := 1.0
	if age < _fade_in:
		a = age / maxf(_fade_in, 0.001)
	elif _flash < _fade_out:
		a = _flash / maxf(_fade_out, 0.001)
	var rise := BADGE_RISE * (1.0 - clampf(age / maxf(_fade_in * 2.0, 0.001), 0.0, 1.0))
	var h := 28.0
	var pos := _snap(Vector2(-_badge_w * 0.5, -_head - BADGE_UP - h + rise))
	var r := Rect2(pos, Vector2(_badge_w, h))
	draw_rect(Rect2(r.position + Vector2(PX, PX), r.size), Color(HudKit.SHADOW, HudKit.SHADOW.a * a))
	draw_rect(r, Color(HudKit.INK, a))
	draw_rect(r.grow(-PX), Color(_mode_color.darkened(0.78), 0.95 * a))
	draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(r.size.x - PX * 2.0, PX)), Color(_mode_color, a))
	draw_rect(Rect2(r.position.x + PX, r.end.y - PX * 2.0, r.size.x - PX * 2.0, PX), Color(_mode_color.darkened(0.4), a))
	if _mode_icon:
		draw_texture_rect(_mode_icon, Rect2(pos + Vector2(PX * 3.0, 2.0), Vector2(24, 24)), false, Color(1, 1, 1, a))
	var tx := pos + Vector2(PX * 3.0 + 24.0 + PX * 2.0, 18.0)
	draw_string_outline(UiStyle.bold, tx, _mode_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(HudKit.INK, a))
	draw_string(UiStyle.bold, tx, _mode_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(_mode_color.lightened(0.3), a))


## Anel do chão (sob o sprite): pontos de px em elipse, com o brilho pulsando.
func draw_ring(ci: CanvasItem) -> void:
	var grow := float(_pulse) * 0.5
	var rx := RING_RX + grow
	var ry := rx * RING_FLAT
	var c := Color(_marker, 0.7 + float(_pulse) * 0.075)
	for i in RING_DOTS:
		var ang := TAU * float(i) / float(RING_DOTS)
		var p := _snap(Vector2(cos(ang) * rx, 2.0 + sin(ang) * ry))
		ci.draw_rect(Rect2(p - Vector2(PX * 0.5, PX * 0.5), Vector2(PX * 2.0, PX * 2.0)), Color(0, 0, 0, 0.45))
	for i in RING_DOTS:
		var ang := TAU * float(i) / float(RING_DOTS)
		var p := _snap(Vector2(cos(ang) * rx, 2.0 + sin(ang) * ry))
		ci.draw_rect(Rect2(p, Vector2(PX, PX)), c)


func _snap(p: Vector2) -> Vector2:
	return Vector2(roundf(p.x / PX) * PX, roundf(p.y / PX) * PX)


## Nó do anel: desenha abaixo do sprite (z relativo) com os números da view.
class Ring extends Node2D:
	var view: Node2D

	func _draw() -> void:
		view.call("draw_ring", self)
