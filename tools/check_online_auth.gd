extends SceneTree

class NoNetwork extends "res://scripts/online/progress_sync.gd":
	func _post(_body: String) -> void:
		pass


class MockBootstrap extends "res://scripts/online/player_bootstrap.gd":
	var sent: Dictionary

	func _post(payload: Dictionary) -> void:
		sent = payload

	func respond(data: Dictionary, status := 200) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(data).to_utf8_buffer())


const TEST_ID := "1ad925ae-1c11-4330-a425-e832f364a311"
const FORM := "UI/Center/Form"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var auth := root.get_node("OnlineAuth")
	# Nunca o login salvo de verdade.
	load("res://scripts/online/login_store.gd").path = "user://online_test_login.cfg"
	load("res://scripts/online/login_store.gd").clear()
	var login: Node = load("res://scenes/login.tscn").instantiate()
	login._bootstrap_script = MockBootstrap
	root.add_child(login)
	current_scene = login
	var form := login.get_node(FORM)
	login._send()
	if login._status.text.is_empty() or not auth._pending.is_empty():
		_fail("empty form")
		return
	login._toggle()
	login._email.text = "beta@example.invalid"
	login._password.text = "test"
	login._confirm.text = "other"
	login._send()
	if not login._status.text.contains("iguais") or not auth._pending.is_empty():
		_fail("password confirmation")
		return
	_reply(auth, auth.SIGNUP, 200, {"id":TEST_ID})
	if not login._status.text.contains("confirmar") or login._register or not login._password.text.is_empty():
		_fail("pending confirmation")
		return
	_reply(auth, auth.LOGIN, 400, {"error_code":"invalid_credentials"})
	if not login._status.text.contains("incorretos"):
		_fail("invalid credentials")
		return
	_reply(auth, auth.LOGIN, 400, {"error_code":"email_not_confirmed"})
	if not login._status.text.contains("Confirme"):
		_fail("unconfirmed")
		return
	_reply(auth, auth.LOGIN, 429, {})
	if not login._status.text.contains("Aguarde"):
		_fail("rate limit")
		return
	_reply(auth, auth.LOGIN, 200, {"user":{"id":TEST_ID}})
	if not auth.user_id.is_empty() or not form.is_inside_tree():
		_fail("partial session")
		return
	var data := {"user":{"id":TEST_ID}, "expires_in":3600, "access_token":"a", "refresh_token":"b"}
	var save: Node = root.get_node("SaveGame")
	save._sync_script = NoNetwork
	save.path = "user://online_test.json"
	var doc: Dictionary = save.new_save()
	doc.tcg.cards = {"base1-1":{"count":2,"at":1234567890123},"base1-2":1}
	doc.extra = "keep"
	var raw := JSON.stringify(doc)
	save._write_raw(save.path, raw)
	_reply(auth, auth.LOGIN, 200, data)
	var flow: MockBootstrap = form.get_node("Bootstrap")
	if flow.sent != {"action":"inspect"}:
		_fail("inspect before disk")
		return
	flow.respond({"status":"empty"})
	if flow._copies != 3 or flow._action != "confirm_link":
		_fail("offer")
		return
	flow._secondary.pressed.emit()
	if flow._alternative != "new" or flow.sent.has("legacy"):
		_fail("new confirmation")
		return
	flow._primary.pressed.emit()
	flow.respond({"status":"empty"})
	flow._primary.pressed.emit()
	flow._primary.pressed.emit()
	if flow.sent.action != "link" or flow.sent.legacy.extra != "keep":
		_fail("explicit link")
		return
	flow.respond({"message":"beta_access_required"},400)
	if not flow._player_id.visible or flow._player_id.editable or flow._player_id.text != auth.user_id:
		_fail("beta player ID")
		return
	flow._player_id.select_all()
	if flow._player_id.get_selected_text() != auth.user_id:
		_fail("select ID")
		return
	# Não alterar a área de transferência pessoal nos checks comuns.
	if OS.get_cmdline_user_args().has("--isolated-clipboard"):
		flow._primary.pressed.emit()
		if DisplayServer.clipboard_get() != auth.user_id or flow._primary.text != "ID copiado!":
			_fail("copy ID")
			return
	flow._secondary.pressed.emit()
	if flow._player_id.visible or flow.sent != {"action":"inspect"}:
		_fail("retry")
		return
	var cards: Dictionary = doc.tcg.cards
	doc.tcg.erase("cards")
	var response := {"status":"ready","revision":1,"state":doc,"cards":{"base1-1":cards["base1-1"],"base1-2":{"count":1}},"imported":3}
	flow.respond(response)
	if flow._action != "enter":
		_fail("receipt")
		return
	flow._primary.pressed.emit()
	await scene_changed
	if save.data().extra != "keep" or save.data().tcg.cards["base1-1"].count != 2 or save._read(save.path) != raw:
		_fail("preserve")
		return
	save._write_raw(save._side("bak"), raw)
	save._write_raw(save.path, "{")
	if not save.legacy_candidate().backup:
		_fail("backup")
		return
	DirAccess.remove_absolute(save._side("bak"))
	DirAccess.remove_absolute(save.path)
	if current_scene.scene_file_path != "res://scenes/title.tscn" or auth.user_id != TEST_ID or root.get_node("SaveGame").enabled:
		_fail("login")
		return
	await process_frame
	await process_frame
	data.access_token = "renewed"
	_reply(auth, auth.REFRESH, 200, data)
	if auth.access_token != "renewed" or auth._timer.is_stopped():
		_fail("refresh")
		return
	_reply(auth, auth.REFRESH, 503, {})
	if auth.user_id != TEST_ID or auth._timer.wait_time != 15.0:
		_fail("retry before expiration")
		return
	data.user.id = "other"
	if auth._accept(data):
		_fail("account changed on refresh")
		return
	_reply(auth, auth.REFRESH, 401, {})
	await scene_changed
	if current_scene.scene_file_path != auth.LOGIN_SCENE or not auth.access_token.is_empty():
		_fail("expired")
		return
	print("ONLINE_AUTH_OK")
	quit()


func _reply(auth: Node, endpoint: String, code: int, data: Dictionary) -> void:
	auth._pending = endpoint
	auth._received(HTTPRequest.RESULT_SUCCESS, code, PackedStringArray(), JSON.stringify(data).to_utf8_buffer())


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
