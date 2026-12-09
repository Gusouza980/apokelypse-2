extends SceneTree

## Capturas das melhorias do Treinador (plano 2026-12-08-melhorias-treinador, T2), empilhadas numa imagem (cada quadro
## 1280×720): a aba Treinador da Tenda rolada até as fichas novas; a máquina do gacha com a Mão experiente no nível 5
## (os "SAI %" deslocados); a run com um brilhante fora da tela (seta na borda) sem e com o Olho de águia. Precisa de janela.
## Uso: godot --path . -s res://tools/capture_trainer_t2.gd -- --out=docs/treinador-capturas-2.png

var _out := "res://docs/treinador-capturas-2.png"
var _shots: Array[Image] = []
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7] as Array[int]
	cfg.tickets = 12


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


## Espera o pulso da seta chegar perto do máximo (alpha 0,6 + 0,4·sin), para a captura mostrar a seta inteira.
func _bright(arrows: Node) -> void:
	for k in 60:
		if float(arrows.get("_alpha")) > 0.92:
			return
		await process_frame


func _shot() -> void:
	# O aviso de conquista (Journal) não entra na captura.
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	img.convert(Image.FORMAT_RGBA8)
	_shots.append(img)


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	data["coins"] = 9400
	data["tupg"] = {"coins": 2, "magnet": 1, "shiny": 1, "luck": 2, "gachaball": 5, "eye": 2}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(4)
	# 1. Tenda, aba Treinador, com o foco na última ficha (Olho de águia): a aba rola até as fichas novas.
	title.call("open_upgrades")
	await _frames(4)
	var ui: Node = title.get("_upgrades")
	ui.call("show_kind", "trainer")
	await _frames(4)
	var cards: Array = (ui.get("_cards") as Dictionary)["trainer"]
	((cards[cards.size() - 1] as Control).get_meta("button") as Button).grab_focus()
	await _frames(30)
	await _shot()
	# 2. Máquina do gacha com a Mão experiente no nível 5.
	title.call("back_to_title")
	await _frames(4)
	title.call("open_gacha")
	await _frames(20)
	await _shot()
	title.queue_free()
	await _frames(3)
	# 3 e 4. Run com um brilhante fora da tela, sem e com o Olho de águia.
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 10:
		await physics_frame
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var sw := load("res://scripts/shiny_wild.gd") as GDScript
	var def: Dictionary = sw.call("def_of", null, 16, -1)
	sw.call("spawn", scene.get_node("FaseFacil"), def, player.global_position + Vector2(1100, 40), 1.0, 1.0, 0.0)
	var up: Node = root.get_node("Upgrades")
	var arrows := scene.get_node("HUD").call("piece", "ShinyArrows") as Control
	up.set("run_eye", 0)
	await _frames(40)
	await _bright(arrows)
	await _shot()
	up.set("run_eye", 2)
	await _frames(20)
	await _bright(arrows)
	await _shot()
	var sheet := Image.create(1280, 720 * _shots.size(), false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 1280, 720), Vector2i(0, 720 * i))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CAPTURA %s" % path)
	_done = true
	quit()
