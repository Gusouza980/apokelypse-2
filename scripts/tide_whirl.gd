class_name TideWhirl
extends Node2D

## Redemoinho do Ginásio de Cerulean (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.3; dados em
## data/key_items.json `whirl`): abre `open_s` s num lago a `dist` px do jogador, nos segundos `at`. Encostar na margem marcada
## (`ring` px) puxa o jogador: a tela escurece e ele volta com a Carta das Marés. Só existe enquanto o item pode ser achado e
## só abre onde há caminho a pé até a margem.
## Desenho em shaders/tide_whirl.gdshader: funil na água da piscina e cordão de raia na roda da margem. A abertura e o
## fechamento cabem dentro de `open_s`; o puxão leva uma cópia do jogador para o funil enquanto a tela escurece.

const GROUP := "tide_whirl"
const Gen := preload("res://scripts/world_gen.gd")
const REACH := 30 ## tiles da busca do caminho
const SIDE := REACH * 2 + 1
const RETRY := 2.0
const LOOK := preload("res://shaders/tide_whirl.gdshader")
const Icon := preload("res://scripts/pixel_icon.gd")
const GROW_S := 0.9 ## a água abre
const SHUT_S := 0.7 ## e fecha, nos últimos segundos
const STEPS := 8.0
const PULL_S := 0.5 ## o mesmo escurecer de ScreenFade
const BLACK_S := 0.7
const ARROW_FAR := 220.0 ## px da margem em que a seta some
const ARROW_AT := 84.0
const ARROW_R := 9 ## px de arte
const TURNS := 16 ## direções da seta
const LATE := 40.0 ## s depois da hora em que ainda tenta abrir

var item: KeyItems.Item
var open := false
var left := 0.0
var shore := Vector2.ZERO ## margem marcada
var pool := Vector2.ZERO ## centro do redemoinho
var opened := 0 ## checks
var _next := 0
var _wait := 0.0
var _t := 0.0
var _taken := false
var _pull := 0.0
var _from := Vector2.ZERO
var _tall := 0.0
var _mat := ShaderMaterial.new()
var _arrow := Sprite2D.new()
var _ghost := Sprite2D.new() ## cópia do jogador levada pela água
var _arrows: Array[ImageTexture] = []


static func place(host: Node, site_id: String) -> void:
	KeyItems.ensure()
	var save := host.get_tree().root.get_node_or_null("SaveGame")
	if save == null:
		return
	for it in KeyItems.items:
		if it.whirl_at.is_empty() or not KeyItems.can_find(save.call("data"), it.id, site_id, it.min_s):
			continue
		var w := TideWhirl.new()
		w.name = "TideWhirl"
		w.item = it
		host.add_child.call_deferred(w)


func _ready() -> void:
	add_to_group(GROUP)
	z_as_relative = false
	z_index = -3
	visible = false
	_mat.shader = LOOK
	_mat.set_shader_parameter("ring", item.whirl_ring * 0.5)
	material = _mat
	_arrows.resize(TURNS)
	_arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_arrow.scale = Vector2(2, 2)
	_arrow.z_as_relative = false
	_arrow.z_index = 4 # acima da horda
	add_child(_arrow)
	_ghost.visible = false
	_ghost.region_enabled = true
	_ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_ghost)


func _physics_process(delta: float) -> void:
	var run := get_tree().get_first_node_in_group("run")
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _taken:
		_carry(delta)
		return
	if run == null or player == null or str(run.get("state")) != "playing":
		return
	if get_tree().get_first_node_in_group("gym_fight") != null:
		queue_free()
		return
	var t := float(run.get("time"))
	if not open:
		if _next >= item.whirl_at.size() or t < item.whirl_at[_next]:
			return
		if t > item.whirl_at[_next] + LATE:
			_next += 1
			return
		_wait -= delta
		if _wait > 0.0 or get_tree().get_first_node_in_group("rift_hold") != null:
			return
		_wait = RETRY
		if _find(player.global_position):
			_next += 1
			open = true
			visible = true
			opened += 1
			left = item.whirl_open_s
			global_position = pool
			_mat.set_shader_parameter("shore", (shore - pool) * 0.5)
			run.call("announce", "A água está respirando num lago próximo...", 3.5, "shiny")
			Sfx.ui(Sfx.SHINY)
		return
	_t += delta
	left -= delta
	_show(player)
	if player.global_position.distance_squared_to(shore) < item.whirl_ring * item.whirl_ring:
		_taken = true
		_take(player)
		Sfx.at(Sfx.LAND, pool)
		ScreenFade.play(get_tree(), PULL_S, BLACK_S, 0.5, _give)
	elif left <= 0.0:
		open = false
		visible = false


func _give() -> void:
	if KeyItems.find(get_tree(), item.id):
		_surface(get_tree().get_first_node_in_group("player") as Node2D)
	queue_free()


## Escolhe a margem: busca em largura a pé do jogador e, entre os tiles de margem com um lago de verdade ao lado, sorteia um.
func _find(from: Vector2) -> bool:
	var cx := floori(from.x / 32.0)
	var cy := floori(from.y / 32.0)
	var seen := PackedByteArray()
	seen.resize(SIDE * SIDE)
	var queue := PackedInt32Array([REACH * SIDE + REACH])
	seen[queue[0]] = 1
	var spots := PackedVector2Array()
	var pools := PackedVector2Array()
	var lo2 := item.whirl_dist.x * item.whirl_dist.x
	var hi2 := item.whirl_dist.y * item.whirl_dist.y
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var x := c % SIDE
		var y := c / SIDE
		var tx := cx + x - REACH
		var ty := cy + y - REACH
		var at := Vector2(tx, ty) * 32.0 + Vector2(16, 16)
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var kind := Gen.terrain(tx + d.x, ty + d.y)
			if kind == Gen.LIQUID:
				var d2 := at.distance_squared_to(from)
				if d2 > lo2 and d2 < hi2 and _deep(tx + d.x * 2, ty + d.y * 2):
					spots.append(at)
					pools.append(Vector2(tx + d.x * 2, ty + d.y * 2) * 32.0 + Vector2(16, 16))
				continue
			var nx := x + d.x
			var ny := y + d.y
			if kind != Gen.FLOOR or nx < 0 or ny < 0 or nx >= SIDE or ny >= SIDE:
				continue
			var n := ny * SIDE + nx
			if seen[n] == 0 and not Gen.is_tree(tx + d.x, ty + d.y):
				seen[n] = 1
				queue.append(n)
	if spots.is_empty():
		return false
	var k := Rng.elite.randi_range(0, spots.size() - 1)
	shore = spots[k]
	pool = pools[k]
	return true


## 3 × 3 tiles de água em volta: cabe o redemoinho.
func _deep(tx: int, ty: int) -> bool:
	for b in range(-1, 2):
		for a in range(-1, 2):
			if Gen.terrain(tx + a, ty + b) != Gen.LIQUID:
				return false
	return true


func _draw() -> void:
	var box := Rect2(Vector2(-42, -42), Vector2(84, 84)).merge(Rect2(shore - pool, Vector2.ZERO).grow(item.whirl_ring + 10.0))
	draw_rect(box, Color.WHITE)


func _show(player: Node2D) -> void:
	queue_redraw()
	var grow := clampf(minf((item.whirl_open_s - left) / GROW_S, left / SHUT_S), 0.0, 1.0)
	_mat.set_shader_parameter("grow", ceilf(grow * STEPS) / STEPS)
	_mat.set_shader_parameter("clock", _t)
	var to := shore - player.global_position
	_arrow.visible = not _taken and to.length_squared() > ARROW_FAR * ARROW_FAR
	if _arrow.visible:
		var k := posmod(roundi(to.angle() / TAU * TURNS), TURNS)
		if _arrows[k] == null:
			_arrows[k] = _arrow_tex(TAU * float(k) / TURNS)
		_arrow.texture = _arrows[k]
		var hop := floorf(fposmod(_t * 6.0, 4.0)) * 2.0
		_arrow.global_position = ((player.global_position + to.normalized() * (ARROW_AT + hop)) * 0.5).round() * 2.0


## Seta dourada com contorno, desenhada px a px já na direção `a`.
static func _arrow_tex(a: float) -> ImageTexture:
	var side := ARROW_R * 2 + 1
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var at := Vector2(x - ARROW_R, y - ARROW_R)
			if _in_arrow(at.rotated(-a)):
				var lit := not _in_arrow((at + Vector2(-1, -1)).rotated(-a))
				var dim := not _in_arrow((at + Vector2(1, 1)).rotated(-a))
				img.set_pixel(x, y, Color("fff0a0") if lit else (Color("c0801a") if dim else Color("ffc928")))
			elif _in_arrow((at + Vector2.LEFT).rotated(-a)) or _in_arrow((at + Vector2.RIGHT).rotated(-a)) \
					or _in_arrow((at + Vector2.UP).rotated(-a)) or _in_arrow((at + Vector2.DOWN).rotated(-a)):
				img.set_pixel(x, y, Color("13172a"))
	return ImageTexture.create_from_image(img)


static func _in_arrow(q: Vector2) -> bool:
	return q.x > -5.0 + maxf(0.0, 3.0 - absf(q.y) * 0.6) and absf(q.y) < (7.5 - q.x) * 0.62


## Começa o puxão: o jogador já some sozinho (hide_t de ScreenFade); a cópia do quadro dele faz o caminho.
func _take(player: Node2D) -> void:
	var body := player.get("body_sprite") as Sprite2D
	if body == null:
		return
	_from = player.global_position
	_arrow.visible = false
	_ghost.texture = body.texture
	_ghost.region_rect = body.region_rect
	_tall = body.region_rect.size.y
	_ghost.scale = body.scale
	_ghost.centered = body.centered
	_ghost.offset = body.offset
	_ghost.global_position = _from
	_ghost.visible = true


## Meia volta em espiral até o centro; no fim o corpo afunda (corta de baixo para cima).
func _carry(delta: float) -> void:
	_t += delta
	_pull = minf(1.0, _pull + delta / PULL_S)
	_mat.set_shader_parameter("clock", _t)
	_mat.set_shader_parameter("pull", _pull)
	if not _ghost.visible:
		return
	var k := floorf(_pull * 10.0) / 10.0
	var arm := (_from - pool) * (1.0 - k)
	_ghost.global_position = ((pool + arm.rotated(k * k * PI)) * 0.5).round() * 2.0
	_ghost.flip_h = int(k * 10.0) % 4 > 1
	if k > 0.6:
		_ghost.region_rect.size.y = roundf(_tall * (1.0 - (k - 0.6) * 1.5))


## A carta sobe da água por cima do jogador quando a tela clareia.
func _surface(player: Node2D) -> void:
	if player == null:
		return
	var card := Sprite2D.new()
	card.name = "TideChart"
	card.texture = Icon.texture("key_%s_floor" % item.id)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.scale = Vector2(2, 2)
	card.z_as_relative = false
	card.z_index = 4
	card.position = Vector2(0, -44)
	card.visible = false
	player.add_child(card)
	var tw := card.create_tween()
	tw.tween_interval(BLACK_S)
	tw.tween_callback(card.show)
	for k in 8: # em passos de 1 px de arte, com um repique no alto
		tw.tween_callback(card.translate.bind(Vector2(0, -6 if k < 6 else (2 if k == 6 else -2))))
		tw.tween_interval(0.06)
	tw.tween_interval(1.5)
	for k in 6:
		tw.tween_callback(card.set_visible.bind(k % 2 == 1))
		tw.tween_interval(0.07)
	tw.tween_callback(card.queue_free)
