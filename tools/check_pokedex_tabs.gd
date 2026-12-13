extends SceneTree

## Abas da Pokédex (planos pokedex-dispositivo, T3, e ivs-e-bolas-do-gacha, T8): Dados (6 barras de segmentos
## com Defesa e Def. Esp., o IV de cada atributo, a nota total e o estilo), Golpes
## (golpe inicial e os aprendíveis com emblema), Evolução (linha evolutiva), Mega (megaevolucao M4), Maestria (maestria, seção 8); [Q]/[E] trocam com volta
## nas pontas; ←→ numa linha da lista também; a aba fica ao trocar de Pokémon; quem você não tem
## mostra só "Registro incompleto".

var _scene: Node
var _dex: Node
var _step := 0
var _wait := 0

func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	_dex._unhandled_input(e)

func _texts() -> Array[String]:
	var out: Array[String] = []
	for n in (_dex.get("_body") as Node).find_children("*", "Label", true, false):
		out.append((n as Label).text)
	return out

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	match _step:
		0:
			_scene.call("open_dex")
			_dex = _scene.get("_dex")
			_step = 1
			_wait = 0
		1:
			if _wait < 3:
				return false
			var cfg: Node = root.get_node("RunConfig")
			cfg.ivs[1] = PackedInt32Array([31, 0, 20, 14, 7, 31])
			_dex.call("_select", 1)
			var t := _texts()
			if int(_dex.get("_tab")) != 0 or not t.has("ATRIBUTOS E IVS (0 A 31)") or not t.has("Vida") or not t.has("Velocidade"):
				return _fail("aba Dados: %s" % str(t))
			# Seis atributos (com Defesa e Def. Esp.), os valores já com os IVs (Bulbasaur, IV de vida 31:
			# 90 vira 122) e o IV de cada um, mais a nota total.
			for want in ["Ataque", "At. Esp.", "Defesa", "Def. Esp.", "IV total", "IV 31", "IV 0", "IV 20", "IV 14", "IV 7", "122", "%d%%" % Ivs.pct(PackedInt32Array([31, 0, 20, 14, 7, 31]))]:
				if not t.has(want):
					return _fail("aba Dados sem '%s': %s" % [want, str(t)])
			# [Q] volta da primeira para a última (Visual, plano skins-e-shinies-do-web F3: os cartões de aparência), outro [Q]
			# vai para Maestria (plano maestria seção 8: Grama e Veneno do Bulbasaur), outro para Mega (plano megaevolucao M4:
			# Bulbasaur não tem mega); [E] [E] [E] voltam para Dados.
			_key(KEY_Q)
			t = _texts()
			if int(_dex.get("_tab")) != 5 or not t.has("NORMAL"):
				return _fail("Q não foi para Visual: %s" % str(t))
			_key(KEY_Q)
			t = _texts()
			if int(_dex.get("_tab")) != 4 or not t.has("GRAMA") or not t.has("VENENO") or not t.has("Nv. 0 / 30"):
				return _fail("Q não foi para Maestria: %s" % str(t))
			_key(KEY_Q)
			if int(_dex.get("_tab")) != 3 or not _texts().has("MEGAEVOLUÇÃO"):
				return _fail("Q não foi para Mega: %s" % str(_texts()))
			_key(KEY_E)
			_key(KEY_E)
			_key(KEY_E)
			if int(_dex.get("_tab")) != 0:
				return _fail("E não voltou para Dados")
			# Golpes: o inicial (Chicote de Vinha) e um aprendível por linha com emblema.
			_dex.call("_set_tab", 1)
			t = _texts()
			var learn: Array = _dex.call("_learnable", ["grass", "poison"])
			if not t.has("GOLPE INICIAL") or not t.has("Chicote de Vinha") or learn.is_empty():
				return _fail("aba Golpes: %s" % str(t))
			var icons := (_dex.get("_body") as Node).find_children("*", "TextureRect", true, false)
			# Mais os que aprende por MT (Loja Kecleon, plano 2026-12-09-loja-kecleon), apagados embaixo.
			var by_tm := KecleonShop.learnable(root.get_node("SaveGame").call("data"), 1).size()
			if icons.size() != learn.size() + 1 + by_tm:
				return _fail("emblemas %d, golpes %d + inicial + %d por MT" % [icons.size(), learn.size(), by_tm])
			# A aba fica ao trocar de Pokémon.
			_dex.call("_select", 7)
			if int(_dex.get("_tab")) != 1 or not _texts().has("Jato d'Água"):
				return _fail("aba não ficou em Golpes ao trocar de Pokémon")
			# → numa linha da lista vai para a próxima aba.
			var row: Button = null
			for r: Button in _dex.get("_pool"):
				if r.visible and int(r.get_meta("dex", -1)) == 7:
					row = r
			var right := InputEventAction.new()
			right.action = "ui_right"
			right.pressed = true
			_dex.call("_row_input", right)
			if row == null or int(_dex.get("_tab")) != 2:
				return _fail("→ na lista não trocou a aba")
			# Quem você não tem: só o aviso.
			_dex.call("_select", 5)
			t = _texts()
			if t.size() != 1 or not t[0].begins_with("Registro incompleto"):
				return _fail("não possuído: %s" % str(t))
			print("POKEDEX_TABS_OK")
			quit()
			return true
	return false
