extends SceneTree

## Controle e polimento do acampamento (plano acampamento-inicio, T7): rodapé troca as dicas
## pelo dispositivo, Pokédex e Gacha abrem com foco, hover do mouse marca o lugar e os olhos
## ficam na mata, longe dos lugares.

var _scene: Node
var _step := 0
var _wait := 0
var _menu: Node
var _camp: Node

func _initialize() -> void:
	root.get_node("RunConfig").dex = 4
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	match _step:
		0:
			_menu = _scene.get_node("UI/Menu")
			_camp = _scene.get_node("Acampamento")
			var footer: Label = _menu.get("_footer")
			if not footer.text.begins_with("Q / E"):
				return _fail("rodape teclado")
			var button := InputEventJoypadButton.new()
			button.button_index = JOY_BUTTON_A
			button.pressed = true
			_menu.call("_input", button)
			if not footer.text.begins_with("LB / RB") or not footer.text.contains("Tickets"):
				return _fail("rodape controle: %s" % footer.text)
			var weak := InputEventJoypadMotion.new()
			weak.axis_value = 0.2
			var key := InputEventKey.new()
			key.pressed = true
			key.keycode = KEY_Q
			_menu.call("_input", weak)
			if not footer.text.begins_with("LB / RB"):
				return _fail("analogico parado trocou dispositivo")
			_menu.call("_input", key)
			if not footer.text.begins_with("Q / E"):
				return _fail("teclado nao voltou")
			# Hover: livro marca a Coleção; chão vazio limpa.
			if str(_camp.call("hover_at", Vector2(-262, -60))) != "collection" or str(_camp.call("hovered")) != "collection":
				return _fail("hover no livro")
			if str(_camp.call("hover_at", Vector2(0, -200))) != "":
				return _fail("hover no vazio")
			# Olhos: 6 pares nos cantos escuros à vista, fora da luz do fogo e das peças.
			var spots: PackedVector2Array = _camp.call("eye_spots")
			if spots.size() != 6:
				return _fail("olhos %d" % spots.size())
			var seen := 0
			for at in spots:
				if at.x > 1.0e5:
					continue
				seen += 1
				if at.distance_to(Vector2(0, 32)) < 330.0 or _camp.call("_prop_at", at) != null:
					return _fail("olho na luz ou numa peca %s" % str(at))
			if seen == 0:
				return _fail("nenhum olho achou canto escuro")
			_scene.call("open_dex")
			_step = 1
			_wait = 0
		1:
			if _wait < 3:
				return false
			var f := root.gui_get_focus_owner()
			if f == null or int(f.get_meta("dex", -1)) != 4:
				return _fail("pokedex sem foco no parceiro: %s" % str(f))
			# Selecionar outra linha refaz a lista: o foco segue a linha escolhida.
			_scene.get("_dex").call("_select", 7)
			_step = 2
			_wait = 0
		2:
			if _wait < 3:
				return false
			var f := root.gui_get_focus_owner()
			if f == null or int(f.get_meta("dex", -1)) != 7:
				return _fail("foco perdeu a linha escolhida")
			_scene.call("back_to_title")
			_scene.call("open_gacha")
			_step = 3
			_wait = 0
		3:
			if _wait < 3:
				return false
			var f := root.gui_get_focus_owner()
			if f == null or str(f.name) != "Tirar1":
				return _fail("gacha sem foco")
			print("CAMP_T7_OK")
			quit()
			return true
	return false

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
