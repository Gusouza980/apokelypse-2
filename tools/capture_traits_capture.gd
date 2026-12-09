extends SceneTree

## Capturas das traits nas capturas (plano 2026-12-09-traits-captura), grade 2 × 2 (quadros 640×360): (1) Zapdos
## capturado com o Poder Lendário novo; (2) companheiro capturado com uma trait Rara; (3) companheiro com trait repetida;
## (4) o fim da run com a linha da trait nos cartões. Precisa de janela. Uso:
## godot --path . -s res://tools/capture_traits_capture.gd -- --out=docs/traits-captura.png [--frames=pasta]

const LEGEND := 145
const CATCH := 25

var _out := "res://docs/traits-captura.png"
var _frames_dir := ""
var _shots: Array[Image] = []
var _started := false
var _done := false
var _scene: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	root.get_node("Rng").set("fixed_seed", 4)
	root.get_node("RunConfig").dex = 4


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot() -> void:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	_shots.append(img)


func _meta(dex: int, legend: bool, id: String, fresh: bool) -> AllyMeta:
	var m := AllyMeta.new()
	m.dex = dex
	m.mon_name = str(Stats.mon_of(dex).get("name", ""))
	m.legend = legend
	m.bond = -1 if legend else 1
	m.emblem = id
	m.emblem_new = fresh
	return m


func _cine(info: Dictionary) -> void:
	var c: CanvasLayer = (load("res://scripts/capture_cine.gd") as GDScript).new()
	_scene.get_node("RunDirector").add_child(c)
	c.call("play", info)
	await _frames(2)
	c.set("_t", float(c.get("_tr")) + float(c.get("_t_panel")) + 1.5)
	await _frames(20)
	await _shot()
	c.queue_free()
	await _frames(2)


func _run() -> void:
	root.get_node("SaveGame").call("use_memory_defaults")
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(30)
	await _cine({"kind": "legend", "dex": LEGEND, "name": "Zapdos", "success": true, "shakes": 3, "bond": -1,
		"legendary": true, "speed": 1.0, "types": ["electric", "flying"], "ball": "poke", "chance": 0.15, "owned": false,
		"meta": _meta(LEGEND, true, Traits.legpow_id, true)})
	await _cine({"dex": CATCH, "name": "Pikachu", "success": true, "shakes": 3, "bond": 1, "legendary": false,
		"speed": 1.0, "types": ["electric"], "meta": _meta(CATCH, false, "typeAtk:electric:2", true)})
	await _cine({"dex": CATCH, "name": "Pikachu", "success": true, "shakes": 3, "bond": 1, "legendary": false,
		"speed": 1.0, "types": ["electric"], "meta": _meta(CATCH, false, "hp:0", false)})
	var end: Node = _scene.get_node("RunEnd")
	var entries: Array = []
	entries.append({"dex": LEGEND, "captured_dex": LEGEND, "final_dex": LEGEND, "name": "Zapdos", "bond": -1, "traits": [],
		"iv": Ivs.neutral(), "owned_iv": PackedInt32Array(), "new": true, "in_team": false, "decision": "new",
		"legend": true, "from": "rift", "emblem": Traits.legpow_id, "emblem_new": true})
	entries.append({"dex": CATCH, "captured_dex": CATCH, "final_dex": CATCH, "name": "Pikachu", "bond": 1, "traits": [],
		"iv": Ivs.neutral(), "owned_iv": PackedInt32Array(), "new": true, "in_team": true, "decision": "new",
		"legend": false, "from": "ally", "emblem": "typeAtk:electric:2", "emblem_new": true})
	entries.append({"dex": 16, "captured_dex": 16, "final_dex": 16, "name": "Pidgey", "bond": 0, "traits": [],
		"iv": Ivs.neutral(), "owned_iv": PackedInt32Array(), "new": true, "in_team": false, "decision": "new",
		"legend": false, "from": "ally", "emblem": "", "emblem_new": false})
	end.call("show_result", true, "15:00", 12, 300, {"coins": 5, "total_coins": 5, "allies": entries})
	await _frames(40)
	var scroll := end.get("_scroll") as ScrollContainer
	var panel := end.get("_allies_panel") as Control
	if scroll and panel:
		scroll.scroll_vertical = int(panel.position.y)
	await _frames(20)
	await _shot()
	_save()


func _save() -> void:
	var cell := Vector2i(640, 360)
	var cols := 2
	var rows := int(ceil(float(_shots.size()) / float(cols)))
	var sheet := Image.create(cell.x * cols, cell.y * rows, false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		var small := _shots[i].duplicate() as Image
		small.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
		if _frames_dir != "":
			_shots[i].save_png("%s/frame_%d.png" % [_frames_dir, i + 1])
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CAPTURA %s (%d quadros)" % [path, _shots.size()])
	_done = true
	quit()
