extends SceneTree

## "Lembrar e-mail e senha", "Manter conectado" e "Sair da conta" (plano 2026-12-14-evolucao-dex-e-login-salvo), com
## respostas simuladas e um arquivo de login à parte.
## Uso: godot --headless --path . --script res://tools/check_online_login_store.gd

class NoNetwork extends "res://scripts/online/progress_sync.gd":
	func _post(_body: String) -> void:
		pass


class MockBootstrap extends "res://scripts/online/player_bootstrap.gd":
	func _post(_payload: Dictionary) -> void:
		pass


const LoginStore := preload("res://scripts/online/login_store.gd")
const PATH := "user://login_store_test.cfg"
const TEST_ID := "1ad925ae-1c11-4330-a425-e832f364a311"
const EMAIL := "beta@example.invalid"
const PASSWORD := "senha-de-teste-123"
const OFFLINE := "http://127.0.0.1:9/"

var _auth: Node
var _login: Node
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_auth = root.get_node("OnlineAuth")
	_auth.logout_url = OFFLINE
	LoginStore.path = PATH
	LoginStore.clear()

	# Sem nada salvo: campos vazios e nenhuma retomada.
	_open()
	_check(_login._email.text.is_empty() and _login._password.text.is_empty(), "campos vazios")
	_check(not _login._remember.button_pressed and not _login._keep.button_pressed, "desmarcados")
	_check(not _login._resume.visible and _auth._pending.is_empty(), "sem retomada")

	# Senha errada não é guardada; a certa é, junto do token.
	_login._remember.button_pressed = true
	_login._keep.button_pressed = true
	_type_and_send("errada")
	_reply(_auth.LOGIN, 400, {"error_code": "invalid_credentials"})
	_check(not FileAccess.file_exists(PATH), "nada salvo com senha errada")
	_type_and_send(PASSWORD)
	_reply(_auth.LOGIN, 200, _session("token-1"))
	_check(LoginStore.value("email") == EMAIL and LoginStore.value("password") == PASSWORD, "e-mail e senha salvos")
	_check(LoginStore.value("token") == "token-1", "token salvo")
	var raw := FileAccess.get_file_as_bytes(PATH)
	for secret: String in [EMAIL, PASSWORD, "token-1"]:
		_check(not raw.hex_encode().contains(secret.to_utf8_buffer().hex_encode()), "em texto puro: " + secret)

	# A renovação troca o token salvo.
	_reply(_auth.REFRESH, 200, _session("token-2"))
	_check(LoginStore.value("token") == "token-2", "token renovado")

	# Próxima abertura: entra direto. Sem rede, o token fica.
	_reopen()
	_check(_auth._pending == _auth.REFRESH and _login._submit.disabled, "retomada automática")
	_auth._request.cancel_request()
	_reply(_auth.REFRESH, 503, {})
	_check(_auth.user_id.is_empty() and LoginStore.value("token") == "token-2", "sem rede mantém o token")
	_check(_login._resume.visible and not _login._submit.disabled, "botão de tentar de novo")
	_check(_login._email.text == EMAIL and _login._password.text == PASSWORD, "campos preenchidos")
	_login._resume.pressed.emit()
	_auth._request.cancel_request()
	_reply(_auth.REFRESH, 200, _session("token-3"))
	_check(_auth.user_id == TEST_ID and LoginStore.value("token") == "token-3", "retomou")
	_check(_login.get_node("UI/Center/Form").has_node("Bootstrap"), "seguiu para a conta")
	_check(LoginStore.value("password") == PASSWORD, "retomada não apaga a senha")

	# Token recusado: apagado, e-mail e senha ficam.
	_reopen()
	_auth._request.cancel_request()
	_reply(_auth.REFRESH, 400, {"error_code": "refresh_token_not_found"})
	_check(LoginStore.value("token").is_empty() and LoginStore.value("password") == PASSWORD, "token recusado")
	_check(not _login._resume.visible and _login._status.text.contains("expirou"), "aviso de expirado")

	# Desmarcar apaga na hora.
	_login._remember.button_pressed = false
	_check(not FileAccess.file_exists(PATH), "desmarcar apaga")

	# Sem "Manter conectado", nada de token.
	_login._keep.button_pressed = false
	_type_and_send(PASSWORD)
	_reply(_auth.LOGIN, 200, _session("token-4"))
	_check(not FileAccess.file_exists(PATH), "nada marcado, nada salvo")

	# Sair da conta: apaga tudo e volta ao login; com gravação pendente, só à força.
	LoginStore.put("email", EMAIL)
	LoginStore.put("password", PASSWORD)
	LoginStore.put("token", "token-5")
	var save: Node = root.get_node("SaveGame")
	save._sync_script = NoNetwork
	save.apply_online(save.new_save(), {}, 1)
	save.sync.enqueue({"kind": "drop", "id": "t1"})
	_login.free()
	_check(not await _auth.logout(), "não sai com gravação pendente")
	_check(FileAccess.file_exists(PATH) and _auth.user_id == TEST_ID, "continua na conta")
	_check(await _auth.logout(true), "saída forçada")
	await scene_changed
	_check(not FileAccess.file_exists(PATH), "sair apaga o salvo")
	_check(_auth.user_id.is_empty() and _auth.access_token.is_empty() and save.sync == null, "sessão encerrada")
	_check(current_scene.scene_file_path == _auth.LOGIN_SCENE, "voltou ao login")
	_check(current_scene._email.text.is_empty() and current_scene._password.text.is_empty(), "login limpo")

	LoginStore.clear()
	if _ok:
		print("ONLINE_LOGIN_STORE_OK")
	quit(0 if _ok else 1)


func _open() -> void:
	_login = load("res://scenes/login.tscn").instantiate()
	_login._bootstrap_script = MockBootstrap
	root.add_child(_login)


## Como fechar e abrir o jogo: sessão só em memória some, o arquivo fica.
func _reopen() -> void:
	_login.free()
	_auth._timer.stop()
	_auth.user_id = ""
	_auth.access_token = ""
	_auth.keep_session = false
	_auth.resume_tried = false
	_open()


func _type_and_send(password: String) -> void:
	_login._email.text = EMAIL
	_login._password.text = password
	_login._send()
	_auth._request.cancel_request()


func _session(token: String) -> Dictionary:
	return {"user": {"id": TEST_ID}, "expires_in": 3600, "access_token": "a", "refresh_token": token}


func _reply(endpoint: String, code: int, data: Dictionary) -> void:
	_auth._pending = endpoint
	_auth._received(HTTPRequest.RESULT_SUCCESS, code, PackedStringArray(), JSON.stringify(data).to_utf8_buffer())


func _check(passed: bool, what: String) -> void:
	if not passed:
		_ok = false
		push_error(what)
