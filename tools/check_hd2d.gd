extends SceneTree

## Efeitos do estilo HD-2D (plano 2026-12-09-hd2d-nivel-1, T2–T4).
## Uso: godot --headless --path . --script res://tools/check_hd2d.gd
## Confere: no Clássico nada do HD-2D existe (camadas, luz, vinheta e grade de sempre); o HD-2D liga e desliga na hora;
## o passe de tela fica abaixo da HUD (e da camada nítida dos números); os números de dano mudam de hospedeiro; a luz do
## jogador não alcança partículas aditivas nem a camada de tela, e as luzes de golpe seguem alcançando tudo; a clareira
## que já nasce em HD-2D monta tudo no _ready.
## Nível 2 (plano 2026-12-29-hd2d-nivel-2-floresta): a profundidade do chão só liga em HD-2D e só no local cujo tema tem
## `hd2d_depth` (hoje, só a Floresta de Viridian), alterna na hora, não cria nó e não mexe na grade de tiro nem na colisão.
## As copas em primeiro plano seguem a mesma chave, andam mais que o chão com a câmera e somem durante a luta em disco.

const DEPTH_SITES: Array[String] = ["viridian_forest"]

const TEST_FILE := "user://check_hd2d.cfg"

var _scene: Node
var _frame := 0
var _fail := ""
var _store: Node
var _classic_grade := Color()


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_store = root.get_node("GameSettings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	_store.set("path", TEST_FILE)
	_store.call("load_file")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		_classic_grade = (_scene.get_node("Grade") as CanvasModulate).color
		return false
	if _frame == 4:
		_classic_checks("Clássico ao nascer")
		_store.call("set_visual_style", "hd2d")
		_hd2d_checks("HD-2D na hora")
		DamageNumbers.emit(self, Vector2(10, 10), "-1", 14, Color.WHITE, true)
		var nums := _scene.find_child("DamageNumbers", true, false)
		var style: Node = _scene.get_node("Hd2dStyle")
		_check(nums != null and nums.get_parent() == style.call("sharp_layer"), "números não nasceram na camada nítida")
		_store.call("set_visual_style", "classic")
		_check(nums != null and is_instance_valid(nums) and nums.get_parent() == _scene, "números não voltaram ao mundo")
		_classic_checks("Clássico na hora")
		_store.call("set_visual_style", "hd2d")
		_check(nums != null and is_instance_valid(nums) and nums.get_parent() == style.call("sharp_layer"), "números não subiram para a camada nítida")
		return false
	if _frame == 6:
		# A clareira que já nasce em HD-2D (ajuste salvo): tudo montado no _ready, antes do primeiro quadro.
		_scene.free()
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		_hd2d_checks("HD-2D ao nascer")
		_store.call("set_visual_style", "classic")
		_classic_checks("Clássico depois de nascer em HD-2D")
		return false
	if _frame == 8:
		_depth_themes()
		_store.call("set_visual_style", "hd2d")
		_check(not _depth(), "mapa sem tema de profundidade com ela ligada")
		_check(_canopy() == 0.0, "mapa sem tema de profundidade com copas")
		_restart(DEPTH_SITES[0])
		_check(_depth(), "floresta que nasce em HD-2D sem profundidade")
		_hd2d_checks("HD-2D na floresta")
		_check(_canopy() == 1.0, "floresta que nasce em HD-2D sem copas")
		return false
	if _frame == 10:
		_canopy_checks()
		var map := _scene.get_node("ClearingMap")
		var grid := (map.get("shot_grid") as PackedByteArray).duplicate()
		var solids := _solids(map)
		var nodes := map.get_child_count()
		_check(solids.count(1) > 0 and grid.count(1) > 0, "floresta sem muro nem tronco para comparar")
		_store.call("set_visual_style", "classic")
		_check(not _depth(), "Clássico na floresta com profundidade")
		_classic_checks("Clássico na floresta")
		_check(map.get("shot_grid") == grid and _solids(map) == solids, "a profundidade mudou a grade de tiro ou a colisão")
		_check(map.get_child_count() == nodes, "a profundidade criou nó no mapa")
		_store.call("set_visual_style", "hd2d")
		_check(_depth(), "a profundidade não voltou na hora")
		_check(_canopy() == 1.0, "as copas não voltaram na hora")
		_restart("pewter_gym")
		_check(not _depth(), "Pewter em HD-2D com profundidade")
		_check(_canopy() == 0.0, "Pewter em HD-2D com copas")
		_store.call("set_visual_style", "classic")
		return _finish()
	return false


func _restart(site: String) -> void:
	_scene.free()
	root.get_node("RunConfig").set("site", site)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _depth() -> bool:
	var map := _scene.get_node("ClearingMap") as Node
	var ground: bool = (map.get("_terrain_mat") as ShaderMaterial).get_shader_parameter(&"f_depth") == true
	var deco: bool = ((map.get("_deco") as Node2D).material as ShaderMaterial).get_shader_parameter(&"f_depth") == true
	_check(ground == deco, "chão e mato com profundidade diferente")
	return ground


func _screen_param(key: StringName) -> Variant:
	var screen := _scene.get_node("Hd2dStyle").call("screen_layer") as CanvasLayer
	return ((screen.get_child(0) as ColorRect).material as ShaderMaterial).get_shader_parameter(key)


## Força das copas em primeiro plano no passe de tela (sem valor posto = o padrão do shader, 0).
func _canopy() -> float:
	var v: Variant = _screen_param(&"canopy")
	return 0.0 if v == null else float(v)


func _canopy_checks() -> void:
	var style: Node = _scene.get_node("Hd2dStyle")
	_check((style.call("screen_layer") as CanvasLayer).get_child_count() == 1, "as copas criaram nó na camada de tela")
	var player := _scene.get_node("Charmander") as Node2D
	var cam := player.get_node("Camera") as Camera2D
	var home := player.global_position
	var shifts: Array[Vector2] = []
	for step: Vector2 in [Vector2.ZERO, Vector2(100, 40)]:
		player.global_position = home + step
		cam.force_update_scroll()
		style.call("_process", 0.0)
		shifts.append(_screen_param(&"canopy_shift") as Vector2)
	var wrap := Hd2dStyle.CANOPY_WRAP
	var moved := (shifts[1] - shifts[0] + Vector2(wrap, wrap) * 0.5).posmod(wrap) - Vector2(wrap, wrap) * 0.5
	_check(moved.distance_to(Vector2(100, 40) * Hd2dStyle.CANOPY_PARALLAX) < 3.0 and Hd2dStyle.CANOPY_PARALLAX > 1.0,
		"copas andaram %s com a câmera a (100, 40)" % moved)
	player.global_position = home
	cam.force_update_scroll()
	# A profundidade do chão manda nas copas na hora, sem transição.
	var ground := _scene.get_node("ClearingMap")
	for on: bool in [false, true]:
		ground.call("set_depth_style", on)
		style.call("_process", 0.0)
		_check(_canopy() == float(on), "copas em %s com a profundidade %s" % [_canopy(), on])
	# Luta em disco: as árvores do mapa somem, as copas também; voltam no fim.
	ground.call("hold_disc", home, 300.0)
	style.call("_process", Hd2dStyle.CANOPY_FADE)
	_check(_canopy() == 0.0, "copas durante a luta em disco")
	ground.call("release_disc")
	style.call("_process", Hd2dStyle.CANOPY_FADE)
	_check(_canopy() == 1.0, "copas não voltaram depois da luta em disco")


func _solids(map: Node) -> PackedByteArray:
	var out := PackedByteArray()
	for y in range(-40, 40):
		for x in range(-60, 60):
			out.append(int(bool(map.call("solid", Vector2(x, y) * 16.0 + Vector2(8, 8)))))
	return out


## Só os locais combinados pedem profundidade, e todos com o estilo de chão que sabe desenhá-la.
func _depth_themes() -> void:
	var sites: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(SiteTheme.PATH)) as Dictionary)["sites"]
	for id: String in sites:
		var theme := SiteTheme.of(id)
		_check(theme.hd2d_depth == DEPTH_SITES.has(id), "%s: hd2d_depth %s" % [id, theme.hd2d_depth])
		_check(not theme.hd2d_depth or theme.ground_style == 1, "%s: profundidade no estilo de chão %d" % [id, theme.ground_style])


func _classic_checks(tag: String) -> void:
	var style: Node = _scene.get_node("Hd2dStyle")
	_check(not bool(style.get("active")), "%s: ativo" % tag)
	_check(style.get_child_count() == 0, "%s: Hd2dStyle com %d filhos" % [tag, style.get_child_count()])
	_check(_scene.find_child("Hd2dScreen", true, false) == null, "%s: camada de tela existe" % tag)
	_check(get_first_node_in_group(DamageNumbers.HOST_GROUP) == null, "%s: camada nítida no grupo" % tag)
	_check(not style.is_processing(), "%s: _process ligado" % tag)
	var vm := (_scene.get_node("HUD/Vignette") as CanvasItem).material as ShaderMaterial
	_check(vm.get_shader_parameter(&"strength") == null, "%s: vinheta não voltou ao padrão" % tag)
	_check((_scene.get_node("Grade") as CanvasModulate).color == _classic_grade, "%s: Grade fora da cor do Clássico" % tag)
	_check(_scene.get_node("Charmander").find_child("Hd2dLight", true, false) == null, "%s: luz do HD-2D no jogador" % tag)


func _hd2d_checks(tag: String) -> void:
	var style: Node = _scene.get_node("Hd2dStyle")
	_check(bool(style.get("active")), "%s: não ativo" % tag)
	var screen := style.call("screen_layer") as CanvasLayer
	var sharp := style.call("sharp_layer") as CanvasLayer
	var hud := _scene.get_node("HUD") as CanvasLayer
	if screen == null or sharp == null:
		_check(false, "%s: sem camadas" % tag)
		return
	_check(screen.is_inside_tree() and screen.visible, "%s: camada de tela fora da árvore" % tag)
	_check(screen.layer > 0 and screen.layer < sharp.layer and sharp.layer < hud.layer,
		"%s: ordem das camadas mundo 0 < tela %d < nítida %d < HUD %d" % [tag, screen.layer, sharp.layer, hud.layer])
	_check(sharp.follow_viewport_enabled, "%s: camada nítida não segue a câmera" % tag)
	var rect := screen.get_child(0) as ColorRect
	_check(rect != null and rect.material is ShaderMaterial and (rect.material as ShaderMaterial).shader.resource_path.ends_with("hd2d_screen.gdshader"),
		"%s: passe sem o shader hd2d_screen" % tag)
	_check(rect != null and rect.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s: passe pega o mouse" % tag)
	var vm := (_scene.get_node("HUD/Vignette") as CanvasItem).material as ShaderMaterial
	_check(vm.get_shader_parameter(&"strength") != null, "%s: vinheta sem os parâmetros do HD-2D" % tag)
	_check((_scene.get_node("Grade") as CanvasModulate).color == Hd2dStyle.AMBIENT, "%s: ambiente não escureceu" % tag)
	var light := style.call("player_light") as PointLight2D
	_check(light != null and light.get_parent() == _scene.get_node("Charmander") and light.is_inside_tree(), "%s: sem luz no jogador" % tag)
	_check(light != null and (light.range_item_cull_mask & FireVfx.LIGHT_MASK_ADDITIVE) == 0, "%s: luz do jogador ilumina o aditivo" % tag)
	_check(light != null and light.range_layer_max < screen.layer, "%s: luz alcança a camada de tela" % tag)
	var lights := _scene.get_node("Charmander").find_children("*", "Light2D", true, false)
	_check(lights.size() >= 1, "%s: luzes no jogador" % tag)
	for l: Node in lights:
		if l != light:
			_check(((l as Light2D).range_item_cull_mask & FireVfx.LIGHT_MASK_ADDITIVE) != 0, "%s: luz de golpe %s sem a máscara do aditivo (Clássico mudaria)" % [tag, l.name])
	var fx := FireVfx.emitter(4, 0.5, FireVfx.white(), true)
	_check(fx.light_mask == FireVfx.LIGHT_MASK_ADDITIVE, "%s: partícula aditiva com máscara %d" % [tag, fx.light_mask])
	fx.free()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("HD2D_OK")
		quit()
	return true
