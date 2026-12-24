extends SceneTree

## Cercas que a manada derruba (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S2v), na partida.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_safari_fences.gd
## Confere: de pé, a cerca bloqueia corpo e fecha o tile na navegação da horda; a manada passa em linha reta, na mesma
## velocidade, e no mesmo tick o desenho vira destroço e a base some; a navegação abre em seguida.

const SITE := "safari_zone"
const Gen := preload("res://scripts/world_gen.gd")

var _scene: Node
var _map: Node
var _herd: Node2D
var _step := 0
var _wait := 0
var _fail := ""
var _fence := Vector2.ZERO
var _lead := Vector2.ZERO
var _way := 0.0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("Rng").call("begin_run")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[passo %d] %s" % [_step, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_safari_fences: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	return true


## Peça desenhada com o pé em `_fence`, no buffer que foi para o MultiMesh.
func _drawn() -> int:
	var buf := PackedFloat32Array()
	_map.call("_safari_deco", buf)
	for o in range(0, buf.size(), SafariLayout.STRIDE):
		var id := int(buf[o + 8])
		if Vector2(buf[o + 10], buf[o + 11]) == _fence and (id in [SafariLayout.Piece.FENCE, SafariLayout.Piece.WRECK]):
			return id
	return -1


func _open_tile() -> bool:
	var t := Vector2i((_fence / 32.0).floor())
	var open := PackedByteArray()
	open.resize(25)
	open.fill(1)
	Obstacles.close_tiles(open, t.x - 2, t.y - 2, 5)
	return open[12] == 1


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 900:
		_check(false, "preso neste passo")
		return _finish()
	match _step:
		0:
			root.get_node("SaveGame").call("use_memory_defaults")
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", SITE)
			cfg.set("mode", "normal")
			cfg.set("dex", 4)
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			for p in SafariLayout.fixed():
				if p.z == SafariLayout.Piece.FENCE:
					_fence = Vector2(p.x, p.y)
			_go()
		1:
			if _wait < 5:
				return false
			var player := _scene.get_node("Charmander") as Node2D
			player.set("dev_god", true)
			var run := _scene.get_node("RunDirector")
			run.set("state", "playing")
			_fence = SafariLayout._origin + Vector2(36, 264)
			player.global_position = _fence + Vector2(0, -120)
			_go()
		2:
			if _wait < 60:
				return false
			_map = get_first_node_in_group("clearing_map")
			_check(_drawn() == SafariLayout.Piece.FENCE, "a cerca começa de pé: %d" % _drawn())
			_check(Obstacles.blocks(_fence, 12.0), "de pé, bloqueia corpo")
			_check(not _open_tile(), "de pé, fecha o tile da horda")
			_herd = get_first_node_in_group("safari_hunt").call("begin_herd") if get_first_node_in_group("safari_hunt") != null else (_scene.find_child("SafariHunt", true, false) as Node).call("begin_herd")
			_herd.set("from", _fence + Vector2(0, -900))
			_go()
		3:
			if not is_instance_valid(_herd):
				_check(false, "a manada acabou sem derrubar a cerca")
				return _finish()
			if not bool(_herd.get("running")):
				return false
			var pos: PackedVector2Array = _herd.get("pos")
			if _lead != Vector2.ZERO:
				_way = _lead.distance_to(pos[0])
				_check(absf(_way - float(_herd.get("_spd")) / 60.0) < 0.01, "a manada mantém a velocidade: %.3f px no tick" % _way)
			_lead = pos[0]
			var id := _drawn()
			var solid := Obstacles.blocks(_fence, 12.0)
			_check((id == SafariLayout.Piece.FENCE) == solid, "desenho e base discordam: peça %d, sólida %s" % [id, solid])
			if id == SafariLayout.Piece.WRECK:
				_check(_open_tile(), "caída, o tile da horda abre")
				_go()
		4:
			if is_instance_valid(_herd) and _wait < 700:
				return false
			_check(_drawn() == SafariLayout.Piece.WRECK and not Obstacles.blocks(_fence, 12.0), "o destroço fica, sem base")
			return _finish()
	return _fail != "" and _finish()


func _go() -> void:
	_step += 1
	_wait = 0
