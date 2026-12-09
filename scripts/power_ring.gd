class_name PowerRing
extends Node2D

## Aro do poder do altar sob os pés do Pokémon (plano 2026-12-08-altares-fontes-armadilhas, P3; web player.js 822–829:
## elipse sob os pés, alfa 0,35 ± 0,15, traço 3). Aqui, além do aro: um miolo de luz bem fraco, quatro brilhos que
## correm pela elipse e, ao acender, o aro abre de pequeno com um clarão. Nos últimos BLINK s pisca (vai acabar).
## Peça única do jogador (CLAUDE.md 1.1): lê `power` e `power_t` do dono a cada quadro enquanto está aceso; apagado,
## para de processar. Quem acende é o altar (ignite); nada é alocado por quadro.

const GROUND_Y := 11.0 ## dos pés (a BuffAura usa 14, um pouco abaixo; aqui o aro abraça os pés)
const RX := 24.0
const RY := 10.0
const WIDTH := 3.0
## Web: alfa 0,35 ± 0,15. Aqui mais forte (desvio intencional): a gradação de cor da clareira (CanvasModulate)
## escurece o aro e no chão de grama ele sumia.
const ALPHA := 0.6
const ALPHA_PULSE := 0.2
const PULSE := 4.0 ## rad/s
const BLINK := 3.0
const OPEN_TIME := 0.35
const FADE := 0.3
const SPARKS := 4
const SEGMENTS := 40

var _pts := PackedVector2Array() ## elipse do aro, reescrita a cada desenho (sem alocar)

var active := false ## o aro está à mostra (com o poder ou apagando)
var _host: Node2D
var _color := Color.WHITE
var _clock := 0.0
var _open := 0.0
var _fade := 0.0


## O aro do jogador `player` (criado na primeira vez, como filho dele).
static func of(player: Node2D) -> PowerRing:
	var ring := player.get_node_or_null("PowerRing") as PowerRing
	if ring == null:
		ring = PowerRing.new()
		ring.name = "PowerRing"
		player.add_child(ring)
	return ring


## Acende (ou troca a cor) com o poder que o dono acabou de ganhar.
func ignite() -> void:
	_open = OPEN_TIME
	_fade = 1.0
	active = true
	set_process(true)


func _ready() -> void:
	z_index = -1
	_host = get_parent() as Node2D
	_pts.resize(SEGMENTS + 1)
	set_process(active)


func _process(delta: float) -> void:
	_clock += delta
	_open = maxf(0.0, _open - delta)
	var id: int = _host.get(&"power") if _host else -1
	if id >= 0 and id < Specials.power_color.size():
		_color = Specials.power_color[id]
		_fade = 1.0
	else:
		_fade = maxf(0.0, _fade - delta / FADE)
		if _fade <= 0.0:
			active = false
			set_process(false)
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var left: float = _host.get(&"power_t") if _host else 0.0
	var k := _fade
	if left > 0.0 and left < BLINK and fmod(_clock * 6.0, 1.0) < 0.35:
		k *= 0.35
	var grow := 1.0 - pow(_open / OPEN_TIME, 2.0)
	var flash := _open / OPEN_TIME
	var rx := RX * lerpf(0.45, 1.0, grow)
	var a := (ALPHA + ALPHA_PULSE * sin(_clock * PULSE)) * k
	var ry := rx * RY / RX
	draw_set_transform(Vector2(0.0, GROUND_Y), 0.0, Vector2(1.0, RY / RX))
	draw_circle(Vector2.ZERO, rx, Color(_color, (0.16 + 0.35 * flash) * k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# O traço sem escala (a elipse em pontos), para ter WIDTH px em toda a volta; contorno escuro por baixo.
	for i in SEGMENTS + 1:
		var t := float(i) * TAU / float(SEGMENTS)
		_pts[i] = Vector2(cos(t) * rx, GROUND_Y + sin(t) * ry)
	draw_polyline(_pts, Color(_color.darkened(0.7), minf(1.0, a + flash) * 0.7), WIDTH + 2.0)
	draw_polyline(_pts, Color(_color.lightened(0.1 + 0.5 * flash), minf(1.0, a + flash)), WIDTH)
	# Brilhos que correm pela elipse (quadradinhos de 2 px, no traço da pixel art).
	for i in SPARKS:
		var ang := _clock * 1.7 + float(i) * TAU / float(SPARKS)
		var p := Vector2(cos(ang) * rx, GROUND_Y + sin(ang) * ry).round()
		draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(_color.lightened(0.7), k))
