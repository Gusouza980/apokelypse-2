extends VBoxContainer

## A conta é consultada antes do disco. Toda retomada reconsulta a conta, inclusive
## se a resposta se perdeu depois do COMMIT no servidor.
@onready var _auth: Node = get_node("/root/OnlineAuth")
@onready var _save: Node = get_node("/root/SaveGame")
var _http := HTTPRequest.new()
var _summary := Label.new()
var _player_id := LineEdit.new()
var _primary := Button.new()
var _secondary := Button.new()
var _candidate: Dictionary = {}
var _action := ""
var _alternative := ""
var _copies := 0
var _link_requested := false


func _ready() -> void:
	name = "Bootstrap"
	add_theme_constant_override("separation", 14)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary.add_theme_font_size_override("font_size", 19)
	var identity := Label.new()
	identity.text = _auth.email
	identity.clip_text = true
	identity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.modulate = UiStyle.GOLD
	add_child(identity)
	add_child(_summary)
	_player_id.editable = false
	_player_id.selecting_enabled = true
	_player_id.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_id.custom_minimum_size.y = 44
	_player_id.add_theme_color_override("font_uneditable_color", UiStyle.TEXT)
	_player_id.add_theme_stylebox_override("read_only", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 2, 3))
	add_child(_player_id)
	for button: Button in [_primary, _secondary]:
		button.custom_minimum_size.y = 48
		button.add_theme_font_override("font", UiStyle.bold)
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_color_override("font_color", UiStyle.GOLD)
		button.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 2, 3))
		add_child(button)
	_primary.pressed.connect(func() -> void: _choose(_action))
	_secondary.pressed.connect(func() -> void: _choose(_alternative))
	var warning := Label.new()
	warning.text = "PRÉVIA  •  Aguarde a confirmação antes de sair."
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warning.add_theme_font_size_override("font_size", 14)
	add_child(warning)
	_http.timeout = 30.0
	_http.max_redirects = 0
	add_child(_http)
	_http.request_completed.connect(_received)
	_choose("inspect")


func _show(message: String, title: String, action: String, other := "", alternative := "") -> void:
	_summary.text = message
	_player_id.visible = action == "copy_id"
	_player_id.text = _auth.user_id if _player_id.visible else ""
	_action = action
	_alternative = alternative
	_primary.text = title
	_secondary.text = other
	_primary.visible = not title.is_empty()
	_secondary.visible = not other.is_empty()
	if _primary.visible:
		_primary.grab_focus()


func _choose(action: String) -> void:
	match action:
		"copy_id":
			if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
				DisplayServer.clipboard_set(_player_id.text)
				_primary.text = "ID copiado!"
			else:
				_player_id.grab_focus()
				_player_id.select_all()
				_primary.text = "ID selecionado"
		"enter":
			get_tree().change_scene_to_file("res://scenes/title.tscn")
		"confirm_new":
			_show("Começar do zero impede vincular um save a esta conta no futuro. O arquivo local ficará intacto.",
				"Voltar", "inspect", "Confirmar início do zero", "new")
		"confirm_link":
			_show("Vincular %d cópias e todo o progresso a esta conta? O vínculo é permanente." % _copies,
				"Confirmar vínculo", "link", "Voltar", "inspect")
		"inspect", "new", "link":
			_show("Consultando a conta…" if action == "inspect" else "Preparando seu progresso…", "", "")
			var payload := {"action": action}
			if action == "link":
				_link_requested = true
				payload["legacy"] = _candidate.state
			_post(payload)


func _post(payload: Dictionary) -> void:
	var headers := PackedStringArray(["Content-Type: application/json", "apikey: " + _auth.KEY,
		"Authorization: Bearer " + _auth.access_token])
	var url: String = _auth.BASE_URL + "/rest/v1/rpc/bootstrap_player"
	if _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload, "", true, true)) != OK:
		_failure("")


func _received(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_failure("")
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary:
		_failure("")
	elif status != 200:
		_failure(str(data.get("message", "")))
	elif data.get("status") == "empty":
		_offer()
	elif data.get("status") == "ready" and data.get("state") is Dictionary and data.get("cards") is Dictionary:
		_restore(data)
	else:
		_failure("")


func _offer() -> void:
	_link_requested = false
	_candidate = _save.legacy_candidate()
	if not _candidate.has("state"):
		if _candidate.unreadable:
			_show("Não foi possível ler o save ou o backup. Confira os arquivos antes de continuar.",
				"Tentar novamente", "inspect", "Começar do zero", "confirm_new")
		else:
			_show("Nenhum save encontrado neste dispositivo. Se tiver progresso em outro computador, entre por ele primeiro.",
				"Começar do zero", "confirm_new", "Procurar novamente", "inspect")
		return
	var state: Dictionary = _candidate.state
	var cards: Dictionary = state.get("tcg", {}).get("cards", {})
	_copies = 0
	for entry: Variant in cards.values():
		var count: Variant = entry.get("count") if entry is Dictionary else entry
		if not count is int or count < 0 or count > 100000:
			_failure("invalid_cards")
			return
		_copies += count
	var source := "Backup encontrado" if _candidate.backup else "Progresso encontrado"
	_show("%s\n\n%d Pokémon  •  %s moedas\n%d cópias no álbum TCG\n\nVincular este progresso à sua conta?" % [
		source, state.owned.size(), str(state.get("coins", "—")), _copies],
		"Vincular progresso", "confirm_link", "Começar do zero", "confirm_new")


func _restore(data: Dictionary) -> void:
	if not data.state.get("owned") is Dictionary or data.state.owned.is_empty():
		_failure("invalid_save")
		return
	var total := 0
	for entry: Variant in data.cards.values():
		if not entry is Dictionary or not entry.has("count"):
			_failure("invalid_cards")
			return
		total += int(entry.count)
	if _link_requested:
		var original: Dictionary = _candidate.state.get("tcg", {}).get("cards", {})
		if data.get("imported") == null or int(data.imported) != _copies or total != _copies:
			_mismatch()
			return
		for id: String in original:
			var old: Variant = original[id]
			var qty: int = old.count if old is Dictionary else old
			if qty != int(data.cards.get(id, {}).get("count", 0)):
				_mismatch()
				return
	if int(data.get("revision", 0)) < 1:
		_failure("")
		return
	_save.apply_online(data.state, data.cards, int(data.revision))
	if _link_requested:
		_show("Progresso vinculado!\n%d exemplares conferidos no álbum online.\nO arquivo original permanece neste dispositivo." % total,
			"Ir ao acampamento", "enter")
	else:
		_choose("enter")


func _mismatch() -> void:
	_link_requested = false
	_show("A conta tem um progresso diferente do arquivo enviado. Confira o álbum antes de jogar. O arquivo local está intacto.",
		"Carregar conta online", "inspect")


func _failure(code: String) -> void:
	var message := "Não foi possível consultar sua conta. Verifique a conexão."
	match code:
		"beta_access_required":
			_show("Para autorizar o vínculo, envie seu ID ao responsável pelo teste beta.",
				"Copiar ID", "copy_id", "Consultar novamente", "inspect")
			return
		"already_linked":
			message = "Este save já está vinculado a outra conta."
		"review_copies":
			message = "A quantidade de cartas precisa de revisão pelo responsável pelo teste."
		"invalid_save", "invalid_cards":
			message = "Não foi possível validar seu progresso ou as cartas. O arquivo local está intacto."
	_show(message, "Consultar novamente", "inspect")
