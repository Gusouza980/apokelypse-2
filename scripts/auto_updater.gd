class_name AutoUpdater
extends Node

## Atualizador automático via GitHub Releases para Windows e Linux (plano 2026-12-10-auto-updater).
## - Consulta `releases/latest` de forma assíncrona na tela inicial (inativo no editor, silencioso se offline).
## - Baixa em streaming direto para `user://updates/` (sem carregar ~350 MB na RAM).
## - Valida SHA-256 (se `checksums.txt` estiver na release), extrai via `ZIPReader` nativo do Godot 4,
##   faz troca atômica renomeando arquivos em uso para `.old` (funciona no Windows sem `.bat`/PowerShell!)
##   com rollback automático em caso de erro, e reinicia o novo executável com `OS.create_process()`.

signal update_available(info: Dictionary)
signal progress_changed(downloaded: int, total: int, speed_bps: float, stage: String)
signal status_changed(stage: String, message: String)
signal update_failed(message: String, fallback_url: String)
signal update_ready_to_restart(new_exe_path: String)

const REPO := "Gusouza980/apokelypse-2"
const API_LATEST := "https://api.github.com/repos/Gusouza980/apokelypse-2/releases/latest"
const RELEASES_PAGE := "https://github.com/Gusouza980/apokelypse-2/releases/latest"
const USER_AGENT := "Apokelypse2-Updater/1.0"
const UPDATE_DIR := "user://updates"
const CHECK_TIMEOUT := 6.0
const DOWNLOAD_TIMEOUT := 600.0
const HASH_CHUNK_BYTES := 262144

enum State { IDLE, CHECKING, DOWNLOADING_CHECKSUMS, DOWNLOADING_ASSET, VERIFYING, APPLYING, DONE }

var _state: int = State.IDLE
var _http: HTTPRequest
var _pending_info: Dictionary = {}
var _checksums: Dictionary = {}
var _download_path := ""
var _last_bytes := 0
var _speed_bps := 0.0
var _speed_tick := 0.0


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.name = "Http"
	_http.use_threads = true
	_http.accept_gzip = false
	_http.max_redirects = 8
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)


func _process(delta: float) -> void:
	if _state != State.DOWNLOADING_ASSET or _http == null:
		return
	var got := _http.get_downloaded_bytes()
	var total := _http.get_body_size()
	if total <= 0:
		total = int(_pending_info.get("asset_size", 0))
	_speed_tick += delta
	if _speed_tick >= 0.25:
		var inst := float(maxi(0, got - _last_bytes)) / maxf(_speed_tick, 0.001)
		_speed_bps = inst if _speed_bps <= 0.0 else lerpf(_speed_bps, inst, 0.35)
		_last_bytes = got
		_speed_tick = 0.0
	progress_changed.emit(got, total, _speed_bps, "downloading")


# ---------------------------------------------------------------- API pública

## Inicia a verificação assíncrona na tela inicial. No editor/headless é ignorada por padrão.
func start_check(force_in_editor := false) -> void:
	if not OS.has_feature("editor"):
		cleanup_old_files(install_dir())
	if (OS.has_feature("editor") or DisplayServer.get_name() == "headless") and not force_in_editor:
		return
	if _state != State.IDLE:
		return
	if platform_key() == "":
		return
	_state = State.CHECKING
	_http.timeout = CHECK_TIMEOUT
	_http.download_file = ""
	var headers := PackedStringArray([
		"User-Agent: " + USER_AGENT,
		"Accept: application/vnd.github+json",
	])
	var err := _http.request(API_LATEST, headers)
	if err != OK:
		_state = State.IDLE


## Inicia o download da release informada em `update_available`.
func start_download(info: Dictionary) -> void:
	if _state != State.IDLE and _state != State.CHECKING:
		return
	_pending_info = info.duplicate(true)
	var fallback := str(_pending_info.get("html_url", RELEASES_PAGE))
	var target_dir := install_dir()
	if not can_write_dir(target_dir):
		update_failed.emit("Sem permissão de escrita na pasta do jogo. Baixe pelo navegador.", fallback)
		return
	var asset_url := str(_pending_info.get("asset_url", ""))
	var asset_name := str(_pending_info.get("asset_name", ""))
	if asset_url == "" or asset_name == "":
		update_failed.emit("Arquivo de atualização indisponível para este sistema.", fallback)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UPDATE_DIR))
	_checksums.clear()
	_last_bytes = 0
	_speed_bps = 0.0
	_speed_tick = 0.0

	var csum_url := str(_pending_info.get("checksum_url", ""))
	if csum_url != "":
		_state = State.DOWNLOADING_CHECKSUMS
		status_changed.emit("downloading", "Preparando atualização...")
		_http.timeout = 15.0
		_http.download_file = ""
		var err := _http.request(csum_url, PackedStringArray(["User-Agent: " + USER_AGENT]))
		if err != OK:
			_begin_asset_download()
	else:
		_begin_asset_download()


## Cancela o download em andamento e remove arquivos parciais.
func cancel_download() -> void:
	if _state == State.APPLYING or _state == State.DONE:
		return
	if _http != null:
		_http.cancel_request()
		_http.download_file = ""
	if _download_path != "" and FileAccess.file_exists(_download_path):
		DirAccess.remove_absolute(_download_path)
	_download_path = ""
	_state = State.IDLE


func _begin_asset_download() -> void:
	var asset_url := str(_pending_info.get("asset_url", ""))
	var asset_name := str(_pending_info.get("asset_name", "update.zip"))
	var fallback := str(_pending_info.get("html_url", RELEASES_PAGE))
	var rel_dest := "%s/%s" % [UPDATE_DIR, asset_name]
	_download_path = ProjectSettings.globalize_path(rel_dest)
	if FileAccess.file_exists(_download_path):
		DirAccess.remove_absolute(_download_path)
	_state = State.DOWNLOADING_ASSET
	_last_bytes = 0
	_speed_bps = 0.0
	_speed_tick = 0.0
	status_changed.emit("downloading", "Baixando atualização...")
	progress_changed.emit(0, int(_pending_info.get("asset_size", 0)), 0.0, "downloading")
	_http.timeout = DOWNLOAD_TIMEOUT
	_http.download_file = rel_dest
	var err := _http.request(asset_url, PackedStringArray(["User-Agent: " + USER_AGENT, "Accept: application/octet-stream"]))
	if err != OK:
		_state = State.IDLE
		update_failed.emit("Não foi possível iniciar o download (código %d)." % err, fallback)


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var cur_state := _state
	if cur_state == State.CHECKING:
		_state = State.IDLE
		if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
			return
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if not (parsed is Dictionary):
			return
		var rel := parsed as Dictionary
		if bool(rel.get("draft", false)) or bool(rel.get("prerelease", false)):
			return
		var tag := str(rel.get("tag_name", "")).strip_edges()
		var local_v := current_version()
		if not is_newer(tag, local_v):
			return
		var picked := pick_release_assets(rel)
		if picked.is_empty():
			return
		var notes := str(rel.get("body", "")).strip_edges()
		var info := {
			"current_version": local_v,
			"version": tag.lstrip("vV"),
			"tag": tag,
			"title": str(rel.get("name", tag)),
			"notes": notes,
			"asset_name": str(picked["asset_name"]),
			"asset_url": str(picked["asset_url"]),
			"asset_size": int(picked["asset_size"]),
			"checksum_url": str(picked["checksum_url"]),
			"html_url": str(rel.get("html_url", RELEASES_PAGE)),
			"can_write": can_write_dir(install_dir()),
		}
		update_available.emit(info)
		return

	if cur_state == State.DOWNLOADING_CHECKSUMS:
		if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
			_checksums = parse_checksums(body.get_string_from_utf8())
		_begin_asset_download()
		return

	if cur_state == State.DOWNLOADING_ASSET:
		_http.download_file = ""
		var fallback := str(_pending_info.get("html_url", RELEASES_PAGE))
		if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
			_state = State.IDLE
			if _download_path != "" and FileAccess.file_exists(_download_path):
				DirAccess.remove_absolute(_download_path)
			update_failed.emit("Falha no download (HTTP %d). Verifique sua conexão." % response_code, fallback)
			return

		var asset_name := str(_pending_info.get("asset_name", ""))
		var expected_hash := str(_checksums.get(asset_name.to_lower(), ""))
		if expected_hash != "":
			_state = State.VERIFYING
			status_changed.emit("verifying", "Verificando integridade (SHA-256)...")
			progress_changed.emit(1, 1, 0.0, "verifying")
			var actual_hash := file_sha256(_download_path)
			if actual_hash == "" or actual_hash.to_lower() != expected_hash.to_lower():
				_state = State.IDLE
				DirAccess.remove_absolute(_download_path)
				update_failed.emit("Arquivo corrompido (SHA-256 inválido). Tente novamente.", fallback)
				return

		_state = State.APPLYING
		status_changed.emit("applying", "Aplicando atualização...")
		progress_changed.emit(1, 1, 0.0, "applying")
		var target_dir := install_dir()
		var exe_name := OS.get_executable_path().get_file()
		var is_linux := platform_key() == "linux"
		var res: Dictionary
		if asset_name.to_lower().ends_with(".zip"):
			res = apply_zip_update(_download_path, target_dir, exe_name, is_linux)
		else:
			res = apply_single_file_update(_download_path, target_dir, exe_name, is_linux)

		if FileAccess.file_exists(_download_path):
			DirAccess.remove_absolute(_download_path)

		if not bool(res.get("ok", false)):
			_state = State.IDLE
			update_failed.emit(str(res.get("error", "Erro ao aplicar a atualização.")), fallback)
			return

		_state = State.DONE
		var new_exe := str(res.get("exe_path", OS.get_executable_path()))
		update_ready_to_restart.emit(new_exe)
		call_deferred("_relaunch_and_quit", new_exe)


func _relaunch_and_quit(new_exe: String) -> void:
	await get_tree().create_timer(0.6).timeout
	var save := get_node_or_null("/root/SaveGame")
	if save and save.sync != null and save.sync.pending():
		await save.sync.drained
	var pid := OS.create_process(new_exe, PackedStringArray())
	if pid <= 0:
		_state = State.IDLE
		var fallback := str(_pending_info.get("html_url", RELEASES_PAGE))
		update_failed.emit("Atualizado, mas não foi possível reiniciar automaticamente. Reabra o jogo.", fallback)
		return
	get_tree().quit(0)


# ---------------------------------------------------------------- funções puras / testáveis

static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0")).strip_edges()


static func install_dir() -> String:
	return OS.get_executable_path().get_base_dir()


static func platform_key(os_name := "") -> String:
	var n := (os_name if os_name != "" else OS.get_name()).to_lower()
	if n == "windows":
		return "windows"
	if n == "linux" or n.find("bsd") >= 0:
		return "linux"
	return ""


## Converte "v0.1.3-rc1" -> [0, 1, 3].
static func parse_semver(v: String) -> PackedInt32Array:
	var s := v.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)
	var dash := s.find("-")
	if dash >= 0:
		s = s.left(dash)
	var plus := s.find("+")
	if plus >= 0:
		s = s.left(plus)
	var parts := s.split(".")
	var out := PackedInt32Array([0, 0, 0])
	for i in mini(3, parts.size()):
		out[i] = int(parts[i])
	return out


## Verdadeiro se `remote` é estritamente mais nova que `local`.
static func is_newer(remote: String, local: String) -> bool:
	var r := parse_semver(remote)
	var l := parse_semver(local)
	for i in 3:
		if r[i] != l[i]:
			return r[i] > l[i]
	return false


## Escolhe o asset compatível com a plataforma + URL opcional de `checksums.txt`.
static func pick_release_assets(release: Dictionary, plat := "") -> Dictionary:
	var p := plat.to_lower() if plat != "" else platform_key()
	if p == "":
		return {}
	var assets_v: Variant = release.get("assets", [])
	if not (assets_v is Array):
		return {}
	var assets := assets_v as Array

	var checksum_url := ""
	var exact_match: Dictionary = {}
	var zip_match: Dictionary = {}
	var fallback_match: Dictionary = {}
	var preferred_name := "apokelypse2-windows.zip" if p == "windows" else "apokelypse2-linux.zip"

	for a_var: Variant in assets:
		if not (a_var is Dictionary):
			continue
		var a := a_var as Dictionary
		var name_raw := str(a.get("name", ""))
		var name_lo := name_raw.to_lower()
		var url := str(a.get("browser_download_url", ""))
		if url == "":
			continue
		if name_lo == "checksums.txt" or name_lo == "sha256sums.txt":
			checksum_url = url
			continue
		if name_lo == preferred_name:
			exact_match = a
		elif name_lo.ends_with(".zip"):
			if p == "windows" and (name_lo.find("win") >= 0):
				zip_match = a
			elif p == "linux" and (name_lo.find("linux") >= 0 or name_lo.find("x86_64") >= 0):
				zip_match = a
		elif p == "windows" and name_lo.ends_with(".exe") and fallback_match.is_empty():
			fallback_match = a

	var chosen := exact_match if not exact_match.is_empty() else (zip_match if not zip_match.is_empty() else fallback_match)
	if chosen.is_empty():
		return {}
	return {
		"asset_name": str(chosen.get("name", "")),
		"asset_url": str(chosen.get("browser_download_url", "")),
		"asset_size": int(chosen.get("size", 0)),
		"checksum_url": checksum_url,
	}


## Faz parse de linhas "hash  nome_do_arquivo" (saída padrão de sha256sum).
static func parse_checksums(text: String) -> Dictionary:
	var out := {}
	for raw_line: String in text.split("\n"):
		var line := raw_line.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var space := line.find(" ")
		if space < 0:
			space = line.find("\t")
		if space != 64:
			continue
		var h := line.left(64).to_lower()
		var fname := line.substr(64).strip_edges()
		if fname.begins_with("*"):
			fname = fname.substr(1)
		fname = fname.get_file().to_lower()
		if fname != "":
			out[fname] = h
	return out


## Calcula SHA-256 em streaming (blocos de 256 KB) para nunca estourar a RAM.
static func file_sha256(abs_path: String) -> String:
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return ""
	var ctx := HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256) != OK:
		return ""
	while not f.eof_reached():
		var chunk := f.get_buffer(HASH_CHUNK_BYTES)
		if chunk.is_empty():
			break
		ctx.update(chunk)
	f.close()
	return ctx.finish().hex_encode()


## Testa se o jogo tem permissão de escrita na pasta de instalação.
static func can_write_dir(dir_path: String) -> bool:
	if dir_path == "":
		return false
	var probe := dir_path.path_join(".apokelypse_write_test")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.store_8(1)
	f.close()
	DirAccess.remove_absolute(probe)
	return true


## Remove arquivos `.old` deixados pela atualização anterior na pasta do executável e restos em `user://updates`.
static func cleanup_old_files(dir_path: String) -> void:
	if dir_path != "":
		var d := DirAccess.open(dir_path)
		if d != null:
			d.list_dir_begin()
			var entry := d.get_next()
			while entry != "":
				if not d.current_is_dir() and entry.ends_with(".old"):
					DirAccess.remove_absolute(dir_path.path_join(entry))
				entry = d.get_next()
			d.list_dir_end()
	var upd_abs := ProjectSettings.globalize_path(UPDATE_DIR)
	if DirAccess.dir_exists_absolute(upd_abs):
		var ud := DirAccess.open(upd_abs)
		if ud != null:
			ud.list_dir_begin()
			var uentry := ud.get_next()
			while uentry != "":
				if not ud.current_is_dir():
					DirAccess.remove_absolute(upd_abs.path_join(uentry))
				uentry = ud.get_next()
			ud.list_dir_end()


## Aplica atualização a partir de um `.zip` com staging, troca atômica via `.old` e rollback em falha.
static func apply_zip_update(zip_path: String, target_dir: String, expected_exe_name: String, is_linux: bool) -> Dictionary:
	var reader := ZIPReader.new()
	var open_err := reader.open(zip_path)
	if open_err != OK:
		return {"ok": false, "error": "Não foi possível abrir o arquivo ZIP da atualização."}
	var files := reader.get_files()
	if files.is_empty():
		reader.close()
		return {"ok": false, "error": "O arquivo ZIP da atualização está vazio."}

	# Detecta se todos os arquivos compartilham uma única pasta raiz dentro do zip (ex.: "Apokelypse2/...")
	var strip_prefix := _common_root_prefix(files)
	var staging := target_dir.path_join(".update_staging")
	_remove_tree(staging)
	if DirAccess.make_dir_recursive_absolute(staging) != OK:
		reader.close()
		return {"ok": false, "error": "Falha ao criar pasta temporária de atualização."}

	var extracted_rel: Array[String] = []
	for raw_entry: String in files:
		if raw_entry.ends_with("/"):
			continue
		var rel := raw_entry.substr(strip_prefix.length()) if strip_prefix != "" else raw_entry
		rel = rel.simplify_path()
		if rel == "" or rel.begins_with("/") or rel.begins_with("..") or rel.find("/../") >= 0:
			reader.close()
			_remove_tree(staging)
			return {"ok": false, "error": "Caminho inválido dentro do pacote de atualização."}
		var data := reader.read_file(raw_entry)
		var out_path := staging.path_join(rel)
		DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
		var wf := FileAccess.open(out_path, FileAccess.WRITE)
		if wf == null:
			reader.close()
			_remove_tree(staging)
			return {"ok": false, "error": "Falha ao extrair arquivo: %s" % rel}
		wf.store_buffer(data)
		wf.close()
		extracted_rel.append(rel)
	reader.close()

	# Valida que o executável alvo existe dentro do pacote extraído
	var found_exe := ""
	for rel: String in extracted_rel:
		if rel.get_file().to_lower() == expected_exe_name.to_lower():
			found_exe = rel
			break
	if found_exe == "":
		_remove_tree(staging)
		return {"ok": false, "error": "Pacote inválido: executável '%s' não encontrado." % expected_exe_name}

	# Troca atômica com log de rollback
	var moved_new: Array[String] = []
	var backed_up: Array[Array] = [] # pares [orig_path, old_path]
	for rel: String in extracted_rel:
		var src := staging.path_join(rel)
		var dst := target_dir.path_join(rel)
		DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
		if FileAccess.file_exists(dst):
			var old_path := dst + ".old"
			if FileAccess.file_exists(old_path):
				DirAccess.remove_absolute(old_path)
			if DirAccess.rename_absolute(dst, old_path) != OK:
				_rollback(moved_new, backed_up)
				_remove_tree(staging)
				return {"ok": false, "error": "Não foi possível substituir '%s' (arquivo bloqueado)." % rel}
			backed_up.append([dst, old_path])
		if DirAccess.rename_absolute(src, dst) != OK:
			_rollback(moved_new, backed_up)
			_remove_tree(staging)
			return {"ok": false, "error": "Falha ao mover arquivo atualizado '%s'." % rel}
		moved_new.append(dst)

	var new_exe_path := target_dir.path_join(found_exe)
	if is_linux:
		OS.execute("chmod", PackedStringArray(["+x", new_exe_path]))
		for rel: String in extracted_rel:
			if rel.ends_with(".sh"):
				OS.execute("chmod", PackedStringArray(["+x", target_dir.path_join(rel)]))

	_remove_tree(staging)
	return {"ok": true, "exe_path": new_exe_path}


## Fallback para atualização de arquivo único (ex.: `.exe` avulso no Windows).
static func apply_single_file_update(src_file: String, target_dir: String, expected_exe_name: String, is_linux: bool) -> Dictionary:
	var dst := target_dir.path_join(expected_exe_name)
	var old_path := dst + ".old"
	var had_old := false
	if FileAccess.file_exists(dst):
		if FileAccess.file_exists(old_path):
			DirAccess.remove_absolute(old_path)
		if DirAccess.rename_absolute(dst, old_path) != OK:
			return {"ok": false, "error": "Não foi possível renomear o executável atual."}
		had_old = true
	var copy_err := DirAccess.copy_absolute(src_file, dst)
	if copy_err != OK:
		if had_old:
			DirAccess.rename_absolute(old_path, dst)
		return {"ok": false, "error": "Falha ao gravar o novo executável."}
	if is_linux:
		OS.execute("chmod", PackedStringArray(["+x", dst]))
	return {"ok": true, "exe_path": dst}


static func _common_root_prefix(files: PackedStringArray) -> String:
	var first_dir := ""
	for f: String in files:
		if f.ends_with("/"):
			continue
		var slash := f.find("/")
		if slash <= 0:
			return ""
		var d := f.left(slash + 1)
		if first_dir == "":
			first_dir = d
		elif first_dir != d:
			return ""
	return first_dir


static func _rollback(moved_new: Array[String], backed_up: Array[Array]) -> void:
	for p: String in moved_new:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	for i in range(backed_up.size() - 1, -1, -1):
		var pair := backed_up[i]
		DirAccess.rename_absolute(str(pair[1]), str(pair[0]))


static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var entry := d.get_next()
	while entry != "":
		if entry != "." and entry != "..":
			var full := path.path_join(entry)
			if d.current_is_dir():
				_remove_tree(full)
			else:
				DirAccess.remove_absolute(full)
		entry = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)
