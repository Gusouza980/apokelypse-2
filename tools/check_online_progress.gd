extends SceneTree

class FakeSync extends "res://scripts/online/progress_sync.gd":
	var requests: Array[String] = []

	func _post(body: String) -> void:
		requests.append(body)

	func send_now() -> void:
		_timer.stop()
		_pump()

	func reply(status: int, response: Dictionary) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	var auth: Node = root.get_node("OnlineAuth")
	auth.user_id = "test"
	save._sync_script = FakeSync
	var base: Dictionary = save.new_save()
	base.extra = {"legacy":true}
	save.apply_online(base, {"base1-1":{"count":1}}, 8)
	var sync: FakeSync = save.sync
	var doc: Dictionary = save.data()
	doc.tcg.cards["base1-1"].count = 999
	doc.extra.legacy = false
	doc.created = 9
	save.save_file()
	sync.send_now()
	if sync.pending() or not sync.requests.is_empty():
		_fail("protected data")
		return
	var cfg := root.get_node("RunConfig")
	cfg.add_ticket()
	cfg.grant(7)
	cfg.note_pulls(1)
	save._flush()
	save.add_coins(50)
	save.save_file()
	doc.pupg["7"] = {"speed":1}
	save.save_file()
	sync.send_now()
	var first: Dictionary = JSON.parse_string(sync.requests[0])
	if first.expected != 8 or first.changes.coins != base.coins + 50 or first.changes.stats.pulls != 1 \
			or first.changes.tickets.t1 != 1 or not first.changes.owned.has("7") or first.changes.has("tcg"):
		_fail("batch")
		return
	doc.pupg["7"].speed = 2
	save.spend_coins(10)
	save.save_file()
	auth._waiting_refresh = true
	sync.reply(401, {})
	if sync._blocked or not sync.pending():
		_fail("expired access while refreshing")
		return
	auth._waiting_refresh = false
	sync.send_now()
	sync.reply(503, {})
	if sync._timer.is_stopped() or save.writes != 0:
		_fail("retry")
		return
	sync.send_now()
	if sync.requests[0] != sync.requests[1] or sync.requests[1] != sync.requests[2]:
		_fail("retry changed")
		return
	sync.reply(200, {"status":"saved","revision":9})
	if save.writes != 1 or not sync.pending():
		_fail("inflight")
		return
	sync.send_now()
	var next: Dictionary = JSON.parse_string(sync.requests[3])
	if next.expected != 9 or next.operation == first.operation or next.changes.pupg["7"].speed != 2 \
			or next.changes.coins != base.coins + 40 or next.changes.size() != 2:
		_fail("diff")
		return
	sync.reply(200, {"status":"saved","revision":10})
	save.save_file()
	sync.send_now()
	if sync.pending() or sync.requests.size() != 4 or save.writes != 2:
		_fail("empty change")
		return
	save.record_run(61, 4, 24, 1)
	sync.send_now()
	var payout: Dictionary = JSON.parse_string(sync.requests.back())
	if payout.changes.stats.runs != 1 or payout.changes.stats.totalKills != 24 or payout.changes.tickets.t1 != 2:
		_fail("payout")
		return
	sync.reply(200, {"status":"conflict","revision":11})
	if not sync._blocked or sync.revision != 10 or not paused:
		_fail("conflict")
		return
	paused = false
	save.disconnect_online()
	if not auto_accept_quit or save.enabled or save.sync != null:
		_fail("cleanup")
		return
	# Um pedido de saída deve aguardar até mesmo uma mudança ainda sem commit explícito.
	save.apply_online(base, {}, 11)
	var closing: FakeSync = save.sync
	save.data().missions = {"day":"test"}
	save.request_quit()
	if not closing._closing or closing.requests.size() != 1 or not closing.pending():
		_fail("quit before save")
		return
	closing.reply(200, {"status":"saved","revision":12})
	if closing.pending() or closing.revision != 12:
		_fail("close after ack")
		return
	print("ONLINE_PROGRESS_OK")
	# request_quit conclui a saída após a confirmação do servidor.



func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
