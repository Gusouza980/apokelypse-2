extends SceneTree

## Visual dos altares, fontes e armadilhas (plano 2026-12-08-altares-fontes-armadilhas, P3): cada peça desenha (as 4
## cores de altar, a fonte, os 3 tipos de armadilha), a fonte cheia e a seca se desenham diferente, o altar apagado
## difere do aceso, o poder aparece na HUD com o nome e a contagem, o aro do poder liga e desliga com o poder e o
## estouro de cada armadilha nasce e se apaga sozinho (nenhum nó sobra). Os desenhos em si são conferidos nas
## capturas (tools/capture_specials_p3.gd); aqui, sem janela, valem os contadores e o estado do último desenho.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_specials_ui_p3.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		(load("res://scripts/special_field.gd") as GDScript).set("mode", 0)
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _piece(path: String, variant: int, tile: Vector2i) -> Node2D:
	var n := Node2D.new()
	n.set_script(load(path))
	_scene.add_child(n)
	n.call("setup", variant, tile)
	return n


func _frames(n: int) -> void:
	for k in n:
		await physics_frame
		await process_frame


func _run() -> void:
	await _frames(5)
	var sp: GDScript = load("res://scripts/specials.gd")
	sp.call("ensure")
	var names: Array = sp.get("power_name")
	var player: Node2D = _scene.get_node("Charmander")
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
	var me := player.global_position
	var t0 := Vector2i(floori(me.x / 32.0), floori(me.y / 32.0))
	# Peças de cada variante perto do jogador (na tela: as que animam só animam perto dela).
	var altars: Array[Node2D] = []
	for v in 4:
		altars.append(_piece("res://scripts/altar.gd", v, t0 + Vector2i(-6 + v * 4, -4)))
	var traps: Array[Node2D] = []
	for v in 3:
		var t := _piece("res://scripts/trap.gd", v, t0 + Vector2i(-6 + v * 6, 5))
		t.set_physics_process(false)
		traps.append(t)
	var spring := _piece("res://scripts/spring.gd", 0, t0 + Vector2i(9, 0))
	await _frames(3)
	for v in 4:
		_check(int(altars[v].get("draws")) > 0 and bool(altars[v].get("drawn_lit")), "o altar %d desenha aceso" % v)
	for v in 3:
		_check(int(traps[v].get("draws")) > 0, "a armadilha %d desenha" % v)
	_check(int(spring.get("draws")) > 0, "a fonte desenha")
	# Fonte cheia × seca: a água se redesenha com a carga.
	_check(absf(float(spring.get("drawn_charge")) - 1.0) < 0.02, "a fonte cheia desenha a água cheia (%.2f)" % spring.get("drawn_charge"))
	var before := int(spring.get("draws"))
	spring.set("charge", 0.05)
	await _frames(20)
	var dry := float(spring.get("drawn_charge"))
	_check(int(spring.get("draws")) > before and dry < float(sp.get("spring_show_full")), "a fonte seca desenha a água baixa (%.2f)" % dry)
	spring.set("charge", 0.5)
	await _frames(20)
	_check(absf(float(spring.get("drawn_charge")) - 0.5) < 0.03, "a volta da carga aparece no desenho (%.2f)" % spring.get("drawn_charge"))
	# Altar: tocar apaga, acende o aro, o clarão e a HUD.
	var hud: Node = _scene.get_node("HUD")
	var piece: Control = hud.call("piece", "Buffs")
	_check(piece != null and not piece.visible, "o painel de buffs existe e começa escondido")
	var altar := altars[2]
	var drawn := int(altar.get("draws"))
	player.global_position = altar.global_position + Vector2(0, 26.0)
	await _frames(4)
	_check(bool(altar.get("used")) and int(altar.get("draws")) > drawn and not bool(altar.get("drawn_lit")), "o altar apagado se redesenha apagado")
	_check(get_nodes_in_group("special_burst").size() == 1, "o toque no altar solta o clarão")
	var ring: Node2D = player.get_node_or_null("PowerRing")
	_check(ring != null and bool(ring.get("active")) and ring.is_processing(), "o aro do poder acende")
	var texts: Array = piece.call("chip_texts")
	var secs0: int = (piece.call("chip_secs") as PackedInt32Array)[0] if not texts.is_empty() else -1
	_check(piece.visible and not texts.is_empty() and str(texts[0]).begins_with(str(names[2]).to_upper() + "|") and secs0 > 0, "a HUD mostra o poder com a contagem (%s)" % str(texts))
	await _frames(70)
	var secs1: int = (piece.call("chip_secs") as PackedInt32Array)[0]
	_check(secs1 > 0 and secs1 < secs0, "a contagem anda (%d -> %d)" % [secs0, secs1])
	# Fim do poder: aro e cápsula somem.
	player.set("power_t", 0.01)
	await _frames(30)
	_check(int(player.get("power")) == -1, "o poder acabou")
	_check(not bool(ring.get("active")) and not ring.is_processing(), "o aro apaga e para")
	_check(not piece.visible, "o painel some")
	await _frames(60)
	_check(get_nodes_in_group("special_burst").is_empty(), "o clarão do altar some sozinho")
	# Estouros: pisar em cada armadilha.
	for v in 3:
		traps[v].set_physics_process(true)
		player.set("hp", float(player.get("max_hp")))
		player.global_position = traps[v].global_position - Vector2(0, 8.0)
		await _frames(3)
		_check(not is_instance_valid(traps[v]) or traps[v].is_queued_for_deletion(), "a armadilha %d estourou" % v)
		player.global_position = me
		await _frames(2)
	var bursts := get_nodes_in_group("special_burst")
	var kinds := {}
	for b in bursts:
		kinds[int(b.get("kind"))] = true
	_check(bursts.size() == 3 and kinds.size() == 3, "os 3 estouros nascem, um de cada tipo (%d)" % bursts.size())
	var layers := 0
	for b in bursts:
		layers += b.get_child_count()
	_check(layers >= 4, "os estouros têm camadas de desenho (%d)" % layers)
	await _frames(150)
	_check(get_nodes_in_group("special_burst").is_empty(), "os estouros somem sozinhos")
	for b in bursts:
		_check(not is_instance_valid(b), "nenhum nó de estouro sobra")
	_done = true
	_finish()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("SPECIALS_UI_P3_OK")
		quit(0)
