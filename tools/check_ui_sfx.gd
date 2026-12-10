extends SceneTree

## Som dos menus (plano 2026-12-10-correcoes-pos-release, item 8): todo botão novo toca HOVER ao ganhar o mouse/foco e CLICK ao
## ser apertado, a menos que a tela já tenha tocado o som dela no mesmo quadro; o aviso de missão toca LEVELUP.
## Uso: godot --headless --path . --script res://tools/check_ui_sfx.gd

var _fail := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += 1
		push_error("FAIL: " + msg)


func _count(id: int) -> int:
	return Sfx.counts[id] if Sfx.counts.size() > id else 0


func _initialize() -> void:
	# O gancho node_added do AudioDirector só vale depois do primeiro quadro.
	await process_frame
	Sfx.record = true
	Sfx.counts.clear()
	var plain := Button.new()
	var own := Button.new()
	own.pressed.connect(func() -> void: Sfx.ui(Sfx.CONFIRM))
	var muted := Button.new()
	muted.set_meta(&"no_auto_sfx", true)
	for b: Button in [plain, own, muted]:
		root.add_child(b)
	await process_frame
	plain.mouse_entered.emit()
	_check(_count(Sfx.HOVER) == 1, "hover do mouse: %d" % _count(Sfx.HOVER))
	plain.focus_entered.emit()
	_check(_count(Sfx.HOVER) == 2, "hover do foco: %d" % _count(Sfx.HOVER))
	muted.mouse_entered.emit()
	muted.pressed.emit()
	await process_frame
	_check(_count(Sfx.HOVER) == 2 and _count(Sfx.CLICK) == 0, "botão com no_auto_sfx não toca nada")
	plain.pressed.emit()
	await process_frame
	_check(_count(Sfx.CLICK) == 1, "clique genérico: %d" % _count(Sfx.CLICK))
	own.pressed.emit()
	await process_frame
	_check(_count(Sfx.CONFIRM) == 1 and _count(Sfx.CLICK) == 1, "tela com som próprio não recebe o genérico: confirm %d, click %d" % [_count(Sfx.CONFIRM), _count(Sfx.CLICK)])
	plain.disabled = true
	plain.mouse_entered.emit()
	_check(_count(Sfx.HOVER) == 2, "botão desligado não toca hover")
	var before := _count(Sfx.LEVELUP)
	root.get_node("Journal").notice.emit("Missão concluída: teste", "Pegue o prêmio no Diário")
	_check(_count(Sfx.LEVELUP) == before + 1, "aviso de missão toca LEVELUP")
	Sfx.record = false
	if _fail == 0:
		print("check_ui_sfx: OK")
	quit(1 if _fail > 0 else 0)

