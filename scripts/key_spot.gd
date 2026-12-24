class_name KeySpot
extends Node2D

## Item-chave enterrado num tile fixo do local de origem (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.2; dados em
## data/key_items.json `spot`): os Dentes de Ouro, na Floresta de Viridian. A `glow_r` px do jogador um brilho dourado
## pisca entre as folhas; ficar `dig_s` s dentro do anel cava e deixa o item no chão (KeyItems.drop); sair desfaz devagar.
## Só existe quando o item ainda pode ser achado.
## Desenho (S2v): a cova no chão (tools/paint_key_spot.gd), que abre em cinco passos com `dug`, terra que voa enquanto o
## jogador cava e um facho pontilhado que sai da terra. O facho é o sinal de longe: nenhum pickup tem luz que sobe do chão.

const Parts := preload("res://scripts/fx_particles.gd")
const ART := preload("res://assets/maps/key_spot.png")
const GROUP := "key_spot"
const GOLD := Color("ffd84a")
const DRAIN := 0.5
const CELL := Vector2(64, 48)
const PIVOT := Vector2(64, 52) ## centro da cova na célula, em px de mundo
const STEP := 0.11 ## s por passo da animação
const BEAM_W := 10 ## fios do facho de cada lado do eixo (px de arte)
const BEAM_H := 92.0 ## altura do facho no eixo (px de arte)
const CLODS := 12
const MOTES := 9
const RING_DOTS := 40
const RING_Y := 0.7 ## achatamento do anel de progresso
const LIGHT: Array[Color] = [Color("fff6c4"), Color("ffe16a"), Color("f0b52e")]

var item: KeyItems.Item
var dug := 0.0 ## 0..1
var _t := 0.0
var _step := -1
var _digging := false
var _air: Node2D ## facho e centelhas, por cima da horda


## Põe no mundo os itens enterrados do local que o jogador ainda não tem e já pode achar (fora o tempo mínimo).
static func place(host: Node, site_id: String) -> void:
	KeyItems.ensure()
	var save := host.get_tree().root.get_node_or_null("SaveGame")
	if save == null:
		return
	for it in KeyItems.items:
		if it.dig_s <= 0.0 or not KeyItems.can_find(save.call("data"), it.id, site_id, it.min_s):
			continue
		var s := KeySpot.new()
		s.name = "KeySpot_%s" % it.id
		s.item = it
		s.position = (Vector2(it.spot_tile) + Vector2(0.5, 0.5)) * 32.0
		host.add_child.call_deferred(s)


func _ready() -> void:
	add_to_group(GROUP)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = -3 # chão: por cima do mato, por baixo de todo mundo
	_air = Node2D.new()
	_air.name = "Air"
	_air.z_as_relative = false
	_air.z_index = 2
	_air.draw.connect(_draw_air)
	add_child(_air)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var d2 := player.global_position.distance_squared_to(global_position)
	visible = d2 < item.glow_r * item.glow_r
	if not visible:
		return
	_t += delta
	var now := int(_t / STEP)
	if now != _step:
		_step = now
		queue_redraw()
		_air.queue_redraw()
	_digging = d2 < item.ring * item.ring and KeyItems.available(get_tree(), item.id)
	if _digging:
		dug = minf(1.0, dug + delta / item.dig_s)
		if int(_t / 0.25) != int((_t - delta) / 0.25):
			Parts.burst(get_tree(), Parts.DUST, global_position, 2, 60.0, -PI * 0.5, 1.6, Color("8a6a3c"), 8.0, 0.4)
		if dug >= 1.0:
			KeyItems.drop(get_tree(), item.id, global_position)
			Sfx.at(Sfx.BREAK, global_position)
			queue_free()
	else:
		dug = maxf(0.0, dug - delta * DRAIN / item.dig_s)


func _draw() -> void:
	var stage := 0 if dug <= 0.02 else clampi(1 + int(dug * 4.0), 1, 4)
	var glow: int = [0, 1, 2, 2, 1, 0][(_step / 2) % 6]
	draw_texture_rect_region(ART, Rect2(-PIVOT, CELL * 2.0), Rect2(Vector2(glow * CELL.x, stage * CELL.y), CELL))
	if dug <= 0.0:
		return
	# Progresso: contas no contorno do anel, com a de cabeça mais clara.
	var lit := int(ceilf(dug * RING_DOTS))
	for k in RING_DOTS:
		var p := (Vector2.from_angle(TAU * float(k) / RING_DOTS - PI * 0.5) * item.ring * Vector2(1.0, RING_Y) / 2.0).round() * 2.0
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(6, 6)), Color(0.08, 0.04, 0.02, 0.75))
		if k < lit:
			draw_rect(Rect2(p, Vector2(2, 2)), LIGHT[0] if k >= lit - 2 else GOLD)


func _draw_air() -> void:
	# Facho em pixels de arte (2 px de mundo): fios verticais curtos que sobem em passos; cheio no pé e no eixo, ralo no alto
	# e nas bordas, com a altura respirando. Fios em vez de pixels soltos: poucos retângulos por desenho.
	var breath: int = [0, 0, 1, 2, 3, 3, 2, 1][_step / 2 % 8]
	for c in range(-BEAM_W, BEAM_W + 1):
		var side := absi(c)
		var tall := int((BEAM_H + breath * 4) * (1.0 - 0.055 * side) - (posmod(c * 37, 11)))
		var run := 3 + posmod(c * 5, 4) # comprimento do fio
		var gap := 1 + side / 3 # falha entre um e outro
		var j := -posmod(c * 23 - _step, run + gap)
		while j < tall:
			var u := clampf(float(j) / tall, 0.0, 1.0)
			var from := maxi(j, 0)
			var to := mini(j + run - int(u * run * 0.7), tall)
			if to > from and (u < 0.72 or posmod(j / (run + gap) + c, 2) == 0):
				var ink := LIGHT[0 if side <= 1 and u < 0.45 else (1 if side <= 4 and u < 0.75 else 2)]
				_air.draw_rect(Rect2(c * 2.0, -6.0 - to * 2.0, 2.0, (to - from) * 2.0), Color(ink, [0.8, 0.62, 0.46, 0.3][mini(3, int(u * 4.0))] * (1.0 if side < 6 else 0.7)))
			j += run + gap
	# Centelhas em cruz que saem da terra e sobem em ziguezague.
	for k in MOTES:
		var u := fmod(_step * STEP * (0.42 + (k % 3) * 0.09) + k * 0.37, 1.0)
		var x := ((k * 47) % 60 - 30) * (1.0 - u * 0.4) + (4.0 if int(u * 9.0 + k) % 2 == 0 else 0.0)
		var p := (Vector2(x, -4.0 - u * (70.0 + (k * 29) % 50)) / 2.0).round() * 2.0
		if (_step + k) % 5 < 2 and u < 0.8:
			_air.draw_rect(Rect2(p - Vector2(4, 0), Vector2(10, 2)), LIGHT[1])
			_air.draw_rect(Rect2(p - Vector2(0, 4), Vector2(2, 10)), LIGHT[1])
		_air.draw_rect(Rect2(p, Vector2(2, 2)), LIGHT[0])
	if not _digging:
		return
	# Terra que voa: cada torrão repete o seu arco, defasado; de vez em quando um tem ouro.
	for k in CLODS:
		var born := fmod(_t * 1.7 + k / float(CLODS), 1.0)
		var turn := int(_t * 1.7 + k / float(CLODS))
		var dir := (float((k * 61 + turn * 37) % 100) / 100.0 - 0.5) * 2.0
		var u := floorf(born * 12.0) / 12.0
		var p := Vector2(dir * 62.0 * u, -8.0 - (120.0 + (k * 43) % 60) * u + 190.0 * u * u)
		_air.draw_texture_rect_region(ART, Rect2((p / 2.0).round() * 2.0 - Vector2(8, 8), Vector2(16, 16)), Rect2((k + turn) % 6 * 8, CELL.y * 5.0, 8, 8))
