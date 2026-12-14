extends SceneTree

## Online 09: serviço de trocas com respostas simuladas, sem rede.

class FakeTrades extends "res://scripts/online/trade_service.gd":
	var requests: Array = []

	func _post(rpc: String, body: String) -> void:
		requests.append([rpc, body])

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())

	func sent(index: int = -1) -> Dictionary:
		return JSON.parse_string(requests[index][1])


var _errors: Array[String] = []
var _completed: Array = []
var _proposed := [0]
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + what)


func _trade(id: int, status: String, sent: bool) -> Dictionary:
	return {"id": id, "nickname": "Ana", "sent": sent, "status": status, "expires_at": 2000,
		"closed_at": null if status == "open" else 1500,
		"give": {"card_id": "base1-1", "serial_no": 7, "beta": false}, "get": {"card_id": "base1-3", "serial_no": 9, "beta": true}}


func _doc(rows: Array, locked: Dictionary = {}, cards: Dictionary = {}) -> Dictionary:
	return {"trades": rows, "locked": locked, "cards": cards, "done_today": 1, "daily_limit": 5, "open_limit": 5}


func _run() -> void:
	var auth: Node = root.get_node("OnlineAuth")
	var save: Node = root.get_node("SaveGame")
	var service := FakeTrades.new()
	service.failed.connect(func(m: String) -> void: _errors.append(m))
	service.completed.connect(func(t: Dictionary) -> void: _completed.append(t))
	service.proposed.connect(func() -> void: _proposed[0] += 1)
	root.add_child(service)
	service.refresh()
	service.accept(1)
	_check(service.requests.is_empty(), "sem sessão não pede nada")
	auth.user_id = "eu"
	auth.access_token = "teste"

	service.refresh()
	service.reply(200, _doc([_trade(2, "open", true), _trade(1, "open", false)], {"base1-1": 1}))
	_check(service.loaded and service.trades.size() == 2 and service.incoming_count() == 1
		and service.locked_count("base1-1") == 1 and service.locked_count("base1-3") == 0, "lista e cadeado")
	_check(_completed.is_empty(), "primeira lista não anima")

	service.request_options("Ana")
	service.reply(200, {"error": "friendship_new", "ready_at": 5000})
	_check(service.option_error == "friendship_new" and service.option_ready_at == 5000 and _errors.is_empty(), "amizade nova")
	service.request_options("Ana")
	_check(not service.propose("base1-1", "base1-3"), "sem opções não propõe")
	service.reply(200, {"mine": [{"card_id": "base1-1", "serial_no": 7, "beta": false, "copies": 3}],
		"theirs": [{"card_id": "base1-3", "serial_no": 9, "beta": true, "copies": 2}]})
	_check(service.propose("base1-1", "base1-3"), "propõe")
	var body: String = service.requests[-1][1]
	_check(body.contains("\"give_serial\":7,") and body.contains("\"want_serial\":9}"), "séries como inteiros: " + body)
	var operation: String = service.sent().operation
	_check(not service.propose("base1-1", "base1-3"), "um pedido por vez")
	service.reply(500, {})
	_check(_errors[-1] == FakeTrades.NETWORK_MESSAGE, "falha de rede")
	service.propose("base1-1", "base1-3")
	_check(service.sent().operation == operation, "reenvio com o mesmo operation")
	service.reply(200, _doc([_trade(2, "open", true)]))
	_check(_proposed[0] == 1, "proposta gravada")
	service.propose("base1-1", "base1-3")
	_check(service.sent().operation != operation, "proposta nova, operation nova")
	service.reply(200, {"error": "card_changed"})
	_check(_errors[-1] == FakeTrades.MESSAGES.card_changed and service.requests[-1][0] == "trades_list", "recusa recarrega")
	service.reply(200, _doc([_trade(3, "open", false)]))
	_check(service.requests[-1][0] == "trade_options", "e busca os exemplares de novo")
	service.reply(200, {"mine": [], "theirs": []})

	save.sync = Node.new()
	save.data()["tcg"] = {"cards": {}, "chests_opened": 4}
	service.accept(3)
	operation = service.sent().operation
	_check(service.sent().trade == 3.0 and str(service.requests[-1][1]).contains("\"trade\":3}") , "aceite")
	service.reply(200, _doc([_trade(3, "done", false)], {}, {"base1-3": {"count": 2, "at": 100}}))
	_check(_completed.size() == 1 and _completed[0].id == 3 and service.incoming_count() == 0, "troca concluída anima")
	_check(save.data().tcg.cards == {"base1-3": {"count": 2, "at": 100}} and save.data().tcg.chests_opened == 4, "álbum atualizado")
	service.accept(3)
	_check(service.sent().operation == operation, "aceite repetido usa o mesmo operation")
	service.reply(200, _doc([_trade(3, "done", false)]))
	_check(_completed.size() == 1, "não anima duas vezes")
	save.sync.free()
	save.sync = null

	service.decline(4)
	_check(service.requests[-1][0] == "trade_decline", "recusar")
	service.reply(200, {"error": "trade_closed"})
	service.reply(200, _doc([]))
	service.cancel(4)
	_check(service.requests[-1][0] == "trade_cancel", "cancelar")
	service.reply(200, _doc([]))

	var copies: Array = []
	service.history_ready.connect(func(_id: String, rows: Array) -> void: copies.append_array(rows))
	service.request_history("base1-1")
	service.reply(200, {"copies": [{"serial_no": 7, "beta": false, "issued_at": 100, "trades": 2, "locked": true}]})
	_check(copies.size() == 1 and copies[0].trades == 2, "histórico da carta")

	auth.user_id = "outra"
	service.refresh()
	_check(service.trades.is_empty() and service.locked_count("base1-1") == 0 and not service.loaded, "outra conta não herda nada")
	auth.user_id = ""
	auth.access_token = ""
	service.free()
	print("check_online_trades: ", "OK" if _fails == 0 else "FALHOU")
	quit(_fails)
