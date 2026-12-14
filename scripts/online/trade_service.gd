extends Node

## Trocas de cartas (plano 2026-12-13-online-trades). Autoload OnlineTrades. O servidor manda: aqui só se pede,
## se mostra a resposta e se atualiza a contagem de cartas do álbum. Uma requisição por vez, nada em disco.

## A lista, os cadeados ou as opções mudaram, ou um pedido começou ou terminou (`busy` mudou).
signal updated
signal failed(message: String)
## Uma proposta nova foi gravada.
signal proposed
## Uma proposta aberta virou troca concluída (minha aceitação ou a do amigo): para a animação.
signal completed(trade: Dictionary)
## Cópias da carta pedida em request_history.
signal history_ready(card_id: String, copies: Array)
## Lista de desejos de um amigo, pedida em request_friend_wishes (plano 2026-12-13-online-wishlist).
signal friend_wishes_ready(nickname: String, cards: Array)

const WISH_LIMIT := 20
const POLL_OPEN := 30.0
const POLL_MENU := 120.0
const MESSAGES := {
	"not_friend": "Vocês não são amigos.",
	"friendship_new": "A amizade precisa ter 24 horas para trocar.",
	"card_unavailable": "Essa carta não está mais disponível para troca.",
	"card_changed": "O exemplar mudou. Confira e confirme de novo.",
	"same_card": "Escolha duas cartas diferentes.",
	"open_limit": "Você chegou ao limite de propostas abertas.",
	"daily_limit": "Você já fez todas as trocas de hoje.",
	"friend_daily_limit": "Seu amigo já fez todas as trocas de hoje.",
	"card_reserved": "Você ofereceu essa carta em outra proposta. Cancele-a antes.",
	"trade_expired": "A proposta expirou.",
	"trade_closed": "A proposta já foi encerrada.",
	"trade_not_found": "A proposta não existe mais.",
	"already_owned": "Você já tem essa carta.",
	"wish_limit": "A lista de desejos tem no máximo 20 cartas.",
	"card_unknown": "Essa carta não pode ser desejada.",
}
const NETWORK_MESSAGE := "Não foi possível falar com o servidor. Tente de novo."

## Propostas, abertas primeiro na ordem do servidor: id, nickname, sent, status, give{card_id, serial_no, beta},
## get{...}, expires_at, closed_at.
var trades: Array = []
var loaded := false
var done_today := 0
var daily_limit := 5
var open_limit := 5
## Amigo cujas opções foram pedidas ("" = nenhum).
var option_peer := ""
## Cartas que podem sair de cada lado: card_id, serial_no, beta, copies. Vazio até chegar.
var options := {}
## Código da recusa das opções ("" = nenhuma) e, para friendship_new, quando libera.
var option_error := ""
var option_ready_at := 0
## Cartas que eu desejo (card_id), na ordem em que entraram.
var wishes: Array = []
var wishes_loaded := false
## Trocas possíveis com cada amigo: nickname, get [card_id], give [{card_id, wished}].
var suggestions: Array = []
var suggestions_loaded := false
var _locked := {}
var _operations := {} ## pedido -> operation, para reenviar sem duplicar
var _watching := false
var _owner := ""
var _queue: Array = [] ## [rpc, argumentos]
var _current: Array = []
var _http: HTTPRequest
var _poll := Timer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.max_redirects = 0
	add_child(_http)
	_http.request_completed.connect(_received)
	_poll.one_shot = true
	_poll.ignore_time_scale = true
	add_child(_poll)
	_poll.timeout.connect(_on_poll)
	_poll.start(POLL_MENU)


func is_online() -> bool:
	var auth := get_node_or_null("/root/OnlineAuth")
	return auth != null and not str(auth.access_token).is_empty()


## Há pedido em andamento (botões de ação ficam desligados).
func busy() -> bool:
	return not _current.is_empty() or not _queue.is_empty()


func incoming_count() -> int:
	var total := 0
	for trade: Dictionary in trades:
		if trade.status == "open" and not trade.sent:
			total += 1
	return total


## Cópias presas em propostas abertas (cadeado no álbum).
func locked_count(card_id: String) -> int:
	return int(_locked.get(card_id, 0))


func set_watching(on: bool) -> void:
	_watching = on
	_poll.start(POLL_OPEN if on else POLL_MENU)
	if on:
		refresh()


func refresh() -> void:
	_check_owner()
	if not _queued("trades_list"):
		_enqueue("trades_list", {})


func request_options(nickname: String) -> void:
	_check_owner()
	option_peer = nickname
	options = {}
	option_error = ""
	option_ready_at = 0
	_enqueue("trade_options", {"nickname": nickname})
	updated.emit()


## Propõe dar `give_card` por `want_card` ao amigo das opções atuais, com os exemplares mostrados.
func propose(give_card: String, want_card: String) -> bool:
	_check_owner()
	var give := _option("mine", give_card)
	var want := _option("theirs", want_card)
	if busy() or not is_online() or give.is_empty() or want.is_empty():
		return false
	var args := {"nickname": option_peer, "give_card": give_card, "want_card": want_card,
		"give_serial": int(give.serial_no), "want_serial": int(want.serial_no)}
	args["operation"] = _operation(JSON.stringify(args))
	_enqueue("trade_propose", args)
	updated.emit()
	return true


func accept(id: int) -> void:
	_close("trade_accept", {"trade": id, "operation": _operation("accept %d" % id)})


func decline(id: int) -> void:
	_close("trade_decline", {"trade": id})


func cancel(id: int) -> void:
	_close("trade_cancel", {"trade": id})


func request_history(card_id: String) -> void:
	_enqueue("card_history", {"card": card_id})


func is_wished(card_id: String) -> bool:
	return wishes.has(card_id)


func request_wishes() -> void:
	_check_owner()
	if not _queued("wish_list"):
		_enqueue("wish_list", {"nickname": null})


func set_wish(card_id: String, on: bool) -> void:
	_enqueue("wish_set", {"card": card_id, "wanted": on})
	updated.emit()


func request_friend_wishes(nickname: String) -> void:
	_enqueue("wish_list", {"nickname": nickname})


func request_suggestions() -> void:
	_check_owner()
	if not _queued("trade_suggestions"):
		_enqueue("trade_suggestions", {})


func _close(rpc: String, args: Dictionary) -> void:
	_check_owner()
	if busy() or not is_online():
		return
	_enqueue(rpc, args)
	updated.emit()


func _option(side: String, card_id: String) -> Dictionary:
	for item: Dictionary in options.get(side, []):
		if item.card_id == card_id:
			return item
	return {}


func _operation(key: String) -> String:
	if not _operations.has(key):
		_operations[key] = Crypto.new().generate_random_bytes(16).hex_encode()
	return _operations[key]


func _in_run() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group("run") != null


func _has_friends() -> bool:
	var social := get_node_or_null("/root/OnlineSocial")
	return social != null and not (social.call("friends") as Array).is_empty()


func _on_poll() -> void:
	_check_owner()
	# Na partida não se consulta: a troca aparece quando o jogador volta ao menu.
	if not _in_run() and (_watching or _has_friends()):
		refresh()
	_poll.start(POLL_OPEN if _watching else POLL_MENU)


func _check_owner() -> void:
	var auth := get_node_or_null("/root/OnlineAuth")
	var now := str(auth.user_id) if auth != null and is_online() else ""
	if now == _owner:
		return
	_owner = now
	trades = []
	loaded = false
	done_today = 0
	_locked = {}
	_operations = {}
	option_peer = ""
	options = {}
	option_error = ""
	wishes = []
	wishes_loaded = false
	suggestions = []
	suggestions_loaded = false
	_queue = []
	_current = []
	if _http != null:
		_http.cancel_request()


func _queued(rpc: String) -> bool:
	var same := func(job: Array) -> bool: return job[0] == rpc and job[1].get("nickname") == null
	return (not _current.is_empty() and same.call(_current)) or _queue.any(same)


func _enqueue(rpc: String, args: Dictionary) -> void:
	_check_owner()
	if not is_online():
		return
	_queue.append([rpc, args])
	_next()
	updated.emit()


func _next() -> void:
	if not _current.is_empty() or _queue.is_empty():
		return
	_current = _queue.pop_front()
	_post(_current[0], JSON.stringify(_current[1]))


func _post(rpc: String, body: String) -> void:
	var auth: Node = get_node("/root/OnlineAuth")
	var headers := PackedStringArray(["Content-Type: application/json", "apikey: " + auth.KEY,
		"Authorization: Bearer " + auth.access_token])
	if _http.request(auth.BASE_URL + "/rest/v1/rpc/" + rpc, headers, HTTPClient.METHOD_POST, body) != OK:
		_received(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _received(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _current.is_empty():
		return
	var rpc: String = _current[0]
	var args: Dictionary = _current[1]
	_current = []
	var data: Variant = null
	if result == HTTPRequest.RESULT_SUCCESS:
		data = JSON.parse_string(body.get_string_from_utf8())
	if status != 200 or not data is Dictionary:
		# Consultas periódicas falham em silêncio; ações avisam e o reenvio usa o mesmo operation.
		if not rpc in ["trades_list", "trade_suggestions"] and not (rpc == "wish_list" and args.nickname == null):
			failed.emit(NETWORK_MESSAGE)
		updated.emit()
	elif data.has("error"):
		_refused(rpc, data)
	else:
		_apply(rpc, args, data)
	_next()


func _refused(rpc: String, data: Dictionary) -> void:
	var code := str(data.error)
	if rpc == "trade_options":
		option_error = code
		option_ready_at = int(data.get("ready_at", 0))
		updated.emit()
		return
	failed.emit(MESSAGES.get(code, NETWORK_MESSAGE))
	refresh()
	if code in ["card_changed", "card_unavailable"] and rpc == "trade_propose":
		request_options(option_peer)
	updated.emit()


func _apply(rpc: String, args: Dictionary, data: Dictionary) -> void:
	match rpc:
		"trade_options":
			if args.nickname == option_peer:
				options = {"mine": _cards(data.get("mine", [])), "theirs": _cards(data.get("theirs", []))}
				updated.emit()
		"card_history":
			var copies: Array = data.get("copies", [])
			for copy: Dictionary in copies:
				for key: String in ["serial_no", "issued_at", "trades"]:
					copy[key] = int(copy.get(key, 0))
			history_ready.emit(args.card, copies)
			updated.emit()
		"wish_list":
			if args.nickname == null:
				_apply_wishes(data)
			else:
				friend_wishes_ready.emit(args.nickname, data.get("wishes", []))
				updated.emit()
		"wish_set":
			_apply_wishes(data)
		"trade_suggestions":
			suggestions = data.get("suggestions", [])
			suggestions_loaded = true
			updated.emit()
		_:
			_apply_list(data)
			if rpc == "trade_propose":
				_operations.clear()
				proposed.emit()


func _apply_wishes(data: Dictionary) -> void:
	wishes = data.get("wishes", [])
	wishes_loaded = true
	updated.emit()


func _cards(rows: Array) -> Array:
	for row: Dictionary in rows:
		row.serial_no = int(row.serial_no)
		row.copies = int(row.get("copies", 1))
	return rows


func _apply_list(data: Dictionary) -> void:
	var before := {}
	for trade: Dictionary in trades:
		before[trade.id] = trade.status
	var fresh: Array = data.get("trades", [])
	var finished: Array = []
	for trade: Dictionary in fresh:
		trade.id = int(trade.id)
		trade.expires_at = int(trade.expires_at)
		trade.closed_at = int(trade.closed_at) if trade.closed_at != null else 0
		trade.give.serial_no = int(trade.give.serial_no)
		trade.get.serial_no = int(trade.get.serial_no)
		if trade.status == "done" and before.get(trade.id) == "open":
			finished.append(trade)
	trades = fresh
	loaded = true
	done_today = int(data.get("done_today", 0))
	daily_limit = int(data.get("daily_limit", daily_limit))
	open_limit = int(data.get("open_limit", open_limit))
	_locked = data.get("locked", {})
	var save := get_node_or_null("/root/SaveGame")
	if save != null and data.get("cards") is Dictionary:
		save.call("apply_online_cards", data.cards)
	updated.emit()
	for trade: Dictionary in finished:
		completed.emit(trade)
