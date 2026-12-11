extends SceneTree

## Colunas de gelo do Articuno, o cenário do Sopro Polar (docs/plans/2026-12-11-articuno-pixel-art.md,
## "Peças de jogo"). Uso: godot --headless --path . -s res://tools/check_articuno_pillars.gd
## Abre a fenda do Articuno, pula a cena e confere na luta: `hazard_blockers()` devolve 4 bloqueadores de
## raio 43 px nas posições do web (data/legend_attacks.json), os perigos do chefe usam os mesmos 4 com 2 de
## vida; o parceiro posto dentro do pé de uma coluna é empurrado para fora (22 px + o corpo); depois de 1
## Sopro Polar absorvido a coluna fica rachada (estado 2, 6 lascas), depois de 2 fica quebrada (estado 3,
## 14 lascas), o bloqueador perde o raio e o pé deixa de ser sólido. Não grava o save.

const Grotto := preload("res://scripts/articuno_grotto.gd")
const ARENA_AT := Vector2(1280, 640)
const WEB_PILLARS: Array[Vector2] = [Vector2(-176, -80), Vector2(208, -80), Vector2(-144, 176), Vector2(176, 176)]
const BLOCK_R := 43.0
const FOOT_R := 22.0
const BODY_R := 12.0 ## raio do corpo que o rift_system._keep passa ao push_out

var _scene: Node
var _wait := 0
var _step := 0
var _fail := false
var _hz: LegendHazards
var _grotto: Node
var _quit_at := 0


func _initialize() -> void:
	root.get_node("SaveGame").set("enabled", false)
	var cfg := root.get_node("RunConfig")
	cfg.dex = 4
	cfg.mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _bad(msg: String) -> bool:
	push_error(msg)
	_fail = true
	quit(1)
	return true


func _process(_delta: float) -> bool:
	if _fail:
		return true
	_wait += 1
	if _wait < 3:
		return false
	var run: Node = _scene.get_node("RunDirector")
	var rift: Node = run.get_node("Rift")
	var player: Node2D = _scene.get_node("Charmander")
	if _step == 0:
		run.call("debug_articuno_rift")
		_step = 1
		return false
	if _step == 1:
		var phase := str(rift.call("phase"))
		var intro: Node = rift.call("intro")
		if phase == "intro" and intro != null and float(intro.call("clock")) > 0.3 and float(intro.call("clock")) < 14.0:
			intro.call("skip")
		if phase == "fight":
			_step = 2
			_wait = 3
		elif Time.get_ticks_msec() > 40000:
			return _bad("a luta nao comecou (%s)" % phase)
		return false
	if _step == 2:
		if _wait < 8:
			return false
		player.set("dev_god", true)
		_grotto = _scene.get_node_or_null("RiftArena")
		if _grotto == null or _grotto.get_script() != Grotto:
			return _bad("sem a Camara Funda")
		var blocks: PackedVector3Array = _grotto.call("hazard_blockers")
		if blocks.size() != 4:
			return _bad("bloqueadores: %d" % blocks.size())
		for i in 4:
			if Vector2(blocks[i].x, blocks[i].y).distance_to(ARENA_AT + WEB_PILLARS[i]) > 0.01 or blocks[i].z != BLOCK_R:
				return _bad("bloqueador %d em %s" % [i, str(blocks[i])])
		var boss := get_nodes_in_group("legend")[0] as Node
		var brain := boss.get_node_or_null("Brain")
		if brain == null:
			return _bad("sem cerebro")
		# para o teste: o chefe não ataca (só as absorções daqui mexem nas colunas)
		brain.set("_rest", 1.0e9)
		brain.set("_cd_shot", 1.0e9)
		_hz = brain.get("hazards")
		if _hz.blockers.size() < 4:
			return _bad("perigos com %d bloqueadores" % _hz.blockers.size())
		for i in 4:
			if _hz.blockers[i] != blocks[i] or _hz.blocker_hp[i] != 2.0:
				return _bad("perigo %d: %s vida %f" % [i, str(_hz.blockers[i]), _hz.blocker_hp[i]])
			if int(_grotto.call("pillar_state", i)) != Grotto.P_FROST:
				return _bad("coluna %d no estado %d" % [i, int(_grotto.call("pillar_state", i))])
		var posts := _scene.get_node_or_null("ArticunoPillars")
		if posts == null or posts.get_child_count() != 4 or not (posts as Node2D).y_sort_enabled:
			return _bad("as colunas nao sao 4 nos com ordenacao por Y")
		# dentro do pé da coluna 2: empurrado para fora
		player.global_position = ARENA_AT + WEB_PILLARS[2] + Vector2(3, 2)
		_step = 3
		_wait = 3
		return false
	if _step == 3:
		if _wait < 6:
			return false
		var d := player.global_position.distance_to(ARENA_AT + WEB_PILLARS[2])
		if d < FOOT_R + BODY_R - 0.5 or d > FOOT_R + BODY_R + 6.0:
			return _bad("o pe da coluna nao empurrou o parceiro (%.1f px)" % d)
		_hz.call("_absorb", 2)
		_step = 4
		_wait = 3
		return false
	if _step == 4:
		if _wait < 6:
			return false
		if int(_grotto.call("pillar_state", 2)) != Grotto.P_CRACKED:
			return _bad("1 sopro: coluna no estado %d" % int(_grotto.call("pillar_state", 2)))
		if _chips(2) != Grotto.N_PILLAR_CRACK:
			return _bad("1 sopro: %d lascas" % _chips(2))
		if _hz.blockers[2].z != BLOCK_R:
			return _bad("a coluna rachada deixou de bloquear")
		for i in [0, 1, 3]:
			if int(_grotto.call("pillar_state", i)) != Grotto.P_FROST:
				return _bad("coluna %d mudou junto" % i)
		_hz.call("_absorb", 2)
		_step = 5
		_wait = 3
		return false
	if _step == 5:
		if _wait < 6:
			return false
		if int(_grotto.call("pillar_state", 2)) != Grotto.P_BROKEN:
			return _bad("2 sopros: coluna no estado %d" % int(_grotto.call("pillar_state", 2)))
		if _chips(2) != Grotto.N_PILLAR_CRACK + Grotto.N_PILLAR_BREAK:
			return _bad("2 sopros: %d lascas" % _chips(2))
		if _hz.blockers[2].z != 0.0:
			return _bad("a coluna quebrada ainda bloqueia")
		# o pé deixa de ser sólido
		player.global_position = ARENA_AT + WEB_PILLARS[2] + Vector2(3, 2)
		_step = 6
		_wait = 3
		return false
	if _step == 6:
		if _wait < 6:
			return false
		if player.global_position.distance_to(ARENA_AT + WEB_PILLARS[2]) > 8.0:
			return _bad("o toco quebrado ainda empurra (%s)" % str(player.global_position - ARENA_AT))
		# as outras continuam sólidas
		var out: Vector2 = _grotto.call("push_out", ARENA_AT + WEB_PILLARS[0], BODY_R)
		if out.distance_to(ARENA_AT + WEB_PILLARS[0]) < FOOT_R + BODY_R - 0.01:
			return _bad("coluna inteira deixou de ser solida")
		print("ARTICUNO_PILLARS_OK")
		_step = 7
		_quit_at = Time.get_ticks_msec() + 400
		return false
	if Time.get_ticks_msec() > _quit_at:
		quit()
		return true
	return false


## Quantas lascas da coluna `i` já saíram (vagas da coluna no pool da arena).
func _chips(i: int) -> int:
	var t0: PackedFloat32Array = _grotto.get("_sh_t0")
	var base := Grotto.N_BURST + i * (Grotto.N_PILLAR_CRACK + Grotto.N_PILLAR_BREAK)
	var n := 0
	for k in Grotto.N_PILLAR_CRACK + Grotto.N_PILLAR_BREAK:
		if t0[base + k] < INF:
			n += 1
	return n
