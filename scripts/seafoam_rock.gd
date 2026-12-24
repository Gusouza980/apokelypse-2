class_name SeafoamRock
extends Node2D

## Pedra que represa um canal das Ilhas Espuma (peça única; quem decide é o SeafoamTide). Anda num trilho reto, só para a
## frente, enquanto o jogador anda contra ela. É obstáculo de corpo, tiro e caminho.
## Desenho (S3v): o bloco fica na altura do chão e a silhueta entra na profundidade do ClearingMap, como o gerador da Usina. O
## sulco com as setas e o rastro raspado são do piso (terrain_seafoam.gdshaderinc): daqui saem `gone` e `called`. Ao cair,
## a pedra afunda em passos e o gelo se amontoa de margem a margem; a água congela rio abaixo a partir dela (`front`).

const PLAYER_R := 12.0
const TIP := 70.0 ## px do fim em que ela já pende para a água e cai sozinha
const STEP := 4.0 ## px entre duas atualizações do obstáculo (cada uma refaz a máscara)
const Parts := preload("res://scripts/fx_particles.gd")
const CALL_R := 230.0 ## px em que as setas do sulco acendem
const CHIP_S := 0.16
const SINK: Array[int] = [-5, -1, 5, 3, 4] ## px de arte por quadro da queda
const SINK_S := 0.08
const FREEZE := 330.0 ## px de arte por s da frente do gelo
const FROZEN := 1.0e6

var canal := 0
var from := Vector2.ZERO
var to := Vector2.ZERO
var gone := 0.0 ## px já andados
var done := false
var radius := 26.0
var speed := 62.0
var pushing := false
var called := false ## jogador perto, pedra ainda parada
var front := -1.0 ## px de arte já congelados rio abaixo (-1: canal cheio; FROZEN: tudo)
var _dir := Vector2.RIGHT
var _len := 1.0
var _obstacle := 0
var _set_at := 0.0
var _chip_t := 0.0
var _fall_t := 0.0
var _shake := 0


func setup(i: int, r: float, spd: float) -> void:
	canal = i
	radius = r
	speed = spd
	from = SeafoamLayout.ROCK_FROM[i]
	to = SeafoamLayout.ROCK_TO[i]
	_dir = (to - from).normalized()
	_len = from.distance_to(to)
	global_position = from
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("seafoam_rock")
	_obstacle = Obstacles.add(from, r)
	_tell_depth()
	queue_redraw()


func _exit_tree() -> void:
	if _obstacle != 0:
		Obstacles.remove(_obstacle)
		_obstacle = 0


## Um passo com o jogador em `p` querendo andar para `wish` (unitário). true no tique em que ela chega ao canal.
func push(p: Vector2, wish: Vector2, delta: float) -> bool:
	pushing = false
	called = not done and p.distance_squared_to(global_position) < CALL_R * CALL_R
	if done:
		return false
	var off := global_position - p
	var reach := radius + PLAYER_R + 8.0
	var tips := gone >= _len - TIP
	if not tips and (off.length_squared() > reach * reach or wish.dot(_dir) < 0.6 or off.normalized().dot(_dir) < 0.35):
		return false
	pushing = true
	gone = minf(_len, gone + speed * delta)
	global_position = from + _dir * gone
	if gone - _set_at >= STEP or gone >= _len:
		_set_at = gone
		Obstacles.move(_obstacle, global_position)
		_tell_depth()
	if gone >= _len:
		done = true
		front = 0.0
		SeafoamSplash.at(get_tree(), global_position)
	return done


func _tell_depth() -> void:
	get_tree().call_group("clearing_map", "set_foam_rock", canal, global_position)


## Só desenho: tremor e lascas do arrasto, a queda e a frente do gelo.
func _process(delta: float) -> void:
	if pushing:
		_chip_t -= delta
		if _chip_t <= 0.0:
			_chip_t = CHIP_S
			_shake = 1 - _shake
			var foot := global_position + _dir * 20.0 + Vector2(0, 8)
			Parts.burst(get_tree(), Parts.DEBRIS, foot, 3, 90.0, -PI * 0.5, 1.6, Color(0.80, 0.92, 0.95), 4.0, 0.35, foot.y + 6.0)
			Parts.burst(get_tree(), Parts.DUST, foot, 1, 26.0, -PI * 0.5, 2.6, Color(0.70, 0.78, 0.82, 0.7), 5.0, 0.4)
			queue_redraw()
	elif _shake != 0:
		_shake = 0
		queue_redraw()
	if done and front < FROZEN:
		var was := int(_fall_t / SINK_S)
		_fall_t += delta
		if int(_fall_t / SINK_S) != was:
			queue_redraw()
		front += FREEZE * delta
		if front > 620.0:
			front = FROZEN


func _draw() -> void:
	var box := Rect2(-SeafoamArt.FOOT * 2.0, SeafoamArt.CELL * 2.0)
	if not done:
		draw_texture_rect_region(SeafoamArt.ART, Rect2(box.position + Vector2(_shake * 2, 0), box.size), SeafoamArt.region(SeafoamArt.Piece.BOULDER))
		return
	var dam := SeafoamArt.region(SeafoamArt.Piece.DAM_DOWN if SeafoamLayout.FLOWS[canal] == SeafoamLayout.G_EAST else SeafoamArt.Piece.DAM_ACROSS)
	var jam := _fall_t > SINK_S * 3.0
	# A barragem vertical vai de margem a margem: o centro dela fica 18 px de arte acima do pé da célula.
	var shift := Vector2(0, 36) if SeafoamLayout.FLOWS[canal] == SeafoamLayout.G_EAST else Vector2.ZERO
	if jam:
		draw_texture_rect_region(SeafoamArt.ART, Rect2(box.position + shift, box.size), dam)
	var low := SINK[mini(int(_fall_t / SINK_S), SINK.size() - 1)]
	var cut := 58 + 11 - low # daqui para baixo está no gelo
	var src := SeafoamArt.region(SeafoamArt.Piece.BOULDER)
	src.size.y = cut
	draw_texture_rect_region(SeafoamArt.ART, Rect2(box.position + Vector2(0, low * 2), Vector2(box.size.x, cut * 2)), src)
	if jam: # os blocos da frente cobrem o pé da pedra
		var y := 63 if shift == Vector2.ZERO else 47
		var half := Rect2(dam.position + Vector2(0, y), Vector2(dam.size.x, 80 - y))
		draw_texture_rect_region(SeafoamArt.ART, Rect2(box.position + shift + Vector2(0, y * 2), half.size * 2.0), half)
