extends SceneTree

## Tela da Loja Kecleon e Mochila (plano 2026-12-09-loja-kecleon), em 1280×720.
## Uso: godot --headless --path . --script res://tools/check_shop_ui.gd
## Confere: o Mercado do acampamento tem Loja e Mochila e os subtítulos; a barraca do cenário abre a loja; a LOJA mostra a
## Menta e as 8 MTs do dia com preço, e toda linha, rótulo e placa ficam dentro da lista e da tela (nada estoura); comprar
## pelo botão desconta o saldo mostrado (a coluna da barraca, com o contador, cabe na moldura) e marca "×1 NA MOCHILA", o selo COMPRADA e o contador "COMPRADAS HOJE"; a 2ª
## compra da mesma MT no dia é bloqueada (não desconta, o Kecleon diz o porquê) e, com a data injetada no dia seguinte,
## libera; a abertura começa ao abrir, camuflada, revela, termina em 1 s e qualquer tecla pula; Q/E troca para a MOCHILA; escolher a MT lista quem aprende; ensinar grava e some da Mochila; a Menta abre as
## 25 naturezas (a atual apagada) dentro da tela, Esc volta, e escolher troca a natureza; a Pokédex, aba Golpes, mostra o
## golpe de MT com a etiqueta e os que ainda aprende por MT.

const DAY := "20261209"

var _scene: Node
var _shop: Control
var _wait := 0
var _step := 0
var _fail := ""


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	KecleonShop.day_override = DAY
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7, 158] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	var up := e.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


func _labels(node: Node, out: Array[Control]) -> void:
	if node is Label or node is RichTextLabel:
		out.append(node as Control)
	for c in node.get_children():
		_labels(c, out)


## Tudo o que está visível dentro de `host` cabe na tela; rótulos sem recorte cabem no pai.
func _fits(host: Control, what: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(1280, 720))
	var list_rect := Rect2(host.global_position, host.size).grow(1.0)
	for b: Button in _shop.get("rows").values():
		if not b.is_visible_in_tree():
			continue
		var r := b.get_global_rect()
		var sc := b.get_parent().get_parent() as ScrollContainer
		# Linha rolada para fora da vista da lista não conta (a rolagem segue o foco).
		if sc and not Rect2(sc.global_position, sc.size).grow(1.0).encloses(r):
			continue
		_check(screen.encloses(r) and list_rect.encloses(r), "%s: linha %s fora (%s)" % [what, b.name, str(r)])
		var ls: Array[Control] = []
		_labels(b, ls)
		for l in ls:
			var lr := l.get_global_rect()
			if l is Label and not (l as Label).clip_text and (l as Label).get_minimum_size().x > l.size.x + 1.0:
				_check(false, "%s: texto '%s' estoura (%d > %d)" % [what, (l as Label).text, int((l as Label).get_minimum_size().x), int(l.size.x)])
			_check(Rect2(r.position - Vector2(1, 1), r.size + Vector2(2, 2)).encloses(lr) or lr.size.x <= 0.0, "%s: rótulo %s fora da linha %s (%s em %s)" % [what, (l as Label).text if l is Label else l.name, b.name, str(lr), str(r)])


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 4:
		return false
	var save: Node = root.get_node("SaveGame")
	var data: Dictionary = save.call("data")
	match _step:
		0:
			data["coins"] = 3000
			data["tms"] = {}
			data["bag"] = {}
			data["ptm"] = {}
			_scene.call("select_tab", "market")
			var menu: Node = _scene.get_node("UI/Menu")
			var market := menu.find_child("Painel_market", true, false)
			_check(market != null and market.find_child("Loja", true, false) != null and market.find_child("Mochila", true, false) != null, "Mercado sem opções")
			var sub := (market.find_child("Loja", true, false) as Node).get_node("Sub") as Label
			_check(sub.text.begins_with("8 MTs hoje"), "subtítulo da loja: " + sub.text)
			# A barraca do cenário abre a loja.
			_scene.call("_on_prop", "market", "shop")
			_shop = _scene.get("_shop")
			_check(_shop.visible and str(_shop.get("tab")) == "shop", "barraca não abriu a loja")
			# Abertura: começa ao abrir a LOJA; no começo o Kecleon está camuflado e a noite cobre a tela; o verde da
			# barraca fica escondido até ele pular para lá; qualquer tecla pula (e não faz mais nada).
			var intro := _shop.find_child("Abertura", true, false) as Control
			_check(intro != null and intro.visible and float(_shop.get("intro_t")) >= 0.0, "abertura não começou")
			_shop.call("seek_intro", 0.0)
			var mat := (_shop.get("_intro_mat") as ShaderMaterial)
			_check(float(mat.get_shader_parameter("camo")) > 0.99 and (_shop.get("_intro_dim") as ColorRect).color.a > 0.9, "começo da abertura")
			_check(not (_shop.get("_keepers") as Array)[0].visible, "Kecleon verde da barraca visível na abertura")
			_shop.call("seek_intro", 0.6)
			_check(float(mat.get_shader_parameter("camo")) < 0.01, "revelado aos 0,6 s")
			var skip := InputEventKey.new()
			skip.keycode = KEY_K
			skip.pressed = true
			_shop.call("_input", skip)
			_check(float(_shop.get("intro_t")) < 0.0 and not intro.visible and (_shop.get("_keepers") as Array)[0].visible, "tecla não pulou a abertura")
			_check(str(_shop.get("tab")) == "shop" and _shop.visible and int(data["coins"]) == 3000, "pular fez outra coisa")
			_shop.call("seek_intro", 1.0)
			_check(float(_shop.get("intro_t")) < 0.0 and not intro.visible, "abertura não termina em 1 s")
			_step = 1
			_wait = 0
		1:
			var rows: Dictionary = _shop.get("rows")
			_check(rows.has("mint"), "sem Menta")
			for id in KecleonShop.daily_tms(data):
				_check(rows.has("tm:" + id), "sem a MT %s" % id)
			_check(rows.size() == 9, "linhas da loja: %d" % rows.size())
			_fits(_shop.get("_list_host"), "loja")
			var saldo := _shop.find_child("Saldo", true, false) as Label
			_check(saldo.text == "3.000", "saldo: " + saldo.text)
			# Compra pelo botão.
			(rows["tm:dragon-claw"] as Button).pressed.emit()
			_step = 2
			_wait = 0
		2:
			var saldo := _shop.find_child("Saldo", true, false) as Label
			_check(saldo.text == "2.220" and KecleonShop.tm_count(data, "dragon-claw") == 1, "depois da compra: %s" % saldo.text)
			var row := (_shop.get("rows") as Dictionary)["tm:dragon-claw"] as Button
			var texts: Array[Control] = []
			_labels(row, texts)
			var marked := false
			for l in texts:
				if l is Label and (l as Label).text == "×1 NA MOCHILA":
					marked = true
			_check(marked, "linha sem ×1 NA MOCHILA")
			_check(row.find_child("SeloComprada", true, false) != null, "linha sem o selo COMPRADA")
			_check((_shop.find_child("CompradasHoje", true, false) as Label).text == "COMPRADAS HOJE: 1 DE 8", "contador: " + (_shop.find_child("CompradasHoje", true, false) as Label).text)
			_fits(_shop.get("_list_host"), "loja com a comprada")
			# Coluna da barraca (troca, parceiro, contador, como funciona): tudo dentro da moldura e da tela.
			var frame := (_shop.find_child("Barraca", true, false) as Control).get_parent() as Control
			var fr := frame.get_global_rect().grow(1.0)
			var side: Array[Control] = []
			_labels(frame, side)
			for l in side:
				if l.is_visible_in_tree() and l is Label and (l as Label).text != "":
					_check(fr.encloses(l.get_global_rect()) and Rect2(0, 0, 1280, 720).encloses(l.get_global_rect()), "barraca: '%s' fora (%s em %s)" % [(l as Label).text, str(l.get_global_rect()), str(fr)])
			# Limite de 1 por dia: a 2ª no mesmo dia é bloqueada (mesmo com Totodile, outra linha que aprende).
			row.pressed.emit()
			_check(KecleonShop.tm_count(data, "dragon-claw") == 1 and int(data["coins"]) == 2220, "2ª no mesmo dia não foi bloqueada")
			_check(str(_shop.get("bubble_text")) == "Já comprou esta MT hoje.", "balão: " + str(_shop.get("bubble_text")))
			# Troca de dia (data injetada; 31/12/2027 também vende a Garra de Dragão): libera de novo.
			KecleonShop.day_override = "20271231"
			_shop.call("refresh")
			row = (_shop.get("rows") as Dictionary)["tm:dragon-claw"] as Button
			_check(row.find_child("SeloComprada", true, false) == null, "selo continuou no outro dia")
			_check((_shop.find_child("CompradasHoje", true, false) as Label).text == "COMPRADAS HOJE: 0 DE 8", "contador no outro dia")
			row.pressed.emit()
			_check(KecleonShop.tm_count(data, "dragon-claw") == 2 and int(data["coins"]) == 1440, "compra no outro dia: %d" % int(data["coins"]))
			KecleonShop.day_override = DAY
			_shop.call("refresh")
			(((_shop.get("rows") as Dictionary)["mint"]) as Button).pressed.emit()
			_check(KecleonShop.count(data, "mint") == 0 and int(data["coins"]) == 1440, "Menta sem moedas comprou")
			data["coins"] = 1500
			_shop.call("buy", "mint")
			_check(KecleonShop.count(data, "mint") == 1 and int(data["coins"]) == 0, "Menta")
			_key(KEY_E)
			_step = 3
			_wait = 0
		3:
			_check(str(_shop.get("tab")) == "bag", "E não foi para a Mochila")
			var rows: Dictionary = _shop.get("rows")
			_check(rows.has("mint") and rows.has("tm:dragon-claw"), "Mochila: %s" % str(rows.keys()))
			(rows["tm:dragon-claw"] as Button).pressed.emit()
			rows = _shop.get("rows")
			_check(rows.has("mon:4") and rows.has("mon:158") and not rows.has("mon:1"), "quem aprende: %s" % str(rows.keys()))
			_fits(_shop.get("_list_host"), "mochila MT")
			(rows["mon:4"] as Button).pressed.emit()
			_check(KecleonShop.taught(data, 4) == (["dragon-claw"] as Array[String]) and KecleonShop.tm_count(data, "dragon-claw") == 1, "ensinar")
			rows = _shop.get("rows")
			_check(not rows.has("mon:4") and rows.has("mon:158"), "Charmander ainda na lista")
			(rows["mon:158"] as Button).pressed.emit()
			rows = _shop.get("rows")
			_check(not rows.has("tm:dragon-claw"), "MT gasta ainda na Mochila")
			# Menta.
			(rows["mint"] as Button).pressed.emit()
			rows = _shop.get("rows")
			_check(rows.has("mon:4") and rows.has("mon:1") and rows.has("mon:7") and rows.has("mon:158"), "Menta: Pokémon %s" % str(rows.keys()))
			(rows["mon:4"] as Button).pressed.emit()
			_step = 4
			_wait = 0
		4:
			var rows: Dictionary = _shop.get("rows")
			var nats := 0
			for k: String in rows.keys():
				if k.begins_with("nat:"):
					nats += 1
			_check(nats == 25 and (rows["nat:hardy"] as Button).disabled, "naturezas: %d" % nats)
			_fits(_shop.get("_list_host"), "naturezas")
			_key(KEY_ESCAPE)
			_step = 5
			_wait = 0
		5:
			_check(int(_shop.get("mint_dex")) == -1 and _shop.visible, "Esc não voltou da natureza")
			_shop.call("use_on", 4)
			_shop.call("use_mint", "modest")
			_check(Natures.of_save(data, 4) == "modest" and KecleonShop.count(data, "mint") == 0, "Menta não trocou")
			_scene.call("back_to_title")
			_scene.call("open_dex")
			var dex: Node = _scene.get("_dex")
			dex.call("_set_tab", 1)
			dex.call("_select", 4)
			_step = 6
			_wait = 0
		6:
			if _wait < 4:
				return false
			var body := (_scene.get("_dex") as Node).get("_body") as Node
			var grid := body.find_child("GradeMT", true, false)
			_check(grid != null and grid.find_child("EtiquetaMT", true, false) != null, "Pokédex sem a MT aprendida")
			var texts: Array[Control] = []
			_labels(grid, texts)
			var named := false
			for l in texts:
				if l is Label and (l as Label).text == "Garra de Dragão":
					named = true
			_check(named, "Pokédex sem Garra de Dragão")
			_check(body.find_child("GradePorMT", true, false) != null, "Pokédex sem as que aprende por MT")
			KecleonShop.day_override = ""
			if _fail == "":
				print("check_shop_ui: OK")
			else:
				print("check_shop_ui: FALHOU: " + _fail)
			quit(0 if _fail == "" else 1)
			return true
	return false
