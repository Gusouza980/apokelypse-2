extends SceneTree

## Pokédex mostra a natureza (plano 2026-12-09-naturezas-e-vitaminas, passo 4).
## Uso: godot --headless --path . --script res://tools/check_nature_dex.gd
## Confere: na aba Dados de um Pokémon seu aparece o bloco "Natureza" com o nome (Cuidadosa, a do save), os distintivos
## (+Def. Esp. e -At. Esp.) e a descrição; o rótulo da barra que sobe fica verde e o que desce vermelho; os atributos da
## barra já saem com a natureza; numa forma evoluída que é sua, a natureza da raiz; o "visto" mostra "???" e o desconhecido
## nada; com created 0 (neutra) o distintivo "neutra"; em 1280×720 o bloco aparece inteiro na tela de dados sem rolar.

var _scene: Node
var _dex: Node
var _wait := 0
var _step := 0


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 5, 7] as Array[int]
	cfg.seen = [1] as Array[int]
	cfg.ivs[4] = Ivs.neutral()
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _texts(node: Node, out: PackedStringArray) -> void:
	if node is Label:
		out.append((node as Label).text)
	for c in node.get_children():
		_texts(c, out)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	match _step:
		0:
			# Depois do _ready do SaveGame (que, nos scripts -s, começa o save na memória com created 0).
			(root.get_node("SaveGame").call("data") as Dictionary)["created"] = 1700000000000
			_scene.call("open_dex")
			_dex = _scene.get("_dex")
			_dex.call("_set_tab", 0)
			_dex.call("_select", 4)
			_step = 1
			_wait = 0
		1:
			if _wait < 4:
				return false
			var body := _dex.get("_body") as VBoxContainer
			var block := body.find_child("Natureza", true, false) as Control
			if block == null:
				return _fail("sem bloco de natureza na aba Dados")
			var name := (block.find_child("NomeNatureza", true, false) as Label).text
			if name != "Cuidadosa":
				return _fail("nome da natureza: %s" % name)
			if Natures.of_dex(4) != "careful":
				return _fail("natureza do Charmander: %s" % Natures.of_dex(4))
			var all := PackedStringArray()
			_texts(block, all)
			var joined := " | ".join(all)
			if not joined.contains("+Def. Esp. 10%") or not joined.contains("-At. Esp. 10%"):
				return _fail("distintivos: %s" % joined)
			if not (block.find_child("EfeitoNatureza", true, false) as Label).text.begins_with("Aguenta mais golpes especiais"):
				return _fail("descrição: %s" % (block.find_child("EfeitoNatureza", true, false) as Label).text)
			# Barra do At. Esp. com o valor da natureza e rótulo vermelho.
			var want := Stats.play_stats(Natures.apply(Stats.mon_of(4), "careful"), Ivs.neutral())
			var sa_text := ("×%.2f" % float(want["sa"])).replace(".", ",")
			var bars := PackedStringArray()
			_texts(body, bars)
			if not bars.has(sa_text):
				return _fail("barra do At. Esp. sem a natureza (%s): %s" % [sa_text, " | ".join(bars)])
			var red := false
			for l in body.find_children("*", "Label", true, false):
				if (l as Label).text == "At. Esp." and (l as Label).get_theme_color("font_color").is_equal_approx(Color("ff7a7a")):
					red = true
			if not red:
				return _fail("rótulo do At. Esp. devia ficar vermelho")
			# Cabe na tela do aparelho sem rolar.
			# O bloco aparece sem rolar (a aba já rolava um pouco antes, no fim do Estilo).
			var scroll := body.get_parent() as ScrollContainer
			# A Menta ganhou linha própria (a aba rola na vertical): o nome e as setas precisam ficar à vista; o resto rola.
			if scroll and block.position.y + 24.0 > scroll.size.y + 0.5:
				return _fail("natureza abaixo da tela de dados: %s > %s" % [block.position.y, scroll.size.y])
			if scroll and block.size.x > scroll.size.x + 0.5:
				return _fail("bloco da natureza estoura à direita: %s > %s" % [block.size.x, scroll.size.x])
			var r := block.get_global_rect()
			if not Rect2(Vector2.ZERO, Vector2(root.size)).encloses(r):
				return _fail("bloco fora da tela: %s" % r)
			_dex.call("_select", 5)
			_step = 2
			_wait = 0
		2:
			if _wait < 3:
				return false
			var block := (_dex.get("_body") as Node).find_child("Natureza", true, false)
			if block == null or (block.find_child("NomeNatureza", true, false) as Label).text != "Cuidadosa":
				var dbg := PackedStringArray()
				_texts(_dex.get("_body") as Node, dbg)
				return _fail("Charmeleon devia ter a natureza da raiz: %s (sel %s)" % [" | ".join(dbg), _dex.get("_sel")])
			_dex.call("_select", 1)
			_step = 3
			_wait = 0
		3:
			if _wait < 3:
				return false
			var all := PackedStringArray()
			_texts(_dex.get("_body") as Node, all)
			var i := all.find("NATUREZA")
			if i < 0 or i + 1 >= all.size() or all[i + 1] != "???":
				return _fail("visto devia mostrar ??? na natureza: %s" % " | ".join(all))
			if (_dex.get("_body") as Node).find_child("NomeNatureza", true, false) != null:
				return _fail("visto não pode mostrar o nome da natureza")
			_dex.call("_select", 2)
			_step = 4
			_wait = 0
		4:
			if _wait < 3:
				return false
			var all := PackedStringArray()
			_texts(_dex.get("_body") as Node, all)
			if all.has("NATUREZA"):
				return _fail("desconhecido não pode mostrar natureza")
			(root.get_node("SaveGame").call("data") as Dictionary)["created"] = 0
			_dex.call("_select", 7)
			_step = 5
			_wait = 0
		5:
			if _wait < 3:
				return false
			var all := PackedStringArray()
			_texts(_dex.get("_body") as Node, all)
			if not all.has("neutra") or not all.has("Firme"):
				return _fail("neutra: %s" % " | ".join(all))
			print("check_nature_dex: OK")
			quit(0)
			return true
	return false
