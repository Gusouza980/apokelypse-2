extends SceneTree

## Capturas da cena da cápsula do gacha (plano gacha-maquina, T3). Precisa de janela.
## Uso: godot --path . --fixed-fps 60 -s res://tools/capture_gacha_spin.gd -- --out=/pasta
## Toca a cena com três tiragens montadas à mão (Poké Ball nova, Master Ball brilhante nova, Ultra Ball repetida) e
## salva quadros de cada fase (VARIANTE_FRAME.png).

var VARIANTS: Array[Dictionary] = [
	{"tag": "poke", "dex": 25, "name": "Pikachu", "ball": 0, "shiny": false, "fresh": true, "refund": 0, "iv": PackedInt32Array([22, 9, 30, 17, 4, 26]), "ref": PackedInt32Array()},
	{"tag": "master", "dex": 6, "name": "Charizard", "ball": 3, "shiny": true, "fresh": true, "refund": 0, "iv": PackedInt32Array([31, 31, 31, 31, 31, 31]), "ref": PackedInt32Array()},
	{"tag": "ultra", "dex": 130, "name": "Gyarados", "ball": 2, "shiny": false, "fresh": false, "refund": 45, "iv": PackedInt32Array([24, 12, 18, 9, 30, 21]), "ref": PackedInt32Array([14, 20, 18, 12, 11, 25])},
]
const SHOTS: Array[int] = [50, 110, 170, 220, 262, 300, 340, 440]
const SPAN := 480

var _scene: Node
var _gacha: Node
var _out := "user://"
var _frame := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	cfg.tickets = 5
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		_scene.call("open_gacha")
		_gacha = _scene.get("_gacha")
	var f := _frame - 460
	if f < 0:
		return false
	var v := f / SPAN
	if v >= VARIANTS.size():
		quit()
		return true
	var at := f % SPAN
	if at == 0:
		_gacha.set("_busy", true)
		_gacha.call("_play_single", VARIANTS[v])
	if SHOTS.has(at):
		root.get_texture().get_image().save_png("%s/spin_%s_%03d.png" % [_out, VARIANTS[v]["tag"], at])
	if at == SPAN - 2:
		_gacha.call("_end_scene")
	return false
