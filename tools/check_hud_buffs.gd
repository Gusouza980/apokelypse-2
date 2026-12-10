extends SceneTree

## Painel de buffs ativos na HUD (plano 2026-12-11-correcoes-2, item 3).
## Uso: godot --headless --path . --script res://tools/check_hud_buffs.gd
## Abre a clareira e confere: sem buff o painel some; poder de altar, potenciador lançado (Dança das Asas), X Velocidade e
## Escudo dão uma ficha cada, na ordem fixa, com tempo > 0 e o efeito curto; parado, não redesenha; ao acabar o tempo as
## fichas somem; com mais de MAX_CHIPS efeitos aparece a ficha "+n"; e o painel não cobre as outras peças em 1280 × 720.

var _fail := ""
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _run() -> void:
	await process_frame
	root.get_node("SaveGame").call("use_memory_defaults")
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 6:
		await physics_frame
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
		horde.set_process(false)
	var hud: Node = scene.get_node("HUD")
	var panel: Node = hud.call("piece", "Buffs")
	_check(panel != null, "peça Buffs ausente")
	if panel == null:
		_finish()
		return
	hud.call("_process", 0.016)
	_check((panel.call("chip_texts") as Array).is_empty() and not (panel as Control).visible, "sem buff o painel devia sumir: %s" % str(panel.call("chip_texts")))

	# Quatro fontes: altar, potenciador, X Velocidade e Escudo.
	player.call("add_power", 0)
	var bag: Node = player.get_node("MoveBag")
	bag.call("try_add_buff", "quiver-dance")
	(player.get("buffs") as Buffs).cast(bag.call("get_move", "quiver-dance"))
	player.call("add_xspeed", 8.0)
	player.call("add_shield", 5.0)
	hud.call("_process", 0.016)
	var texts: Array = panel.call("chip_texts")
	var secs: PackedInt32Array = panel.call("chip_secs")
	print("fichas: ", texts)
	_check(texts.size() == 6, "esperava 6 fichas (a Dança das Asas tem 3 efeitos): %s" % str(texts))
	if texts.size() == 6:
		_check(str(texts[0]).begins_with(Specials.power_name[0].to_upper() + "|"), "1ª ficha não é o poder do altar: %s" % texts[0])
		_check(str(texts[1]).begins_with("DANÇA DAS ASAS|") and str(texts[1]).contains("|×1|"), "2ª ficha não é a Dança das Asas ×1: %s" % texts[1])
		_check(str(texts[1]).contains("ATQ ESP +8%"), "efeito da Dança das Asas: %s" % texts[1])
		_check(str(texts[2]).begins_with("DANÇA DAS ASAS|") and str(texts[3]).begins_with("DANÇA DAS ASAS|") and str(texts[2]) != str(texts[1]), "um efeito por ficha: %s %s" % [texts[2], texts[3]])
		_check(str(texts[4]).contains("RECARGA -"), "5ª ficha não é a X Velocidade: %s" % texts[4])
		_check(str(texts[5]).contains("INVULNERÁVEL"), "6ª ficha não é o Escudo: %s" % texts[5])
		for s in secs:
			_check(s > 0, "ficha sem tempo: %s" % str(secs))
	_check((panel as Control).visible, "painel com buffs devia aparecer")
	# Segundo lançamento: ×2 e o efeito dobra.
	(player.get("buffs") as Buffs).cast(bag.call("get_move", "quiver-dance"))
	hud.call("_process", 0.016)
	texts = panel.call("chip_texts")
	_check(texts.size() == 6 and str(texts[1]).contains("|×2|") and str(texts[1]).contains("ATQ ESP +16%"), "acúmulo ×2: %s" % str(texts))

	# Custo do tique com 4 fichas (lê o jogador, monta a assinatura, compara segundos e fio).
	var t0 := Time.get_ticks_usec()
	for k in 2000:
		panel.call("tick", 0.0)
	print("tique do painel com 4 fichas: %.2f µs" % (float(Time.get_ticks_usec() - t0) / 2000.0))

	# Parado: sem redesenho (mesmo segundo, mesmo degrau do fio, fora do piscar).
	var before := int(panel.get("redraws"))
	hud.call("_process", 0.0)
	hud.call("_process", 0.0)
	_check(int(panel.get("redraws")) == before, "redesenhou sem nada mudar (%d → %d)" % [before, int(panel.get("redraws"))])

	# O tempo anda: o rótulo dos segundos desce.
	var first: int = (panel.call("chip_secs") as PackedInt32Array)[5]
	player.set("shield_t", 2.2)
	hud.call("_process", 0.016)
	_check((panel.call("chip_secs") as PackedInt32Array)[5] == 3 and first == 5, "segundos do Escudo: %d → %d" % [first, (panel.call("chip_secs") as PackedInt32Array)[5]])

	# Tudo acaba: as fichas somem.
	player.set("power_t", 0.0)
	player.set("power", -1)
	player.set("xspeed_t", 0.0)
	player.set("shield_t", 0.0)
	(player.get("buffs") as Buffs).tick(100.0)
	hud.call("_process", 0.016)
	_check((panel.call("chip_texts") as Array).is_empty() and not (panel as Control).visible, "fichas seguiram depois do fim: %s" % str(panel.call("chip_texts")))

	# Clima a favor do tipo do jogador (Sol e Fogo) e um condicional (Chama, vida abaixo de 1/3), sem tempo.
	Weather.start("sun", 60.0, true)
	player.set("hp", float(player.get("max_hp")) * 0.2)
	hud.call("_process", 0.016)
	texts = panel.call("chip_texts")
	secs = panel.call("chip_secs")
	_check(texts.size() == 2 and str(texts[0]).contains("FOGO +50%") and str(texts[1]).begins_with("CHAMA|") and secs[1] == -1,
			"clima a favor e Chama: %s %s" % [str(texts), str(secs)])
	Weather.stop()
	Weather.clear()
	player.set("hp", float(player.get("max_hp")))
	hud.call("_process", 0.016)
	_check((panel.call("chip_texts") as Array).is_empty(), "clima/Chama seguiram: %s" % str(panel.call("chip_texts")))

	# Muitos ao mesmo tempo: MAX_CHIPS − 1 fichas e a "+n".
	player.call("add_power", 1)
	player.call("add_xspeed", 8.0)
	player.call("add_shield", 5.0)
	player.call("frenzy_hit")
	player.call("add_leaf_shield", 2)
	player.call("extreme_boost")
	SiteBoon.grant("fairy", 0.3, 0.1, 30.0, "Dança da Lua")
	(player.get("buffs") as Buffs).cast(bag.call("get_move", "quiver-dance"))
	hud.call("_process", 0.016)
	texts = panel.call("chip_texts")
	var max_chips := int(panel.get("MAX_CHIPS"))
	_check(texts.size() == max_chips and str(texts.back()).begins_with("+"), "ficha +n: %s" % str(texts))
	_check(str(texts[1]).begins_with("DANÇA DA LUA|") and str(texts[1]).contains("FADA +30%"), "bênção do local: %s" % str(texts[1]))
	_check(str(texts[2]).begins_with("DANÇA DA LUA|") and str(texts[2]).contains("OUTROS +10%"), "a bênção tem uma ficha por bônus: %s" % str(texts[2]))

	# Não cobre as outras peças em 1280 × 720 (Grande).
	var rect := (panel as Control).get_global_rect()
	_check(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(rect), "painel fora da tela %s" % str(rect))
	for name: String in ["PartnerCard", "Clock", "Dock", "Actives", "Held", "Weather", "Mega", "Bosses"]:
		var other := hud.call("piece", name) as Control
		if other != null and other.visible:
			_check(not other.get_global_rect().intersects(rect), "painel sobre %s (%s × %s)" % [name, str(rect), str(other.get_global_rect())])
	# O aviso de medalha (quando entra) fica acima do painel.
	var medal_bottom := float((load("res://scripts/hud_medal.gd") as GDScript).get_script_constant_map()["TOP"]) \
			+ float((load("res://scripts/hud_medal.gd") as GDScript).get_script_constant_map()["H"])
	var top := (panel as Control).position.y # nas unidades das peças (a raiz escala as duas igual)
	_check(top >= medal_bottom, "painel sob o aviso de medalha (%.0f < %.0f)" % [top, medal_bottom])
	SiteBoon.reset()
	_finish()


func _finish() -> void:
	if _fail != "":
		push_error(_fail)
		print("HUD_BUFFS FALHOU: ", _fail)
	else:
		print("HUD_BUFFS_OK")
	_done = true


func _check(ok: bool, what: String) -> void:
	if not ok and _fail == "":
		_fail = "buffs: " + what
