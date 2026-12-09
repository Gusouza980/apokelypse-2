extends SceneTree

## Pokédex com formas "vistas" (plano 2026-12-03-companheiros-captura, T6): uma forma que o jogador só viu (companheiro
## capturado ou evoluído na run) aparece colorida e com nome, com o selo "VISTO" na lista e na tela, sem atributos nem
## IVs e sem poder virar parceiro; o contador segue contando só os possuídos e acrescenta "· N vistos"; quem não foi
## visto continua silhueta e "???". Uso: godot --headless --path . --script res://tools/check_pokedex_seen.gd

var _scene: Node
var _dex: Node
var _wait := 0
var _step := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 7] as Array[int]
	cfg.seen = [] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _row(dex: int) -> Button:
	for row: Button in (_dex.get("_pool") as Array):
		if row.visible and int(row.get_meta("dex", -1)) == dex:
			return row
	return null


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var cfg: Node = root.get_node("RunConfig")
	match _step:
		0:
			# Visto depois de a Pokédex já estar montada (como ao voltar de uma run): abrir relê a coleção.
			cfg.call("note_seen", 2)
			cfg.call("note_seen", 3)
			_scene.call("open_dex")
			_dex = _scene.get("_dex")
			_dex.call("_select", 3)
			_step = 1
			_wait = 0
		1:
			if _wait < 3:
				return false
			var count := str((_dex.get("_count") as Label).text)
			if not count.begins_with("2 / ") or not count.ends_with("· 2 vistos"):
				return _fail("contador: %s" % count)
			var seen_row := _row(3)
			if seen_row == null:
				return _fail("linha do 003 não está visível")
			if (seen_row.get_node("Nome") as Label).text != "Venusaur" or (seen_row.get_node("Mini") as TextureRect).material != null:
				return _fail("visto deveria estar colorido e com nome: %s" % (seen_row.get_node("Nome") as Label).text)
			if not (seen_row.get_node("Visto") as Label).visible:
				return _fail("linha do visto sem o selo VISTO")
			var unknown := _row(1)
			if unknown == null or (unknown.get_node("Nome") as Label).text != "???" or (unknown.get_node("Mini") as TextureRect).material == null:
				return _fail("o 001 (nem visto nem possuído) deveria seguir silhueta e ???")
			if (unknown.get_node("Visto") as Label).visible or (_row(4).get_node("Visto") as Label).visible:
				return _fail("selo VISTO em quem não é só visto")
			# Ficha do visto: nome, tipos e sprite colorido, selo na tela, sem IVs e sem escolher como parceiro.
			if str((_dex.get("_hero_name") as Label).text) != "Venusaur" or (_dex.get("_hero_sprite") as TextureRect).material != null:
				return _fail("tela do visto: %s" % (_dex.get("_hero_name") as Label).text)
			if not (_dex.get("_hero_seen") as Label).visible:
				return _fail("tela do visto sem o selo")
			var pick := _dex.get("_pick") as Button
			if not pick.disabled or not pick.text.begins_with("Só visto"):
				return _fail("botão do visto: %s (desligado %s)" % [pick.text, pick.disabled])
			for n in (_dex.get("_body") as Node).find_children("*", "Label", true, false):
				if (n as Label).text.to_upper().contains("IV TOTAL") or (n as Label).text.to_upper().begins_with("ATRIBUTOS E IVS"):
					return _fail("o visto mostra IVs")
			# Quem o jogador tem: sem selo, com IVs.
			_dex.call("_select", 4)
			if (_dex.get("_hero_seen") as Label).visible:
				return _fail("selo VISTO no Charmander (possuído)")
			# Um não visto: silhueta e ???.
			_dex.call("_select", 1)
			if str((_dex.get("_hero_name") as Label).text) != "???" or (_dex.get("_hero_sprite") as TextureRect).material == null:
				return _fail("não visto deveria ser silhueta")
			print("POKEDEX_SEEN_OK")
			quit()
			return true
	return false
