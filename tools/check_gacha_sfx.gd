extends SceneTree

## Sons do gacha (plano 2026-12-10-correcoes-pos-release, item 7). O som fica desligado em headless (Sfx.on), então o check liga a
## contagem `Sfx.record` e confere, pelo número de disparos de cada efeito: sem tickets = ERROR; tiragem única de um brilhante
## novo = manivela (CLICK), cápsula caindo (BALL), tremor (SHAKE), abertura da bola (SELECT/CONFIRM/CHEST), SHINY e SHINY_GET;
## tiragem de 10 = um som por casa revelada (SELECT/CHEST/SHINY, 10 no total contando a melhor) e moedas (COIN) dos repetidos;
## escolher o IV no cartão = CONFIRM.
## Uso: godot --headless --path . --script res://tools/check_gacha_sfx.gd

var _fail := ""
var _started := false
var _done := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _count(id: int) -> int:
	return Sfx.counts[id] if Sfx.counts.size() > id else 0


func _wait_done(gacha: Node) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(gacha.get("_done")) and Time.get_ticks_msec() - t0 < 30000:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.get_node("Rng").set("fixed_seed", 3)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("dex", 4)
	cfg.set("tickets", 0)
	cfg.set("tickets_ten", 0)
	Sfx.record = true
	Sfx.counts = PackedInt32Array()
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(3)
	title.call("open_gacha")
	var gacha: Node = title.get("_gacha")
	await _frames(2)
	var click0 := _count(Sfx.CLICK) # o gancho global dos menus (AudioDirector) pode tocar CLICK/HOVER nos botões: conta só a diferença
	gacha.call("_spin", 1)
	_check(_count(Sfx.ERROR) == 1, "sem tickets: ERROR (%d)" % _count(Sfx.ERROR))
	# Tiragem única: um brilhante novo.
	root.get_node("Balance").set("gacha_shiny_chance", 1.0)
	cfg.set("tickets", 11)
	gacha.call("_spin", 1)
	await _wait_done(gacha)
	_check(bool(gacha.get("_done")), "a cena do ×1 terminou")
	_check(_count(Sfx.CLICK) - click0 >= 3, "manivela: estalos (%d)" % _count(Sfx.CLICK))
	_check(_count(Sfx.BALL) == 1, "cápsula caindo: BALL (%d)" % _count(Sfx.BALL))
	_check(_count(Sfx.SHAKE) == 1, "tremor da cápsula: SHAKE (%d)" % _count(Sfx.SHAKE))
	_check(_count(Sfx.SELECT) + _count(Sfx.CONFIRM) + _count(Sfx.CHEST) >= 1, "abertura da bola")
	_check(_count(Sfx.SHINY) == 1 and _count(Sfx.SHINY_GET) == 1, "brilhante novo: SHINY e SHINY_GET (%d, %d)" % [_count(Sfx.SHINY), _count(Sfx.SHINY_GET)])
	gacha.call("_advance")
	await _frames(2)
	# Tiragem de 10, sem brilhante: uma casa = um som; repetidos pagam moedas.
	root.get_node("Balance").set("gacha_shiny_chance", 0.0)
	var reveal0 := _count(Sfx.SELECT) + _count(Sfx.CHEST) + _count(Sfx.SHINY)
	var open0 := _count(Sfx.CONFIRM)
	var ball0 := _count(Sfx.BALL)
	gacha.call("_spin", 10)
	await _wait_done(gacha)
	await _frames(2)
	_check(bool(gacha.get("_done")), "a cena do ×10 terminou")
	var reveals := _count(Sfx.SELECT) + _count(Sfx.CHEST) + _count(Sfx.SHINY) - reveal0 + (_count(Sfx.CONFIRM) - open0)
	_check(reveals >= 10, "um som por casa revelada (+ a abertura da melhor): %d" % reveals)
	_check(_count(Sfx.BALL) - ball0 == 1, "as 10 cápsulas caem juntas: um BALL (%d)" % (_count(Sfx.BALL) - ball0))
	var refund := 0
	for item: Dictionary in gacha.get("_items"):
		refund += int(item["refund"])
	if refund > 0:
		await _frames(120)
		_check(_count(Sfx.COIN) >= 1, "moedas dos repetidos: COIN (%d)" % _count(Sfx.COIN))
	var confirm0 := _count(Sfx.CONFIRM)
	gacha.set("_iv_item", (gacha.get("_items") as Array)[0])
	gacha.call("_on_iv_chosen", false)
	_check(_count(Sfx.CONFIRM) == confirm0 + 1, "escolher no cartão: CONFIRM")
	Sfx.record = false
	_finish()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("GACHA_SFX_OK")
		quit()
	_done = true
