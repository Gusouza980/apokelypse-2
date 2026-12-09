extends SceneTree

## Coleção do acampamento (plano acampamento-inicio, T5): livro e gacha do cenário abrem as
## telas, fechar volta para a aba Coleção com o foco no que abriu, a troca de parceiro só
## aparece ao fechar a Pokédex e os contadores batem com o RunConfig.

var _scene: Node
var _step := 0
var _wait := 0
var _menu: Node
var _camp: Node

func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1] as Array[int]
	cfg.tickets = 3
	cfg.tickets_ten = 1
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
			var counts := str((_menu.find_child("ContagemDex", true, false) as Label).text)
			if counts != "2 / 969":
				return _fail("contagem dex %s" % counts)
			if not str((_menu.find_child("ContagemGacha", true, false) as Label).text).begins_with("3"):
				return _fail("contagem gacha")
			# Clique no livro (pé em -262,-44): abre a Pokédex direto, a partir de Jogar.
			if not bool(_camp.call("click_at", Vector2(-262, -60))):
				return _fail("clique no livro errou")
			if not _scene.get("_dex").visible or str(_scene.call("current_tab")) != "collection":
				return _fail("livro nao abriu a pokedex na colecao")
			# Troca de parceiro com a Pokédex aberta: o mundo espera o fechar.
			root.get_node("RunConfig").choose_partner(1)
			_scene.get("_dex").emit_signal("partner_changed")
			if int(_camp.call("partner_dex")) != 4:
				return _fail("parceiro trocou atras da pokedex")
			_scene.call("back_to_title")
			if int(_camp.call("partner_dex")) != 1 or _scene.get("_dex").visible:
				return _fail("fechar nao trouxe o parceiro novo")
			_step = 1
			_wait = 0
		1:
			var focus := root.gui_get_focus_owner()
			if focus == null or str(focus.name) != "Pokedex":
				return _fail("foco nao voltou para pokedex: %s" % str(focus))
			# Clique em pixel transparente ao lado do gacha não acerta nada; no corpo, abre.
			if bool(_camp.call("click_at", Vector2(-222, -124))):
				return _fail("pixel vazio contou como clique")
			if not bool(_camp.call("click_at", Vector2(-196, -60))) or not _scene.get("_gacha").visible:
				return _fail("gacha do cenario nao abriu")
			_scene.call("back_to_title")
			_step = 2
			_wait = 0
		2:
			var focus := root.gui_get_focus_owner()
			if focus == null or str(focus.name) != "Gacha":
				return _fail("foco nao voltou para gacha")
			# Peça de lugar fechado só troca a aba.
			_camp.call("click_at", Vector2(240, 150))
			if str(_scene.call("current_tab")) != "journal" or _scene.get("_screens").visible:
				return _fail("mural nao levou ao diario")
			print("CAMP_T5_OK")
			quit()
			return true
	return false

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
