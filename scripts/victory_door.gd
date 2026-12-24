class_name VictoryDoor
extends Node2D

## Porta da Estrada Vitória (peça única): mostra o tipo de quem a guarda e a vantagem que dá. Quem decide é o VictoryClimb.
## Desenho (S4v): fachada pintada (tools/paint_victory_doors.gd) com pilares e folhas do tipo, e a tábua da vantagem na verga.
## As folhas correm para dentro dos pilares em passos. A verga encobre quem passa por baixo (ClearingMap.set_gate_mask). O nó
## também traz a saída do norte da sala e, sem tipo, é a parede trincada. O interior só aparece quando algo se abre.

const ART := preload("res://assets/maps/victory_doors.png")
const FONT := preload("res://assets/fonts/Silkscreen-Bold.ttf")
const CELL := Vector2(144, 112) ## px de arte
const FOOT := Vector2(72, 100)
const TYPES: Array[String] = ["rock", "fighting", "fire", "ground"]
const PERKS: Array[String] = ["hp", "atk", "cd", "spd"]
const EXIT_ROW := 4
const CRACK_ROW := 5 ## e a seguinte: parada, 5 estágios, aberta e 3 quadros de pó
const CRACK_OPEN := 6
const LEAF := Rect2(40, 52, 64, 32) ## folhas dentro da célula
const STEPS := 8.0 ## passos do curso das folhas
const OPEN_S := 0.95
const SHUT_S := 0.32
const FONT_THIN := preload("res://assets/fonts/Silkscreen-Regular.ttf")
const FONT_SIZE := 16
const DUST_EVERY := 4.2 ## s entre dois fios de pó da parede trincada
const HIDE_EVERY := 0.4 ## s entre duas buscas de altares, fontes e armadilhas dentro da sala que ainda não se vê

## Máscara de profundidade por linha (dados fixos: a imagem é lida uma vez).
static var _masks: Dictionary = {}

var room := 0
var type_id := ""
var open := false
var lean := 0.0 ## parede trincada: 0..1
var _row := 0
var _perk_row := 0
var _big := ""
var _small := ""
var _slide := 0.0 ## 0 fechada, 1 aberta
var _exit: Node2D
var _exit_open := false
var _exit_slide := 0.0
var _clock := 0.0
var _shake := 0.0
var _seen := -1
var _hide_t := 0.0
var _feet: Array[Vector2] = []


func setup(r: int, type: String, perk_text: String, perk := "") -> void:
	room = r
	type_id = type
	z_as_relative = false
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var gate := VictoryLayout.GATE_Y[VictoryLayout.ROOM_GATE[r]]
	position = Vector2(VictoryLayout.door_px(r, false).x, gate * 32.0)
	if type == "":
		_row = CRACK_ROW
		queue_redraw()
		return
	_row = maxi(0, TYPES.find(type))
	_perk_row = maxi(0, PERKS.find(perk))
	_big = perk_text.get_slice(" ", 0)
	_small = perk_text.trim_prefix(_big).strip_edges().trim_prefix("de ").to_upper()
	_exit = Node2D.new()
	_exit.position = Vector2(0, (VictoryLayout.NORTH_DOOR.y + 2) * 32.0)
	_exit.draw.connect(_draw_exit)
	_exit.visible = false # aparece com a sala
	add_child(_exit)
	_mask(position, _row)
	queue_redraw()


func _mask(foot: Vector2, row: int) -> void:
	if not _masks.has(row):
		# Do tamanho dos códigos de ReliefField: até o pé, e só o que é volume (sombra e chão ficam de fora).
		var img := ART.get_image().get_region(Rect2i(0, row * int(CELL.y), int(CELL.x), int(FOOT.y) + 1))
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a <= 0.78:
					img.set_pixel(x, y, Color.TRANSPARENT)
		_masks[row] = img
	_feet.append(foot)
	get_tree().call_group("clearing_map", "set_gate_mask", foot, _masks[row])


func _exit_tree() -> void:
	for f in _feet:
		get_tree().call_group("clearing_map", "set_gate_mask", f, null)


func set_open(on: bool) -> void:
	open = on
	if on:
		reveal()
	_shake = 0.5
	queue_redraw()


## A saída do norte (vencido o duelo) e o fim dela, quando o salão de trás desaba.
func set_exit(on: bool) -> void:
	_exit_open = on


func bury_exit() -> void:
	if _exit != null and _exit.visible:
		_exit.visible = false
		get_tree().call_group("clearing_map", "set_gate_mask", _feet[1], null)


## O interior da sala passa a aparecer no chão do mapa.
func reveal() -> void:
	if VictoryArt.shown[room] == 1:
		return
	VictoryArt.shown[room] = 1
	get_tree().call_group("clearing_map", "retile", VictoryArt.room_rect(room))
	_show_props(true)
	if _exit != null:
		_exit.visible = true
		_mask(position + _exit.position, EXIT_ROW)


## Altares, fontes e armadilhas do interior: escondidos enquanto a sala parece rocha (PropStream os põe e tira a qualquer hora).
func _show_props(on: bool) -> void:
	var area := VictoryArt.room_rect(room)
	for n: Node2D in get_tree().get_nodes_in_group("special"):
		if area.has_point(Vector2i((n.global_position / 32.0).floor())):
			n.visible = on


func set_lean(v: float) -> void:
	if v > lean:
		_shake = 0.12
	lean = v


func _process(delta: float) -> void:
	_clock += delta
	_shake = maxf(0.0, _shake - delta)
	_slide = move_toward(_slide, 1.0 if open else 0.0, delta / (OPEN_S if open else SHUT_S))
	_exit_slide = move_toward(_exit_slide, 1.0 if _exit_open else 0.0, delta / OPEN_S)
	_hide_t -= delta
	if _hide_t <= 0.0 and VictoryArt.shown[room] == 0:
		_hide_t = HIDE_EVERY
		_show_props(false)
	# Redesenha só quando um passo da animação muda.
	var rate := 24.0 if _row == CRACK_ROW and _shake > 0.0 else 5.0
	var now := int(_slide * STEPS) + 16 * int(_exit_slide * STEPS) + 256 * (int(_clock * rate) & 1023) if _live() else -2
	if now != _seen:
		_seen = now
		queue_redraw()
		if _exit != null:
			_exit.queue_redraw()


func _live() -> bool:
	var cam := get_viewport().get_camera_2d()
	return cam != null and absf(cam.global_position.y - position.y) < 900.0


func _cell(col: int, row: int, at := Vector2.ZERO) -> void:
	draw_texture_rect_region(ART, Rect2(at - FOOT * 2.0, CELL * 2.0), Rect2(Vector2(col, row) * CELL, CELL))


func _draw() -> void:
	if _row == CRACK_ROW:
		_draw_crack()
		return
	_doorway(self, _row, _slide)
	if _slide > 0.0:
		_cell(2 + (int(_clock * 5.0) & 1), _row)
	# Tábua: ícone e número em cima, o nome da vantagem embaixo. Fonte do jogo, no tamanho nativo dela (1 px de arte).
	var tone := Color("fff3c4") if open else Color("e6cf98")
	var w := FONT.get_string_size(_big, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var x := -roundf((w + 32.0) * 0.25) * 2.0
	draw_texture_rect_region(ART, Rect2(Vector2(x + 13.0, -138.0) - Vector2(14, 14), Vector2(28, 28)), Rect2(Vector2(4, _perk_row) * CELL + FOOT - Vector2(7, 7), Vector2(14, 14)))
	draw_string(FONT, Vector2(x + 32.0, -130.0), _big, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, tone)
	draw_string(FONT_THIN, Vector2(-70.0, -106.0), _small, HORIZONTAL_ALIGNMENT_CENTER, 140, FONT_SIZE, tone)


func _draw_exit() -> void:
	_doorway(_exit, EXIT_ROW, _exit_slide)
	if _exit_slide > 0.0:
		_exit.draw_texture_rect_region(ART, Rect2(-FOOT * 2.0, CELL * 2.0), Rect2(Vector2(2 + (int(_clock * 5.0) & 1), EXIT_ROW) * CELL, CELL))


## Folhas recortadas pelo vão (somem dentro dos pilares) e a fachada por cima.
func _doorway(on: Node2D, row: int, slide: float) -> void:
	var gone := roundf(slide * STEPS) / STEPS * 32.0
	var jolt := 2.0 if slide > 0.0 and slide < 1.0 and int(_clock * 20.0) % 2 == 0 else 0.0
	var left := 32.0 - gone
	if left > 0.0:
		var src := Rect2(Vector2(1, row) * CELL + LEAF.position, Vector2(left, LEAF.size.y))
		var at := (LEAF.position - FOOT) * 2.0 + Vector2(0, jolt)
		on.draw_texture_rect_region(ART, Rect2(at, src.size * 2.0), Rect2(src.position + Vector2(gone, 0), src.size))
		on.draw_texture_rect_region(ART, Rect2(at + Vector2(64.0 + gone * 2.0, 0), src.size * 2.0), Rect2(src.position + Vector2(32, 0), src.size))
	on.draw_texture_rect_region(ART, Rect2(-FOOT * 2.0, CELL * 2.0), Rect2(Vector2(0, row) * CELL, CELL))


func _draw_crack() -> void:
	var jolt := Vector2(2.0 if int(_clock * 24.0) % 2 == 0 else -2.0, 0) if _shake > 0.0 and not open else Vector2.ZERO
	# Do primeiro toque em diante a parede já muda: a cada quinto do empurrão a fresta avança um estágio.
	var stage := CRACK_OPEN if open else (0 if lean <= 0.0 else 1 + mini(4, int(lean * 5.0)))
	_cell(stage % 5, CRACK_ROW + stage / 5, jolt)
	if open:
		return
	if _shake > 0.0:
		_cell(2 + int(_clock * 9.0) % 3, CRACK_ROW + 1)
	# De tempos em tempos escorre um fio de pó da rachadura: é o que denuncia a parede a quem está atento.
	var u := fposmod(_clock, DUST_EVERY)
	if lean > 0.0:
		u = fposmod(_clock, 0.7)
	if u < 0.8:
		for k in 6:
			var y := -84.0 + floorf((u * 90.0 + k * 9.0) * 0.5) * 2.0
			if y < -30.0:
				draw_rect(Rect2(float((k * 5) % 7) * 2.0 - 6.0, y, 2, 4 if k % 2 == 0 else 2), Color(0.70, 0.62, 0.54, 0.85))
