class_name ShieldBubble
extends Node2D

## Bolha do Escudo Brilhante em volta do Pokémon (plano 2026-12-08-itens, A4), no estilo do aro do altar (power_ring.gd):
## véu de luz bem fraco, contorno claro com contorno escuro por baixo, um reflexo que gira em cima e quatro brilhos que
## correm pela borda. Ao acender, a bolha abre de pequena com um clarão; nos últimos BLINK s pisca; ao acabar, encolhe
## e some em FADE s. Peça única do jogador (CLAUDE.md 1.1): lê `shield_t` do dono por quadro só enquanto está acesa;
## apagada, para de processar. Quem acende é a HUD ao ouvir ActiveBag.used (hud_actives.gd); nada é alocado por quadro.

const CENTER := Vector2(0.0, -6.0) ## do nó do jogador até o meio do corpo
const R := 25.0
const WIDTH := 2.0
const COLOR := Color("8fe0ff")
const BLINK := 1.5
const OPEN_TIME := 0.25
const FADE := 0.25
const SPARKS := 4
const SEGMENTS := 36
const SHEEN := 0.9 ## rad/s do reflexo

var active := false
var _host: Node2D
var _clock := 0.0
var _open := 0.0
var _fade := 0.0
var _pts := PackedVector2Array()


## A bolha do jogador `player` (criada na primeira vez, como filha dele).
static func of(player: Node2D) -> ShieldBubble:
	var b := player.get_node_or_null("ShieldBubble") as ShieldBubble
	if b == null:
		b = ShieldBubble.new()
		b.name = "ShieldBubble"
		player.add_child(b)
	return b


func ignite() -> void:
	_open = OPEN_TIME
	_fade = 1.0
	active = true
	visible = true
	set_process(true)


func _ready() -> void:
	z_index = 2
	_host = get_parent() as Node2D
	_pts.resize(SEGMENTS + 1)
	set_process(active)
	visible = active


func _process(delta: float) -> void:
	_clock += delta
	_open = maxf(0.0, _open - delta)
	var left: float = _host.get(&"shield_t") if _host else 0.0
	if left > 0.0:
		_fade = 1.0
	else:
		_fade = maxf(0.0, _fade - delta / FADE)
		if _fade <= 0.0:
			active = false
			visible = false
			set_process(false)
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var left: float = _host.get(&"shield_t") if _host else 0.0
	var k := _fade
	if left > 0.0 and left < BLINK and fmod(_clock * 7.0, 1.0) < 0.35:
		k *= 0.4
	var grow := 1.0 - pow(_open / OPEN_TIME, 2.0)
	var flash := _open / OPEN_TIME
	# Ao acabar, a bolha encolhe enquanto some.
	var r := R * lerpf(0.55, 1.0, grow) * lerpf(0.8, 1.0, _fade)
	draw_circle(CENTER, r, Color(COLOR, (0.1 + 0.3 * flash) * k))
	draw_circle(CENTER, r * 0.55, Color(COLOR.lightened(0.5), 0.06 * k))
	for i in SEGMENTS + 1:
		var t := float(i) * TAU / float(SEGMENTS)
		_pts[i] = CENTER + Vector2(cos(t), sin(t)) * r
	draw_polyline(_pts, Color(COLOR.darkened(0.7), 0.6 * k), WIDTH + 2.0)
	draw_polyline(_pts, Color(COLOR.lightened(0.2 + 0.5 * flash), minf(1.0, 0.8 + flash) * k), WIDTH)
	# Reflexo que gira devagar em cima da bolha (arco curto, branco).
	var a0 := -2.5 + sin(_clock * SHEEN) * 0.35
	draw_arc(CENTER, r - 4.0, a0, a0 + 0.9, 8, Color(1, 1, 1, 0.75 * k), 2.0)
	# Brilhos que correm pela borda (quadradinhos de 2 px de arte).
	for i in SPARKS:
		var ang := -_clock * 2.2 + float(i) * TAU / float(SPARKS)
		var p := (CENTER + Vector2(cos(ang), sin(ang)) * r).round()
		draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(1, 1, 1, k))
