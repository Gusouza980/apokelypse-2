class_name UpdateModalUi
extends Control

## Modal pixel art de atualização automática da tela inicial (Acampamento).
## Estados: "hidden", "available", "progress", "error", "restarting".

signal update_confirmed(info: Dictionary)
signal update_cancelled()
signal dismissed()

const RELEASES_PAGE := "https://github.com/Gusouza980/apokelypse-2/releases/latest"
const MODAL_SIZE := Vector2(580.0, 410.0)
const CONTENT_X := 32.0
const CONTENT_W := 516.0
const BAR_W := 516.0
const BAR_H := 22.0
const BAR_BORDER := 2.0

const OVERLAY_COLOR := Color(0.02, 0.02, 0.03, 0.78)
const BG_PANEL := Color("1d1510")
const BG_LEATHER := Color("281d14")
const BG_DARK := Color("16100c")
const BG_WARN := Color("2b1b0e")
const BG_ERROR := Color("241312")

const BORDER_WOOD := Color("8a6a3e")
const BORDER_MUTED := Color("4f3c24")
const BORDER_WARN := Color("e59b45")

const GOLD := Color("ffd23f")
const GOLD_HI := Color("fff4b0")
const GOLD_FILL := Color("d89216")
const GOLD_FILL_HI := Color("ffe37a")
const GOLD_FILL_LO := Color("9e640b")
const GOLD_BTN_TEXT := Color("1d1510")

const INK := Color("f4ecd8")
const INK_SOFT := Color("c9bfa6")
const INK_DIM := Color("8a7962")
const GREEN := Color("7ad36b")
const GREEN_HI := Color("b6f2a8")
const GREEN_LO := Color("49943d")
const RED := Color("ff7a6b")
const WARN_TEXT := Color("ffb454")

## Ícone 14x14 (exibido em escala 2x = 28x28): escudo em madeira/bronze com seta dourada de download.
const UPDATE_ICON_ROWS: Array[String] = [
	"..kkkkkkkkkk..",
	".klllbbbbbbsk.",
	"klmdddwwdddmsk",
	"kbddddyyddddsk",
	"kbddddyyddddsk",
	"kbddwwyyooddsk",
	"kbdddwyyodddsk",
	"kbddddyoddddsk",
	".kbddddddddsk.",
	"..kbdwyyodsk..",
	"...kbddddsk...",
	"....kbddsk....",
	".....kbsk.....",
	"......kk......",
]

const UPDATE_ICON_PAL := {
	"k": Color("110b08"),
	"l": Color("c99c58"),
	"b": Color("8a6a3e"),
	"s": Color("594022"),
	"m": Color("2a1e15"),
	"d": Color("1a120d"),
	"w": Color("fff4b0"),
	"y": Color("ffd23f"),
	"o": Color("d48a18"),
}

static var _icon_tex: Texture2D

var _built := false
var _state := "hidden"
var _stage := "downloading"
var _info: Dictionary = {}
var _fallback_url := RELEASES_PAGE
var _can_write := true
var _can_retry := true

var _stage_host: Control
var _panel: Panel
var _icon_rect: TextureRect
var _title_lbl: Label
var _badges_row: HBoxContainer
var _ver_old_lbl: Label
var _ver_new_lbl: Label
var _size_pill: PanelContainer
var _size_lbl: Label
var _header_sub_lbl: Label

var _available_view: Control
var _notes_panel: Panel
var _notes_scroll: ScrollContainer
var _notes_lbl: Label
var _warn_panel: PanelContainer
var _warn_lbl: Label
var _btn_confirm: Button
var _btn_dismiss: Button

var _progress_view: Control
var _prog_title_lbl: Label
var _bar_frame: Panel
var _bar_fill: ColorRect
var _bar_shine: ColorRect
var _bar_shade: ColorRect
var _bar_pct_lbl: Label
var _prog_sub_lbl: Label
var _prog_hint_lbl: Label
var _btn_cancel: Button

var _error_view: Control
var _err_scroll: ScrollContainer
var _err_lbl: Label
var _btn_err_browser: Button
var _btn_err_retry: Button
var _btn_err_close: Button


func _init() -> void:
	visible = false
	_state = "hidden"


func _ready() -> void:
	_ensure_built()
	if _state == "hidden":
		visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _state == "hidden":
		return
	if event.is_action_pressed("ui_cancel"):
		if handle_cancel() and is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_tab_prev") or event.is_action_pressed("ui_tab_next") or event.is_action_pressed("ui_settings"):
		if is_inside_tree():
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- API pública

func show_available(info: Dictionary) -> void:
	_ensure_built()
	_info = info.duplicate(true)
	_can_write = bool(_info.get("can_write", true))
	var raw_url := str(_info.get("html_url", RELEASES_PAGE)).strip_edges()
	_fallback_url = raw_url if raw_url != "" else RELEASES_PAGE
	_state = "available"

	_title_lbl.text = "NOVA ATUALIZAÇÃO"
	_title_lbl.add_theme_color_override("font_color", GOLD)
	_apply_version_badges()
	_badges_row.visible = true
	_header_sub_lbl.visible = false

	var notes := str(_info.get("notes", "")).strip_edges()
	_notes_lbl.text = notes if notes != "" else "Melhorias, correções e novidades disponíveis nesta versão."
	_notes_scroll.scroll_vertical = 0

	if _can_write:
		_notes_panel.size = Vector2(CONTENT_W, 204.0)
		_warn_panel.visible = false
		_btn_confirm.text = "ATUALIZAR AGORA"
	else:
		_notes_panel.size = Vector2(CONTENT_W, 162.0)
		_warn_panel.visible = true
		_btn_confirm.text = "Abrir no Navegador"

	_switch_view("available")
	visible = true
	_focus_widget(_btn_confirm)


func set_progress(downloaded: int, total: int, speed_bps: float, stage: String) -> void:
	_ensure_built()
	_state = "progress"
	_stage = stage if stage in ["downloading", "verifying", "applying"] else "downloading"

	_title_lbl.text = "ATUALIZANDO APOKELYPSE 2"
	_title_lbl.add_theme_color_override("font_color", GOLD)
	_apply_header_context("Baixando e instalando pacote oficial...")

	var ratio := 0.0
	if _stage == "downloading":
		_prog_title_lbl.text = "BAIXANDO ATUALIZAÇÃO..."
		_prog_title_lbl.add_theme_color_override("font_color", GOLD)
		if total > 0:
			ratio = clampf(float(downloaded) / float(total), 0.0, 1.0)
			var spd := _format_speed(speed_bps)
			_prog_sub_lbl.text = "%s / %s%s" % [_format_pair_bytes(downloaded, total), _format_pair_bytes(total, total), ("  ·  " + spd) if spd != "" else ""]
		elif downloaded > 0:
			var spd := _format_speed(speed_bps)
			_prog_sub_lbl.text = "Baixado: %s%s" % [_format_bytes(downloaded), ("  ·  " + spd) if spd != "" else ""]
		else:
			_prog_sub_lbl.text = "Preparando download..."
		_prog_hint_lbl.text = "Seu progresso e save permanecem intactos."
		_btn_cancel.disabled = false
	elif _stage == "verifying":
		_prog_title_lbl.text = "VERIFICANDO INTEGRIDADE..."
		_prog_title_lbl.add_theme_color_override("font_color", GOLD)
		ratio = clampf(float(downloaded) / float(total), 0.0, 1.0) if total > 0 else 1.0
		_prog_sub_lbl.text = "Validando SHA-256..."
		_prog_hint_lbl.text = "Não feche o jogo durante esta etapa."
		_btn_cancel.disabled = true
	else:
		_prog_title_lbl.text = "APLICANDO ARQUIVOS..."
		_prog_title_lbl.add_theme_color_override("font_color", GOLD)
		ratio = clampf(float(downloaded) / float(total), 0.0, 1.0) if total > 0 else 1.0
		_prog_sub_lbl.text = "Substituindo arquivos com segurança..."
		_prog_hint_lbl.text = "Não feche o jogo durante esta etapa."
		_btn_cancel.disabled = true

	_paint_progress_bar(ratio, false)
	_btn_cancel.visible = true
	_paint_cancel_btn(_stage == "downloading")

	_switch_view("progress")
	visible = true
	if _stage == "downloading":
		_focus_widget(_btn_cancel)
	else:
		_release_modal_focus()


func show_error(message: String, fallback_url: String, can_retry := true) -> void:
	_ensure_built()
	_state = "error"
	_can_retry = can_retry
	var clean_url := fallback_url.strip_edges()
	if clean_url != "":
		_fallback_url = clean_url
	elif _fallback_url == "":
		_fallback_url = RELEASES_PAGE

	_title_lbl.text = "ERRO NA ATUALIZAÇÃO"
	_title_lbl.add_theme_color_override("font_color", RED)
	_badges_row.visible = false
	_header_sub_lbl.text = "Não foi possível concluir a atualização automática."
	_header_sub_lbl.visible = true

	var clean_msg := message.strip_edges()
	_err_lbl.text = clean_msg if clean_msg != "" else "Ocorreu um erro inesperado durante a atualização."
	_err_scroll.scroll_vertical = 0

	_btn_err_retry.visible = _can_retry
	_wire_error_focus_neighbors()

	_switch_view("error")
	visible = true
	_focus_widget(_btn_err_browser)


func show_restarting() -> void:
	_ensure_built()
	_state = "restarting"

	_title_lbl.text = "ATUALIZAÇÃO PRONTA"
	_title_lbl.add_theme_color_override("font_color", GREEN)
	_apply_header_context("Nova versão instalada com sucesso.")

	_prog_title_lbl.text = "ATUALIZAÇÃO CONCLUÍDA!"
	_prog_title_lbl.add_theme_color_override("font_color", GREEN)
	_prog_sub_lbl.text = "Reiniciando Apokelypse 2..."
	_prog_hint_lbl.text = ""
	_paint_progress_bar(1.0, true)
	_btn_cancel.visible = false
	_btn_cancel.disabled = true

	_switch_view("progress")
	visible = true
	_release_modal_focus()


func close_modal() -> void:
	_state = "hidden"
	visible = false
	_release_modal_focus()


func current_state() -> String:
	return _state


func handle_cancel() -> bool:
	if not visible or _state == "hidden":
		return false
	if _state == "available" or _state == "error":
		Sfx.ui(Sfx.BACK)
		close_modal()
		dismissed.emit()
		return true
	if _state == "progress" or _state == "restarting":
		return true
	return false


# ---------------------------------------------------------------- construção

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var overlay := ColorRect.new()
	overlay.name = "Overlay"
	overlay.color = OVERLAY_COLOR
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	_stage_host = UiStyle.stage()
	_stage_host.name = "Palco"
	add_child(_stage_host)

	_panel = Panel.new()
	_panel.name = "PainelModal"
	_panel.position = (UiStyle.STAGE - MODAL_SIZE) * 0.5
	_panel.size = MODAL_SIZE
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", UiStyle.box(BG_PANEL, BORDER_WOOD, 3, 0))
	_stage_host.add_child(_panel)

	var inner_frame := Panel.new()
	inner_frame.name = "MolduraInterna"
	inner_frame.position = Vector2(6.0, 6.0)
	inner_frame.size = MODAL_SIZE - Vector2(12.0, 12.0)
	inner_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_frame.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0, 0), BORDER_MUTED, 1, 0))
	_panel.add_child(inner_frame)

	for corner: Vector2 in [
		Vector2(10.0, 10.0),
		Vector2(MODAL_SIZE.x - 14.0, 10.0),
		Vector2(10.0, MODAL_SIZE.y - 14.0),
		Vector2(MODAL_SIZE.x - 14.0, MODAL_SIZE.y - 14.0),
	]:
		var stud := ColorRect.new()
		stud.position = corner
		stud.size = Vector2(4.0, 4.0)
		stud.color = GOLD
		stud.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(stud)

	_build_header()
	_build_available_view()
	_build_progress_view()
	_build_error_view()
	_switch_view("available")


func _build_header() -> void:
	var icon_socket := Panel.new()
	icon_socket.name = "IconeCaixa"
	icon_socket.position = Vector2(CONTENT_X, 22.0)
	icon_socket.size = Vector2(36.0, 36.0)
	icon_socket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_socket.add_theme_stylebox_override("panel", UiStyle.box(BG_DARK, BORDER_WOOD, 1, 0))
	_panel.add_child(icon_socket)

	_icon_rect = TextureRect.new()
	_icon_rect.name = "IconeAtualizacao"
	_icon_rect.texture = _update_icon()
	_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_icon_rect.position = Vector2(4.0, 4.0)
	_icon_rect.size = Vector2(28.0, 28.0)
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_socket.add_child(_icon_rect)

	_title_lbl = _trimmed_label("NOVA ATUALIZAÇÃO", UiStyle.bold, 18, GOLD)
	_title_lbl.name = "TituloModal"
	_title_lbl.position = Vector2(CONTENT_X + 46.0, 26.0)
	_title_lbl.size = Vector2(CONTENT_W - 46.0, 28.0)
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_color_override("font_outline_color", Color("0f0906"))
	_title_lbl.add_theme_constant_override("outline_size", 4)
	_panel.add_child(_title_lbl)

	_badges_row = HBoxContainer.new()
	_badges_row.name = "LinhaBadges"
	_badges_row.position = Vector2(CONTENT_X, 66.0)
	_badges_row.size = Vector2(CONTENT_W, 24.0)
	_badges_row.add_theme_constant_override("separation", 8)
	_badges_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_badges_row)

	var ver_pill := _pill_panel(BG_DARK, BORDER_MUTED)
	ver_pill.name = "BadgeVersao"
	_badges_row.add_child(ver_pill)

	var ver_hbox := HBoxContainer.new()
	ver_hbox.add_theme_constant_override("separation", 6)
	ver_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ver_pill.add_child(ver_hbox)

	_ver_old_lbl = UiStyle.label("v0.0.0", UiStyle.regular, 11, INK_SOFT)
	ver_hbox.add_child(_ver_old_lbl)

	var arrow_lbl := UiStyle.label("->", UiStyle.bold, 11, GOLD)
	ver_hbox.add_child(arrow_lbl)

	_ver_new_lbl = UiStyle.label("v0.0.0", UiStyle.bold, 11, GREEN)
	ver_hbox.add_child(_ver_new_lbl)

	_size_pill = _pill_panel(BG_LEATHER, BORDER_MUTED)
	_size_pill.name = "BadgeTamanho"
	_badges_row.add_child(_size_pill)

	_size_lbl = UiStyle.label("", UiStyle.bold, 11, GOLD)
	_size_pill.add_child(_size_lbl)

	_header_sub_lbl = _trimmed_label("", UiStyle.regular, 11, INK_SOFT)
	_header_sub_lbl.name = "SubtituloCabecalho"
	_header_sub_lbl.position = Vector2(CONTENT_X, 68.0)
	_header_sub_lbl.size = Vector2(CONTENT_W, 20.0)
	_header_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_sub_lbl.visible = false
	_panel.add_child(_header_sub_lbl)

	var divider := ColorRect.new()
	divider.name = "DivisorCabecalho"
	divider.position = Vector2(CONTENT_X, 98.0)
	divider.size = Vector2(CONTENT_W, 2.0)
	divider.color = BORDER_MUTED
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(divider)


func _build_available_view() -> void:
	_available_view = Control.new()
	_available_view.name = "VistaDisponivel"
	_available_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_available_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_available_view)

	var notes_cap := UiStyle.label("NOTAS DA VERSÃO", UiStyle.bold, 10, INK_SOFT)
	notes_cap.position = Vector2(CONTENT_X, 108.0)
	notes_cap.size = Vector2(CONTENT_W, 14.0)
	_available_view.add_child(notes_cap)

	_notes_panel = Panel.new()
	_notes_panel.name = "CaixaNotas"
	_notes_panel.position = Vector2(CONTENT_X, 126.0)
	_notes_panel.size = Vector2(CONTENT_W, 204.0)
	_notes_panel.add_theme_stylebox_override("panel", UiStyle.box(BG_DARK, BORDER_MUTED, 2, 0))
	_available_view.add_child(_notes_panel)

	var notes_pad := MarginContainer.new()
	notes_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notes_pad.add_theme_constant_override("margin_left", 12)
	notes_pad.add_theme_constant_override("margin_right", 10)
	notes_pad.add_theme_constant_override("margin_top", 10)
	notes_pad.add_theme_constant_override("margin_bottom", 10)
	_notes_panel.add_child(notes_pad)

	_notes_scroll = _make_scroll("RolagemNotas")
	notes_pad.add_child(_notes_scroll)

	_notes_lbl = UiStyle.label("", UiStyle.regular, 11, INK, true)
	_notes_lbl.name = "TextoNotas"
	_notes_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_lbl.add_theme_constant_override("line_spacing", 4)
	_notes_scroll.add_child(_notes_lbl)

	_warn_panel = PanelContainer.new()
	_warn_panel.name = "AvisoPermissao"
	_warn_panel.position = Vector2(CONTENT_X, 294.0)
	_warn_panel.size = Vector2(CONTENT_W, 38.0)
	_warn_panel.custom_minimum_size = Vector2(CONTENT_W, 38.0)
	_warn_panel.visible = false
	var warn_box := UiStyle.box(BG_WARN, BORDER_WARN, 2, 0).duplicate() as StyleBoxFlat
	warn_box.content_margin_left = 10.0
	warn_box.content_margin_right = 10.0
	warn_box.content_margin_top = 4.0
	warn_box.content_margin_bottom = 4.0
	_warn_panel.add_theme_stylebox_override("panel", warn_box)
	_available_view.add_child(_warn_panel)

	_warn_lbl = UiStyle.label("Pasta sem permissão de escrita: abra no navegador para baixar.", UiStyle.bold, 10, WARN_TEXT, true)
	_warn_lbl.custom_minimum_size = Vector2(CONTENT_W - 24.0, 0.0)
	_warn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_warn_panel.add_child(_warn_lbl)

	var footer := HBoxContainer.new()
	footer.name = "RodapeDisponivel"
	footer.position = Vector2(CONTENT_X, 344.0)
	footer.size = Vector2(CONTENT_W, 40.0)
	footer.add_theme_constant_override("separation", 12)
	_available_view.add_child(footer)

	_btn_confirm = Button.new()
	_btn_confirm.name = "BtnAtualizarAgora"
	_btn_confirm.text = "ATUALIZAR AGORA"
	_btn_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_confirm.size_flags_stretch_ratio = 1.75
	_btn_confirm.custom_minimum_size = Vector2(0.0, 40.0)
	_btn_confirm.focus_mode = Control.FOCUS_ALL
	_style_gold_button(_btn_confirm, 13)
	_btn_confirm.pressed.connect(_on_confirm_pressed)
	footer.add_child(_btn_confirm)

	_btn_dismiss = Button.new()
	_btn_dismiss.name = "BtnDepois"
	_btn_dismiss.text = "[Esc] Depois"
	_btn_dismiss.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_dismiss.size_flags_stretch_ratio = 1.0
	_btn_dismiss.custom_minimum_size = Vector2(0.0, 40.0)
	_btn_dismiss.focus_mode = Control.FOCUS_ALL
	_style_wood_button(_btn_dismiss, 12)
	_btn_dismiss.pressed.connect(_on_dismiss_pressed)
	footer.add_child(_btn_dismiss)

	_btn_confirm.focus_neighbor_right = _btn_confirm.get_path_to(_btn_dismiss)
	_btn_dismiss.focus_neighbor_left = _btn_dismiss.get_path_to(_btn_confirm)


func _build_progress_view() -> void:
	_progress_view = Control.new()
	_progress_view.name = "VistaProgresso"
	_progress_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_progress_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_progress_view)

	var card := Panel.new()
	card.name = "PainelProgresso"
	card.position = Vector2(22.0, 128.0)
	card.size = Vector2(536.0, 184.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiStyle.box(BG_LEATHER, BORDER_MUTED, 2, 0))
	_progress_view.add_child(card)

	_prog_title_lbl = _trimmed_label("BAIXANDO ATUALIZAÇÃO...", UiStyle.bold, 15, GOLD)
	_prog_title_lbl.name = "TituloEtapa"
	_prog_title_lbl.position = Vector2(CONTENT_X, 150.0)
	_prog_title_lbl.size = Vector2(CONTENT_W, 24.0)
	_prog_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prog_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progress_view.add_child(_prog_title_lbl)

	_bar_frame = Panel.new()
	_bar_frame.name = "BarraProgresso"
	_bar_frame.position = Vector2(CONTENT_X, 190.0)
	_bar_frame.size = Vector2(BAR_W, BAR_H)
	_bar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_frame.add_theme_stylebox_override("panel", UiStyle.box(BG_DARK, BORDER_WOOD, int(BAR_BORDER), 0))
	_progress_view.add_child(_bar_frame)

	_bar_fill = ColorRect.new()
	_bar_fill.name = "Preenchimento"
	_bar_fill.position = Vector2(BAR_BORDER, BAR_BORDER)
	_bar_fill.size = Vector2(0.0, BAR_H - BAR_BORDER * 2.0)
	_bar_fill.color = GOLD_FILL
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_frame.add_child(_bar_fill)

	_bar_shine = ColorRect.new()
	_bar_shine.position = Vector2.ZERO
	_bar_shine.size = Vector2(0.0, 3.0)
	_bar_shine.color = GOLD_FILL_HI
	_bar_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_fill.add_child(_bar_shine)

	_bar_shade = ColorRect.new()
	_bar_shade.position = Vector2(0.0, BAR_H - BAR_BORDER * 2.0 - 2.0)
	_bar_shade.size = Vector2(0.0, 2.0)
	_bar_shade.color = GOLD_FILL_LO
	_bar_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_fill.add_child(_bar_shade)

	_bar_pct_lbl = UiStyle.label("0%", UiStyle.bold, 12, INK)
	_bar_pct_lbl.name = "Porcentagem"
	_bar_pct_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_pct_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bar_pct_lbl.add_theme_color_override("font_outline_color", BG_DARK)
	_bar_pct_lbl.add_theme_constant_override("outline_size", 4)
	_bar_frame.add_child(_bar_pct_lbl)

	_prog_sub_lbl = _trimmed_label("", UiStyle.regular, 11, INK)
	_prog_sub_lbl.name = "SubtituloProgresso"
	_prog_sub_lbl.position = Vector2(CONTENT_X, 226.0)
	_prog_sub_lbl.size = Vector2(CONTENT_W, 20.0)
	_prog_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prog_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progress_view.add_child(_prog_sub_lbl)

	_prog_hint_lbl = _trimmed_label("", UiStyle.regular, 9, INK_DIM)
	_prog_hint_lbl.name = "DicaProgresso"
	_prog_hint_lbl.position = Vector2(CONTENT_X, 266.0)
	_prog_hint_lbl.size = Vector2(CONTENT_W, 16.0)
	_prog_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prog_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progress_view.add_child(_prog_hint_lbl)

	_btn_cancel = Button.new()
	_btn_cancel.name = "BtnCancelar"
	_btn_cancel.text = "Cancelar"
	_btn_cancel.position = Vector2((MODAL_SIZE.x - 184.0) * 0.5, 344.0)
	_btn_cancel.size = Vector2(184.0, 40.0)
	_btn_cancel.focus_mode = Control.FOCUS_ALL
	_btn_cancel.pressed.connect(_on_cancel_pressed)
	_paint_cancel_btn(true)
	_progress_view.add_child(_btn_cancel)


func _build_error_view() -> void:
	_error_view = Control.new()
	_error_view.name = "VistaErro"
	_error_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_error_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_error_view)

	var err_panel := Panel.new()
	err_panel.name = "CaixaErro"
	err_panel.position = Vector2(CONTENT_X, 120.0)
	err_panel.size = Vector2(CONTENT_W, 180.0)
	err_panel.add_theme_stylebox_override("panel", UiStyle.box(BG_ERROR, RED, 2, 0))
	_error_view.add_child(err_panel)

	var err_pad := MarginContainer.new()
	err_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	err_pad.add_theme_constant_override("margin_left", 14)
	err_pad.add_theme_constant_override("margin_right", 12)
	err_pad.add_theme_constant_override("margin_top", 14)
	err_pad.add_theme_constant_override("margin_bottom", 14)
	err_panel.add_child(err_pad)

	_err_scroll = _make_scroll("RolagemErro")
	err_pad.add_child(_err_scroll)

	_err_lbl = UiStyle.label("", UiStyle.regular, 12, INK, true)
	_err_lbl.name = "TextoErro"
	_err_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_err_lbl.add_theme_constant_override("line_spacing", 4)
	_err_scroll.add_child(_err_lbl)

	var err_hint := _trimmed_label("Você pode baixar pelo navegador ou tentar novamente.", UiStyle.regular, 10, INK_SOFT)
	err_hint.position = Vector2(CONTENT_X, 310.0)
	err_hint.size = Vector2(CONTENT_W, 16.0)
	_error_view.add_child(err_hint)

	var footer := HBoxContainer.new()
	footer.name = "RodapeErro"
	footer.position = Vector2(CONTENT_X, 344.0)
	footer.size = Vector2(CONTENT_W, 40.0)
	footer.add_theme_constant_override("separation", 10)
	_error_view.add_child(footer)

	_btn_err_browser = Button.new()
	_btn_err_browser.name = "BtnAbrirNavegador"
	_btn_err_browser.text = "ABRIR NO NAVEGADOR"
	_btn_err_browser.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_err_browser.size_flags_stretch_ratio = 1.35
	_btn_err_browser.custom_minimum_size = Vector2(0.0, 40.0)
	_btn_err_browser.focus_mode = Control.FOCUS_ALL
	_style_gold_button(_btn_err_browser, 11)
	_btn_err_browser.pressed.connect(_on_browser_pressed)
	footer.add_child(_btn_err_browser)

	_btn_err_retry = Button.new()
	_btn_err_retry.name = "BtnTentarNovamente"
	_btn_err_retry.text = "Tentar Novamente"
	_btn_err_retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_err_retry.size_flags_stretch_ratio = 1.1
	_btn_err_retry.custom_minimum_size = Vector2(0.0, 40.0)
	_btn_err_retry.focus_mode = Control.FOCUS_ALL
	_style_wood_button(_btn_err_retry, 11, true)
	_btn_err_retry.pressed.connect(_on_retry_pressed)
	footer.add_child(_btn_err_retry)

	_btn_err_close = Button.new()
	_btn_err_close.name = "BtnFecharErro"
	_btn_err_close.text = "[Esc] Fechar"
	_btn_err_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_err_close.size_flags_stretch_ratio = 0.85
	_btn_err_close.custom_minimum_size = Vector2(0.0, 40.0)
	_btn_err_close.focus_mode = Control.FOCUS_ALL
	_style_wood_button(_btn_err_close, 11)
	_btn_err_close.pressed.connect(_on_dismiss_pressed)
	footer.add_child(_btn_err_close)


# ---------------------------------------------------------------- ações e estado

func _switch_view(which: String) -> void:
	_available_view.visible = which == "available"
	_progress_view.visible = which == "progress"
	_error_view.visible = which == "error"


func _on_confirm_pressed() -> void:
	Sfx.ui(Sfx.SELECT)
	if not _can_write:
		_open_fallback_url()
		return
	var payload := _info.duplicate(true)
	set_progress(0, int(_info.get("asset_size", 0)), 0.0, "downloading")
	update_confirmed.emit(payload)


func _on_retry_pressed() -> void:
	Sfx.ui(Sfx.SELECT)
	var payload := _info.duplicate(true)
	set_progress(0, int(_info.get("asset_size", 0)), 0.0, "downloading")
	update_confirmed.emit(payload)


func _on_browser_pressed() -> void:
	Sfx.ui(Sfx.SELECT)
	_open_fallback_url()


func _on_dismiss_pressed() -> void:
	Sfx.ui(Sfx.BACK)
	close_modal()
	dismissed.emit()


func _on_cancel_pressed() -> void:
	if _stage != "downloading":
		return
	Sfx.ui(Sfx.BACK)
	update_cancelled.emit()
	close_modal()


func _open_fallback_url() -> void:
	var url := _fallback_url.strip_edges()
	if url == "":
		url = RELEASES_PAGE
	if DisplayServer.get_name() != "headless":
		OS.shell_open(url)


# ---------------------------------------------------------------- helpers visuais

func _apply_version_badges() -> void:
	_ver_old_lbl.text = _format_version(str(_info.get("current_version", "")))
	_ver_new_lbl.text = _format_version(str(_info.get("version", _info.get("tag", ""))))
	var asset_bytes := int(_info.get("asset_size", 0))
	var size_txt := _format_approx_size(asset_bytes)
	_size_pill.visible = size_txt != ""
	_size_lbl.text = size_txt


func _apply_header_context(fallback_sub: String) -> void:
	if str(_info.get("version", "")) != "" or str(_info.get("tag", "")) != "":
		_apply_version_badges()
		_badges_row.visible = true
		_header_sub_lbl.visible = false
	else:
		_badges_row.visible = false
		_header_sub_lbl.text = fallback_sub
		_header_sub_lbl.visible = true


func _paint_progress_bar(ratio: float, completed: bool) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	var inner_max_w := BAR_W - BAR_BORDER * 2.0
	var fill_w := float(roundi(inner_max_w * clamped))
	_bar_fill.size.x = fill_w
	_bar_shine.size.x = fill_w
	_bar_shade.size.x = fill_w

	if completed:
		_bar_frame.add_theme_stylebox_override("panel", UiStyle.box(BG_DARK, GREEN, int(BAR_BORDER), 0))
		_bar_fill.color = GREEN
		_bar_shine.color = GREEN_HI
		_bar_shade.color = GREEN_LO
		_bar_pct_lbl.text = "100%"
	else:
		_bar_frame.add_theme_stylebox_override("panel", UiStyle.box(BG_DARK, BORDER_WOOD, int(BAR_BORDER), 0))
		_bar_fill.color = GOLD_FILL
		_bar_shine.color = GOLD_FILL_HI
		_bar_shade.color = GOLD_FILL_LO
		_bar_pct_lbl.text = "%d%%" % clampi(roundi(clamped * 100.0), 0, 100)


func _paint_cancel_btn(enabled_btn: bool) -> void:
	var fill := BG_LEATHER if enabled_btn else BG_DARK
	var edge := BORDER_WOOD if enabled_btn else BORDER_MUTED
	for st: String in ["normal", "pressed", "disabled"]:
		_btn_cancel.add_theme_stylebox_override(st, UiStyle.box(fill, edge, 2, 0))
	var hot := UiStyle.box(Color("3a291c"), GOLD, 2, 0) if enabled_btn else UiStyle.box(fill, edge, 2, 0)
	_btn_cancel.add_theme_stylebox_override("hover", hot)
	_btn_cancel.add_theme_stylebox_override("focus", hot)
	_btn_cancel.add_theme_font_override("font", UiStyle.bold)
	_btn_cancel.add_theme_font_size_override("font_size", 12)
	var txt_col := INK if enabled_btn else INK_DIM
	for fc: String in ["font_color", "font_pressed_color", "font_disabled_color"]:
		_btn_cancel.add_theme_color_override(fc, txt_col)
	for fc: String in ["font_hover_color", "font_focus_color"]:
		_btn_cancel.add_theme_color_override(fc, GOLD if enabled_btn else txt_col)


func _wire_error_focus_neighbors() -> void:
	if _btn_err_retry.visible:
		_btn_err_browser.focus_neighbor_right = _btn_err_browser.get_path_to(_btn_err_retry)
		_btn_err_retry.focus_neighbor_left = _btn_err_retry.get_path_to(_btn_err_browser)
		_btn_err_retry.focus_neighbor_right = _btn_err_retry.get_path_to(_btn_err_close)
		_btn_err_close.focus_neighbor_left = _btn_err_close.get_path_to(_btn_err_retry)
	else:
		_btn_err_browser.focus_neighbor_right = _btn_err_browser.get_path_to(_btn_err_close)
		_btn_err_close.focus_neighbor_left = _btn_err_close.get_path_to(_btn_err_browser)


func _focus_widget(ctrl: Control) -> void:
	if ctrl != null and ctrl.visible and is_inside_tree():
		ctrl.grab_focus.call_deferred()


func _release_modal_focus() -> void:
	if not is_inside_tree():
		return
	var owner_focus := get_viewport().gui_get_focus_owner()
	if owner_focus != null and is_ancestor_of(owner_focus):
		owner_focus.release_focus()


static func _trimmed_label(text_val: String, font: Font, font_sz: int, col: Color) -> Label:
	var l := UiStyle.label(text_val, font, font_sz, col)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	return l


static func _pill_panel(fill: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var box := UiStyle.box(fill, border, 1, 0).duplicate() as StyleBoxFlat
	box.content_margin_left = 8.0
	box.content_margin_right = 8.0
	box.content_margin_top = 3.0
	box.content_margin_bottom = 3.0
	p.add_theme_stylebox_override("panel", box)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func _make_scroll(node_name: String) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = node_name
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.focus_mode = Control.FOCUS_NONE
	sc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	sc.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var bar := sc.get_v_scroll_bar()
	bar.custom_minimum_size = Vector2(8.0, 0.0)
	var track := UiStyle.box(BG_PANEL, BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	track.content_margin_left = 4.0
	track.content_margin_right = 4.0
	for st: String in ["scroll", "scroll_focus"]:
		bar.add_theme_stylebox_override(st, track)
	for pair: Array in [["grabber", BORDER_WOOD], ["grabber_highlight", INK_SOFT], ["grabber_pressed", GOLD]]:
		var grab := UiStyle.box(pair[1] as Color, pair[1] as Color, 0, 0).duplicate() as StyleBoxFlat
		grab.content_margin_top = 8.0
		grab.content_margin_bottom = 8.0
		bar.add_theme_stylebox_override(str(pair[0]), grab)
	return sc


static func _style_gold_button(btn: Button, font_sz: int) -> void:
	var normal := UiStyle.box(GOLD_FILL, GOLD, 2, 0)
	var hot := UiStyle.box(GOLD, GOLD_HI, 2, 0)
	var pressed := UiStyle.box(GOLD_FILL_LO, GOLD, 2, 0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hot)
	btn.add_theme_stylebox_override("focus", hot)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_font_override("font", UiStyle.bold)
	btn.add_theme_font_size_override("font_size", font_sz)
	for fc: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(fc, GOLD_BTN_TEXT)


static func _style_wood_button(btn: Button, font_sz: int, accent := false) -> void:
	var border_col := BORDER_WOOD if accent else BORDER_MUTED
	var normal := UiStyle.box(BG_LEATHER, border_col, 2, 0)
	var hot := UiStyle.box(Color("38281c"), GOLD, 2, 0)
	var pressed := UiStyle.box(BG_PANEL, BORDER_WOOD, 2, 0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hot)
	btn.add_theme_stylebox_override("focus", hot)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_font_override("font", UiStyle.bold)
	btn.add_theme_font_size_override("font_size", font_sz)
	var base_txt := INK if accent else INK_SOFT
	btn.add_theme_color_override("font_color", base_txt)
	btn.add_theme_color_override("font_pressed_color", INK)
	btn.add_theme_color_override("font_hover_color", GOLD)
	btn.add_theme_color_override("font_focus_color", GOLD)


static func _update_icon() -> Texture2D:
	if _icon_tex == null:
		var img := ChestArt.rows_image(UPDATE_ICON_ROWS, UPDATE_ICON_PAL)
		_icon_tex = ImageTexture.create_from_image(img)
	return _icon_tex


static func _format_version(raw: String) -> String:
	var clean := raw.strip_edges().lstrip("vV")
	return ("v" + clean) if clean != "" else "---"


static func _format_approx_size(bytes_val: int) -> String:
	if bytes_val <= 0:
		return ""
	if bytes_val < 1048576:
		return "~%d KB" % maxi(1, roundi(float(bytes_val) / 1024.0))
	if bytes_val < 1073741824:
		return "~%d MB" % maxi(1, roundi(float(bytes_val) / 1048576.0))
	return "~%.1f GB" % (float(bytes_val) / 1073741824.0)


static func _format_bytes(bytes_val: int) -> String:
	var b := maxi(0, bytes_val)
	if b < 1024:
		return "%d B" % b
	if b < 1048576:
		return "%.1f KB" % (float(b) / 1024.0)
	return "%.1f MB" % (float(b) / 1048576.0)


static func _format_pair_bytes(bytes_val: int, ref_total: int) -> String:
	var b := maxi(0, bytes_val)
	if ref_total >= 1048576:
		return "%.1f MB" % (float(b) / 1048576.0)
	if ref_total >= 1024:
		return "%.1f KB" % (float(b) / 1024.0)
	return "%d B" % b


static func _format_speed(bps: float) -> String:
	if bps <= 0.0:
		return ""
	if bps < 1024.0:
		return "%.0f B/s" % bps
	if bps < 1048576.0:
		return "%.1f KB/s" % (bps / 1024.0)
	return "%.1f MB/s" % (bps / 1048576.0)
