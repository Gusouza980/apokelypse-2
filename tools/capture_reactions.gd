extends SceneTree

## Capturas das reações com companheiros e do golpe combinado (plano 2026-12-14-reacoes-implementacao), em jogo:
## a clareira, o jogador, dois companheiros e inimigos parados. Precisa de janela (sem --headless).
## Uso:
##   godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tools/capture_reactions.gd [-- --out=pasta --only=a,b]
## Salva em docs/reacoes/ (ou --out):
##   NN-<id>.png          tira de 5 quadros de cada reação (recorte em volta do ponto, sem ampliar)
##   extra-<nome>.png     Condução (saltos), pulso do Curto-circuito, contágio da Praga, Execução e cura da Colheita
##   combo-<forma>-<tipo>.png  6 quadros da tela inteira (1 px de arte = 1 px na imagem) do golpe combinado com as duas camadas
##   tipos.png            o motivo de cada um dos 18 tipos (camada do companheiro), em grade 6 × 3
## --only filtra pelos nomes (reacoes, extras, combos, tipos, ou o id de uma reação / forma).
## As reações são chamadas direto no desenho (Reactions.fx): os inimigos não levam dano e ficam para a tira toda.

const STRIP: Array[int] = [3, 8, 14, 21, 30]
const COMBO_AT: Array[int] = [5, 13, 22, 32, 46, 60]
const CROP := Vector2i(340, 300)

var _out := "res://docs/reacoes"
var _only: PackedStringArray = []
var _scene: Node
var _player: Node2D
var _horde: Node
var _fx: Node
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7).split(",")
	var numbers: Variant = load("res://scripts/damage_numbers.gd")
	numbers.enabled = false
	root.get_node("Rng").set("fixed_seed", 1)
	seed(1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _want(names: Array) -> bool:
	if _only.is_empty():
		return true
	for n: String in names:
		if _only.has(n):
			return true
	return false


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _screen(world: Vector2) -> Vector2i:
	return Vector2i(_player.get_viewport().get_canvas_transform() * world)


func _crop(image: Image, center: Vector2i, size: Vector2i) -> Image:
	var rect := Rect2i(center - size / 2, size).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(image, rect, rect.position - (center - size / 2))
	return out


func _save(image: Image, name_: String) -> void:
	var dir := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	DirAccess.make_dir_recursive_absolute(dir)
	image.save_png("%s/%s.png" % [dir, name_])
	print("salvo: %s/%s.png" % [dir, name_])


## Tira: chama `fire` e junta os recortes dos quadros de `at_frames` lado a lado.
func _strip(name_: String, center: Vector2, fire: Callable, at_frames: Array[int] = STRIP, size: Vector2i = CROP) -> void:
	await _frames(50) # o que veio antes acaba
	var sheet := Image.create(size.x * at_frames.size(), size.y, false, Image.FORMAT_RGBA8)
	fire.call()
	var frame := 0
	for k in at_frames.size():
		await _frames(at_frames[k] - frame)
		frame = at_frames[k]
		var img := await _shot()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(_crop(img, _screen(center), size), Rect2i(Vector2i.ZERO, size), Vector2i(size.x * k, 0))
	_save(sheet, name_)


func _spawn_group(center: Vector2, n: int, radius: float) -> Array[int]:
	var out: Array[int] = []
	for k in n:
		var a := TAU * float(k) / float(n) + 0.4
		var d := radius * (0.35 + 0.65 * float((k * 5) % 7) / 6.0) if k > 0 else 0.0
		var i: int = _horde.call("spawn", k % 6, center + Vector2(cos(a), sin(a)) * d, 1000.0, 0.0, 0.0)
		out.append(_horde.get("handle")[i])
	return out


func _run() -> void:
	await _frames(5)
	var combat: Node = root.get_node("Combat")
	var world := get_first_node_in_group("world")
	var node := world.get_node_or_null("FaseFacil")
	if node:
		node.queue_free()
	get_first_node_in_group("run").set("state", "stress")
	_player = get_first_node_in_group("player")
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	var team: Node = load("res://scripts/ally_team.gd").call("of", self)
	var ivs: PackedInt32Array = load("res://scripts/ivs.gd").call("neutral")
	team.call("adopt", 7, ivs, 1)
	team.call("adopt", 1, ivs, 1)
	await _frames(3)
	for a: Node in team.get("allies"):
		(a.get("bag").get("moves") as Array).clear()
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	var sys: Node = combat.get("reactions")
	_fx = sys.get("fx")
	_horde = world.get_node("Horda")
	await _frames(40)
	var data: Dictionary = load("res://scripts/reactions.gd").call("data")
	var list: Array = data["reactions"]
	var p := _player.global_position + Vector2(-200, 110)
	var group := _spawn_group(p, 9, 100.0)
	await _frames(20)

	if _want(["reacoes"] + list.map(func(r: Dictionary) -> String: return str(r["id"]))):
		for id in list.size():
			var r: Dictionary = list[id]
			if not _want(["reacoes", str(r["id"])]):
				continue
			await _strip("%02d-%s" % [id, r["id"]], p, func() -> void: _fx.call("reaction", id, p, float(r["radius"])))

	if _want(["extras"]):
		await _strip("extra-conducao-saltos", p, func() -> void:
			_fx.call("reaction", 0, p, 130.0)
			var from := p
			for k in 5:
				var to: Vector2 = combat.call("pos", group[k + 1])
				_fx.call("chain", from, to)
				from = to)
		await _strip("extra-curto-pulso", p, func() -> void: _fx.call("pulse", 6, p, 80.0))
		await _strip("extra-praga-contagio", p, func() -> void: _fx.call("plague", p, 100.0))
		await _strip("extra-execucao-golpe", p, func() -> void:
			_fx.call("reaction", 14, p, 70.0)
			for k in 3:
				_fx.call("execute", combat.call("pos", group[k + 2])))
		await _strip("extra-colheita-cura", _player.global_position, func() -> void: _fx.call("heal", _player.global_position))

	if _want(["tipos"]):
		var cell := Vector2i(400, 400)
		var sheet := Image.create(cell.x * 6, cell.y * 3, false, Image.FORMAT_RGBA8)
		for t in 18:
			await _frames(45)
			_fx.call("combo_layer", 1, t, 2, p, 0.0, 215.0)
			await _frames(19)
			var img := await _shot()
			img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(_crop(img, _screen(p), cell), Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * (t % 6), cell.y * floori(t / 6.0)))
		_save(sheet, "tipos")

	# Golpe combinado: inimigos em volta do jogador; forma, tipo do jogador e dos dois companheiros.
	var types: Array = load("res://scripts/mastery.gd").get("TYPES")
	var shapes: Array = data["combo"]["shapes"]
	var cases := [[0, "water", "electric", "grass", 0.0], [0, "psychic", "fire", "dark", 0.0],
		[1, "ice", "fire", "ghost", 0.0], [1, "grass", "poison", "rock", 0.0],
		[2, "fire", "rock", "fairy", 0.0], [2, "ghost", "water", "fighting", 0.0],
		[3, "electric", "dragon", "steel", -0.35], [3, "dragon", "ice", "bug", 2.6]]
	var any := false
	for c: Array in cases:
		any = any or _want(["combos", str(shapes[c[0]]["id"])])
	if any:
		var at := _player.global_position
		for k in 44:
			var a := TAU * float(k) / 44.0 * 3.0 + 0.2
			var d := 90.0 + 330.0 * float((k * 7) % 11) / 10.0
			_horde.call("spawn", k % 6, at + Vector2(cos(a), sin(a) * 0.8) * d, 1000.0, 0.0, 0.0)
		await _frames(20)
		var combo: Dictionary = data["combo"]
		for c: Array in cases:
			var shape: Dictionary = shapes[c[0]]
			if not _want(["combos", str(shape["id"])]):
				continue
			await _frames(70)
			var ids := PackedInt32Array([types.find(c[1]), types.find(c[2]), types.find(c[3])])
			var aim: float = c[4]
			var size := float(shape["size"])
			var view := root.get_texture().get_size()
			var half := Vector2i(view) / 2
			var sheet := Image.create(half.x * 3, half.y * 2, false, Image.FORMAT_RGBA8)
			_fx.call("combo", c[0], at, aim, size, ids)
			var l1 := int(round((float(combo["delay"]) + float(combo["layer_gap"])) * 60.0))
			var l2 := int(round((float(combo["delay"]) + float(combo["layer_gap"]) * 2.0) * 60.0))
			var next := 0
			for f in range(1, COMBO_AT[COMBO_AT.size() - 1] + 1):
				await process_frame
				if f == l1:
					_fx.call("combo_layer", 1, ids[1], c[0], at, aim, size)
				if f == l2:
					_fx.call("combo_layer", 2, ids[2], c[0], at, aim, size)
				if next < COMBO_AT.size() and f == COMBO_AT[next]:
					var img := await _shot()
					img.convert(Image.FORMAT_RGBA8)
					img.resize(half.x, half.y, Image.INTERPOLATE_NEAREST)
					sheet.blit_rect(img, Rect2i(Vector2i.ZERO, half), Vector2i(half.x * (next % 3), half.y * floori(next / 3.0)))
					next += 1
			_save(sheet, "combo-%s-%s" % [shape["id"], c[1]])

	quit(0)
	_done = true
