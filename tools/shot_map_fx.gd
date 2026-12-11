extends SceneTree

## Capturas das mecânicas do chão (plano docs/plans/2026-12-11-mapas-interativos.md), em janela (não headless):
##   godot --path . --fixed-fps 60 --script res://tools/shot_map_fx.gd
## Para cada caso: abre a clareira do local, para o diretor da run, põe o jogador no trecho e alguns selvagens em volta
## (os do trecho ficam parados nele), espera o indicador aparecer e salva docs/map-mechanics/<nome>.png (quadro inteiro) e
## <nome>-zoom.png (recorte ×3 em volta do jogador, sem filtro). `-- --only=<trecho>` roda só os casos cujo nome contém o
## trecho (ex.: --only=fuchsia).

## [nome, local, tipo do chão, dex do jogador, tiques até a foto]
const CASES: Array = [
	["fuchsia-musgo-lento", "fuchsia_gym", "moss", 4, 50],
	["fuchsia-pantano", "fuchsia_gym", "toxic_swamp", 4, 50],
	["agua-lento", "", "water", 4, 30],
	["cerulean-piscina-nado", "cerulean_gym", "pool", 7, 30],
	["cinnabar-lava", "cinnabar_gym", "lava", 7, 30],
	["celadon-azaleia", "celadon_gym", "azalea", 4, 30],
	["cerulean-cave-correnteza", "cerulean_cave", "river", 4, 30],
]
const OUT := "res://docs/map-mechanics/"

var _scene: Node
var _player: Node2D
var _horde
var _case := 0
var _step := 0
var _wait := 0
var _spot := Vector2.INF
var _cases: Array = CASES


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			var only := arg.substr(7)
			var keep: Array = []
			for c: Array in CASES:
				if str(c[0]).contains(only):
					keep.append(c)
			_cases = keep
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))


func _process(_delta: float) -> bool:
	_wait += 1
	match _step:
		0:
			if _case == 0:
				root.get_node("SaveGame").call("use_memory_defaults")
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", _cases[_case][1])
			cfg.set("mode", "normal")
			cfg.set("threat", 1.0)
			cfg.set("dex", int(_cases[_case][3]))
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 6:
				return false
			(_scene.get_node("RunDirector") as Node).process_mode = Node.PROCESS_MODE_DISABLED
			_horde = _scene.get_node("Horda")
			_horde.call("clear")
			_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", 1.0, SiteTheme.current()))
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", false)
			_player.set("hovers", false)
			var code := MapFx.code_of(_cases[_case][2])
			_spot = MapFx.find_code(code, Vector2(260, 120)) if _cases[_case][2] != "moss" else _densest(code)
			if _spot == Vector2.INF:
				push_error("sem trecho %s" % _cases[_case][2])
				_step = 3
				return false
			_player.global_position = _spot
			var map := _scene.get_node("ClearingMap")
			map.call("warp_to", _spot)
			# Alguns selvagens perto, parados (atordoados), para a cena ter a horda.
			var n: int = _horde.species_count()
			for k in 5:
				var sid := (k * 7) % maxi(1, n)
				var at := _spot + Vector2.from_angle(float(k) * 1.3 + 0.4) * (70.0 + 18.0 * float(k))
				var h: int = _horde.spawn(sid, at)
				_horde.stun_for(_horde.index_of(h), 60.0)
			_step = 2
			_wait = 0
		2:
			if _wait < int(_cases[_case][4]):
				return false
			_save(str(_cases[_case][0]))
			_step = 3
			_wait = 0
		3:
			_scene.queue_free()
			_step = 4
			_wait = 0
		4:
			if _wait < 3:
				return false
			_case += 1
			if _case >= _cases.size():
				print("shot_map_fx: OK")
				quit(0)
				return true
			_step = 0
	return false


## Centro do trecho com mais células de `code` num raio de ~3 tiles (o canteiro de musgo, para a foto mostrar o tapete).
func _densest(code: int) -> Vector2:
	var best := Vector2.INF
	var best_n := 0
	for gy in range(-30, 31):
		for gx in range(-30, 31):
			var c := Vector2(gx, gy) * 32.0 + Vector2(16, 16)
			if MapFx.code_at(c) != code:
				continue
			var n := 0
			for j in range(-12, 13):
				for i in range(-12, 13):
					if MapFx.code_at(c + Vector2(i, j) * 8.0) == code:
						n += 1
			if n > best_n:
				best_n = n
				best = c
	return best


func _save(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	var cam := root.get_viewport().get_camera_2d()
	var xf := root.get_viewport().get_canvas_transform()
	var vis := root.get_viewport().get_visible_rect().size
	var sp := (xf * _player.global_position) * (Vector2(img.get_size()) / vis)
	var r := Rect2i(Vector2i(int(sp.x) - 160, int(sp.y) - 130), Vector2i(320, 190)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop := img.get_region(r)
	crop.resize(r.size.x * 3, r.size.y * 3, Image.INTERPOLATE_NEAREST)
	crop.save_png(ProjectSettings.globalize_path(OUT + name + "-zoom.png"))
	if cam == null:
		push_error("sem câmera")
