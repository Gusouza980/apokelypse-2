class_name AllyCapture
extends Node

## Atordoamento e captura de companheiros na run (plano companheiros-captura, T3; web: run-allies.js). Quem morre na
## horda tem `stun_chance` de ficar atordoado (um `StunnedMon`); o jogador, perto dele, joga a Pokébola (tecla C ou
## clique). A cena é de `capture_cine.gd`; o resultado (captura ou fuga) é sorteado aqui, com seed, antes da cena, que
## só o encena. Um por mundo, criado sob demanda.

## Fim de uma tentativa: o Pokémon (que sai logo depois) e se foi capturado.
signal attempted(mon: StunnedMon, success: bool)

static var _inst: AllyCapture

## Não sorteia atordoamento nas próximas mortes elegíveis enquanto > 0 (testes e painel DEV usam `force`).
var force := 0
var stunned: Array[StunnedMon] = []
var near: StunnedMon
var _cine: Node
var _compare: Node
var _active: StunnedMon
var _meta: AllyMeta
var _player: Node2D
var _run: Node


static func of(tree: SceneTree) -> AllyCapture:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return null
	var cap := AllyCapture.new()
	cap.name = "AllyCapture"
	cap.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.add_child(cap)
	_inst = cap
	return cap


## Isca Dourada (active_bag.gd): × no atordoamento e bônus de captura enquanto dura.
func _lure_stun() -> float:
	var bag := ActiveBag.of(get_tree())
	return bag.stun_mul() if bag != null else 1.0


func _lure_capture() -> float:
	var bag := ActiveBag.of(get_tree())
	return bag.capture_bonus() if bag != null else 0.0


static func cfg() -> Dictionary:
	return AllyRoll.data()["capture"]


## Chamado quando a horda mata o inimigo da espécie `dex`: sorteia o atordoamento. Devolve se atordoou.
## Só vale com a run em andamento (o estresse e as telas não atordoam).
func try_stun(dex: int, name_text: String, at: Vector2) -> bool:
	if not _running() or busy():
		return false
	if force > 0:
		force -= 1
	elif Rng.ally.randf() >= float(cfg()["stun_chance"]) * _lure_stun():
		return false
	var s := StunnedMon.new()
	s.name = "Atordoado%d" % dex
	get_parent().add_child(s)
	s.global_position = at
	s.setup(dex, name_text, float(cfg()["stun_timeout"]))
	s.recovered.connect(_on_recovered)
	stunned.append(s)
	_say("%s está atordoado! Dá para tentar capturar." % name_text, "good")
	return true


func busy() -> bool:
	return _cine != null or _compare != null


func _running() -> bool:
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run")
	return _run != null and str(_run.get("state")) == "playing"


func _say(text: String, tone: String) -> void:
	if _run != null and _run.has_method("announce"):
		_run.call("announce", text, 3.2, tone)


func _on_recovered(s: StunnedMon) -> void:
	stunned.erase(s)
	if near == s:
		near = null
	_say("%s se recuperou…" % s.mon_name, "")
	s.queue_free()


func _physics_process(_delta: float) -> void:
	if busy() or not _running():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	var best: StunnedMon = null
	var best_d := INF
	var reach := float(cfg()["grab_reach"])
	for s in stunned:
		var d := _player.global_position.distance_to(s.global_position)
		s.near = false
		if d <= reach and d < best_d and not bool(_player.get("down")):
			best_d = d
			best = s
	near = best
	if near != null:
		near.near = true


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_C and near != null:
		start_capture(near)
		get_viewport().set_input_as_handled()
		return
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT and near != null:
		var at := near.get_global_mouse_position()
		if at.distance_to(near.global_position + Vector2(0.0, -14.0)) <= 34.0:
			start_capture(near)
			get_viewport().set_input_as_handled()


## Sorteia a Pokébola de `dex`: {success, shakes, meta}. Sucesso = 40% + `bonus` (Sorte de captura), teto 95%; a falha
## balança a bola 1, 2 ou 3 vezes (34/33/33, como no web); o sucesso sempre 3, e já traz o que a captura rende (com a
## trait de espécie, já concedida: plano 2026-12-09-traits-captura).
func roll_outcome(dex: int, bonus: float) -> Dictionary:
	var rng := Rng.ally
	var chance := minf(float(cfg()["capture_cap"]), float(cfg()["capture_chance"]) + bonus)
	var success := rng.randf() < chance
	var shakes := 3
	if not success:
		shakes = 1 + AllyRoll.pick_weighted(PackedFloat32Array(cfg()["fail_shake_weights"]), rng)
	var team := AllyTeam.of(get_tree())
	var meta: AllyMeta = team.roll_meta(dex) if success else null
	# Trait de espécie da captura (run-allies.js metaFromEnemy: 30%, para a linha do capturado, na hora).
	if meta != null:
		meta.roll_emblem(Rng.trait_catch)
	return {"success": success, "shakes": shakes, "meta": meta}


## Joga a Pokébola em `s`: sorteia o resultado (captura, balanços da falha, o que a captura rende) e abre a cena.
## Devolve se começou.
func start_capture(s: StunnedMon) -> bool:
	if s == null or busy() or not _running() or not stunned.has(s):
		return false
	if _player == null or bool(_player.get("down")):
		return false
	if _player.global_position.distance_to(s.global_position) > float(cfg()["grab_reach"]):
		return false
	if not s.spend_ball():
		return false
	var perks = Upgrades.perks_for(int(_player.get("species")))
	var out := roll_outcome(s.dex, perks.ally_capture + _lure_capture() + s.bonus)
	_meta = out["meta"]
	_active = s
	var info := {
		"dex": s.dex, "name": s.mon_name, "success": out["success"], "shakes": out["shakes"],
		"bond": _meta.bond if _meta else -1, "legendary": _meta != null and _meta.is_legendary(),
		"speed": perks.catch_speed, "meta": _meta, "types": Stats.mon_of(s.dex).get("types", []),
		"at": s.global_position,
	}
	s.set_hidden_for_capture(true)
	_cine = (load("res://scripts/capture_cine.gd") as GDScript).new()
	_cine.name = "CaptureCine"
	_run.add_child(_cine)
	_cine.connect("finished", _on_cine_finished)
	_run.call("begin_capture")
	_cine.call("play", info)
	return true


func _on_cine_finished(success: bool) -> void:
	_cine.queue_free()
	_cine = null
	var s := _active
	_active = null
	stunned.erase(s)
	if near == s:
		near = null
	attempted.emit(s, success)
	s.queue_free()
	if success and _meta != null:
		var meta := _meta
		_meta = null
		present(meta)
		return
	_run.call("end_capture")
	_meta = null


## Abre a tela de comparação com a captura `meta` ao lado do time atual (a run segue em "capture", parada) e aplica a
## escolha: ficar (vaga livre), trocar um dos dois ou soltar o novo.
func present(meta: AllyMeta) -> void:
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run")
	if _run.get("state") != "capture":
		_run.call("begin_capture")
	var team := AllyTeam.of(get_tree())
	_compare = (load("res://scripts/ally_compare.gd") as GDScript).new()
	_compare.name = "AllyCompare"
	_run.add_child(_compare)
	_compare.connect("resolved", _on_compare_resolved.bind(meta))
	_compare.call("open", meta, team.allies)


func _on_compare_resolved(action: String, index: int, meta: AllyMeta) -> void:
	_compare.queue_free()
	_compare = null
	AllyTeam.of(get_tree()).resolve(meta, action, index)
	_run.call("end_capture")


## Abre a tela de comparação com um companheiro sorteado de `dex` (painel DEV), sem captura.
func debug_offer(dex: int) -> void:
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run")
	if _run == null or str(_run.get("state")) != "playing" or busy():
		return
	present(AllyTeam.of(get_tree()).roll_meta(dex))


## Atordoa o inimigo mais perto do jogador já (painel DEV): cria o atordoado na posição dele.
func debug_stun_nearest() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return false
	var ref := Combat.nearest_ref(player.global_position, 700.0)
	if ref == Combat.NONE:
		return false
	var at := Combat.pos(ref)
	var horde := Combat.get_horde()
	var i := horde.index_of(ref) if horde else -1
	if i < 0:
		return false
	var dex := horde.species_dex[horde.species[i]]
	var name_text := str(Stats.mon_of(dex).get("name", ""))
	Combat.hurt(ref, 1.0e12, "teste", Stats.NONE)
	var saved := force
	force = 1
	var ok := try_stun(dex, name_text, at)
	force = saved
	return ok
