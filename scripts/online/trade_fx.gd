extends Control

## Animação curta de troca concluída (plano 2026-12-13-online-trades), por cima da tela Social: as duas cartas entram,
## trocam de lado em arco (a sua sai pela direita, a do amigo chega pela esquerda), um brilho marca o cruzamento e o
## texto confirma. Só tweens e o shader das cartas (GL Compatibility). Qualquer tecla, botão ou clique pula.
## Várias trocas seguidas entram numa fila.

signal finished

const S := preload("res://scripts/online/social_style.gd")
const CARD_FX := preload("res://shaders/tcg_card_fx.gdshader")

const CARD := Vector2(200, 280)
## Duração de cada fase (s): entrada, troca e leitura do texto.
const T_IN := 0.35
const T_SWAP := 0.9
const T_HOLD := 1.4
const T_OUT := 0.3
const ARC := 90.0

var _queue: Array = []
var _tween: Tween
var _progress := 0.0
var _time := 0.0
var _dim: ColorRect
var _stage: Control
var _cards: Array[Control] = []
var _mats: Array[ShaderMaterial] = []
var _flash: _Flash
var _title: Label
var _line: Label
var _skip: Label
var _from := [Vector2.ZERO, Vector2.ZERO]
var _to := [Vector2.ZERO, Vector2.ZERO]
var _focus_back: Control


func _init() -> void:
	name = "AnimacaoTroca"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	focus_mode = Control.FOCUS_ALL
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.015, 0.01, 0.9)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_stage = UiStyle.stage()
	add_child(_stage)
	_flash = _Flash.new()
	_flash.position = UiStyle.STAGE * 0.5 - Vector2(160, 160)
	_flash.size = Vector2(320, 320)
	_stage.add_child(_flash)
	for i in 2:
		var frame := Panel.new()
		frame.name = "CartaAnimada%d" % i
		frame.size = CARD + Vector2(8, 8)
		frame.pivot_offset = frame.size * 0.5
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := UiStyle.box(S.POCKET_EMPTY, S.GOLD, 2, 0).duplicate() as StyleBoxFlat
		box.shadow_color = Color(0, 0, 0, 0.5)
		box.shadow_size = 8
		box.shadow_offset = Vector2(4, 6)
		frame.add_theme_stylebox_override("panel", box)
		var pic := TextureRect.new()
		pic.name = "Arte"
		pic.position = Vector2(4, 4)
		pic.size = CARD
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = CARD_FX
		mat.set_shader_parameter("pixel_grid", 96.0)
		pic.material = mat
		frame.add_child(pic)
		var tag := UiStyle.label("", UiStyle.bold, 12, S.INK)
		tag.name = "Etiqueta"
		tag.position = Vector2(0, frame.size.y + 8)
		tag.size = Vector2(frame.size.x, 18)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		frame.add_child(tag)
		var chip := S.beta_chip()
		chip.position = Vector2(frame.size.x - 40, -6)
		frame.add_child(chip)
		_stage.add_child(frame)
		_cards.append(frame)
		_mats.append(mat)
	_title = UiStyle.label("TROCA CONCLUÍDA", UiStyle.bold, 26, S.GOLD)
	_title.name = "TituloAnimacao"
	_title.position = Vector2(0, 92)
	_title.size = Vector2(UiStyle.STAGE.x, 36)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_child(_title)
	_line = UiStyle.label("", S.name_font(), 18, S.INK)
	_line.name = "LinhaAnimacao"
	_line.position = Vector2(140, 560)
	_line.size = Vector2(UiStyle.STAGE.x - 280, 28)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.clip_text = true
	_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stage.add_child(_line)
	_skip = UiStyle.label("[Qualquer tecla] Pular", UiStyle.bold, 12, S.INK_SOFT)
	_skip.position = Vector2(0, 640)
	_skip.size = Vector2(UiStyle.STAGE.x, 20)
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_child(_skip)
	var mid := UiStyle.STAGE * 0.5 - (CARD + Vector2(8, 8)) * 0.5 + Vector2(0, 10)
	_from = [mid - Vector2(250, 0), mid + Vector2(250, 0)]
	_to = [mid + Vector2(250, 0), mid - Vector2(250, 0)]


func playing() -> bool:
	return visible


## Progresso da troca (0 = cartas no lugar de origem, 1 = já trocadas), para os checks e as capturas.
func progress() -> float:
	return _progress


## Enfileira uma troca concluída ({nickname, give, get}).
func play(trade: Dictionary) -> void:
	_queue.append(trade)
	if not visible:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_end()
		return
	var trade: Dictionary = _queue.pop_front()
	if not visible:
		var owner := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		_focus_back = owner
	visible = true
	if is_inside_tree():
		grab_focus()
	var copies: Array = [trade.get("give", {}), trade.get("get", {})]
	for i in 2:
		var copy: Dictionary = copies[i] if copies[i] is Dictionary else {}
		var cd := TcgCollection.card_by_id(str(copy.get("card_id", "")))
		var tier := str(cd.get("tier", "common"))
		var frame := _cards[i] as Panel
		var pic := frame.get_node("Arte") as TextureRect
		var tex := TcgArt.load_card_texture(str(cd.get("image", ""))) if not cd.is_empty() else null
		pic.texture = tex if tex != null else TcgArt.card_back()
		_mats[i].set_shader_parameter("tier", TcgCollection.tier_index(tier))
		_mats[i].set_shader_parameter("reveal", 0.0)
		var box := frame.get_theme_stylebox("panel") as StyleBoxFlat
		box.border_color = Color(str(TcgCollection.tier_info(tier).get("color", "#b4b8c4")))
		var serial := UiStyle.thousands(int(copy.get("serial_no", 0)))
		(frame.get_node("Etiqueta") as Label).text = ("Você deu · nº %s" if i == 0 else "Você recebeu · nº %s") % serial
		(frame.get_node("Beta") as Control).visible = bool(copy.get("beta", false))
	var cd_get := TcgCollection.card_by_id(str((copies[1] as Dictionary).get("card_id", "")) if copies[1] is Dictionary else "")
	_line.text = "%s chegou de %s" % [str(cd_get.get("name", "A carta")), str(trade.get("nickname", ""))]
	_set_progress(0.0)
	modulate.a = 0.0
	_title.modulate.a = 0.0
	_line.modulate.a = 0.0
	for c: Control in _cards:
		c.scale = Vector2(0.6, 0.6)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, T_IN)
	_tween.parallel().tween_property(_cards[0], "scale", Vector2.ONE, T_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_cards[1], "scale", Vector2.ONE, T_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_progress, 0.0, 1.0, T_SWAP).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_title, "modulate:a", 1.0, 0.25)
	_tween.parallel().tween_property(_line, "modulate:a", 1.0, 0.25)
	_tween.tween_interval(T_HOLD)
	_tween.tween_property(self, "modulate:a", 0.0, T_OUT)
	_tween.tween_callback(_next)


## Posições em arco: a sua carta passa por cima, a do amigo por baixo; inclinam no meio do caminho.
func _set_progress(t: float) -> void:
	_progress = t
	var lift := sin(t * PI)
	for i in 2:
		var c := _cards[i]
		var dir := -1.0 if i == 0 else 1.0
		c.position = (_from[i] as Vector2).lerp(_to[i], t) + Vector2(0, dir * ARC * lift)
		c.rotation = -dir * 0.22 * lift
		c.z_index = 1 if i == 0 else 0
	_flash.strength = clampf(1.0 - absf(t - 0.5) * 4.0, 0.0, 1.0)
	_flash.queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	for i in _mats.size():
		_mats[i].set_shader_parameter("time_sec", _time)
		_mats[i].set_shader_parameter("tilt", Vector2(sin(_time * 1.4 + float(i)) * 0.4, cos(_time * 1.1 + float(i)) * 0.3))


## Pula a animação (e as da fila).
func skip() -> void:
	if not visible:
		return
	_queue.clear()
	if _tween != null:
		_tween.kill()
	_end()


func _end() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_set_progress(1.0)
	visible = false
	modulate.a = 1.0
	if is_instance_valid(_focus_back) and _focus_back.is_visible_in_tree():
		_focus_back.grab_focus()
	_focus_back = null
	finished.emit()


func _gui_input(event: InputEvent) -> void:
	if _skips(event):
		skip()
		accept_event()


func _input(event: InputEvent) -> void:
	if visible and _skips(event):
		skip()
		get_viewport().set_input_as_handled()


static func _skips(event: InputEvent) -> bool:
	if event is InputEventKey:
		return (event as InputEventKey).pressed and not (event as InputEventKey).echo
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	return false


## Brilho do cruzamento: anéis dourados que crescem e somem.
class _Flash extends Control:
	var strength := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if strength <= 0.0:
			return
		var c := size * 0.5
		for ring in 4:
			var k := float(ring) / 4.0
			draw_circle(c, 40.0 + 110.0 * k * (0.6 + strength * 0.4), Color(1.0, 0.82, 0.25, 0.16 * strength * (1.0 - k)))
		draw_arc(c, 60.0 + 80.0 * (1.0 - strength), 0.0, TAU, 48, Color(1.0, 0.9, 0.5, 0.7 * strength), 3.0)
