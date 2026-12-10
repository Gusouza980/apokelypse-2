extends SceneTree

## Verificação automatizada offline/headless do sistema de Atualização Automática (plano 2026-12-10-auto-updater).
## Uso: godot --headless --path /home/gustavo/godot-projects/apokelypse-2 --script res://tools/check_auto_updater.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: " + msg)
		print("  [FAIL] " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== check_auto_updater: iniciando ===")
	var upd_cls := load("res://scripts/auto_updater.gd") as Script
	_assert(upd_cls != null, "auto_updater.gd precisa compilar")

	# 1. Versão no project.godot e SemVer
	var cur_v: String = upd_cls.call("current_version")
	_assert(cur_v != "" and cur_v != "0.0.0", "project.godot precisa definir application/config/version (veio '%s')" % cur_v)
	_assert(bool(upd_cls.call("is_newer", "v0.1.3", "0.1.2")), "v0.1.3 > 0.1.2")
	_assert(bool(upd_cls.call("is_newer", "0.2.0", "v0.1.9")), "0.2.0 > v0.1.9")
	_assert(bool(upd_cls.call("is_newer", "v1.0.0", "0.9.9")), "v1.0.0 > 0.9.9")
	_assert(not bool(upd_cls.call("is_newer", "v0.1.2", "0.1.2")), "v0.1.2 == 0.1.2 não é mais nova")
	_assert(not bool(upd_cls.call("is_newer", "0.1.1", "0.1.2")), "0.1.1 < 0.1.2 não é mais nova")
	_assert(bool(upd_cls.call("is_newer", "v0.1.3-beta1", "0.1.2")), "v0.1.3-beta1 > 0.1.2")

	# 2. Seleção de assets para Windows e Linux + checksums.txt
	var fake_rel := {
		"tag_name": "v0.1.3",
		"assets": [
			{"name": "Apokelypse2-Windows.zip", "browser_download_url": "https://example.com/win.zip", "size": 360000000},
			{"name": "Apokelypse2-Linux.zip", "browser_download_url": "https://example.com/lin.zip", "size": 330000000},
			{"name": "checksums.txt", "browser_download_url": "https://example.com/checksums.txt", "size": 190},
		],
	}
	var win_pick: Dictionary = upd_cls.call("pick_release_assets", fake_rel, "windows")
	var lin_pick: Dictionary = upd_cls.call("pick_release_assets", fake_rel, "linux")
	_assert(str(win_pick.get("asset_name", "")) == "Apokelypse2-Windows.zip", "Windows deve escolher Apokelypse2-Windows.zip")
	_assert(str(win_pick.get("checksum_url", "")) == "https://example.com/checksums.txt", "Windows deve detectar checksums.txt")
	_assert(str(lin_pick.get("asset_name", "")) == "Apokelypse2-Linux.zip", "Linux deve escolher Apokelypse2-Linux.zip")

	# Fallback .exe avulso no Windows
	var exe_only_rel := {
		"assets": [{"name": "Apokelypse2.exe", "browser_download_url": "https://example.com/Apokelypse2.exe", "size": 364000000}],
	}
	var win_fb: Dictionary = upd_cls.call("pick_release_assets", exe_only_rel, "windows")
	_assert(str(win_fb.get("asset_name", "")) == "Apokelypse2.exe", "Fallback Windows deve aceitar .exe avulso")

	# 3. Parse de checksums.txt + SHA-256 em streaming + apply_zip_update + cleanup_old_files em /tmp
	var tmp_root := "/tmp/apokelypse2_updater_check"
	upd_cls.call("_remove_tree", tmp_root)
	var install_d := tmp_root + "/install"
	DirAccess.make_dir_recursive_absolute(install_d)
	_assert(bool(upd_cls.call("can_write_dir", install_d)), "can_write_dir deve ser true em /tmp")

	# Cria arquivos antigos simulando v0.1.2
	var old_exe := install_d + "/Apokelypse2.x86_64"
	var old_pck := install_d + "/Apokelypse2.pck"
	var wf1 := FileAccess.open(old_exe, FileAccess.WRITE)
	wf1.store_string("OLD_EXE_V012")
	wf1.close()
	var wf2 := FileAccess.open(old_pck, FileAccess.WRITE)
	wf2.store_string("OLD_PCK_V012")
	wf2.close()

	# Cria ZIP novo simulando v0.1.3 com pasta raiz wrapper para testar strip_prefix
	var zip_path := tmp_root + "/Apokelypse2-Linux.zip"
	var packer := ZIPPacker.new()
	_assert(packer.open(zip_path) == OK, "ZIPPacker deve criar zip de teste")
	packer.start_file("Apokelypse2/Apokelypse2.x86_64")
	packer.write_file("NEW_EXE_V013".to_utf8_buffer())
	packer.close_file()
	packer.start_file("Apokelypse2/Apokelypse2.pck")
	packer.write_file("NEW_PCK_V013".to_utf8_buffer())
	packer.close_file()
	packer.close()

	var sha: String = upd_cls.call("file_sha256", zip_path)
	_assert(sha.length() == 64, "file_sha256 deve retornar 64 hex chars (veio %d)" % sha.length())
	var parsed_csum: Dictionary = upd_cls.call("parse_checksums", "%s  Apokelypse2-Linux.zip\n" % sha)
	_assert(str(parsed_csum.get("apokelypse2-linux.zip", "")) == sha, "parse_checksums deve casar o hash do arquivo")

	var res: Dictionary = upd_cls.call("apply_zip_update", zip_path, install_d, "Apokelypse2.x86_64", true)
	_assert(bool(res.get("ok", false)), "apply_zip_update deve suceder: %s" % str(res.get("error", "")))
	_assert(FileAccess.get_file_as_string(old_exe) == "NEW_EXE_V013", "Executável deve ter sido atualizado para NEW_EXE_V013")
	_assert(FileAccess.get_file_as_string(old_pck) == "NEW_PCK_V013", "PCK deve ter sido atualizado para NEW_PCK_V013")
	_assert(FileAccess.file_exists(old_exe + ".old"), "Backup .old do executável deve existir logo após troca")

	# Cleanup remove .old na próxima abertura
	upd_cls.call("cleanup_old_files", install_d)
	_assert(not FileAccess.file_exists(old_exe + ".old"), "cleanup_old_files deve remover .old")
	_assert(FileAccess.get_file_as_string(old_exe) == "NEW_EXE_V013", "cleanup_old_files deve manter o executável novo")

	# Teste de ZIP inválido (sem o executável esperado) não corrompe instalação
	var bad_zip := tmp_root + "/bad.zip"
	var bp := ZIPPacker.new()
	bp.open(bad_zip)
	bp.start_file("readme.txt")
	bp.write_file("nada".to_utf8_buffer())
	bp.close_file()
	bp.close()
	var bad_res: Dictionary = upd_cls.call("apply_zip_update", bad_zip, install_d, "Apokelypse2.x86_64", true)
	_assert(not bool(bad_res.get("ok", true)), "ZIP sem executável deve falhar com segurança")
	_assert(FileAccess.get_file_as_string(old_exe) == "NEW_EXE_V013", "ZIP inválido não pode alterar executável existente")

	upd_cls.call("_remove_tree", tmp_root)

	# 4. Modal de UI + estados
	var modal_script := load("res://scripts/update_modal_ui.gd") as Script
	_assert(modal_script != null, "update_modal_ui.gd precisa compilar")
	var modal: Control = modal_script.new()
	root.add_child(modal)
	await process_frame
	_assert(not modal.visible and str(modal.call("current_state")) == "hidden", "Modal deve iniciar oculto")
	modal.call("show_available", {
		"current_version": "0.1.2",
		"version": "0.1.3",
		"tag": "v0.1.3",
		"notes": "- Movimento fluido das árvores\n- Animação de ataque dos inimigos selvagens",
		"asset_size": 364000000,
		"html_url": "https://github.com/Gusouza980/apokelypse-2/releases/latest",
		"can_write": true,
	})
	_assert(modal.visible and str(modal.call("current_state")) == "available", "show_available deve exibir estado 'available'")
	modal.call("set_progress", 150000000, 364000000, 8500000.0, "downloading")
	_assert(str(modal.call("current_state")) == "progress", "set_progress deve entrar no estado 'progress'")
	_assert(bool(modal.call("handle_cancel")) and modal.visible, "Esc durante download não deve fechar o modal à força")
	modal.call("show_error", "Erro de rede simulado.", "https://github.com/Gusouza980/apokelypse-2/releases/latest", true)
	_assert(str(modal.call("current_state")) == "error", "show_error deve entrar no estado 'error'")
	modal.call("show_restarting")
	_assert(str(modal.call("current_state")) == "restarting", "show_restarting deve entrar no estado 'restarting'")
	modal.call("close_modal")
	_assert(not modal.visible and str(modal.call("current_state")) == "hidden", "close_modal deve ocultar o modal")
	modal.queue_free()

	# 5. Integração com TitleScreen
	var title_scene := load("res://scenes/title.tscn") as PackedScene
	if title_scene:
		var title := title_scene.instantiate()
		root.add_child(title)
		await process_frame
		_assert(title.get("_updater") != null and title.get("_update_modal") != null, "TitleScreen deve instanciar AutoUpdater e UpdateModalUi")
		title.queue_free()
		await process_frame

	if _failures == 0:
		print("check_auto_updater_OK")
		quit(0)
	else:
		print("=== check_auto_updater: FAILED (%d erros) ===" % _failures)
		quit(1)
