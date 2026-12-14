extends SceneTree

## Online 07: serviço de amigos e presença com respostas simuladas, sem rede.

class FakeFriends extends "res://scripts/online/friends_service.gd":
	var requests: Array = []
	var beats: Array = []

	func _post(rpc: String, body: String) -> void:
		requests.append([rpc, JSON.parse_string(body)])

	func _post_beat(body: String) -> void:
		beats.append(JSON.parse_string(body))

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())


var _errors: Array[String] = []
var _acted: Array = []
var _profiles: Array = []
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + what)


func _doc(friends: Array, incoming: Array = []) -> Dictionary:
	return {"friends": friends, "incoming": incoming, "outgoing": [], "blocked": []}


func _friend(nick: String) -> Dictionary:
	return {"nickname": nick, "online": true, "playing": false, "dex": 25, "shiny": false, "skin": "", "seen_ago": 5}


func _run() -> void:
	var auth: Node = root.get_node("OnlineAuth")
	var service := FakeFriends.new()
	service.failed.connect(func(m: String) -> void: _errors.append(m))
	service.acted.connect(func(r: String, n: String) -> void: _acted.append([r, n]))
	service.profile_ready.connect(func(p: Dictionary) -> void: _profiles.append(p))
	root.add_child(service)
	service.refresh()
	service.beat()
	_check(service.requests.is_empty() and service.beats.is_empty(), "sem sessão não envia nada")
	auth.user_id = "eu"
	auth.access_token = "teste"

	service.refresh()
	service.reply(200, _doc([], ["Ana"]))
	_check(service.is_loaded() and service.pending_count() == 1, "pedido recebido")
	service.beat()
	_check(service.beats.is_empty(), "sem amigo não bate")
	service.accept("Ana")
	_check(service.busy and service.requests[-1] == ["friend_accept", {"nickname": "Ana"}], "aceitar")
	service.accept("Ana")
	_check(service.requests.size() == 2, "uma ação por vez")
	service.reply(200, _doc([_friend("Ana")]))
	_check(_acted == [["friend_accept", "Ana"]] and service.beats.size() == 1, "virou amigo: bate já")
	_check(service.beats[-1].playing == false, "no jogo")

	service.set_run(true, 7)
	service.set_run(false)
	service.set_run(true, 9)
	await process_frame
	_check(service.beats.size() == 2 and service.beats[-1].playing and int(service.beats[-1].dex) == 9,
		"recomeçar manda uma batida só, com o Pokémon da partida")
	service.set_run(false)
	await process_frame

	service.refresh()
	service.request("  Bia ")
	_check(service.requests[-1] == ["friend_request", {"nickname": "Bia"}], "ação passa na frente da consulta")
	service.reply(200, {"error": "player_not_found"})
	_check(_errors[-1] == FakeFriends.MESSAGES.player_not_found and service.friends().size() == 1, "recusa do servidor")
	service.open_profile("Ana")
	service.reply(200, {"nickname": "Ana", "showcase": []})
	_check(_profiles.size() == 1 and service.friends().size() == 1, "perfil do amigo")
	service.open_profile("Ana")
	service.reply(200, {"error": "not_friend"})
	_check(service.requests[-1][0] == "friends_list", "não é mais amigo: recarrega a lista")
	service.reply(500, {})
	var errors := _errors.size()
	_check(service.friends().size() == 1, "falha mantém a lista")
	service.refresh()
	service.reply(500, {})
	_check(_errors.size() == errors, "consulta de fundo falha em silêncio")

	_check(FakeFriends.status_text({"playing": true, "online": true}) == "em partida", "em partida")
	_check(FakeFriends.status_text({"online": false, "seen_ago": 7200}) == "visto há 2 h", "visto há")
	_check(FakeFriends.status_text({"online": false, "seen_ago": null}) == "offline", "nunca visto")

	auth.user_id = "outra"
	_check(not service.is_loaded(), "outra conta não herda a lista")
	auth.user_id = ""
	auth.access_token = ""
	service.free()
	print("check_online_friends: ", "OK" if _fails == 0 else "FALHOU")
	quit(_fails)
