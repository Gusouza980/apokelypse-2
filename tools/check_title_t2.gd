extends SceneTree

var _scene: Node
var _step: int = 0

func _initialize() -> void:
	var cfg: Node = load("res://scripts/run_config.gd").new()
	_check_config(cfg)
	cfg.free()
	var packed: PackedScene = load("res://scenes/title.tscn")
	_scene = packed.instantiate()
	root.add_child(_scene)

func _check_config(cfg: Node) -> void:
	cfg.mode = "easy"
	if not is_equal_approx(cfg.atk_mul(), 1.15):
		push_error("atk facil")
		quit(1)
		return
	cfg.mode = "hard"
	if not is_equal_approx(cfg.boss_hp_mul(), Difficulty.of("hard").boss_hp) or cfg.boss_hp_mul() <= 1.0: # data/difficulty.json
		push_error("chefe dificil")
		quit(1)
		return
	cfg.mode = "normal"
	if cfg.finale_hp() != 81900: # 35 × 900 × vida de chefe do Normal (2,6)
		push_error("hp normal %s" % cfg.finale_hp())
		quit(1)
		return

func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		# Acampamento (plano acampamento-inicio): os modos ficam no painel da aba Jogar, e a
		# Pokédex abre por cima; voltar fecha a Pokédex sem entrar na run.
		_scene.select_tab("journal")
		_scene.open_modes()
		if str(_scene.current_tab()) != "play" or not _scene.get_node("UI/Menu").find_child("Painel_play", true, false).visible:
			push_error("modo nao abriu")
			quit(1)
			return true
		_scene.open_dex()
		if not _scene._dex.visible or _scene.get_node("UI/Menu").visible:
			push_error("pokedex nao abriu")
			quit(1)
			return true
		_scene.back_to_title()
		if _scene._dex.visible or not _scene.get_node("UI/Menu").visible or current_scene != null and str(current_scene.name) == "SliceClearing":
			push_error("voltar entrou na run")
			quit(1)
			return true
		_scene.open_modes()
		_scene._picked = "easy"
		_scene.confirm_mode()
		return false
	if _step < 4:
		return false
	var current := current_scene
	if current == null or str(current.name) != "SliceClearing":
		push_error("continuar nao entrou na run %s" % str(current))
		quit(1)
		return true
	print("T2_OK")
	quit()
	return true
