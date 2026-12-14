extends SceneTree

class Wire extends "res://scripts/online/progress_sync.gd":
	var sent: Array[Dictionary] = []

	func _post(body: String) -> void:
		sent.append(JSON.parse_string(body))

	func flush_now() -> void:
		_timer.stop()
		_pump()

	func reply(data: Dictionary) -> void:
		data.status = "saved"
		data.revision = revision + 1
		_received(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), JSON.stringify(data).to_utf8_buffer())


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var save := root.get_node("SaveGame")
	var cfg := root.get_node("RunConfig")
	root.get_node("OnlineAuth").user_id = "test"
	root.get_node("Rng").fixed_seed = 4
	save._sync_script = Wire
	var base: Dictionary = save.new_save()
	base.tickets.t1 = 1
	save.apply_online(base, {}, 1)
	var sync: Wire = save.sync
	var gacha: Control = load("res://scripts/gacha_ui.gd").new()
	root.add_child(gacha)
	gacha._spin(1)
	if sync.sent[0].events[0].kind != "pull" or cfg.tickets != 1 or not paused:
		_fail("client rolled before ack")
		return
	var iv := [15,16,17,18,19,20]
	var owned: Dictionary = base.owned.duplicate(true)
	owned["7"] = {"from":"gacha","iv":Ivs.to_dict(PackedInt32Array(iv))}
	sync.reply({"values":{"owned":owned,"tickets":{"t1":0,"t10":0},"stats":{"pulls":1}},
		"draws":[{"dex":7,"name":"Squirtle","shiny":false,"shiny_new":false,"fresh":true,
		"ball":1,"iv":iv,"ref":[],"refund":0,"trait":"","trait_new":false}]})
	if paused or not cfg.owns(7) or cfg.iv_of(7)[3] != 18 or cfg.tickets != 0:
		_fail("gacha result")
		return
	gacha.queue_free()
	await process_frame
	cfg.site = "viridian_forest"
	cfg.mode = "normal"
	var arena: Node = load("res://scenes/slice_clearing.tscn").instantiate()
	root.add_child(arena)
	var run := arena.get_node("RunDirector")
	sync.flush_now()
	if sync.sent.back().events[0].kind != "start":
		_fail("start")
		return
	sync.reply({})
	for i in range(1,24):
		run.time = 30.0*i
		run.kills = i*60
		run._checkpoint()
		sync.flush_now()
		sync.reply({})
	run.time = 720.0
	run.kills = 1440
	run.win()
	run._end_shown = true
	run._show_end()
	if sync.sent.back().events.back().kind != "finish" or save.data().tcg.chests_opened != 0:
		_fail("premature issuance")
		return
	var before: int = save.coins()
	sync.reply({"chest":{"mode":"normal","total_bonus_coins":220,"new_cards":1,"items":[
		{"kind":"card","id":"base1-1","count":1,"tier":"holo","is_new":true,"refund_coins":0},
		{"kind":"coins","amount":220}]}})
	if save.coins() != before + 220 or save.data().tcg.chests_opened != 1 or run._payout.tcg_chest.items[0].card.id != "base1-1":
		_fail("chest")
		return
	if OS.get_cmdline_user_args().has("--sample"):
		print("SAMPLE=",JSON.stringify({"start":sync.sent[1],"finish":sync.sent.back(),"base":base}))
	save.disconnect_online()
	print("ONLINE_ECONOMY_OK")
	quit()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
