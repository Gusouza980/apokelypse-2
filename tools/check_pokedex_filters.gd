extends SceneTree

## Filtros da Pokédex (plano 2026-12-09-filtros-da-pokedex): situação × tipo × geração × busca × brilhante × 1ª forma dão as
## listas esperadas num save de teste; ordem por nº, nome e recém-conseguidos; contador "N de M"; LED e Limpar; o
## escolhido que some da lista vai para o parceiro (ou o primeiro); estado vazio; atalhos [S], [T], Esc e [Del]; o
## seletor de tipo conta por tipo; maestria ([M]: com / sem, só quem o jogador tem, combinada com tipo e situação, zerada
## pelo Limpar); filtrar não cria nem destrói nós.
## Uso: godot --headless --path . --script res://tools/check_pokedex_filters.gd

## Ganhos em ordem de obtenção (o último é o mais novo). 6 (Charizard), 448 (Lucario) e 25 (Pikachu, da linha do Pichu)
## são formas evoluídas.
const OWNED: Array[int] = [4, 7, 1, 25, 133, 152, 155, 158, 252, 255, 258, 393, 448, 6]
const SEEN: Array[int] = [5, 2]
const FIRE := 1 ## índice de "fire" em TYPES
const WATER := 2

var _scene: Node
var _dex: Node
var _wait := 0
var _fails := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = OWNED.duplicate()
	cfg.seen = SEEN.duplicate()
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + msg)


func _rows() -> Array[int]:
	var out: Array[int] = []
	out.assign(_dex.get("_rows_dex"))
	return out


func _count() -> String:
	return str((_dex.get("_count") as Label).text)


func _put(field: String, value: Variant) -> void:
	_dex.set(field, value)
	_dex.call("_apply_filters")


func _search(text: String) -> void:
	(_dex.get("_search") as LineEdit).text = text
	_dex.call("_apply_filters")


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	_dex.call("_unhandled_input", ev)


func _expect(label: String, want: Array[int]) -> void:
	var got := _rows()
	_check(got == want, "%s: esperava %s, veio %s" % [label, want, got.slice(0, 20)])


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	# O save (autoload) já carregou: datas de obtenção crescentes e brilhantes do 4 e do 25.
	var data: Dictionary = root.get_node("SaveGame").call("data")
	var owned: Dictionary = {}
	for k in OWNED.size():
		owned[str(OWNED[k])] = {"at": 1_760_000_000_000 + k * 1000, "from": "gacha"}
	data["owned"] = owned
	data["shiny"] = {"4": {"at": 1, "from": "gacha"}, "25": {"at": 1, "from": "gacha"}}
	# Maestria (plano maestria, seção 8): a linha do Charmander e a do Bulbasaur com a 1ª medalha do tipo principal.
	data["pmastery"] = {}
	data["pmasteryXp"] = {}
	Mastery.end_run_in(data, 4, 1600)
	Mastery.end_run_in(data, 1, 3100)
	Mastery.end_run_in(data, 7, 200)
	_scene.call("open_dex")
	_dex = _scene.get("_dex")
	_run()
	if _fails == 0:
		print("POKEDEX_FILTERS_OK")
	quit(1 if _fails > 0 else 0)
	return true


func _run() -> void:
	var list := _dex.get("_list") as Control
	var nodes := list.get_child_count()
	var total := (_dex.get("_roster") as Array).size()
	var led := _dex.get("_led") as Panel
	var clear := _dex.get("_key_clear") as Button
	# Padrão: todos, por nº, contador de possuídos, LED apagado, Limpar desligado.
	_dex.call("refresh")
	_check(_rows().size() == total and _rows()[0] == 1 and _rows()[total - 1] == 1024, "padrão: %d linhas" % _rows().size())
	_check(_count().begins_with("14 / %d" % total), "contador padrão: %s" % _count())
	_check(not bool(_dex.call("filters_busy")) and clear.disabled, "LED/Limpar no padrão")
	_check(led.get_theme_stylebox("panel") == _dex.get("_led_off"), "LED aceso sem filtro")
	# Situação.
	var own_sorted := OWNED.duplicate()
	own_sorted.sort()
	_put("_f_status", 1)
	_expect("tenho", own_sorted)
	_check(_count() == "14 de %d" % total, "contador tenho: %s" % _count())
	_check(led.get_theme_stylebox("panel") == _dex.get("_led_on") and not clear.disabled, "LED/Limpar com filtro")
	_put("_f_status", 2)
	_check(_rows().size() == total - OWNED.size() and _rows()[0] == 2, "faltam: %d" % _rows().size())
	# Tipo: só quem o jogador conhece (tem ou viu).
	_put("_f_status", 0)
	_put("_f_type", FIRE)
	_expect("fogo", [4, 5, 6, 155, 255])
	_set_gen(1)
	_expect("fogo × Kanto", [4, 5, 6])
	_check(_count() == "3 de 151", "contador fogo × Kanto: %s" % _count())
	_put("_f_status", 1)
	_expect("fogo × Kanto × tenho", [4, 6])
	_put("_f_shiny", true)
	_expect("fogo × Kanto × tenho × brilhante", [4])
	_put("_f_type", -1)
	_expect("Kanto × tenho × brilhante", [4, 25])
	_set_gen(0)
	_expect("brilhante", [4, 25])
	_put("_f_shiny", false)
	_put("_f_status", 0)
	# 1ª forma (rootsOnly): esconde Charizard, Lucario e Pikachu.
	_put("_f_status", 1)
	_put("_f_roots", true)
	var roots: Array[int] = []
	roots.assign(own_sorted.filter(func(d: int) -> bool: return d != 6 and d != 448 and d != 25))
	_expect("tenho × 1ª forma", roots)
	_put("_f_roots", false)
	_put("_f_status", 0)
	# Busca: ignora a geração; nome só de quem o jogador conhece; nº exato.
	_set_gen(2)
	_search("pika")
	_expect("busca pika em Johto", [25])
	_check(not _lit_gen(), "tecla de geração acesa durante a busca")
	_search("char")
	_expect("busca char", [4, 5, 6])
	_search("Venusaur")
	_expect("busca de quem não conhece", [])
	_search("#3")
	_expect("busca #3", [3])
	_search("25")
	_expect("busca 25 (nº exato)", [25])
	_put("_f_status", 2)
	_expect("busca 25 × faltam", [])
	_put("_f_status", 0)
	_search("char")
	_put("_f_type", WATER)
	_expect("busca char × água", [])
	_put("_f_type", -1)
	_search("")
	_check(_lit_gen(), "a tecla de Johto devia voltar a acender")
	_set_gen(0)
	# Ordem.
	_put("_f_status", 1)
	_put("_f_sort", 1)
	var names: Array[String] = []
	for d in _rows():
		names.append(_name(d))
	var sorted_names := names.duplicate()
	sorted_names.sort()
	_check(names == sorted_names and names[0] == "Bulbasaur", "ordem por nome: %s" % [names])
	_put("_f_status", 0)
	var r := _rows()
	_check(r.size() == total and r[16] == 3 and _name(r[0]) == "Bulbasaur" and _name(r[15]) == "Treecko", "nome: conhecidos primeiro, ??? depois pelo nº: %s" % [r.slice(0, 18)])
	_put("_f_status", 1)
	_put("_f_sort", 2)
	var newest := OWNED.duplicate()
	newest.reverse()
	_expect("recém-conseguidos", newest)
	_put("_f_status", 0)
	_check(_rows()[OWNED.size()] == 2, "recém: os que não tem depois, pelo nº (%d)" % _rows()[OWNED.size()])
	# Limpar zera filtros, ordem e busca; a geração fica.
	_set_gen(3)
	_put("_f_status", 1)
	_put("_f_shiny", true)
	_search("tor")
	_dex.call("clear_filters")
	_check(int(_dex.get("_f_status")) == 0 and int(_dex.get("_f_type")) == -1 and not bool(_dex.get("_f_shiny")) and not bool(_dex.get("_f_roots")) and int(_dex.get("_f_sort")) == 0 and int(_dex.get("_f_mastery")) == 0, "limpar não zerou os filtros")
	_check((_dex.get("_search") as LineEdit).text == "" and int(_dex.get("_gen")) == 3, "limpar: busca vazia e geração mantida")
	_check(not bool(_dex.call("filters_busy")) and clear.disabled and _rows()[0] == 252, "limpar: lista de Hoenn (%d)" % _rows()[0])
	_set_gen(0)
	# Seleção: o escolhido que some vai para o parceiro, se ele ficou; senão para o primeiro.
	_dex.call("_select", 7)
	_put("_f_type", FIRE)
	_check(int(_dex.get("_sel")) == 4, "escolhido sumiu (fogo): devia ir para o parceiro, foi %d" % int(_dex.get("_sel")))
	_dex.call("_select", 155)
	_put("_f_status", 2)
	_check(int(_dex.get("_sel")) == 5, "escolhido sumiu (faltam, sem o parceiro): devia ir para o 1º (5), foi %d" % int(_dex.get("_sel")))
	_check(str((_dex.get("_hero_name") as Label).text) == "Charmeleon", "a ficha devia seguir o escolhido")
	# Vazio: mantém o escolhido e mostra o aviso.
	_put("_f_shiny", true)
	_check(_rows().is_empty() and int(_dex.get("_sel")) == 5, "vazio: lista %s, escolhido %d" % [_rows(), int(_dex.get("_sel"))])
	var empty := _dex.get("_empty") as Label
	_check(empty.visible and empty.text.begins_with("Nenhum com estes filtros"), "aviso de vazio")
	_check(_count() == "0 de %d" % total, "contador vazio: %s" % _count())
	# Atalhos: [Del] limpa, [S] alterna a situação, [T] abre o seletor, Esc fecha só o seletor.
	_key(KEY_DELETE)
	_check(not bool(_dex.call("filters_busy")) and not empty.visible, "[Del] não limpou")
	_key(KEY_S)
	_check(int(_dex.get("_f_status")) == 1, "[S] → tenho")
	_key(KEY_S)
	_key(KEY_S)
	_check(int(_dex.get("_f_status")) == 0, "[S] volta a todos")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_BACK
	back.pressed = true
	_dex.call("_unhandled_input", back)
	_check(int(_dex.get("_f_status")) == 1, "Select/Back do controle → tenho")
	_dex.call("clear_filters")
	_key(KEY_T)
	var pop := _dex.get("_type_pop") as Control
	_check(pop.visible and not (_dex.get("_list_scroll") as Control).visible, "[T] devia abrir o seletor")
	var keys: Array = _dex.get("_type_keys")
	_check(keys.size() == 19 and (keys[FIRE + 1] as Button).text.ends_with(" 5") and not (keys[FIRE + 1] as Button).disabled, "seletor: fogo 5 (%s)" % (keys[FIRE + 1] as Button).text)
	_check((keys[6] as Button).disabled, "seletor: gelo (0) devia apagar")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	_dex.call("_unhandled_input", esc)
	_check(not pop.visible and _dex.is_visible_in_tree(), "Esc devia fechar só o seletor")
	(keys[WATER + 1] as Button).emit_signal("pressed")
	_expect("seletor → água", [7, 158, 258, 393])
	_dex.call("clear_filters")
	# Maestria (web menu.js:410-411): [M] cicla todos → com maestria → sem maestria; só quem o jogador tem; a medalha é
	# da linha (Charizard conta pela do Charmander; o Charmeleon só visto não entra em nenhum dos dois).
	var mkey := _dex.get("_key_mastery") as Button
	_key(KEY_M)
	_check(int(_dex.get("_f_mastery")) == 1 and mkey.text == "MAESTRIA", "[M] → com maestria (%s)" % mkey.text)
	_expect("com maestria", [1, 4, 6])
	_check(_count() == "3 de %d" % total, "contador com maestria: %s" % _count())
	_check(led.get_theme_stylebox("panel") == _dex.get("_led_on") and not clear.disabled, "LED/Limpar com maestria")
	_key(KEY_M)
	var miss: Array[int] = []
	for d in OWNED:
		if not [1, 4, 6].has(d):
			miss.append(d)
	miss.sort()
	_check(int(_dex.get("_f_mastery")) == 2 and mkey.text == "SEM MAEST.", "[M] → sem maestria (%s)" % mkey.text)
	_expect("sem maestria", miss)
	_put("_f_type", FIRE)
	_expect("sem maestria × fogo", [155, 255])
	_put("_f_mastery", 1)
	_expect("com maestria × fogo", [4, 6])
	_put("_f_status", 2)
	_expect("com maestria × faltam", [])
	_dex.call("clear_filters")
	_check(int(_dex.get("_f_mastery")) == 0 and mkey.text == "MAESTRIA" and not bool(_dex.call("filters_busy")), "Limpar zera a maestria")
	_key(KEY_M)
	_key(KEY_M)
	_key(KEY_M)
	_check(int(_dex.get("_f_mastery")) == 0, "[M] volta a todos")
	_dex.call("clear_filters")
	# Nenhum nó novo na lista virtual.
	_check(list.get_child_count() == nodes and (_dex.get("_pool") as Array).size() == 24, "filtrar mudou os nós da lista: %d → %d" % [nodes, list.get_child_count()])


func _set_gen(g: int) -> void:
	_dex.call("_set_gen", g)


func _lit_gen() -> bool:
	var keys: Array = _dex.get("_tab_buttons")
	var g := int(_dex.get("_gen"))
	var box := (keys[g] as Button).get_theme_stylebox("normal") as StyleBoxFlat
	return box.bg_color == Color("4aa6ff")


func _name(dex: int) -> String:
	return str((_dex.get("_by_dex") as Dictionary).get(dex, {}).get("name", ""))
