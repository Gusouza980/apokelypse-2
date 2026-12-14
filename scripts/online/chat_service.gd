extends Node

## Chat privado entre amigos (plano 2026-12-13-online-chat). Autoload OnlineChat: o aviso de mensagem nova chega
## também na partida. Consulta periódica, uma requisição por vez, nada em disco.

## Não lidas, conversa aberta ou envio pendente mudaram.
signal updated
## Falha de uma ação do jogador (a conversa aberta segue como está).
signal failed(message: String)
## A mensagem em envio foi gravada no servidor: a tela limpa o campo.
signal sent
## Um amigo (não silenciado) mandou mensagem desde a última consulta.
signal arrived(nickname: String)
signal reported

const MAX_LENGTH := 300
const POLL_OPEN := 3.0
const POLL_MENU := 30.0
const POLL_RUN := 60.0
const MESSAGES := {
	"not_friend": "Vocês não são mais amigos.",
	"message_invalid": "Escreva de 1 a 300 caracteres.",
	"card_not_owned": "Você não tem mais essa carta.",
	"too_fast": "Muitas mensagens seguidas. Espere um pouco.",
	"message_not_found": "Essa mensagem não existe mais.",
	"report_limit": "Você já fez muitas denúncias hoje.",
}
const NETWORK_MESSAGE := "Não foi possível falar com o servidor. Tente de novo."

## Apelido da conversa aberta ("" = nenhuma).
var peer := ""
## Mensagens da conversa aberta, na ordem do servidor: id, mine, body, card_id, sent_at.
var messages: Array = []
var muted := false
## A primeira busca da conversa aberta já respondeu.
var loaded := false
## Envio em andamento ou que falhou: nickname, body, card (pode ser ""), operation, failed. Vazio = nada pendente.
var pending := {}
var _unread := {} ## apelido -> {count, muted, last_id}
var _seen_unread := false
var _owner := ""
var _cursor := 0
var _marked := 0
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


func unread_count(nickname: String) -> int:
	return int(_unread.get(nickname, {}).get("count", 0))


func is_muted(nickname: String) -> bool:
	return bool(_unread.get(nickname, {}).get("muted", nickname == peer and muted))


## Total para o selo; quem está silenciado não conta.
func total_unread() -> int:
	var total := 0
	for entry: Dictionary in _unread.values():
		if not entry.muted:
			total += int(entry.count)
	return total


func open(nickname: String) -> void:
	_check_owner()
	if peer == nickname:
		return
	peer = nickname
	messages = []
	muted = false
	loaded = false
	_cursor = 0
	_marked = 0
	_poll.start(POLL_OPEN)
	_fetch()
	updated.emit()


func close() -> void:
	if peer.is_empty():
		return
	peer = ""
	messages = []
	loaded = false
	_poll.start(POLL_MENU)
	updated.emit()


## Manda texto e, se houver, uma carta própria. Devolve false se não dá para enviar agora.
func send(body: String, card_id: String = "") -> bool:
	_check_owner()
	var words := body.strip_edges()
	if peer.is_empty() or not pending.is_empty() or not is_online():
		return false
	if words.length() > MAX_LENGTH or (words.is_empty() and card_id.is_empty()):
		failed.emit(MESSAGES.message_invalid)
		return false
	pending = {"nickname": peer, "body": words, "card": card_id,
		"operation": Crypto.new().generate_random_bytes(16).hex_encode(), "failed": false}
	_push_send()
	updated.emit()
	return true


## Reenvia com o mesmo `operation`: se o servidor já gravou, não duplica.
func retry() -> void:
	if pending.is_empty() or not pending.failed:
		return
	pending.failed = false
	_push_send()
	updated.emit()


func discard() -> void:
	if not pending.is_empty() and pending.failed:
		pending = {}
		updated.emit()


func report(message_id: int, reason: String = "") -> void:
	_enqueue("chat_report", {"message_id": message_id, "reason": reason.left(200)})


func set_muted(on: bool) -> void:
	if not peer.is_empty():
		_enqueue("chat_mute", {"nickname": peer, "muted": on})


## Só consulta quem tem amigo: sem amigo não há quem escreva.
func refresh_unread() -> void:
	_check_owner()
	if is_online() and _has_friends() and not _queued("chat_unread"):
		_enqueue("chat_unread", {})


func _has_friends() -> bool:
	var social := get_node_or_null("/root/OnlineSocial")
	return social != null and not (social.call("friends") as Array).is_empty()


func _fetch() -> void:
	if not peer.is_empty() and not _queued("chat_fetch"):
		_enqueue("chat_fetch", {"nickname": peer, "after_id": _cursor})


func _push_send() -> void:
	_enqueue("chat_send", {"nickname": pending.nickname, "body": pending.body,
		"card": null if str(pending.card).is_empty() else pending.card, "operation": pending.operation})


func _interval() -> float:
	if not peer.is_empty():
		return POLL_OPEN
	return POLL_RUN if _in_run() else POLL_MENU


func _in_run() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group("run") != null


func _on_poll() -> void:
	_check_owner()
	_fetch()
	if peer.is_empty():
		refresh_unread()
	_poll.start(_interval())


## Sessão encerrada ou outra conta: nada da anterior fica.
func _check_owner() -> void:
	var auth := get_node_or_null("/root/OnlineAuth")
	var now := str(auth.user_id) if auth != null and is_online() else ""
	if now == _owner:
		return
	_owner = now
	peer = ""
	messages = []
	loaded = false
	pending = {}
	_unread = {}
	_seen_unread = false
	_queue = []
	_current = []
	if _http != null:
		_http.cancel_request()


func _queued(rpc: String) -> bool:
	return (not _current.is_empty() and _current[0] == rpc) or _queue.any(func(job: Array) -> bool: return job[0] == rpc)


func _enqueue(rpc: String, args: Dictionary) -> void:
	_check_owner()
	if not is_online():
		return
	_queue.append([rpc, args])
	_next()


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
		_network_failure(rpc)
	elif data.has("error"):
		_refused(rpc, str(data.error))
	else:
		_apply(rpc, args, data)
	_next()


func _network_failure(rpc: String) -> void:
	if rpc == "chat_send" and not pending.is_empty():
		pending.failed = true
		updated.emit()
	# Consultas periódicas falham em silêncio: a próxima corrige.
	if rpc in ["chat_send", "chat_report", "chat_mute"]:
		failed.emit(NETWORK_MESSAGE)


func _refused(rpc: String, code: String) -> void:
	if rpc == "chat_send":
		pending = {}
	failed.emit(MESSAGES.get(code, NETWORK_MESSAGE))
	if code == "not_friend":
		close()
		var social := get_node_or_null("/root/OnlineSocial")
		if social:
			social.call("refresh")
	updated.emit()


func _apply(rpc: String, args: Dictionary, data: Dictionary) -> void:
	match rpc:
		"chat_unread":
			_apply_unread(data.get("unread", []))
		"chat_fetch":
			# Resposta de uma conversa que já foi fechada ou trocada.
			if args.nickname == peer:
				_apply_messages(data)
		"chat_send":
			pending = {}
			sent.emit()
			# O cursor só anda pela busca: assim a mensagem do amigo gravada antes da minha não se perde.
			_fetch()
			updated.emit()
		"chat_mute":
			if args.nickname == peer:
				muted = bool(data.get("muted", false))
			if _unread.has(args.nickname):
				_unread[args.nickname].muted = bool(data.get("muted", false))
			updated.emit()
		"chat_report":
			reported.emit()


func _apply_unread(rows: Array) -> void:
	var fresh := {}
	var news: Array[String] = []
	for row: Dictionary in rows:
		var nick := str(row.nickname)
		if nick == peer:
			continue
		fresh[nick] = {"count": int(row.count), "muted": bool(row.muted), "last_id": int(row.last_id)}
		# Na primeira consulta da sessão o que já esperava vai só para o selo, sem aviso.
		if _seen_unread and not bool(row.muted) and int(row.last_id) > int(_unread.get(nick, {}).get("last_id", 0)):
			news.append(nick)
	_seen_unread = true
	_unread = fresh
	updated.emit()
	for nick: String in news:
		arrived.emit(nick)
		_notice(nick)


## Na partida, só um aviso discreto na fila do diário, desligável nos Ajustes (decisão D4).
func _notice(nickname: String) -> void:
	var settings := get_node_or_null("/root/GameSettings")
	var journal := get_node_or_null("/root/Journal")
	if _in_run() and journal and settings and bool(settings.call("get_value", "chat_notice")):
		journal.notice.emit("Mensagem de " + nickname, "Responda no acampamento, em Social")


func _apply_messages(data: Dictionary) -> void:
	muted = bool(data.get("muted", false))
	var changed := not loaded
	loaded = true
	var last_theirs := 0
	for row: Dictionary in data.get("messages", []):
		var id := int(row.id)
		if id <= _cursor:
			continue
		_cursor = id
		changed = true
		messages.append({"id": id, "mine": bool(row.mine), "body": str(row.body),
			"card_id": str(row.card_id) if row.card_id != null else "", "sent_at": int(row.sent_at)})
		if not bool(row.mine):
			last_theirs = id
	_unread.erase(peer)
	if last_theirs > _marked:
		_marked = last_theirs
		_enqueue("chat_mark_read", {"nickname": peer, "up_to": last_theirs})
	if changed:
		updated.emit()
