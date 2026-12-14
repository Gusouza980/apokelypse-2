extends Control

## Um exemplar numa troca (plano 2026-12-13-online-trades): legenda ("VOCÊ DÁ"), a carta com o brilho do álbum, selo
## Beta, nome, raridade e número de série. Usado na revisão da proposta, na confirmação do aceite e na animação.

const S := preload("res://scripts/online/social_style.gd")
const CARD_FX := preload("res://shaders/tcg_card_fx.gdshader")

var caption: Label
var card: TextureRect
var frame: Panel
var _mat: ShaderMaterial
var _frame_box: StyleBoxFlat
var _beta: PanelContainer
var _name: Label
var _tier: Label
var _serial: Label
var _extra: Label
var _time := 0.0
var _phase := 0.0
var _card_size := Vector2.ZERO


## `width` é a largura do bloco; a carta fica centrada no topo, abaixo da legenda.
func build(card_size: Vector2, width: float, caption_text: String) -> void:
	_card_size = card_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(width, card_size.y + 122.0)
	custom_minimum_size = size
	caption = UiStyle.label(caption_text, UiStyle.bold, 13, S.GOLD)
	caption.name = "Legenda"
	caption.size = Vector2(width, 20)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(caption)
	frame = Panel.new()
	frame.name = "Moldura"
	frame.position = Vector2((width - card_size.x) * 0.5 - 4.0, 26)
	frame.size = card_size + Vector2(8, 8)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_box = UiStyle.box(S.POCKET_EMPTY, S.BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	_frame_box.shadow_color = Color(0, 0, 0, 0.45)
	_frame_box.shadow_size = 5
	_frame_box.shadow_offset = Vector2(3, 4)
	frame.add_theme_stylebox_override("panel", _frame_box)
	add_child(frame)
	card = TextureRect.new()
	card.name = "Carta"
	card.position = Vector2(4, 4)
	card.size = card_size
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = CARD_FX
	_mat.set_shader_parameter("pixel_grid", 80.0)
	card.material = _mat
	frame.add_child(card)
	_beta = S.beta_chip()
	_beta.position = Vector2(frame.size.x - 40, -6)
	frame.add_child(_beta)
	var y := frame.position.y + frame.size.y + 8.0
	_name = _line("NomeCarta", y, 15, UiStyle.bold, S.INK)
	_tier = _line("RaridadeCarta", y + 22, 11, UiStyle.bold, S.INK_SOFT)
	_serial = _line("SerieCarta", y + 40, 13, UiStyle.bold, S.INK)
	_extra = _line("ExtraCarta", y + 60, 11, UiStyle.bold, S.ONLINE)


func _line(node_name: String, y: float, font_size: int, font: Font, color: Color) -> Label:
	var l := UiStyle.label("", font, font_size, color)
	l.name = node_name
	l.position = Vector2(0, y)
	l.size = Vector2(size.x, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(l)
	return l


## `entry`: {card_id, serial_no, beta}. `extra`: linha verde opcional (ex.: "Nova no seu álbum").
func show_copy(entry: Dictionary, extra := "") -> void:
	var cd := TcgCollection.card_by_id(str(entry.get("card_id", "")))
	var tier := str(cd.get("tier", "common"))
	var info := TcgCollection.tier_info(tier)
	var tcol := Color(str(info.get("color", "#b4b8c4")))
	var tex := TcgArt.load_card_texture(str(cd.get("image", ""))) if not cd.is_empty() else null
	card.texture = tex if tex != null else TcgArt.card_back()
	_mat.set_shader_parameter("tier", TcgCollection.tier_index(tier))
	_mat.set_shader_parameter("reveal", 0.0)
	_frame_box.border_color = tcol
	_name.text = str(cd.get("name", "Carta desconhecida"))
	_name.add_theme_color_override("font_color", S.GOLD if tier in ["holo", "ultra", "secret"] else S.INK)
	_tier.text = "%s · %s/%d" % [str(info.get("label", tier)), str(cd.get("number", "?")), int(cd.get("set_total", 0))]
	_tier.add_theme_color_override("font_color", tcol)
	var serial := int(entry.get("serial_no", 0))
	_serial.text = "Cópia nº %s" % UiStyle.thousands(serial) if serial > 0 else ""
	_beta.visible = bool(entry.get("beta", false))
	_extra.text = extra
	_phase = float(str(entry.get("card_id", "")).hash() % 7)


func advance(delta: float) -> void:
	_time += delta
	_mat.set_shader_parameter("time_sec", _time)
	_mat.set_shader_parameter("tilt", Vector2(sin(_time * 0.9 + _phase) * 0.35, cos(_time * 0.7 + _phase) * 0.25))


## Raridade de uma carta pelo id (para o aviso de raridades diferentes).
static func tier_of(card_id: String) -> String:
	return str(TcgCollection.card_by_id(card_id).get("tier", "common"))


static func tier_label(card_id: String) -> String:
	var tier := tier_of(card_id)
	return str(TcgCollection.tier_info(tier).get("label", tier))
