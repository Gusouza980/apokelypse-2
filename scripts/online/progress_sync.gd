extends CanvasLayer

## Um envio em voo. O corpo e a chave de operação ficam congelados até o ACK.
## A próxima diferença é calculada sobre o último estado confirmado.
signal confirmed
signal drained
signal reward_ready(result: Dictionary)

var _events: Array[Dictionary] = []
var _wait_reward := false
var _reward_inflight := false

const SECTIONS := [
	"coins", "partner", "owned", "seen", "shiny", "shinyOff", "skins", "skinPick",
	"tickets", "pupg", "tupg", "pstart", "pstart2", "pbond", "mstones", "mseq",
	"pdiff", "pmastery", "pmasteryXp", "pmasteryOver", "bag", "tms", "ptm", "pnat",
	"ptraitOwn", "ptraitSel", "tmbuy", "regions", "stats", "legends", "missions",
	"ach", "evoMoves", "key_items",
]
@onready var _auth: Node = get_node("/root/OnlineAuth")
var revision := 0
var _owner_id := ""
var _snapshot: Dictionary = {}
var _state: Dictionary = {}
var _inflight: Dictionary = {}
var _body := ""
var _dirty := false
var _blocked := false
var _closing := false
var _attempt := 0
var _http := HTTPRequest.new()
var _timer := Timer.new()
var _status := Label.new()
var _dialog := ConfirmationDialog.new()
var _hide := Timer.new()


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http.timeout = 15.0
	_http.max_redirects = 0
	_http.request_completed.connect(_received)
	add_child(_http)
	for timer: Timer in [_timer, _hide]:
		timer.one_shot = true
		timer.ignore_time_scale = true
		add_child(timer)
	# Diário e vínculo também recebem mudanças entre os commits de gameplay.
	var checkpoint := Timer.new()
	checkpoint.wait_time = 30.0
	checkpoint.ignore_time_scale = true
	checkpoint.timeout.connect(mark_dirty)
	add_child(checkpoint)
	checkpoint.start()
	_timer.timeout.connect(_pump)
	_hide.timeout.connect(_status.hide)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 2, 3))
	add_child(_status)
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_status.offset_top -= 12
	_status.offset_bottom -= 12
	_status.hide()
	_dialog.title = "Progresso online"
	_dialog.confirmed.connect(_discard)
	_dialog.canceled.connect(_cancel_close)
	add_child(_dialog)


func start(state: Dictionary, initial_revision: int) -> void:
	_owner_id = _auth.user_id
	revision = initial_revision
	_state = state
	for key: String in SECTIONS:
		if state.has(key):
			_snapshot[key] = state[key]
	_snapshot = _snapshot.duplicate(true)
	get_tree().auto_accept_quit = false


func stop() -> void:
	_owner_id = ""
	_timer.stop()
	_http.cancel_request()
	get_tree().auto_accept_quit = true
	queue_free()


## Compras e ganhos são propostas até a resposta. Nenhum valor declarado pelo
## cliente substitui o cálculo de saldo da função econômica.
func enqueue(event: Dictionary) -> void:
	if _blocked or _owner_id.is_empty():
		return
	_events.append(event)
	mark_dirty()


func transact(event: Dictionary) -> Dictionary:
	if _blocked or _owner_id.is_empty() or _wait_reward or _reward_inflight:
		return {}
	_wait_reward = true
	enqueue(event)
	if _body.is_empty():
		_timer.stop()
		_pump()
	return await reward_ready


func mark_dirty() -> void:
	if _blocked or _owner_id.is_empty():
		return
	_dirty = true
	if _body.is_empty() and _timer.is_stopped():
		_timer.start(0.25)


func pending() -> bool:
	return _dirty or not _body.is_empty()


func _pump() -> void:
	if _blocked or _owner_id.is_empty() or _auth.user_id != _owner_id:
		return
	if _body.is_empty():
		_dirty = false
		for key: String in SECTIONS:
			if _state.has(key) and _state[key] != _snapshot.get(key):
				_inflight[key] = _state[key]
		if _inflight.is_empty() and _events.is_empty():
			_finish()
			return
		_inflight = _inflight.duplicate(true)
		_body = _pack(_events)
		_events.clear()
		_reward_inflight = _wait_reward
		_wait_reward = false
	_message("Salvando…")
	_post(_body)


func _pack(events: Array[Dictionary]) -> String:
	return JSON.stringify({"expected": revision, "operation": Crypto.new().generate_random_bytes(16).hex_encode(),
		"changes": _inflight, "events": events}, "", true, true)


func _post(body: String) -> void:
	var headers := PackedStringArray(["Content-Type: application/json", "apikey: " + _auth.KEY,
		"Authorization: Bearer " + _auth.access_token])
	var url: String = _auth.BASE_URL + "/functions/v1/economy"
	if _http.request(url, headers, HTTPClient.METHOD_POST, body) != OK:
		_retry()


func _received(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _owner_id.is_empty() or _owner_id != _auth.user_id or _body.is_empty():
		return
	if result != HTTPRequest.RESULT_SUCCESS or status >= 500 or status in [408, 429] or (status == 401 and _auth.refresh_needed()):
		_retry()
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if status in [400, 422]:
		push_warning("gravação recusada (%d %s)" % [status, data.get("error", "") if data is Dictionary else ""])
		if _resend_without_ticks() or _undo_refused():
			return
	if status != 200 or not data is Dictionary or data.get("status") != "saved" or int(data.get("revision", 0)) != revision + 1:
		_block(data is Dictionary and data.get("status") == "conflict")
		return
	revision += 1
	_snapshot.merge(_inflight, true)
	_inflight = {}
	_body = ""
	_attempt = 0
	if _reward_inflight:
		_reward_inflight = false
		var response: Dictionary = get_parent().normalize_online(data)
		if response.has("values"):
			for key: String in response.values.keys():
				_state[key] = response.values[key]
			get_parent().apply_to_config()
			_snapshot.merge(response.values.duplicate(true), true)
		if response.has("chest"):
			_apply_chest(response.chest)
		reward_ready.emit(response)
	confirmed.emit()
	if _dirty:
		_timer.start(0.05)
	else:
		_message("Salvo online")
		_hide.start(1.4)
		_finish()


## Recusa no meio da partida (plano 2026-12-29-recusa-nao-derruba-partida), passo 1: o aviso de 30 s sai do envio e o resto
## vai de novo, com outra chave de operação (o servidor não gravou nada). Falso se não havia aviso no envio.
func _resend_without_ticks() -> bool:
	var sent: Dictionary = JSON.parse_string(_body)
	var kept: Array[Dictionary] = []
	for event: Dictionary in sent.events:
		if event.kind != "tick":
			kept.append(event)
	if kept.size() == (sent.events as Array).size():
		return false
	_attempt = 0
	if kept.is_empty() and _inflight.is_empty():
		_resume_after_refusal()
		return true
	_body = _pack(kept)
	_post(_body)
	return true


## Passo 2: volta as seções ao último estado confirmado e a partida segue. Perde só o que mudou desde a última gravação.
## Início e fim da partida não passam por aqui: sem o início nada seria gravado, e o fim já é o pagamento.
func _undo_refused() -> bool:
	if get_tree().get_first_node_in_group("run") == null or _closing or _wait_reward or _reward_inflight:
		return false
	var ticks: Array[Dictionary] = []
	for event: Dictionary in (JSON.parse_string(_body).events as Array) + _events:
		if event.kind == "start":
			return false
	for event: Dictionary in _events:
		if event.kind == "tick":
			ticks.append(event)
	_events = ticks
	for key: String in SECTIONS:
		if _snapshot.has(key):
			if _state.get(key) != _snapshot[key]:
				_state[key] = _snapshot[key].duplicate(true) if _snapshot[key] is Dictionary else _snapshot[key]
		else:
			_state.erase(key)
	get_parent().apply_to_config()
	_attempt = 0
	_resume_after_refusal()
	return true


func _resume_after_refusal() -> void:
	_inflight = {}
	_body = ""
	_message("O servidor recusou um registro • A partida continua")
	_hide.start(4.0)
	if _dirty or not _events.is_empty():
		_timer.start(0.25)
	else:
		_finish()


func _apply_chest(chest: Dictionary) -> void:
	var tcg: Dictionary = _state.tcg
	for item: Dictionary in chest.items:
		if item.kind == "card":
			var old: Variant = tcg.cards.get(item.id)
			var at := int(Time.get_unix_time_from_system() * 1000.0)
			if old is Dictionary:
				at = int(old.get("at", at))
			tcg.cards[item.id] = {"count": item.count, "at": at}
			item.card = TcgCollection.card_by_id(item.id)
	tcg.chests_opened = int(tcg.get("chests_opened", 0)) + 1
	_state.coins += int(chest.total_bonus_coins)
	_snapshot.coins = int(_snapshot.coins) + int(chest.total_bonus_coins)


func _message(text: String) -> void:
	_hide.stop()
	_status.text = "  " + text + "  "
	_status.show()


func _retry() -> void:
	_attempt = mini(5, _attempt + 1)
	_timer.start(minf(30.0, pow(2, _attempt)))
	_message("Envio pendente • Tentando novamente…")
	if _closing:
		_offer_exit()


func _block(conflict: bool) -> void:
	_blocked = true
	_closing = false
	get_tree().paused = true
	_message("Progresso não sincronizado")
	_dialog.dialog_text = ("Outra sessão salvou primeiro." if conflict else "O servidor recusou a gravação.") + \
		"\nO progresso online foi preservado. As alterações não confirmadas serão perdidas ao voltar ao login."
	_dialog.ok_button_text = "Voltar ao login"
	_dialog.get_cancel_button().hide()
	_dialog.popup_centered()


func _finish() -> void:
	if not pending():
		if _closing:
			_dialog.hide()
		drained.emit()
		if _closing:
			get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _owner_id.is_empty():
		get_parent().request_quit()


func request_quit() -> void:
	mark_dirty()
	if _closing or _blocked or _attempt > 0:
		_closing = true
		_offer_exit()
		return
	_closing = true
	_message("Aguardando confirmação para sair…")
	if _body.is_empty():
		_timer.stop()
		_pump()


func _offer_exit() -> void:
	_dialog.dialog_text = "Existem alterações sem confirmação. Sair agora pode perder progresso."
	_dialog.ok_button_text = "Sair sem salvar"
	_dialog.get_cancel_button().text = "Cancelar saída"
	_dialog.get_cancel_button().show()
	_dialog.popup_centered()


func _discard() -> void:
	if _closing:
		get_tree().quit()
	else:
		_auth.end_session("Entre novamente para carregar o progresso do servidor.")


func _cancel_close() -> void:
	_closing = false
	if _blocked:
		_block.call_deferred(false)
