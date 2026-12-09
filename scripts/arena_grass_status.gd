extends Node2D

## Estado do jogador na arena de Planta (fatia K5c; scripts/arena_grass.gd): nó único que segue o jogador (VFX único,
## CLAUDE.md 1.1) e desenha, só quando há o que mostrar:
## - o pólen entrando: um anel no pé que enche enquanto ele fica numa nuvem (aviso antes da confusão);
## - confuso: pólen girando em volta da cabeça e o símbolo das setas trocadas (← →) com o arco do tempo que falta;
## - preso pela trepadeira: voltas de cipó em volta das pernas.

const HEAD := 46.0

var _mech: Node
var _player: Node2D
var _pollen := Color(0.95, 0.86, 0.38)
var _bright := Color(1.0, 0.96, 0.72)
var _vine := Color(0.2, 0.44, 0.16)
var _leaf := Color(0.56, 0.82, 0.38)
var _expo := 0.0
var _conf := 0.0
var _conf_max := 1.0
var _root := 0.0
var _t := 0.0


func setup(mech: Node, pollen: Color, bright: Color, vine: Color, leaf: Color) -> void:
	_mech = mech
	_pollen = pollen
	_bright = bright
	_vine = vine
	_leaf = leaf


## Chamado uma vez por tique pela mecânica.
func track(player: Node2D) -> void:
	_player = player
	if player == null or _mech == null:
		return
	var expo := float(_mech.call("exposure_k"))
	var conf := float(player.get("conf_t"))
	var root := float(_mech.get("root_left"))
	if conf > 0.0 and _conf <= 0.0:
		_conf_max = maxf(conf, 0.01)
	var busy := expo > 0.0 or conf > 0.0 or root > 0.0
	if busy or _expo > 0.0 or _conf > 0.0 or _root > 0.0:
		global_position = player.global_position
		_expo = expo
		_conf = conf
		_root = root
		queue_redraw()


func _process(delta: float) -> void:
	_t += delta


func _draw() -> void:
	if _expo > 0.0:
		# Anel de pólen no pé que enche: vazio cinza, cheio amarelo.
		draw_arc(Vector2(0, 4), 18.0, 0.0, TAU, 24, Color(0.1, 0.1, 0.05, 0.35), 4.0)
		draw_arc(Vector2(0, 4), 18.0, -PI * 0.5, -PI * 0.5 + TAU * _expo, 24, Color(_pollen, 0.95), 4.0)
	if _conf > 0.0:
		var head := Vector2(0, -HEAD)
		# Pólen girando em volta da cabeça.
		for k in 6:
			var a := _t * 4.0 + TAU * float(k) / 6.0
			var p := head + Vector2(cos(a) * 18.0, sin(a) * 6.0 + 8.0)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), _bright if k % 2 == 0 else _pollen)
		# Placa com as setas trocadas: fundo escuro, seta da direita em cima apontando para a esquerda e vice-versa.
		var box := Rect2(head + Vector2(-17, -30), Vector2(34, 20))
		draw_rect(box, Color(0.08, 0.07, 0.03, 0.85))
		draw_rect(box, _pollen, false, 2.0)
		var y0 := box.position.y + 6.0
		var y1 := box.position.y + 14.0
		_arrow(Vector2(box.end.x - 6, y0), Vector2(box.position.x + 6, y0))
		_arrow(Vector2(box.position.x + 6, y1), Vector2(box.end.x - 6, y1))
		# Tempo que falta: arco em volta da placa.
		var left := clampf(_conf / _conf_max, 0.0, 1.0)
		draw_arc(head + Vector2(0, -20), 24.0, -PI * 0.5, -PI * 0.5 + TAU * left, 28, Color(_bright, 0.9), 2.0)
	if _root > 0.0:
		# Voltas de cipó nas pernas, com folhas.
		for k in 3:
			var y := 2.0 - float(k) * 7.0
			draw_arc(Vector2(0, y), 13.0 - float(k), PI * 0.1, PI * 1.9, 14, _vine, 4.0)
			draw_arc(Vector2(0, y - 1.0), 13.0 - float(k), PI * 0.2, PI * 0.9, 8, _leaf, 2.0)
		draw_rect(Rect2(Vector2(10, -10), Vector2(5, 3)), _leaf)
		draw_rect(Rect2(Vector2(-15, -3), Vector2(5, 3)), _leaf)


func _arrow(from: Vector2, to: Vector2) -> void:
	draw_line(from, to, _bright, 2.0)
	var d := (to - from).normalized()
	var n := Vector2(-d.y, d.x)
	draw_line(to, to - d * 5.0 + n * 4.0, _bright, 2.0)
	draw_line(to, to - d * 5.0 - n * 4.0, _bright, 2.0)
