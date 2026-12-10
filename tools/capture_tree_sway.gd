extends SceneTree

## Mede o balanço das copas com a câmera andando (plano 2026-12-10-correcoes-pos-release, item 2). Precisa de janela.
## Uso:
##   godot --path . --fixed-fps 60 --disable-vsync -s res://tools/capture_tree_sway.gd -- [--frames=60] [--out=/pasta]
##         [--hd2d] [--live] [--probe]
## Para cada direção (parado, só x, só y, diagonal) o mesmo trajeto roda duas vezes: primeiro com sway_px = 0 (copa
## parada, referência) e depois com o balanço normal. Em passo fixo os dois passes têm câmera e árvores nos mesmos
## pixels. Por direção imprime: velocidade média da copa (|Δ desvio| por quadro, px de tela, desvio = encaixe horizontal
## entre o quadro com e sem balanço), pico, saltos (> 0,5 px num quadro), amplitude, cintilação (quanto a diferença
## com/sem balanço pula entre quadros) e tremor (menor diferença entre quadros seguidos no melhor encaixe inteiro, com e
## sem balanço). Sem HD-2D por padrão (--hd2d liga). --live: o Charmander anda pelas teclas (física) a partir da clareira.
## --probe: lê a fase e o desvio que o shader calculou (troque antes, por pouco tempo, a última linha do
## tree_sway.gdshader como descrito em _process). --out salva faixas ampliadas da copa (faixa_<caso>.png).

const SPEED := 126.0 ## px de mundo por s (Charmander.SPEED, Fácil)
const SETTLE := 40
const START_FOREST := Vector2(33 * 32 + 16, -12 * 32 + 16) ## bosque a leste (capture_scenery.gd)
const START_CLEAR := Vector2(16, 16) ## clareira inicial: com --live o jogador anda sem bater nas árvores
const DIRS: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2(0.7071068, 0.7071068)]
const MAX_TREES := 8
const JUMP := 0.5

var _scene: Node
var _player: Node2D
var _map: Node
var _out := ""
var _frames := 90
var _png := 0
var _dir := 0
var _pass := 0 ## 0 = referência (sem balanço), 1 = balanço normal
var _frame := 0
var _img_size := Vector2.ZERO ## tamanho da imagem capturada (o da textura do viewport pode diferir)
var START := START_FOREST
var _probe := false ## --probe: a copa mostra os números do shader em cor (só leitura do vento)
var _p_dx := 0.0
var _p_n := 0
var _p_flip := 0
var _p_last: PackedColorArray = PackedColorArray()
var _live := false ## --live: tempo real, o jogador anda pelas teclas (sem referência sem balanço)
var _warm := 0 ## quadros de espera no começo: a janela ainda muda de tamanho ao aplicar os ajustes
var _trees: Array[Rect2] = [] ## copa de cada árvore medida, em px de mundo (os Sprite2D voltam ao depósito)
var _rects: Array[Rect2] = [] ## copa na tela no quadro passado (a imagem lida no _process é a do quadro anterior)
var _ref: Array = [] ## [quadro][árvore] -> Image do passe de referência
var _last: PackedFloat32Array = PackedFloat32Array()
var _sum := 0.0
var _peak := 0.0
var _n := 0
var _jumps := 0
var _amp := 0.0
var _last_e: PackedFloat32Array = PackedFloat32Array()
var _flick := 0.0
var _e_sum := 0.0
var _crawl := 0.0
var _crawl_n := 0
var _crawl_ref := 0.0 ## o mesmo no passe sem balanço: só a reamostragem da câmera
var _crawl_ref_n := 0
var _prev_on: Array = []
var _results: Array[String] = []
var _strip_img: Image ## 24 quadros seguidos da copa da 1ª árvore (passe com balanço), ampliados 3×


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames = int(arg.substr(9))
		elif arg.begins_with("--png="):
			_png = int(arg.substr(6))
	var numbers: Variant = load("res://scripts/damage_numbers.gd")
	numbers.enabled = false
	root.get_node("Rng").set("fixed_seed", 1)
	seed(1)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	for name_ in ["FaseFacil", "Horda"]:
		var node := _scene.get_node_or_null(name_)
		if node:
			node.queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	_live = OS.get_cmdline_user_args().has("--live")
	if _live:
		START = START_CLEAR
	if not _live:
		_player.process_mode = Node.PROCESS_MODE_DISABLED
	_map = _scene.get_node("ClearingMap")


func _process(_delta: float) -> bool:
	if _dir >= DIRS.size():
		for line in _results:
			print(line)
		print("CAPTURE_TREE_SWAY_OK")
		return true
	if _warm < 120:
		_warm += 1
		if _warm == 1:
			# Sem o HD-2D: o desfoque de tilt-shift muda com a altura na tela e esconde o pixel da copa.
			var hd := _scene.get_node_or_null("Hd2dStyle")
			if hd != null and not OS.get_cmdline_user_args().has("--hd2d"):
				hd.call("_on_style_changed", "classic")
			elif hd != null:
				hd.call("_on_style_changed", "hd2d")
		if _warm == 120 and OS.get_cmdline_user_args().has("--probe"):
			# Sonda: só lê a cor da copa. Para usar, troque antes, à mão e por pouco tempo, a última linha de
			# tree_sway.gdshader por: COLOR = vec4(fract(ph / 6.2832), (off_x + 2.35) / 4.7, fract(origin.y * 0.125 + 0.5), 1.0);
			# (fase em r, desvio do balanço em g, posição do pé na célula em b).
			_probe = true
		return false
	var dir := DIRS[_dir]
	_frame += 1
	if _frame == 1:
		(_map.get("_tree_mat") as ShaderMaterial).set_shader_parameter("sway_px", 1.6 if _pass == 1 else 0.0)
		_player.global_position = START
		_map.call("warp_to", START)
	if _live:
		_keys(dir if _frame >= SETTLE else Vector2.ZERO)
	else:
		_player.global_position = START + dir * SPEED * float(maxi(0, _frame - SETTLE)) / 60.0
	if _frame == SETTLE and _pass == 0:
		_pick_trees(dir)
	if _frame == SETTLE:
		_rects.clear()
		for w in _trees:
			_rects.append(_canopy(w))
		_last.resize(_trees.size())
		_last.fill(0.0)
		_last_e.resize(_trees.size())
		_last_e.fill(0.0)
		_flick = 0.0
		_e_sum = 0.0
		_crawl = 0.0
		_crawl_n = 0
		if _pass == 0:
			_crawl_ref = 0.0
			_crawl_ref_n = 0
		_prev_on.clear()
		_prev_on.resize(_trees.size())
		_sum = 0.0
		_peak = 0.0
		_n = 0
		_jumps = 0
		_amp = 0.0
	if _frame > SETTLE:
		_measure(_frame - SETTLE - 1)
		if _out != "" and _frame - SETTLE <= _png:
			root.get_texture().get_image().save_png("%s/sway_%s_p%d_%02d.png" % [_out, _tag(dir), _pass, _frame - SETTLE])
	if _frame >= SETTLE + _frames:
		if _pass == 1 and _strip_img != null:
			_strip_img.save_png("%s/faixa_%s.png" % [_out, _tag(dir)])
			_strip_img = null
		if _pass == 1 and _probe:
			_results.append("sonda caso=%s arvores=%d desvio_medio=%.4f px de arte/quadro trocas_de_fase=%d" % [_tag(dir), _trees.size(), _p_dx / maxf(1.0, float(_p_n)), _p_flip])
			_p_dx = 0.0
			_p_n = 0
			_p_flip = 0
			_dir += 1
			_pass = 0
		elif _pass == 1:
			var steps := maxf(1.0, float(_n))
			_results.append("caso=%s arvores=%d vel_media=%.3f px/quadro pico=%.2f saltos=%d amplitude=%.2f px cintilacao=%.3f tremor=%.2f (sem balanço %.2f) jogador=%s" % [_tag(dir), _trees.size(), _sum / steps, _peak, _jumps, _amp, _flick / maxf(1e-6, _e_sum), _crawl / maxf(1.0, float(_crawl_n)), _crawl_ref / maxf(1.0, float(_crawl_ref_n)), _player.global_position - START])
			_dir += 1
			_pass = 0
		else:
			_pass = 1
		_frame = 0
	return false


func _tag(dir: Vector2) -> String:
	if dir == Vector2.ZERO:
		return "parado"
	if dir.y == 0.0:
		return "x"
	if dir.x == 0.0:
		return "y"
	return "diag"


## Árvores que ficam inteiras na tela durante todo o trajeto.
func _pick_trees(dir: Vector2) -> void:
	_trees.clear()
	_ref.clear()
	_img_size = Vector2(root.get_texture().get_image().get_size())
	var vp := _img_size
	var scale := (_player.get_node("Camera") as Camera2D).zoom.x * _img_size.x / root.get_visible_rect().size.x
	var travel := dir * SPEED * float(_frames) / 60.0 * scale
	var inner := Rect2(Vector2(8, 120), vp - Vector2(16, 260)) # sem a HUD de cima e a barra de baixo
	for list: Array in _map.get("_slot_trees"):
		for s: Sprite2D in list:
			if _trees.size() >= MAX_TREES:
				return
			if not s.visible or s.texture == null or not s.is_inside_tree():
				continue
			var world := _world_canopy(s)
			var r := _canopy(world)
			var r2 := Rect2(r.position - travel - dir * 8.0, r.size)
			if inner.encloses(r) and inner.encloses(r2):
				_trees.append(world)


## Copa no mundo: metade de cima do retângulo do sprite.
func _world_canopy(s: Sprite2D) -> Rect2:
	var xf := s.global_transform
	var rect := s.get_rect()
	var a := xf * rect.position
	var b := xf * rect.end
	var r := Rect2(a, b - a).abs()
	r.size.y *= 0.5
	return r


## Retângulo do mundo na janela: câmera presa ao jogador (sem suavização nem tremor) e esticamento da janela.
## Calculado à mão porque o canvas_transform do viewport só é atualizado no desenho.
func _canopy(world: Rect2) -> Rect2:
	var cam := _player.get_node("Camera") as Camera2D
	var k := cam.zoom.x * _img_size.x / root.get_visible_rect().size.x
	var half := _img_size * 0.5
	var a := (world.position - _player.global_position) * k + half
	return Rect2(a, world.size * k)


func _measure(k: int) -> void:
	var img := root.get_texture().get_image()
	if _probe:
		_measure_probe(k, img)
		return
	if _pass == 0:
		_ref.append([])
	for i in _trees.size():
		var r := _rects[i]
		_rects[i] = _canopy(_trees[i])
		var crop := Rect2i(Vector2i(roundi(r.position.x), roundi(r.position.y)), Vector2i(int(r.size.x), int(r.size.y)))
		var cur := img.get_region(crop)
		cur.convert(Image.FORMAT_RGBA8)
		if _out != "" and _pass == 1 and i == 0 and k < 24:
			_strip(cur, k)
		if _pass == 0:
			(_ref[k] as Array).append(cur)
			if k > 0 and _prev_on[i] != null:
				_crawl_ref += _best_fit(_prev_on[i] as Image, cur)
				_crawl_ref_n += 1
			_prev_on[i] = cur
			continue
		var ref := _ref[k][i] as Image
		if ref.get_size() != cur.get_size():
			push_warning("copa %d fora da tela no quadro %d" % [i, k])
			continue
		var d := _shift(ref, cur)
		_amp = maxf(_amp, absf(d))
		if k > 0:
			var v := absf(d - _last[i])
			_sum += v
			_peak = maxf(_peak, v)
			_n += 1
			if v > JUMP:
				_jumps += 1
		_last[i] = d
		# Cintilação: a diferença média entre a copa com e sem balanço (mesmos pixels de câmera) deve mudar devagar,
		# como o vento; se pula de um quadro para o outro, as escadinhas da copa estão tremendo.
		var e := _energy(ref, cur)
		if k > 0:
			_flick += absf(e - _last_e[i])
			_e_sum += e
		_last_e[i] = e
		# Tremor das escadinhas: o mesmo quadro com balanço contra o anterior, no melhor encaixe inteiro (a câmera
		# anda pixels inteiros); o que sobra é o vento (devagar) mais o que pula de um quadro para o outro.
		if k > 0 and _prev_on[i] != null:
			_crawl += _best_fit(_prev_on[i] as Image, cur)
			_crawl_n += 1
		_prev_on[i] = cur


## Menor diferença média por pixel (0..765) entre `a` e `b` deslocada de -3..3 px em x e y (miolo da copa).
func _best_fit(a: Image, b: Image) -> float:
	var w := mini(a.get_width(), b.get_width())
	var h := mini(a.get_height(), b.get_height())
	var wa := a.get_width()
	var wb := b.get_width()
	var da := a.get_data()
	var db := b.get_data()
	var best := 1e20
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var c := 0
			var n := 0
			for y in range(4, h - 4, 2):
				for x in range(4, w - 4, 2):
					var ia := (y * wa + x) * 4
					var ib := ((y + dy) * wb + x + dx) * 4
					c += absi(da[ia] - db[ib]) + absi(da[ia + 1] - db[ib + 1]) + absi(da[ia + 2] - db[ib + 2])
					n += 1
			best = minf(best, float(c) / float(maxi(1, n)))
	return best


## Diferença média por pixel (0..765) entre duas copas do mesmo tamanho.
func _energy(a: Image, b: Image) -> float:
	var da := a.get_data()
	var db := b.get_data()
	var c := 0
	for i in range(0, da.size(), 4):
		c += absi(da[i] - db[i]) + absi(da[i + 1] - db[i + 1]) + absi(da[i + 2] - db[i + 2])
	return float(c) / float(maxi(1, da.size() / 4))


## Deslocamento horizontal de `b` em relação a `a` (px), por soma de diferenças absolutas em -6..6 com parábola.
func _shift(a: Image, b: Image) -> float:
	var w := a.get_width()
	var h := a.get_height()
	var da := a.get_data()
	var db := b.get_data()
	var best := 0
	var costs := PackedFloat32Array()
	costs.resize(13)
	for k in 13:
		var s := k - 6
		var c := 0
		for y in h:
			var row := y * w * 4
			for x in range(6, w - 6):
				var ia := row + x * 4
				var ib := ia + s * 4
				c += absi(da[ia] - db[ib]) + absi(da[ia + 1] - db[ib + 1]) + absi(da[ia + 2] - db[ib + 2])
		costs[k] = float(c)
		if costs[k] < costs[best]:
			best = k
	var off := 0.0
	if best > 0 and best < 12:
		var l := costs[best - 1]
		var m := costs[best]
		var rr := costs[best + 1]
		var den := l - 2.0 * m + rr
		if den > 1e-6:
			off = 0.5 * (l - rr) / den
	return float(best - 6) + off


func _strip(cur: Image, k: int) -> void:
	if k >= 12:
		return
	var w := mini(56, cur.get_width())
	var h := mini(40, cur.get_height())
	var part := cur.get_region(Rect2i((cur.get_width() - w) / 2, cur.get_height() - h, w, h))
	part.resize(w * 4, h * 4, Image.INTERPOLATE_NEAREST)
	if _strip_img == null:
		_strip_img = Image.create(part.get_width() * 6 + 20, part.get_height() * 2 + 4, false, Image.FORMAT_RGBA8)
	_strip_img.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i((k % 6) * (part.get_width() + 4), (k / 6) * (part.get_height() + 4)))


var _held: Array[Key] = []


## Tempo real: aperta/solta as teclas de andar (Charmander._axis lê as teclas físicas).
func _keys(dir: Vector2) -> void:
	var want: Array[Key] = []
	if dir.x > 0.0:
		want.append(KEY_D)
	if dir.y > 0.0:
		want.append(KEY_S)
	for k: Key in [KEY_D, KEY_S]:
		var on := want.has(k)
		if on != _held.has(k):
			var e := InputEventKey.new()
			e.physical_keycode = k
			e.keycode = k
			e.pressed = on
			Input.parse_input_event(e)
			if on:
				_held.append(k)
			else:
				_held.erase(k)


## Sonda: lê, no meio da copa de cada árvore, a fase e o desvio que o shader calculou neste quadro.
func _measure_probe(k: int, img: Image) -> void:
	if _pass == 0:
		for i in _trees.size():
			_rects[i] = _canopy(_trees[i])
		return
	if k == 0:
		_p_last.resize(_trees.size())
	for i in _trees.size():
		var r := _rects[i]
		_rects[i] = _canopy(_trees[i])
		var at := Vector2i(r.get_center())
		if not Rect2i(Vector2i.ZERO, img.get_size()).has_point(at):
			continue
		var c := img.get_pixelv(at)
		if k > 0:
			var prev := _p_last[i]
			_p_dx += absf(c.g - prev.g) * 4.7
			_p_n += 1
			if absf(c.r - prev.r) > 0.02:
				_p_flip += 1
		_p_last[i] = c
