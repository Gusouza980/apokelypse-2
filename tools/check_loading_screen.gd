extends SceneTree

## Tela de loading do Pikachu (plano 2026-12-03-loading-pikachu).
## Uso: godot --headless --path . --script res://tools/check_loading_screen.gd
## Monta só a parte visual (LoadingScene), sem disparar o carregamento, e confere: o Pikachu é o dex 25 e
## carrega as folhas Shoot (desde o começo) e Charge (no ritmo de ataque); o progresso vai de 0 a 1 em passos,
## inclusive tentando recuar, e a carga mostrada nunca desce nem passa do real; um quadro travado (delta
## grande) não faz a carga saltar além do passo limitado; no 100% a bateria fica cheia (todas as células),
## o rótulo mostra 100% e o clarão termina (is_finished); e ao tirar a tela da árvore não sobra nó.

const STEPS := [0.1, 0.05, 0.3, 0.2, 0.5, 0.5, 0.45, 0.6, 0.62, 0.8, 0.7, 0.95, 0.9, 1.0, 0.4]
const DT := 1.0 / 60.0
const STEP_FRAMES := 30

var _layer: CanvasLayer
var _scene: LoadingScene
var _frame := 0
var _fail := ""
var _nodes_before := 0


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_nodes_before = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		_layer = CanvasLayer.new()
		_layer.layer = 100
		root.add_child(_layer)
		_scene = LoadingScene.new()
		_layer.add_child(_scene)
		_scene.set_progress(0.0, "Carregando a clareira")
		return false
	if _frame == 3:
		_main_checks()
		_layer.queue_free()
		if _fail != "":
			return _finish()
		return false
	if _frame == 6:
		var after := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		_check(after == _nodes_before, "sobrou nó da tela de loading (%d antes, %d depois)" % [_nodes_before, after])
		return _finish()
	return false


func _main_checks() -> void:
	var pika := _scene.get("_pika") as PmdSprite
	_check(pika != null, "sem Pikachu na tela")
	if pika == null:
		return
	_check(pika.dex == LoadingScene.PIKACHU and pika.dex == 25, "o mascote não é o Pikachu (dex %d)" % pika.dex)
	var sheets := pika.get("_textures") as Dictionary
	_check(sheets.has("Shoot") and sheets["Shoot"] != null, "o Pikachu não começou atacando (sem folha Shoot)")
	_check(str(pika.get("_cur")) == "Shoot", "o Pikachu não começa no Shoot")
	var tex := BatteryPainter.texture()
	_check(tex.get_width() == BatteryPainter.W and tex.get_height() == BatteryPainter.H, "textura da bateria com tamanho errado")
	_check(_scene.charge() == 0.0, "a bateria não começa vazia")
	var real := 0.0
	var prev := 0.0
	for value in STEPS:
		_scene.set_progress(float(value), "Etapa")
		real = maxf(real, float(value))
		for i in STEP_FRAMES:
			_scene.step(DT)
			var c := _scene.charge()
			_check(c >= prev, "a carga recuou (%.4f -> %.4f) no passo %.2f" % [prev, c, float(value)])
			_check(c <= real + 0.000001, "a carga passou do real (%.4f > %.4f)" % [c, real])
			prev = c
		if float(value) == 0.5:
			# Quadro travado (troca de cena): o passo da animação é limitado, a carga não salta.
			_scene.set_progress(0.58, "Etapa")
			real = maxf(real, 0.58)
			var before := _scene.charge()
			_scene.step(0.25)
			var jump := _scene.charge() - before
			_check(jump <= maxf((real - before) * (1.0 - exp(-LoadingScene.EASE * LoadingScene.MAX_DT)), LoadingScene.MIN_SPEED * LoadingScene.MAX_DT) + 0.000001,
				"quadro travado fez a carga saltar %.4f" % jump)
			prev = _scene.charge()
	_check(sheets.has("Charge") and sheets["Charge"] != null, "o Pikachu não usou a folha Charge")
	var guard := 0
	while not _scene.is_finished() and guard < 600:
		_scene.step(DT)
		guard += 1
	_check(_scene.charge() == 1.0, "a bateria não encheu no 100%% (%.4f)" % _scene.charge())
	_check(_scene.is_finished(), "o clarão de bateria completa não terminou")
	_check(int(_scene.get("_lit")) == BatteryPainter.CELLS, "nem todas as células acenderam (%d)" % int(_scene.get("_lit")))
	_check((_scene.get("_pct") as Label).text == "100%", "rótulo da carga não mostra 100%% (%s)" % (_scene.get("_pct") as Label).text)
	_check((_scene.get("_step") as Label).text == "Etapa", "o texto da etapa não chegou à tela")
	_check(str(pika.get("_cur")) == "Idle", "o Pikachu não parou de atacar com a bateria cheia")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail != "":
		push_error(_fail)
		quit(1)
		return true
	print("LOADING_SCREEN_OK")
	quit()
	return true
