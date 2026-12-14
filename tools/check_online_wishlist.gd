extends SceneTree

## Online 10: lista de desejos e sugestões no serviço de trocas, com respostas simuladas.

class FakeTrades extends "res://scripts/online/trade_service.gd":
	var requests: Array = []

	func _post(rpc: String, body: String) -> void:
		requests.append([rpc, JSON.parse_string(body)])

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())


var _errors: Array[String] = []
var _friend: Array = []
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + what)


func _run() -> void:
	var auth: Node = root.get_node("OnlineAuth")
	var service := FakeTrades.new()
	service.failed.connect(func(m: String) -> void: _errors.append(m))
	service.friend_wishes_ready.connect(func(n: String, c: Array) -> void: _friend.append([n, c]))
	root.add_child(service)
	service.request_wishes()
	service.set_wish("base1-3", true)
	_check(service.requests.is_empty(), "sem sessão não pede nada")
	auth.user_id = "eu"
	auth.access_token = "teste"

	service.request_wishes()
	_check(service.requests[-1] == ["wish_list", {"nickname": null}], "minha lista")
	service.request_friend_wishes("Ana")
	service.request_wishes()
	service.reply(200, {"wishes": ["base1-3"]})
	_check(service.wishes_loaded and service.is_wished("base1-3") and not service.is_wished("base1-4"), "desejos")
	_check(service.requests[-1] == ["wish_list", {"nickname": "Ana"}], "lista do amigo")
	service.reply(200, {"wishes": ["base1-1"]})
	_check(_friend == [["Ana", ["base1-1"]]] and service.wishes == ["base1-3"], "a do amigo não mistura com a minha")
	_check(service.requests.size() == 2, "sem pedido repetido")

	service.set_wish("base1-4", true)
	_check(service.requests[-1] == ["wish_set", {"card": "base1-4", "wanted": true}], "desejar")
	service.reply(200, {"wishes": ["base1-3", "base1-4"]})
	_check(service.is_wished("base1-4"), "entrou na lista")
	service.set_wish("base1-5", true)
	service.reply(200, {"error": "wish_limit"})
	_check(_errors[-1] == FakeTrades.MESSAGES.wish_limit and service.wishes.size() == 2, "limite")
	service.reply(200, {"trades": [], "locked": {}, "cards": {}, "done_today": 0})
	service.set_wish("base1-4", false)
	service.reply(500, {})
	_check(_errors[-1] == FakeTrades.NETWORK_MESSAGE, "falha ao desejar avisa")

	service.request_suggestions()
	service.reply(500, {})
	_check(_errors.size() == 2, "sugestões falham em silêncio")
	service.request_suggestions()
	service.reply(200, {"suggestions": [{"nickname": "Ana", "get": ["base1-3"], "give": [{"card_id": "base1-1", "wished": true}]}]})
	_check(service.suggestions_loaded and service.suggestions[0].get == ["base1-3"] and service.suggestions[0].give[0].wished, "sugestões")

	auth.user_id = "outra"
	service.refresh()
	_check(service.wishes.is_empty() and service.suggestions.is_empty() and not service.wishes_loaded, "outra conta não herda nada")
	auth.user_id = ""
	auth.access_token = ""
	service.free()
	print("check_online_wishlist: ", "OK" if _fails == 0 else "FALHOU")
	quit(_fails)
