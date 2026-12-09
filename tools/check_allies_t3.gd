extends SceneTree

## Atordoamento e captura, a lógica (plano 2026-12-03-companheiros-captura, T3): chance de atordoar, alcance, tempo,
## sorteio da Pokébola (40% + Sorte de captura, balanços da falha), estado da run durante a cena e a entrega ao time.
## A cena em si (pixel art) é conferida em captura. Uso: godot --headless --path . --script res://tools/check_allies_t3.gd

var _fail := ""
var _frame := 0
var _scene: Node
var _cap: Node
var _run: Node
var _player: Node2D
var _step := 0
var _t0 := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame == 4:
		_stun_and_reach()
		return false
	if _frame == 8:
		_t0 = Time.get_ticks_msec()
		_start_capture()
		return false
	if _frame == 12:
		_during_cine()
		return false
	# A cena da Pokébola só termina quando o jogador confirma a tela de resultado: aperta Enter quando ela aceitar.
	if _step == 1 and _frame > 12:
		var cine: Node = _cap.get("_cine")
		if cine != null and bool(cine.call("can_confirm")):
			var ev := InputEventKey.new()
			ev.keycode = KEY_ENTER
			ev.pressed = true
			root.push_input(ev)
	# Se a captura deu certo, a tela de comparação abre: solta o novo para seguir.
	var compare: Node = _cap.get("_compare") if _cap != null else null
	if _step == 1 and compare != null:
		compare.call("choose_release")
	if _step == 1 and _frame > 12 and (not bool(_cap.call("busy")) or Time.get_ticks_msec() - _t0 > 60000):
		_after_cine()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("ALLIES_T3_OK")
			quit()
		return true
	return false


func _clear_stunned() -> void:
	for s in (_cap.get("stunned") as Array).duplicate():
		s.queue_free()
	(_cap.get("stunned") as Array).clear()


func _stun_and_reach() -> void:
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander")
	_player.set("dev_god", true)
	_cap = (load("res://scripts/ally_capture.gd") as GDScript).call("of", self)
	_check(_cap != null, "sem AllyCapture")
	var stunned: Array = _cap.get("stunned")
	# Chance de atordoar: 1% por morte elegível.
	var hits := 0
	var n := 20000
	for i in n:
		if bool(_cap.call("try_stun", 25, "Pikachu", Vector2(5000, 5000))):
			hits += 1
			_clear_stunned()
	var pct := float(hits) / float(n) * 100.0
	_check(pct > 0.7 and pct < 1.3, "chance de atordoar %.2f%%" % pct)
	# Fora da run em andamento (estresse, telas): nunca atordoa.
	_run.set("state", "stress")
	var none := 0
	_cap.set("force", 5)
	for i in 5:
		if bool(_cap.call("try_stun", 25, "Pikachu", Vector2.ZERO)):
			none += 1
	_check(none == 0, "atordoou fora da run em andamento")
	_run.set("state", "playing")
	_cap.set("force", 0)
	# Alcance e tempo.
	_cap.set("force", 1)
	_check(bool(_cap.call("try_stun", 25, "Pikachu", _player.global_position + Vector2(200, 0))), "force não atordoou")
	var s: Node2D = stunned[0]
	_cap.call("_physics_process", 0.0)
	_check(_cap.get("near") == null, "perto demais de longe")
	s.global_position = _player.global_position + Vector2(40, 0)
	_cap.call("_physics_process", 0.0)
	_check(_cap.get("near") == s, "não achou o atordoado a 40 px")
	s.global_position = _player.global_position + Vector2(90, 0)
	_cap.call("_physics_process", 0.0)
	_check(_cap.get("near") == null, "achou a 90 px")
	s.set("left", 0.01)
	s._physics_process(1.0)
	_check(stunned.is_empty(), "o atordoado não se recuperou aos 55 s")
	# Sorteio da Pokébola: 40% base; com "Sorte de captura" 5 = 50%; falha em 1/2/3 balanços (34/33/33); sucesso em 3.
	var ok := 0
	var shakes := [0, 0, 0, 0]
	var N := 8000
	for i in N:
		var o: Dictionary = _cap.call("roll_outcome", 25, 0.0)
		if o["success"]:
			ok += 1
			_check(o["meta"] != null and int(o["shakes"]) == 3, "sucesso sem meta ou sem 3 balanços")
		else:
			shakes[int(o["shakes"])] += 1
			_check(o["meta"] == null, "falha com meta")
	_check(absf(float(ok) / N * 100.0 - 40.0) < 2.0, "captura base %.1f%%" % (float(ok) / N * 100.0))
	var fails := N - ok
	for k in [1, 2, 3]:
		var want := 34.0 if k == 1 else 33.0
		_check(absf(float(shakes[k]) / fails * 100.0 - want) < 3.0, "balanços da falha %d: %.1f%%" % [k, float(shakes[k]) / fails * 100.0])
	ok = 0
	for i in N:
		if bool((_cap.call("roll_outcome", 25, 0.10) as Dictionary)["success"]):
			ok += 1
	_check(absf(float(ok) / N * 100.0 - 50.0) < 2.0, "captura com +10%%: %.1f%%" % (float(ok) / N * 100.0))
	ok = 0
	for i in N:
		if bool((_cap.call("roll_outcome", 25, 5.0) as Dictionary)["success"]):
			ok += 1
	_check(absf(float(ok) / N * 100.0 - 95.0) < 1.5, "teto de 95%%: %.1f%%" % (float(ok) / N * 100.0))
	# Entrega ao time: sem ouvinte, entra se há vaga e troca o mais antigo se cheio.
	var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	var meta: RefCounted = team.call("roll_meta", 7)
	_check(meta != null and int(meta.get("dex")) == 7 and (meta.get("traits") as Array).size() == int(meta.get("bond")) + 1, "meta da captura")
	team.call("offer", meta)
	_check((team.get("allies") as Array).size() == 1, "offer não adotou com vaga")
	team.call("offer", team.call("roll_meta", 25))
	team.call("offer", team.call("roll_meta", 1))
	_check((team.get("allies") as Array).size() == 2 and int(((team.get("allies") as Array)[0] as Node2D).get("dex")) == 25, "offer não trocou o mais antigo")
	team.call("clear")


func _start_capture() -> void:
	_clear_stunned()
	_cap.set("force", 1)
	_cap.call("try_stun", 25, "Pikachu", _player.global_position + Vector2(30, 0))
	_cap.call("_physics_process", 0.0)
	_check(_cap.get("near") != null, "sem atordoado perto")
	_check(bool(_cap.call("start_capture", _cap.get("near"))), "não começou a captura")
	_check(str(_run.get("state")) == "capture" and paused, "estado da run na cena: %s" % str(_run.get("state")))
	_step = 1


func _during_cine() -> void:
	# Não abre o menu de pausa durante a cena e não começa outra.
	_run.call("set_paused", true)
	_check(str(_run.get("state")) == "capture", "a pausa abriu durante a cena")
	_check(not bool(_cap.call("start_capture", _cap.get("near"))) if _cap.get("near") != null else true, "segunda captura durante a cena")


func _after_cine() -> void:
	_check(str(_run.get("state")) == "playing" and not paused, "a run não voltou: %s" % str(_run.get("state")))
	_check((_cap.get("stunned") as Array).is_empty(), "o atordoado ficou depois da captura")
	_check(not bool(_cap.call("busy")), "AllyCapture seguiu ocupado")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
