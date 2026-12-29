extends SceneTree

## Recusa do servidor no meio da partida (plano 2026-12-29-recusa-nao-derruba-partida).

class Wire extends "res://scripts/online/progress_sync.gd":
	var sent: Array[Dictionary] = []

	func _post(body: String) -> void:
		sent.append(JSON.parse_string(body))

	func flush_now() -> void:
		_timer.stop()
		_pump()

	func answer(status: int, data: Dictionary) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(data).to_utf8_buffer())

	func ok() -> void:
		answer(200, {"status": "saved", "revision": revision + 1})

	func refuse() -> void:
		answer(422, {"error": "invalid_run"})

	func kinds() -> Array:
		return (sent.back().events as Array).map(func(e: Dictionary) -> String: return e.kind)


var _bad := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var save := root.get_node("SaveGame")
	var cfg := root.get_node("RunConfig")
	root.get_node("OnlineAuth").user_id = "test"
	save._sync_script = Wire
	save.apply_online(save.new_save(), {}, 1)
	var sync: Wire = save.sync
	var run := Node.new()
	run.add_to_group("run")
	root.add_child(run)
	var tick := {"kind": "tick", "seconds": 465, "kills": 10, "bosses": 0}
	var coins: int = save.coins()

	# 1. Só o aviso, recusado (o caso do dono): nada mais a enviar, a partida segue e o próximo aviso sai normal.
	sync.enqueue(tick)
	sync.flush_now()
	sync.refuse()
	_ok(not sync._blocked and not paused and not sync.pending() and sync.revision == 1, "aviso sozinho")
	sync.enqueue(tick)
	sync.flush_now()
	sync.ok()
	_ok(sync.revision == 2 and not sync.pending(), "aviso seguinte")

	# 2. Aviso com um ticket junto: o ticket vai de novo sem o aviso e é gravado.
	cfg.add_ticket()
	save._flush()
	sync.enqueue(tick)
	sync.flush_now()
	var first: Dictionary = sync.sent.back()
	sync.refuse()
	_ok(sync.kinds() == ["drop"] and sync.sent.back().operation != first.operation and sync.sent.back().expected == 2
			and sync.sent.back().changes.tickets.t1 == 1, "reenvio sem o aviso")
	sync.ok()
	_ok(sync.revision == 3 and cfg.tickets == 1 and save.data().tickets.t1 == 1, "ticket gravado")

	# 3. O próprio ticket recusado: volta ao último estado confirmado, no save e no RunConfig, e a gravação seguinte passa limpa.
	cfg.add_ticket()
	save._flush()
	save.add_coins(50)
	save.save_file()
	sync.flush_now()
	cfg.add_ticket() # entrou enquanto o envio estava em voo
	save._flush()
	sync.enqueue(tick)
	sync.refuse()
	_ok(not sync._blocked and not paused and cfg.tickets == 1 and save.data().tickets.t1 == 1 and save.coins() == coins, "volta ao confirmado")
	sync.flush_now()
	_ok(sync.kinds() == ["tick"] and (sync.sent.back().changes as Dictionary).is_empty(), "só o aviso fica na fila")
	sync.ok()
	save.add_coins(5)
	save.save_file()
	_ok(sync._snapshot.coins == coins, "o confirmado não muda junto com o save")
	sync.flush_now()
	sync.ok()
	_ok(sync.revision == 5 and save.coins() == coins + 5, "gravação depois da volta")

	# 4. Fim da partida com aviso junto: o fim é reenviado sozinho.
	sync.enqueue(tick)
	sync.transact({"kind": "finish"})
	_ok(sync.kinds() == ["tick", "finish"], "fim no envio")
	sync.refuse()
	_ok(sync.kinds() == ["finish"] and not sync._blocked, "fim sem o aviso")
	sync.ok()
	_ok(sync.revision == 6 and not sync._reward_inflight, "fim gravado")

	# 5. Continuam bloqueando: início e fim recusados, conflito com outra sessão e recusa fora da partida.
	for case: String in ["start", "finish", "conflict", "menu"]:
		save.disconnect_online()
		save.apply_online(save.new_save(), {}, 1)
		sync = save.sync
		if case == "menu":
			run.remove_from_group("run")
		if case == "finish":
			sync.transact({"kind": case})
		else:
			sync.enqueue({"kind": "start" if case == "start" else "buy"})
			sync.flush_now()
		if case == "conflict":
			sync.answer(200, {"status": "conflict"})
		else:
			sync.refuse()
		_ok(sync._blocked and paused, "bloqueia: " + case)
		paused = false
	save.disconnect_online()
	if not _bad:
		print("ONLINE_REFUSAL_OK")
	quit(1 if _bad else 0)


func _ok(cond: bool, what: String) -> void:
	if not cond:
		_bad = true
		push_error("falhou: " + what)
