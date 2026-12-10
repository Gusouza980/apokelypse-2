extends SceneTree

## Captura da aba Configurações do menu de pausa (plano 2026-12-10-correcoes-pos-release, item 3). Precisa de janela.
## Uso:
##   godot --path . -s res://tools/capture_pause_settings.gd -- --out=docs/pausa-configuracoes.png
## Em 1280 × 720 e 1920 × 1080: a aba aberta no topo e com o foco no último volume (rolada até os controles). Monta as
## quatro vistas numa imagem só e confere que a página não passa da borda do papel e que a rolagem chega ao fim.

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]

var _scene: Node
var _run: Node
var _menu: Node
var _out := "user://pausa-configuracoes.png"
var _frame := 0
var _step := 0
var _shots: Array[Image] = []
var _fail := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("SaveGame").call("use_memory_defaults")
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 30:
		return false
	var size_i := _step / 2
	var phase := _step % 2
	var local := _frame - 30 - _step * 20
	if local == 0:
		if phase == 0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			root.size = SIZES[size_i]
			DisplayServer.window_set_size(SIZES[size_i])
		_open(phase == 1)
	elif local == 19:
		_check_layout(SIZES[size_i], phase == 1)
		_shots.append(root.get_texture().get_image())
		_step += 1
		if _step >= SIZES.size() * 2:
			_save()
			if _fail != "":
				print("CAPTURE_PAUSE_SETTINGS FALHOU: " + _fail)
			else:
				print("CAPTURE_PAUSE_SETTINGS_OK")
			return true
	return false


func _open(bottom: bool) -> void:
	_run = _scene.get_node("RunDirector")
	_menu = _run.get_node("PauseMenu")
	if not bool(_menu.call("is_open")):
		_run.call("set_paused", true)
	_menu.call("select_tab", "settings")
	if bottom:
		var rows: Array = (_menu.get("_page") as Node).call("items")
		_menu.call("_select", rows.size() - 1)


func _check_layout(size: Vector2i, bottom: bool) -> void:
	var page := _menu.get("_page") as Control
	var paper := page.get_parent().get_parent() as Control # _page_box dentro do PaperCard
	var scroll := page.get("scroll") as ScrollContainer
	var pr := paper.get_global_rect()
	var gr := page.get_global_rect()
	print("%s %s: papel %s pagina %s rolagem %s max %d pos %d" % [size, "fim" if bottom else "topo", pr, gr, scroll.get_global_rect(), int(scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page), scroll.scroll_vertical])
	# Margem de baixo do _page_box (18 px): a página tem de caber dentro dela.
	if gr.end.y > pr.end.y - 18.0 + 0.5 or gr.end.x > pr.end.x + 0.5:
		_fail += "página passa do papel em %s; " % size
	var sr := scroll.get_global_rect()
	if sr.end.y > pr.end.y + 0.5:
		_fail += "rolagem passa do papel em %s; " % size
	var bar := scroll.get_v_scroll_bar()
	if bottom and bar.visible and absf(float(scroll.scroll_vertical) - (bar.max_value - bar.page)) > 1.0:
		_fail += "foco no último volume não rolou até o fim em %s; " % size


func _save() -> void:
	var w := 0
	var h := 0
	for img in _shots:
		img.convert(Image.FORMAT_RGBA8)
	# Lado a lado por resolução (topo | fim), a 1920 × 1080 reduzida para a largura de 1280.
	var rows: Array[Image] = []
	for i in SIZES.size():
		var a := _shots[i * 2]
		var b := _shots[i * 2 + 1]
		if a.get_width() != 1280:
			var k := 1280.0 / float(a.get_width())
			a.resize(1280, int(a.get_height() * k), Image.INTERPOLATE_LANCZOS)
			b.resize(1280, int(b.get_height() * k), Image.INTERPOLATE_LANCZOS)
		var row := Image.create(a.get_width() * 2 + 8, a.get_height(), false, Image.FORMAT_RGBA8)
		row.fill(Color.BLACK)
		row.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
		row.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(a.get_width() + 8, 0))
		rows.append(row)
		w = maxi(w, row.get_width())
		h += row.get_height() + 8
	var out := Image.create(w, h - 8, false, Image.FORMAT_RGBA8)
	out.fill(Color.BLACK)
	var y := 0
	for row in rows:
		out.blit_rect(row, Rect2i(Vector2i.ZERO, row.get_size()), Vector2i(0, y))
		y += row.get_height() + 8
	out.save_png(_out)
