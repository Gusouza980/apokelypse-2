extends Node

## Perfil e vitrine (plano 2026-12-13-online-profile). Uma requisição por vez, nada em disco; o servidor é a fonte.

signal updated
signal failed(message: String)

const SHOWCASE_MAX := 6
const NICK_PATTERN := "^[A-Za-z0-9_ÁÀÂÃÉÊÍÓÔÕÚÜÇÑáàâãéêíóôõúüçñ]{3,16}$"
const MESSAGES := {
	"nickname_invalid": "Use de 3 a 16 letras, números ou _.",
	"nickname_taken": "Esse apelido já é de outro jogador.",
	"profile_exists": "Sua conta já tem apelido.",
	"profile_required": "Escolha um apelido na tela Social antes de montar a vitrine.",
	"showcase_invalid": "Não foi possível montar a vitrine. Atualize e tente de novo.",
}

## Vazio até a primeira resposta. Chaves: nickname (null = sem apelido), showcase, unique_cards, total_copies,
## catalog_total, runs, beta_cards.
var profile := {}
var busy := false
var _rpc := ""
var _toggle_card := ""
var _http: HTTPRequest


static func valid_nickname(name: String) -> bool:
	var pattern := RegEx.create_from_string(NICK_PATTERN)
	return pattern.search(name) != null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.max_redirects = 0
	add_child(_http)
	_http.request_completed.connect(_received)


func is_online() -> bool:
	var auth := get_node_or_null("/root/OnlineAuth")
	return auth != null and not str(auth.access_token).is_empty()


func has_nickname() -> bool:
	return profile.get("nickname") is String


func showcase() -> Array:
	return profile.get("showcase", [])


func in_showcase(card_id: String) -> bool:
	return showcase().any(func(c: Dictionary) -> bool: return c.card_id == card_id)


func is_beta(card_id: String) -> bool:
	return (profile.get("beta_cards", []) as Array).has(card_id)


func refresh() -> void:
	_call("my_profile", {})


func claim(name: String) -> void:
	if not valid_nickname(name):
		failed.emit(MESSAGES.nickname_invalid)
		return
	_call("claim_nickname", {"name": name})


## Põe na vitrine a cópia mais antiga (menor número de série) da carta, ou tira a que estiver lá.
func toggle_showcase(card_id: String) -> void:
	if busy:
		return
	if not has_nickname():
		failed.emit(MESSAGES.profile_required)
		return
	if in_showcase(card_id):
		_call("set_showcase", {"instances": _ids_without(card_id)})
	elif showcase().size() >= SHOWCASE_MAX:
		failed.emit("A vitrine já tem %d cartas. Tire uma antes." % SHOWCASE_MAX)
	else:
		_toggle_card = card_id
		_call("my_copies", {"card": card_id})


func _ids_without(card_id: String) -> Array:
	var ids := []
	for card: Dictionary in showcase():
		if card.card_id != card_id:
			ids.append(card.id)
	return ids


func _call(rpc: String, args: Dictionary) -> void:
	if busy:
		return
	if not is_online():
		failed.emit("Entre na sua conta para ver o perfil.")
		return
	busy = true
	_rpc = rpc
	_post(rpc, JSON.stringify(args))


func _post(rpc: String, body: String) -> void:
	var auth: Node = get_node("/root/OnlineAuth")
	var headers := PackedStringArray(["Content-Type: application/json", "apikey: " + auth.KEY,
		"Authorization: Bearer " + auth.access_token])
	var url: String = auth.BASE_URL + "/rest/v1/rpc/" + rpc
	if _http.request(url, headers, HTTPClient.METHOD_POST, body) != OK:
		_received(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _received(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	var card := _toggle_card
	_toggle_card = ""
	var data: Variant = null
	if result == HTTPRequest.RESULT_SUCCESS:
		data = JSON.parse_string(body.get_string_from_utf8())
	if status != 200 or data == null:
		var code := str(data.get("message", "")) if data is Dictionary else ""
		failed.emit(MESSAGES.get(code, "Não foi possível falar com o servidor. Tente de novo."))
		return
	if _rpc == "my_copies":
		if not data is Array or data.is_empty():
			failed.emit(MESSAGES.showcase_invalid)
			return
		var ids := _ids_without(card)
		ids.append(data[0].id)
		_call("set_showcase", {"instances": ids})
		return
	if not data is Dictionary or not data.get("showcase") is Array:
		failed.emit(MESSAGES.showcase_invalid)
		return
	profile = data
	updated.emit()
