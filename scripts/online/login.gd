extends Node

@onready var _form: VBoxContainer = $UI/Center/Form
@onready var _auth: Node = get_node("/root/OnlineAuth")
var _email := LineEdit.new()
var _password := LineEdit.new()
var _confirm := LineEdit.new()
var _submit := Button.new()
var _switch := Button.new()
var _status := Label.new()
var _register := false
var _bootstrap_script: Script = preload("res://scripts/online/player_bootstrap.gd")


func _ready() -> void:
	$UI/Center/Form/Logo.texture = preload("res://assets/ui/logo.png")
	_field(_email, "E-mail", false)
	_field(_password, "Senha", true)
	_field(_confirm, "Repita a senha", true)
	_email.text_submitted.connect(func(_value: String) -> void: _password.grab_focus())
	_password.text_submitted.connect(_on_password)
	_confirm.text_submitted.connect(func(_value: String) -> void: _send())
	_submit.custom_minimum_size.y = 52
	_submit.add_theme_font_override("font", UiStyle.bold)
	_submit.add_theme_font_size_override("font_size", 20)
	_submit.add_theme_stylebox_override("normal", UiStyle.box(Color("efa935"), UiStyle.GOLD, 2, 3))
	_submit.add_theme_stylebox_override("hover", UiStyle.box(UiStyle.GOLD, Color.WHITE, 2, 3))
	_submit.add_theme_stylebox_override("pressed", UiStyle.box(Color("d89216"), UiStyle.GOLD, 2, 3))
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_submit.add_theme_color_override(key, Color("30210f"))
	_submit.pressed.connect(_send)
	_form.add_child(_submit)
	_switch.flat = true
	_switch.add_theme_font_size_override("font_size", 18)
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


func _field(field: LineEdit, hint: String, secret: bool) -> void:
	var box: StyleBoxFlat = UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 2, 3).duplicate()
	box.content_margin_left = 14
	box.content_margin_right = 14
	field.add_theme_stylebox_override("normal", box)
	field.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, UiStyle.GOLD, 2, 3))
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
	_auth.submit(address, _password.text, _register)


func _busy(value: bool) -> void:
	_submit.disabled = value
	_switch.disabled = value
	for field: LineEdit in [_email, _password, _confirm]:
		field.editable = not value


func _done(message: String) -> void:
	_busy(false)
	_mode(false)
	if not _auth.user_id.is_empty():
		for child: Control in _form.get_children():
			if child != _form.get_node("Logo"):
				child.hide()
		_form.add_child(_bootstrap_script.new())
		return
	_status.text = message
	_password.grab_focus()
