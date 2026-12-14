extends Node

## Amigos e presença (plano 2026-12-13-online-friends). Autoload OnlineSocial: a presença segue durante a partida.
## Consulta periódica, nada em disco; sem sessão não envia nada.

## A lista (ou o estado de `busy`) mudou.
signal updated
## Uma ação do jogador, ou a lista pedida com a aba aberta, falhou.
signal failed(message: String)
## Uma ação deu certo (rpc e apelido).
signal acted(rpc: String, nickname: String)
signal profile_ready(profile: Dictionary)

const BEAT_SECONDS := 60.0
const POLL_WATCHING := 30.0
const POLL_IDLE := 120.0
const MESSAGES := {
	"profile_required": "Escolha um apelido na aba Perfil antes de adicionar amigos.",
	"player_not_found": "Nenhum jogador com esse apelido.",
	"friend_self": "Esse apelido é o seu.",
	"blocked_by_you": "Você bloqueou esse jogador. Desbloqueie antes.",
	"rate_limited": "Muitos pedidos em pouco tempo. Tente de novo mais tarde.",
	"friend_limit": "A lista de amigos de um dos dois está cheia (100).",
	"request_limit": "Você tem 50 pedidos sem resposta. Cancele algum antes.",
	"block_limit": "Sua lista de bloqueados está cheia.",
	"request_not_found": "Esse pedido não existe mais.",
	"not_friend": "Vocês não são mais amigos.",
}
const NETWORK_MESSAGE := "Não foi possível falar com o servidor. Tente de novo."

## Chaves: friends (nickname, online, playing, dex, shiny, skin, seen_ago), incoming, outgoing, blocked (apelidos).
var list := {}
## Há uma ação do jogador ou um perfil em andamento (consultas periódicas não contam).
var busy := false
var _owner := ""
var _watching := false
var _playing := false
var _run_dex := 0
var _beat_queued := false
var _rpc := ""
var _nick := ""
var _http: HTTPRequest
var _beat_http: HTTPRequest
var _poll := Timer.new()
var _beat_timer := Timer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = _request_node()
	_http.request_completed.connect(_received)
	_beat_http = _request_node()
	for timer: Timer in [_poll, _beat_timer]:
		timer.ignore_time_scale = true
		add_child(timer)
	_poll.timeout.connect(_on_poll)
	_beat_timer.timeout.connect(beat)
	_poll.start(POLL_IDLE)
	_beat_timer.start(BEAT_SECONDS)


func _request_node() -> HTTPRequest:
	var http := HTTPRequest.new()
	http.timeout = 15.0
	http.max_redirects = 0
	add_child(http)
	return http


func is_online() -> bool:
	var auth := get_node_or_null("/root/OnlineAuth")
	return auth != null and not str(auth.access_token).is_empty()


func is_loaded() -> bool:
	_check_owner()
	return not list.is_empty()


func friends() -> Array:
	return list.get("friends", [])


func incoming() -> Array:
	return list.get("incoming", [])


func outgoing() -> Array:
	return list.get("outgoing", [])


func blocked() -> Array:
	return list.get("blocked", [])


func pending_count() -> int:
	return incoming().size()


## "em partida", "no jogo" ou há quanto tempo foi visto.
static func status_text(friend: Dictionary) -> String:
	if friend.get("playing", false):
		return "em partida"
	if friend.get("online", false):
		return "no jogo"
	var ago: Variant = friend.get("seen_ago")
	if not (ago is float or ago is int):
		return "offline"
	var seconds := int(ago)
	if seconds < 3600:
		return "visto há %d min" % maxi(1, seconds / 60)
	if seconds < 86400:
		return "visto há %d h" % (seconds / 3600)
	return "visto há %d d" % (seconds / 86400)


## A aba Amigos aberta consulta a cada 30 s; fora dela, 120 s só para o selo.
func set_watching(on: bool) -> void:
	if _watching == on:
		return
	_watching = on
	_poll.start(POLL_WATCHING if on else POLL_IDLE)
	if on:
		refresh()


func refresh() -> void:
	_check_owner()
	if is_online() and _rpc.is_empty():
		_send("friends_list", "")


func request(nickname: String) -> void:
	_act("friend_request", nickname.strip_edges())


func accept(nickname: String) -> void:
	_act("friend_accept", nickname)


## Recusa, cancela e desfaz.
func remove(nickname: String) -> void:
	_act("friend_remove", nickname)


func block(nickname: String) -> void:
	_act("block", nickname)


func unblock(nickname: String) -> void:
	_act("unblock", nickname)


func open_profile(nickname: String) -> void:
	_act("friend_profile", nickname)


## A partida avisa início e fim (run_director.gd); o envio sai no fim do quadro, uma vez só ao recomeçar.
func set_run(playing: bool, dex: int = 0) -> void:
	_playing = playing
	_run_dex = dex
	if not _beat_queued:
		_beat_queued = true
		beat.call_deferred()


## Só bate quem tem ao menos um amigo.
func beat() -> void:
	_beat_queued = false
	_check_owner()
	if not is_online() or friends().is_empty():
		return
	var cfg := get_node_or_null("/root/RunConfig")
	var save := get_node_or_null("/root/SaveGame")
	var dex := _run_dex if _playing else (int(cfg.dex) if cfg else 4)
	_post_beat(JSON.stringify({"playing": _playing, "dex": dex,
		"shiny": bool(save.call("plays_shiny", dex)) if save else false,
		"skin": str(save.call("plays_skin", dex)) if save else ""}))


func _on_poll() -> void:
	# Na partida não há selo à vista: nada a consultar.
	if get_tree().get_first_node_in_group("run") == null:
		refresh()


## Sessão encerrada ou outra conta: nada da lista anterior fica.
func _check_owner() -> void:
	var auth := get_node_or_null("/root/OnlineAuth")
	var now := str(auth.user_id) if auth != null and is_online() else ""
	if now == _owner:
		return
	_owner = now
	list = {}
	busy = false
	_rpc = ""
	if _http != null:
		_http.cancel_request()


func _act(rpc: String, nickname: String) -> void:
	_check_owner()
	if busy or nickname.is_empty():
		return
	if not is_online():
		failed.emit("Entre na sua conta para usar os amigos.")
		return
	# Uma consulta periódica em andamento cede a vez à ação.
	if not _rpc.is_empty():
		_http.cancel_request()
	busy = true
	_send(rpc, nickname)
	updated.emit()


func _send(rpc: String, nickname: String) -> void:
	_rpc = rpc
	_nick = nickname
	_post(rpc, "{}" if nickname.is_empty() else JSON.stringify({"nickname": nickname}))


func _headers() -> PackedStringArray:
	var auth: Node = get_node("/root/OnlineAuth")
	return PackedStringArray(["Content-Type: application/json", "apikey: " + auth.KEY,
		"Authorization: Bearer " + auth.access_token])


func _url(rpc: String) -> String:
	return str(get_node("/root/OnlineAuth").BASE_URL) + "/rest/v1/rpc/" + rpc


func _post(rpc: String, body: String) -> void:
	if _http.request(_url(rpc), _headers(), HTTPClient.METHOD_POST, body) != OK:
		_received(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


## A presença não tem resposta a tratar: se falhar, a próxima batida corrige.
func _post_beat(body: String) -> void:
	_beat_http.cancel_request()
	_beat_http.request(_url("presence_beat"), _headers(), HTTPClient.METHOD_POST, body)


func _received(result: int, status: int, _response: PackedStringArray, body: PackedByteArray) -> void:
	var rpc := _rpc
	var nick := _nick
	var was_action := busy
	_rpc = ""
	busy = false
	var data: Variant = null
	if result == HTTPRequest.RESULT_SUCCESS:
		data = JSON.parse_string(body.get_string_from_utf8())
	if status != 200 or not data is Dictionary:
		if was_action or _watching:
			failed.emit(NETWORK_MESSAGE)
		updated.emit()
		return
	if data.has("error"):
		failed.emit(MESSAGES.get(data.error, NETWORK_MESSAGE))
		updated.emit()
		# A lista mudou do outro lado.
		if data.error in ["request_not_found", "not_friend"]:
			refresh()
		return
	if rpc == "friend_profile":
		updated.emit()
		profile_ready.emit(data)
		return
	if not data.get("friends") is Array:
		updated.emit()
		return
	var had_friends := not friends().is_empty()
	list = data
	updated.emit()
	if was_action:
		acted.emit(rpc, nick)
	if not had_friends and not friends().is_empty():
		beat()
