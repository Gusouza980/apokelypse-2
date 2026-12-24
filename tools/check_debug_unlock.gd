extends SceneTree

## Modo debug: Regions.debug_open() abre todas as regiões e locais num save novo; fora dele (release e checks em --headless)
## valem as regras de insígnias e vitórias. Uso: godot --headless --path . --script res://tools/check_debug_unlock.gd
## (sem --headless, numa janela de desenvolvimento, o mesmo script confere que tudo abre).

var _fail := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += 1
		push_error("FAIL: " + msg)


func _initialize() -> void:
	Regions.ensure()
	var fresh: Dictionary = {}
	var want_open := OS.is_debug_build() and DisplayServer.get_name() != "headless"
	_check(Regions.debug_open() == want_open, "debug_open = build de desenvolvimento com janela")
	var total := 0
	for r in Regions.regions:
		_check(Regions.region_open(fresh, r.id) == (want_open or r == Regions.regions[0]), "região %s" % r.id)
		for s in r.sites:
			total += 1
			var open := Regions.is_open(fresh, s.id)
			_check(open == (want_open or Regions.lock_reason(fresh, s.id) == ""), "local %s: is_open coerente com lock_reason" % s.id)
			if want_open and not s.wip: # fase em obras não abre nem no debug
				_check(open and Regions.lock_reason(fresh, s.id) == "", "debug: %s aberto" % s.id)
	if not want_open:
		_check(not Regions.is_open(fresh, "pewter_gym") and not Regions.is_open(fresh, "viridian_gym"), "fora do debug: Pewter e Viridian travados num save novo")
	_check(not Regions.region_open(fresh, "inexistente"), "região inexistente segue fechada")
	if _fail == 0:
		print("check_debug_unlock: OK (%d locais, debug=%s)" % [total, want_open])
	quit(1 if _fail > 0 else 0)
