extends SceneTree

## Capturas da tela de login com "Lembrar e-mail e senha", "Manter conectado" e "Entrar com a sessão salva", e da
## linha final de Ajustes com "Sair da conta" (plano 2026-12-14-evolucao-dex-e-login-salvo). Sem rede: o arquivo de
## login é de teste, com dados falsos, e `resume_tried` vem marcado antes de haver token salvo.
## Uso (janela, não headless; XDG_DATA_HOME temporário):
## godot --path . -s res://tools/capture_online_login.gd -- --out=/caminho/da/pasta

const LoginStore := preload("res://scripts/online/login_store.gd")
const PATH := "user://capture_online_login.cfg"
const EMAIL := "beta@example.invalid"

var _out := "/tmp"
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot(file: String, wait := 0.35) -> void:
	if wait > 0.0:
		await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var win := DisplayServer.window_get_size()
	if win.x < img.get_width():
		img.resize(win.x, win.y, Image.INTERPOLATE_BILINEAR)
	img.save_png(_out.path_join(file))
	print("captura: ", _out.path_join(file), " ", img.get_size())


func _open_login() -> Node:
	var login: Node = (load("res://scenes/login.tscn") as PackedScene).instantiate()
	root.add_child(login)
	await _frames(4)
	return login


func _run() -> void:
	await _frames(2)
	var auth: Node = root.get_node("OnlineAuth")
	auth.logout_url = "http://127.0.0.1:9/"
	# Antes de qualquer token salvo: a tela não tenta retomar a sessão.
	auth.resume_tried = true
	LoginStore.path = PATH
	LoginStore.clear()
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var settings: Node = root.get_node("GameSettings")
	settings.set("path", "user://capture_online_login_settings.cfg")

	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 450)]:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(size)
		await _frames(10)
		var tag := "%dx%d" % [size.x, size.y]

		# Primeira vez: nada salvo, caixas desmarcadas.
		LoginStore.clear()
		var login: Node = await _open_login()
		await _shot("login_vazio_%s.png" % tag)
		(login.get("_remember") as Control).grab_focus()
		await _shot("login_foco_caixa_%s.png" % tag)
		login.call("_toggle")
		await _frames(2)
		await _shot("login_criar_conta_%s.png" % tag)
		(login.get("_status") as Label).text = "As senhas precisam ser iguais."
		(login.get("_confirm") as Control).grab_focus()
		await _shot("login_criar_conta_erro_%s.png" % tag)
		login.free()

		# Com e-mail, senha e sessão salvos (dados falsos): caixas marcadas e o botão da sessão salva.
		LoginStore.put("email", EMAIL)
		LoginStore.put("password", "senha-falsa-123")
		LoginStore.put("token", "token-falso")
		login = await _open_login()
		await _shot("login_salvo_%s.png" % tag)
		(login.get("_keep") as Control).grab_focus()
		await _shot("login_salvo_foco_manter_%s.png" % tag)
		(login.get("_resume") as Control).grab_focus()
		(login.get("_status") as Label).text = "Sem conexão com o servidor. Tente de novo em instantes."
		await _shot("login_salvo_foco_sessao_%s.png" % tag)
		login.call("_busy", true)
		(login.get("_status") as Label).text = "Entrando…"
		await _shot("login_ocupado_%s.png" % tag)
		login.free()
		LoginStore.clear()

		# Ajustes do acampamento com conta conectada (sem access_token: os serviços ficam offline).
		auth.user_id = "captura"
		var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
		root.add_child(title)
		await _frames(6)
		title.call("select_tab", "settings")
		await _frames(2)
		var out := title.find_child("SairConta", true, false) as Button
		await _shot("ajustes_conta_%s.png" % tag)
		out.grab_focus()
		await _shot("ajustes_conta_foco_%s.png" % tag)
		# Só o texto e o estado de cada passo (sem chamar logout).
		out.text = "Confirmar saída"
		await _shot("ajustes_confirmar_%s.png" % tag)
		out.text = "Salvando…"
		out.disabled = true
		await _shot("ajustes_salvando_%s.png" % tag)
		out.disabled = false
		out.text = "Sair sem salvar"
		await _shot("ajustes_sem_salvar_%s.png" % tag)
		title.free()
		auth.user_id = ""
		await _frames(2)

	LoginStore.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_online_login_settings.cfg"))
	_done = true
