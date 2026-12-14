extends SceneTree

## Online 06: serviço de perfil e vitrine com respostas simuladas, sem rede.

class FakeProfile extends "res://scripts/online/profile_service.gd":
	var requests: Array = []

	func _post(rpc: String, body: String) -> void:
		requests.append([rpc, JSON.parse_string(body)])

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())


var _errors: Array[String] = []
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + what)


func _doc(nickname: Variant, cards: Array) -> Dictionary:
	var shown := []
	for c: String in cards:
		shown.append({"id": "id-" + c, "card_id": c, "serial_no": 1, "beta": false})
	return {"nickname": nickname, "showcase": shown, "unique_cards": 9, "total_copies": 12, "catalog_total": 309,
		"runs": 3, "beta_cards": ["base1-1"]}


func _run() -> void:
	var service := FakeProfile.new()
	service.failed.connect(func(message: String) -> void: _errors.append(message))
	root.add_child(service)
	service.refresh()
	_check(service.requests.is_empty() and _errors.size() == 1, "sem sessão não envia nada")
	root.get_node("OnlineAuth").access_token = "teste"

	for name: String in ["ab", "com espaço", "abcdefghijklmnopq", "<b>x</b>"]:
		_check(not FakeProfile.valid_nickname(name), "apelido inválido: " + name)
	for name: String in ["abc", "João_2", "ÑANDÚ"]:
		_check(FakeProfile.valid_nickname(name), "apelido válido: " + name)

	service.refresh()
	service.refresh()
	_check(service.requests.size() == 1 and service.busy, "uma requisição por vez")
	service.reply(200, _doc(null, []))
	_check(not service.has_nickname() and service.is_beta("base1-1"), "perfil sem apelido e selo beta")
	service.toggle_showcase("base1-2")
	_check(service.requests.size() == 1 and _errors[-1] == FakeProfile.MESSAGES.profile_required, "vitrine exige apelido")

	service.claim("João")
	_check(service.requests[-1] == ["claim_nickname", {"name": "João"}], "pedido do apelido")
	service.reply(400, {"message": "nickname_taken"})
	_check(_errors[-1] == FakeProfile.MESSAGES.nickname_taken and not service.busy, "apelido ocupado")
	service.claim("João2")
	service.reply(200, _doc("João2", ["base1-1"]))
	_check(service.has_nickname() and service.in_showcase("base1-1"), "apelido criado")

	service.toggle_showcase("base1-2")
	_check(service.requests[-1] == ["my_copies", {"card": "base1-2"}], "busca as cópias")
	service.reply(200, [{"id": "antiga", "card_id": "base1-2", "serial_no": 4, "beta": true},
		{"id": "nova", "card_id": "base1-2", "serial_no": 9, "beta": false}])
	_check(service.requests[-1] == ["set_showcase", {"instances": ["id-base1-1", "antiga"]}], "usa a cópia mais antiga")
	service.reply(200, _doc("João2", ["base1-1", "base1-2"]))
	service.toggle_showcase("base1-1")
	_check(service.requests[-1] == ["set_showcase", {"instances": ["id-base1-2"]}], "tira da vitrine")
	service.reply(200, _doc("João2", ["a", "b", "c", "d", "e", "f"]))
	var sent := service.requests.size()
	service.toggle_showcase("g")
	_check(service.requests.size() == sent and _errors[-1].begins_with("A vitrine já tem 6"), "limite de 6")
	service.refresh()
	service.reply(500, {})
	_check(service.showcase().size() == 6 and not service.busy, "falha mantém o último perfil")

	root.get_node("OnlineAuth").access_token = ""
	service.free()
	print("check_online_profile: ", "OK" if _fails == 0 else "FALHOU")
	quit(_fails)
