extends SceneTree

## Capturas dos VFX de fogo (docs/plans/2026-11-29-vfx-fogo.md). Precisa de janela (sem --headless).
## Uso:
##   godot --path . --fixed-fps 60 -s res://tools/capture_fire_vfx.gd -- --out=/pasta [--evolved=1] [--foes=12]
## Salva quadros inteiros (full_NN.png) e recortes 2× em volta do Charmander (zoom_NN.png).
## --moves=a,b escolhe os golpes além da Brasa; --walk=1 faz o Charmander andar.
## --dist=N põe os inimigos a N px à direita (a Brasa voa e cresce até eles).
## Usa a clareira com a horda em lote, sem a fase fácil, e o jogador com os três golpes.
## --dex=N joga com outro Pokémon; --frames=a,b,c escolhe os quadros salvos (golpes Elétricos,
## plano golpes-eletrico-normal, T2).
## --status=1: sem golpes; 5 inimigos parados em fila, cada um com um estado (Encharcado 6, Paralisia
## 5, Drenado 3, veneno 3, confusão 3), para ver os indicadores (plano estados-de-tipo, T2).
## --area=F: fator de área do jogador (`radius_mul`), para ver o desenho crescer com o alcance (plano
## fator-de-area, T2).
## --dir=G: o leque de inimigos fica na direção G graus, para ver golpes mirando para os lados, cima
## e baixo (plano colisao-e-origem-dos-golpes, T2).
## --style=classic|hd2d: estilo visual da captura (sem gravar o ajuste de quem joga; plano fogo-pixel-art).

var FRAMES: Array[int] = [30, 45, 52, 60, 75, 90, 104, 120]

var _scene: Node
var _player: Node2D
var _out := "user://"
var _evolved := false
var _foes := 6
var _dist := 240.0
var _moves: Array[String] = ["flamethrower", "fire-spin"]
var _walk := false
var _frame := 0
var _status := false
var _grit := 0 ## --grit=N: Revancha fixa (golpes Normais, T3), para a veia e a poeira vermelha
var _area := 0.0
var _dir := 0.0 ## --dir=graus: direção do leque de inimigos (0 = direita, 90 = baixo)


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--evolved="):
			_evolved = arg.substr(10) == "1"
		elif arg.begins_with("--foes="):
			_foes = int(arg.substr(7))
		elif arg.begins_with("--moves="):
			_moves.assign(arg.substr(8).split(","))
		elif arg.begins_with("--walk="):
			_walk = arg.substr(7) == "1"
		elif arg.begins_with("--dist="):
			_dist = float(arg.substr(7))
		elif arg.begins_with("--dex="):
			root.get_node("RunConfig").set("dex", int(arg.substr(6)))
		elif arg.begins_with("--status="):
			_status = arg.substr(9) == "1"
		elif arg.begins_with("--dir="):
			_dir = deg_to_rad(float(arg.substr(6)))
		elif arg.begins_with("--area="):
			_area = float(arg.substr(7))
		elif arg.begins_with("--style="):
			var settings := root.get_node_or_null("GameSettings")
			if settings != null:
				settings.set("path", "user://capture_settings.cfg")
				settings.call("set_visual_style", arg.substr(8))
		elif arg.begins_with("--grit="):
			_grit = int(arg.substr(7))
		elif arg.begins_with("--frames="):
			FRAMES.clear()
			for f in arg.substr(9).split(","):
				FRAMES.append(int(f))
	# Sem números de dano: a captura é do fogo.
	var numbers: Variant = load("res://scripts/damage_numbers.gd")
	numbers.enabled = false
	var rng: Node = root.get_node("Rng")
	rng.set("fixed_seed", 1)
	seed(1)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	for name_ in ["FaseFacil"]:
		var node := _scene.get_node_or_null(name_)
		if node:
			node.queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)


func _process(_delta: float) -> bool:
	_frame += 1
	if _area > 0.0:
		_player.set("radius_mul", _area)
	if _walk and _frame == 3:
		# Segura S: anda para baixo, para os golpes que dependem de movimento (Roda de Fogo).
		var key := InputEventKey.new()
		key.physical_keycode = KEY_S
		key.pressed = true
		Input.parse_input_event(key)
	if _frame == 2:
		_arm()
	if _grit > 0:
		_player.set("grit", _grit)
		_player.set("grit_t", 4.0)
	if FRAMES.has(_frame):
		_save(FRAMES.find(_frame))
	return _frame > FRAMES[FRAMES.size() - 1]


func _arm() -> void:
	var bag: Node = _player.get_node("MoveBag")
	if _status:
		_arm_status(bag)
		return
	# A bolsa aceita só dois golpes de dano; para a captura, os outros entram direto.
	var defs: Dictionary = bag.get("_defs")
	for id in _moves:
		var move: Dictionary = (defs[id] as Dictionary).duplicate(true)
		move["lvl"] = 1
		move["evolved"] = false
		(bag.get("moves") as Array).append(move)
	if _evolved:
		for id in ["ember"] + _moves:
			bag.call("evolve", id)
	var horde: Node = _scene.get_node("Horda")
	var at := _player.global_position
	for i in _foes:
		var ang := _dir - 0.25 + 0.5 * float(i) / float(maxi(1, _foes - 1))
		var dist := _dist + 24.0 * float(i % 3)
		horde.call("spawn", i % 6, at + Vector2.from_angle(ang) * dist)


func _arm_status(bag: Node) -> void:
	(bag.get("moves") as Array).clear()
	var horde: Node = _scene.get_node("Horda")
	var combat: Node = root.get_node("Combat")
	var at := _player.global_position
	for k in 5:
		var h := int(horde.call("spawn", k % 6, at + Vector2(-110.0 + 55.0 * float(k), 70.0)))
		# Parados sem travar (a trava tem estática própria, que cobriria os indicadores).
		var sp: PackedFloat64Array = horde.get("speed")
		sp[int(horde.call("index_of", h))] = 0.0
		horde.set("speed", sp)
		match k:
			0:
				combat.call("soak", h, 6)
			1:
				combat.call("para", h, 5)
			2:
				combat.call("leech", h, 3)
			3:
				combat.call("poison", h, 3)
			4:
				combat.call("confuse", h, 3, 0.0)


func _save(index: int) -> void:
	var image := root.get_texture().get_image()
	image.save_png("%s/full_%02d.png" % [_out, index])
	var size := image.get_size()
	var center := Vector2i(_player.get_global_transform_with_canvas().origin)
	var crop := Rect2i(center.x - 150, center.y - 130, 400, 260)
	crop = crop.intersection(Rect2i(Vector2i.ZERO, size))
	var zoom := image.get_region(crop)
	zoom.resize(crop.size.x * 3, crop.size.y * 3, Image.INTERPOLATE_NEAREST)
	zoom.save_png("%s/zoom_%02d.png" % [_out, index])
