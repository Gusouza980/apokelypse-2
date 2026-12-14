extends Node

## Apenas chave publicável. A identidade vem do Auth, nunca de um save.
const BASE_URL := "https://vecxlnbhxwsxsrgygchf.supabase.co"
const URL := BASE_URL + "/auth/v1/"
const KEY := "sb_publishable_jEgwa23G5eZalJCDoUGChQ_hZ1m7xSP"
const LOGIN := "token?grant_type=password"
const SIGNUP := "signup"
const REFRESH := "token?grant_type=refresh_token"
const LOGIN_SCENE := "res://scenes/login.tscn"
const LoginStore := preload("res://scripts/online/login_store.gd")
## Quanto a saída da conta espera a fila de gravação esvaziar.
const LOGOUT_WAIT_MS := 5000

signal completed(message: String)

var user_id := ""
var email := ""
var access_token := ""
var notice := ""
## "Manter conectado": o refresh token de cada resposta vai para o LoginStore (o servidor troca o token a cada uso).
var keep_session := false
## A sessão salva entra sozinha só na primeira tela de login de cada abertura.
var resume_tried := false
var logout_url := URL + "logout?scope=local"
var _resuming := false
var _revoke := HTTPRequest.new()
var _refresh_token := ""
var _expires_at := 0
var _waiting_refresh := false
var _pending := ""
var _request := HTTPRequest.new()
var _timer := Timer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_request.timeout = 15.0
	_request.max_redirects = 0
	add_child(_request)
	_request.request_completed.connect(_received)
	_revoke.timeout = 10.0
	_revoke.max_redirects = 0
	add_child(_revoke)
	_timer.one_shot = true
	_timer.ignore_time_scale = true
	add_child(_timer)
	_timer.timeout.connect(_renew)


func submit(email: String, password: String, signup: bool) -> void:
	if not _pending.is_empty() or not user_id.is_empty():
		return
	resume_tried = true
	_send(SIGNUP if signup else LOGIN, {"email": email.strip_edges(), "password": password})


## Retoma a sessão salva por "Manter conectado", sem senha. Responde em `completed`, como o login.
func resume(token: String) -> void:
	if not _pending.is_empty() or not user_id.is_empty() or token.is_empty():
		return
	resume_tried = true
	keep_session = true
	_resuming = true
	_send(REFRESH, {"refresh_token": token})


## Saída pedida pelo jogador: apaga o que foi salvo neste computador e encerra a sessão. Antes, espera a fila de
## gravação; se ela não esvaziar, devolve false sem sair (`force` sai mesmo assim).
func logout(force := false) -> bool:
	var save := get_node("/root/SaveGame")
	if save.sync != null:
		save.sync.mark_dirty()
		var limit := Time.get_ticks_msec() + LOGOUT_WAIT_MS
		while not force and save.sync != null and save.sync.pending() and Time.get_ticks_msec() < limit:
			await get_tree().process_frame
		if not force and save.sync != null and save.sync.pending():
			return false
	if not access_token.is_empty():
		# Revoga o refresh token no servidor; sem resposta, o arquivo local já foi apagado do mesmo jeito.
		_revoke.request(logout_url, PackedStringArray(["apikey: " + KEY, "Authorization: Bearer " + access_token]),
			HTTPClient.METHOD_POST)
	LoginStore.clear()
	end_session("Você saiu da conta.")
	return true


func _renew() -> void:
	_send(REFRESH, {"refresh_token": _refresh_token})


func _send(endpoint: String, payload: Dictionary) -> void:
	_pending = endpoint
	var headers := PackedStringArray(["Content-Type: application/json", "apikey: " + KEY])
	if _request.request(URL + endpoint, headers, HTTPClient.METHOD_POST, JSON.stringify(payload)) != OK:
		_received(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _received(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var endpoint := _pending
	_pending = ""
	var resuming := _resuming
	_resuming = false
	var transient := result != HTTPRequest.RESULT_SUCCESS or status >= 500 or status == 429
	var data: Variant = JSON.parse_string(body.get_string_from_utf8()) if not transient else null
	if not data is Dictionary:
		data = {}
	var message := "Não foi possível conectar. Verifique a internet e tente de novo."
	if status == 429:
		message = "Muitas tentativas. Aguarde um pouco e tente de novo."
	elif not transient and status in [200, 201]:
		if _accept(data):
			if endpoint != REFRESH or resuming:
				completed.emit("")
			return
		if endpoint == SIGNUP and data.has("id"):
			message = "Confira seu e-mail para confirmar a conta. Depois, entre com sua senha."
	elif not transient:
		match data.get("error_code", ""):
			"email_not_confirmed":
				message = "Confirme seu e-mail antes de entrar."
			"invalid_credentials":
				message = "E-mail ou senha incorretos."
			"weak_password":
				message = "Senha muito fraca. Tente uma senha mais longa e variada."
			_:
				message = "Confira os dados ou tente entrar em uma conta existente."
	if resuming:
		# Sem rede, o token continua salvo para tentar de novo; recusado, é apagado.
		keep_session = false
		if not transient:
			LoginStore.put("token", "")
			message = "Sua sessão salva expirou. Entre novamente."
		completed.emit(message)
		return
	if endpoint != REFRESH:
		completed.emit(message)
		return
	if transient:
		# Uma falha de rede não invalida o refresh token nem descarta a fila.
		_waiting_refresh = true
		_timer.start(15.0)
		return
	LoginStore.put("token", "")
	end_session("Sessão encerrada. Entre novamente.")


func refresh_needed() -> bool:
	return _waiting_refresh or _pending == REFRESH or (_expires_at > 0 and Time.get_ticks_msec() >= _expires_at)


func end_session(message: String) -> void:
	var save := get_node("/root/SaveGame")
	if save.sync != null and save.sync.pending():
		message += " Há alterações sem confirmação."
	save.disconnect_online()
	_request.cancel_request()
	_pending = ""
	_resuming = false
	keep_session = false
	_waiting_refresh = false
	_expires_at = 0
	_timer.stop()
	user_id = ""
	email = ""
	access_token = ""
	_refresh_token = ""
	notice = message
	get_tree().paused = false
	get_tree().change_scene_to_file(LOGIN_SCENE)


func _accept(data: Dictionary) -> bool:
	var user: Variant = data.get("user")
	if not user is Dictionary or not user.get("id") is String or user.id.is_empty():
		return false
	if user.get("is_anonymous", false) or (not user_id.is_empty() and user.id != user_id):
		return false
	for field: String in ["access_token", "refresh_token"]:
		if not data.get(field) is String or data[field].is_empty():
			return false
	if typeof(data.get("expires_in")) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var seconds := int(data.expires_in)
	if seconds <= 0:
		return false
	user_id = user.id
	email = str(user.get("email", ""))
	access_token = data.access_token
	_refresh_token = data.refresh_token
	LoginStore.put("token", _refresh_token if keep_session else "")
	_waiting_refresh = false
	_expires_at = Time.get_ticks_msec() + seconds * 1000
	_timer.start(maxf(seconds - 60.0, seconds * 0.5))
	return true
