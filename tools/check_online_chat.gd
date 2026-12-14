extends SceneTree

## Online 08: serviço do chat com respostas simuladas, sem rede.

class FakeChat extends "res://scripts/online/chat_service.gd":
	var requests: Array = []

	func _post(rpc: String, body: String) -> void:
		requests.append([rpc, JSON.parse_string(body)])

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())

	func _has_friends() -> bool:
		return true


var _errors: Array[String] = []
var _arrived: Array[String] = []
var _sent := [0]
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + what)


func _msg(id: int, mine: bool, body: String, card: Variant = null) -> Dictionary:
	return {"id": id, "mine": mine, "body": body, "card_id": card, "sent_at": 1000 + id}


func _unread(last: int, count: int = 1, muted: bool = false) -> Dictionary:
	return {"unread": [{"nickname": "Ana", "count": count, "last_id": last, "muted": muted}]}


func _run() -> void:
	var auth: Node = root.get_node("OnlineAuth")
	var chat := FakeChat.new()
	chat.failed.connect(func(m: String) -> void: _errors.append(m))
	chat.arrived.connect(func(n: String) -> void: _arrived.append(n))
	chat.sent.connect(func() -> void: _sent[0] += 1)
	root.add_child(chat)
	chat.refresh_unread()
	chat.open("Ana")
	_check(chat.requests.is_empty() and not chat.send("oi"), "sem sessão não envia nada")
	chat.close()
	auth.user_id = "eu"
	auth.access_token = "teste"

	chat.refresh_unread()
	chat.reply(200, _unread(5, 2))
	_check(chat.total_unread() == 2 and _arrived.is_empty(), "o que já esperava vai só para o selo")
	chat.refresh_unread()
	chat.reply(200, _unread(6, 3))
	_check(_arrived == ["Ana"] and chat.unread_count("Ana") == 3, "mensagem nova avisa")
	chat.refresh_unread()
	chat.reply(200, _unread(7, 4, true))
	_check(_arrived.size() == 1 and chat.total_unread() == 0, "silenciado não avisa nem conta")

	chat.open("Ana")
	_check(chat.requests[-1] == ["chat_fetch", {"nickname": "Ana", "after_id": 0.0}], "abre e busca")
	chat.reply(200, {"muted": false, "messages": [_msg(1, false, "[b]oi[/b]"), _msg(2, true, "olá", "base1-1")]})
	_check(chat.loaded and chat.messages.size() == 2 and chat.messages[0].body == "[b]oi[/b]"
		and chat.messages[1].card_id == "base1-1", "histórico")
	_check(chat.requests[-1] == ["chat_mark_read", {"nickname": "Ana", "up_to": 1.0}], "marca como lida")
	_check(chat.total_unread() == 0 and chat.unread_count("Ana") == 0, "selo zera")
	chat.reply(200, {"ok": true})

	_check(chat.send("  tudo bem?  "), "envia")
	var operation: String = chat.pending.operation
	_check(operation.length() == 32 and chat.requests[-1][1].body == "tudo bem?" and chat.requests[-1][1].card == null, "pedido de envio")
	_check(not chat.send("outra"), "uma por vez")
	chat.reply(500, {})
	_check(chat.pending.failed and _errors[-1] == FakeChat.NETWORK_MESSAGE, "falha de rede guarda o envio")
	chat.retry()
	_check(chat.requests[-1][1].operation == operation, "reenvio com o mesmo operation")
	chat.reply(200, {"message": _msg(4, true, "tudo bem?")})
	_check(chat.pending.is_empty() and _sent[0] == 1 and chat.requests[-1] == ["chat_fetch", {"nickname": "Ana", "after_id": 2.0}],
		"busca de novo sem andar o cursor")
	chat.reply(200, {"muted": false, "messages": [_msg(3, false, "antes da sua"), _msg(4, true, "tudo bem?")]})
	_check(chat.messages.map(func(m: Dictionary) -> int: return m.id) == [1, 2, 3, 4], "ordem do servidor, sem repetir")
	chat.reply(200, {"ok": true})

	_check(not chat.send("x".repeat(301)) and not chat.send("   "), "limites no cliente")
	_check(chat.send("", "base1-1") and chat.requests[-1][1].card == "base1-1", "só a carta")
	chat.reply(200, {"error": "too_fast"})
	_check(chat.pending.is_empty() and _errors[-1] == FakeChat.MESSAGES.too_fast, "recusa do servidor")

	chat.set_muted(true)
	chat.reply(200, {"muted": true})
	_check(chat.muted and chat.is_muted("Ana"), "silenciar")
	chat.report(1, "ofensa")
	_check(chat.requests[-1] == ["chat_report", {"message_id": 1.0, "reason": "ofensa"}], "denunciar")
	chat.reply(200, {"ok": true})

	chat.send("tchau")
	chat.reply(200, {"error": "not_friend"})
	_check(chat.peer.is_empty() and chat.messages.is_empty(), "perdeu a amizade: fecha a conversa")

	auth.user_id = "outra"
	chat.open("Bia")
	_check(chat.total_unread() == 0 and chat.messages.is_empty(), "outra conta não herda nada")
	auth.user_id = ""
	auth.access_token = ""
	chat.free()
	print("check_online_chat: ", "OK" if _fails == 0 else "FALHOU")
	quit(_fails)
