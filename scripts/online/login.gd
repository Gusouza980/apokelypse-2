extends Node

@onready var _form: VBoxContainer = $UI/Center/Form
@onready var _auth: Node = get_node("/root/OnlineAuth")
var _email := LineEdit.new()
var _password := LineEdit.new()
var _confirm := LineEdit.new()
var _submit := Button.new()
var _switch := Button.new()
var _status := Label.new()
var _remember := CheckBox.new()
var _keep := CheckBox.new()
var _resume := Button.new()
var _register := false
## Enviados no último "Entrar"; vão para o LoginStore só se a conta aceitar.
var _sent_email := ""
var _sent_password := ""
var _bootstrap_script: Script = preload("res://scripts/online/player_bootstrap.gd")
const LoginStore := preload("res://scripts/online/login_store.gd")


func _ready() -> void:
	$UI/Center/Form/Logo.texture = preload("res://assets/ui/logo.png")
	_field(_email, "E-mail", false)
	_field(_password, "Senha", true)
	_field(_confirm, "Repita a senha", true)
	_email.text_submitted.connect(func(_value: String) -> void: _password.grab_focus())
	_password.text_submitted.connect(_on_password)
	_confirm.text_submitted.connect(func(_value: String) -> void: _send())
	_email.text = LoginStore.value("email")
	_check(_remember, "Lembrar e-mail e senha", not LoginStore.value("password").is_empty())
	_remember.toggled.connect(func(on: bool) -> void:
		if not on:
			LoginStore.put("email", "")
			LoginStore.put("password", ""))
	_check(_keep, "Manter conectado", not LoginStore.value("token").is_empty())
	_keep.toggled.connect(func(on: bool) -> void:
		if not on:
			LoginStore.put("token", "")
			_resume.hide())
	_submit.custom_minimum_size.y = 52
	_submit.add_theme_font_override("font", UiStyle.bold)
	_submit.add_theme_font_size_override("font_size", 20)
	_submit.add_theme_stylebox_override("normal", UiStyle.box(Color("efa935"), UiStyle.GOLD, 2, 3))
	_submit.add_theme_stylebox_override("hover", UiStyle.box(UiStyle.GOLD, Color.WHITE, 2, 3))
	_submit.add_theme_stylebox_override("pressed", UiStyle.box(Color("d89216"), UiStyle.GOLD, 2, 3))
	_submit.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, Color.WHITE, 2, 3))
	_submit.add_theme_stylebox_override("disabled", UiStyle.box(Color("efa93559"), Color("ffe27a66"), 2, 3))
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_submit.add_theme_color_override(key, Color("30210f"))
	_submit.add_theme_color_override("font_disabled_color", Color("30210fa6"))
	_submit.pressed.connect(_send)
	_form.add_child(_submit)
	# Secundário: só contorno, Silkscreen menor que o "Entrar".
	_resume.text = "Entrar com a sessão salva"
	_resume.custom_minimum_size.y = 40
	_resume.add_theme_font_override("font", UiStyle.bold)
	_resume.add_theme_font_size_override("font_size", 14)
	_resume.add_theme_stylebox_override("normal", UiStyle.box(Color(0, 0, 0, 0.35), UiStyle.EDGE_HI, 2, 3))
	_resume.add_theme_stylebox_override("hover", UiStyle.box(UiStyle.PANEL_HI, UiStyle.GOLD, 2, 3))
	_resume.add_theme_stylebox_override("pressed", UiStyle.box(UiStyle.PANEL, UiStyle.GOLD, 2, 3))
	_resume.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, UiStyle.GOLD, 2, 3))
	_resume.add_theme_stylebox_override("disabled", UiStyle.box(Color(0, 0, 0, 0.25), UiStyle.EDGE, 2, 3))
	for key: String in ["font_color", "font_pressed_color"]:
		_resume.add_theme_color_override(key, UiStyle.TEXT)
	for key: String in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		_resume.add_theme_color_override(key, UiStyle.GOLD)
	_resume.add_theme_color_override("font_disabled_color", Color(UiStyle.MUTED, 0.6))
	_resume.pressed.connect(_resume_session)
	_form.add_child(_resume)
	_switch.flat = true
	_switch.add_theme_font_size_override("font_size", 18)
	_switch.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, UiStyle.GOLD, 2, 3))
	_switch.add_theme_color_override("font_color", UiStyle.TEXT)
	for key: String in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		_switch.add_theme_color_override(key, UiStyle.GOLD)
	_switch.add_theme_color_override("font_disabled_color", Color(UiStyle.MUTED, 0.6))
	_switch.pressed.connect(_toggle)
	_form.add_child(_switch)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 54
	_status.modulate = Color("ffdc9a")
	_form.add_child(_status)
	var warning := Label.new()
	warning.text = "PRÉVIA  •  Aguarde a confirmação antes de sair.\nSeu save anterior permanece intacto."
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warning.add_theme_font_size_override("font_size", 15)
	_form.add_child(warning)
	_auth.completed.connect(_done)
	_mode(false)
	_status.text = _auth.notice
	_auth.notice = ""
	if not _auth.resume_tried and not LoginStore.value("token").is_empty():
		_resume_session()


func _resume_session() -> void:
	var token := LoginStore.value("token")
	if token.is_empty() or _submit.disabled:
		return
	_sent_password = ""
	_busy(true)
	_status.text = "Entrando…"
	_auth.resume(token)


## Caixa na largura do formulário: ícone quadrado no padrão dos campos (marcada em dourado, como o "Entrar"),
## contorno dourado no foco e texto esmaecido quando desabilitada.
func _check(box: CheckBox, text: String, on: bool) -> void:
	box.text = text
	box.button_pressed = on
	box.custom_minimum_size.y = 36
	box.add_theme_font_size_override("font_size", 17)
	box.add_theme_constant_override("h_separation", 12)
	var plain: StyleBoxFlat = UiStyle.box(Color.TRANSPARENT, Color.TRANSPARENT, 2, 3).duplicate()
	plain.content_margin_left = 12
	plain.content_margin_right = 12
	var hot: StyleBoxFlat = plain.duplicate()
	hot.bg_color = Color(UiStyle.PANEL_HI, 0.75)
	hot.border_color = UiStyle.EDGE_HI
	var focus: StyleBoxFlat = plain.duplicate()
	focus.border_color = UiStyle.GOLD
	for key: String in ["normal", "pressed", "disabled"]:
		box.add_theme_stylebox_override(key, plain)
	for key: String in ["hover", "hover_pressed"]:
		box.add_theme_stylebox_override(key, hot)
	box.add_theme_stylebox_override("focus", focus)
	for key: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		box.add_theme_color_override(key, UiStyle.TEXT)
	for key: String in ["font_hover_color", "font_hover_pressed_color"]:
		box.add_theme_color_override(key, Color.WHITE)
	box.add_theme_color_override("font_disabled_color", Color(UiStyle.MUTED, 0.6))
	box.add_theme_icon_override("unchecked", _tick(UiStyle.PANEL, UiStyle.EDGE_HI, Color.TRANSPARENT))
	box.add_theme_icon_override("checked", _tick(Color("efa935"), UiStyle.GOLD, Color("30210f")))
	box.add_theme_icon_override("unchecked_disabled", _tick(Color(UiStyle.PANEL, 0.6), UiStyle.EDGE, Color.TRANSPARENT))
	box.add_theme_icon_override("checked_disabled", _tick(Color("efa93566"), Color("ffe27a66"), Color("30210fa6")))
	_form.add_child(box)


## Ícone 22 × 22 em pixel art: quadrado de borda 2 px e, se `mark` não for transparente, um visto de 2 px.
static func _tick(fill: Color, edge: Color, mark: Color) -> ImageTexture:
	const N := 22
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	for i in N:
		for j in 2:
			img.set_pixel(i, j, edge)
			img.set_pixel(i, N - 1 - j, edge)
			img.set_pixel(j, i, edge)
			img.set_pixel(N - 1 - j, i, edge)
	if mark.a > 0.0:
		# Perna curta de (5, 11) a (9, 15) e longa de (9, 15) a (16, 6), com 2 px de espessura.
		for k in 5:
			img.fill_rect(Rect2i(5 + k, 10 + k, 2, 2), mark)
		for k in 8:
			img.fill_rect(Rect2i(9 + k, 14 - k, 2, 2), mark)
	return ImageTexture.create_from_image(img)


func _field(field: LineEdit, hint: String, secret: bool) -> void:
	var box: StyleBoxFlat = UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 2, 3).duplicate()
	box.content_margin_left = 14
	box.content_margin_right = 14
	field.add_theme_stylebox_override("normal", box)
	field.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, UiStyle.GOLD, 2, 3))
	var locked: StyleBoxFlat = UiStyle.box(Color(UiStyle.PANEL, 0.6), UiStyle.EDGE, 2, 3).duplicate()
	locked.content_margin_left = 14
	locked.content_margin_right = 14
	field.add_theme_stylebox_override("read_only", locked)
	field.add_theme_color_override("font_uneditable_color", UiStyle.MUTED)
	field.add_theme_color_override("font_placeholder_color", Color("bcd0bf"))
	field.placeholder_text = hint
	field.secret = secret
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD if secret else LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	field.custom_minimum_size.y = 48
	field.add_theme_font_size_override("font_size", 19)
	_form.add_child(field)


func _on_password(_value: String) -> void:
	if _register:
		_confirm.grab_focus()
	else:
		_send()


func _toggle() -> void:
	_mode(not _register)


func _mode(register: bool) -> void:
	_register = register
	_confirm.visible = register
	_password.clear()
	_confirm.clear()
	if not register:
		_password.text = LoginStore.value("password")
	_keep.visible = not register
	_remember.visible = not register
	_resume.visible = not register and not LoginStore.value("token").is_empty()
	_status.text = ""
	_submit.text = "Criar conta" if register else "Entrar"
	_switch.text = "Já tenho uma conta" if register else "Criar uma conta"
	_email.grab_focus()


func _send() -> void:
	if _submit.disabled:
		return
	var address := _email.text.strip_edges()
	if address.count("@") != 1 or address.begins_with("@") or address.ends_with("@") or _password.text.is_empty():
		_status.text = "Informe seu e-mail e sua senha."
		return
	if _register and _confirm.text != _password.text:
		_status.text = "As senhas precisam ser iguais."
		return
	_busy(true)
	_status.text = "Conectando…"
	_sent_email = address
	_sent_password = "" if _register else _password.text
	_auth.keep_session = _keep.button_pressed and not _register
	_auth.submit(address, _password.text, _register)


func _busy(value: bool) -> void:
	_submit.disabled = value
	_switch.disabled = value
	for button: Button in [_remember, _keep, _resume]:
		button.disabled = value
	for field: LineEdit in [_email, _password, _confirm]:
		field.editable = not value


func _done(message: String) -> void:
	_busy(false)
	if not _auth.user_id.is_empty() and not _sent_password.is_empty() and _remember.button_pressed:
		LoginStore.put("email", _sent_email)
		LoginStore.put("password", _sent_password)
	_sent_password = ""
	_mode(false)
	if not _auth.user_id.is_empty():
		for child: Control in _form.get_children():
			if child != _form.get_node("Logo"):
				child.hide()
		_form.add_child(_bootstrap_script.new())
		return
	_status.text = message
	_password.grab_focus()
