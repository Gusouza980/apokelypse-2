extends SceneTree

## Ficha dos golpes de vários golpes com o Multigolpe e a Rajada extra do jogador (plano 2026-12-08-multigolpe-ficha): "Golpes por uso" soma `multi` ao mínimo e ao máximo
## (teto `hits_cap`), igual ao lançamento (MoveCaster._adjusted; web combat.js rollHits e moves.js info).
## Uso: godot --headless --path . --script res://tools/check_multi_sheet.gd

var _fail := ""


func _initialize() -> void:
	var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	var sheet := load("res://scripts/move_sheet.gd") as GDScript
	var pin: Dictionary = (moves["pin-missile"] as Dictionary).duplicate(true)
	pin["lvl"] = 1
	_check(_hits(sheet, pin, {}, 0) == "2-5", "sem bônus: 2-5 (%s)" % _hits(sheet, pin, {}, 0))
	_check(_hits(sheet, pin, {}, 2) == "4-7", "com +2: 4-7 (%s)" % _hits(sheet, pin, {}, 2))
	_check(_hits(sheet, pin, {}, 20) == "12", "o teto é 12 (%s)" % _hits(sheet, pin, {}, 20))
	var twin: Dictionary = (moves["twinneedle"] as Dictionary).duplicate(true)
	_check(_hits(sheet, twin, {}, 0) == "2" and _hits(sheet, twin, {}, 3) == "5", "mínimo igual ao máximo mostra um número só (%s, %s)" % [_hits(sheet, twin, {}, 0), _hits(sheet, twin, {}, 3)])
	var next: Dictionary = pin.duplicate(true)
	next["hitsMin"] = 3
	next["hitsMax"] = 6
	var up: Array = sheet.call("rows", pin, next, 1.0, 1.0, 2)
	var row := _find(up)
	_check(not row.is_empty() and str(row["cur"]) == "4-7" and str(row["next"]) == "5-8", "a ficha de melhora compara com o bônus nos dois lados (%s)" % [row])
	var other: Dictionary = (moves["ember"] as Dictionary).duplicate(true)
	_check(_find(sheet.call("rows", {}, other, 1.0, 1.0, 3)).is_empty(), "golpe de um golpe só não ganha a linha")
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("MULTI_SHEET_OK")
		quit()


func _hits(sheet: GDScript, move: Dictionary, cur: Dictionary, multi: int) -> String:
	var r := _find(sheet.call("rows", cur, move, 1.0, 1.0, multi))
	return str(r.get("next", ""))


func _find(rows: Array) -> Dictionary:
	for r: Dictionary in rows:
		if str(r["label"]) == "Golpes por uso":
			return r
	return {}


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
