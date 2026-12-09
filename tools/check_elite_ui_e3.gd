extends SceneTree

## Elites, entrada épica e visual (plano 2026-12-08-elites, E3). Roda a clareira de verdade, quadro a quadro (passo fixo):
## - o jogo NUNCA pausa na entrada: árvore sem pausa, escala de tempo 1 e o relógio da run anda em todo quadro do presságio
##   e do grito; o jogador anda (tecla D), atira (dano dos golpes dele sobe) e leva dano;
## - presságio antes do elite (nó EliteOmen, ainda sem elite), depois o elite surge e grita (sinal scream_started);
## - no grito o elite não anda nem fere pelo toque, mas toma dano; depois persegue o jogador;
## - as ondas afastam os selvagens comuns do raio (horda e nó), e não mexem em quem está fora, no chefe, no lendário, no
##   brilhante, no outro elite nem no jogador;
## - o clarão fica no limite (pico ≤ 0,38, ≤ 2 pulsos por segundo) e a opção "Tremor forte" desligada reduz tremor e clarão;
## - a seta de borda aparece com o elite fora da vista; nome grande e placa na HUD; aura e poças abaixo dos sprites.

const DT := 1.0 / 60.0
const TEST_SETTINGS := "user://check_elite_e3_settings.cfg"

var _scene: Node
var _frames := 0
var _fail := ""
var _run: Node
var _er: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _step := "boot"
var _at := Vector2.ZERO
var _elite: Node2D
var _t_prev := -1.0
var _entr_frames := 0
var _screams := 0
var _p0 := Vector2.ZERO
var _hp0 := 0.0
var _dmg0 := 0.0
var _inside: Array[int] = [] ## refs da horda no raio
var _inside_d0 := PackedFloat32Array()
var _outside := -1
var _outside_p := Vector2.ZERO
var _nodes: Dictionary = {} ## nome -> nó de teste
var _node_p0: Dictionary = {}
var _elite_p := Vector2.ZERO
var _hurt_done := false
var _shake_full := 0.0
var _shake_low := 0.0
var _flash_full := 0.0
var _flash_low := 0.0
var _flash_hi := 0.0
var _wait := 0
var _real_settings := ""
var _chase_d0 := 0.0
var _omen_seen := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	if _frames < 5:
		return false
	if _frames > 2400:
		_check(false, "tempo esgotado no passo %s" % _step)
	if _fail == "":
		_tick()
	if _fail != "" or _step == "done":
		_key(KEY_D, false)
		_restore_settings()
		print("ERROR: %s" % _fail if _fail != "" else "ELITE_UI_E3_OK tremor %.2f/%.2f clarão %.3f/%.3f empurrados %d" % [_shake_full, _shake_low, _flash_hi, _flash_low, _inside.size()])
		quit(1 if _fail != "" else 0)
		return true
	return false


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


func _restore_settings() -> void:
	if _real_settings == "":
		return
	var gs := root.get_node("GameSettings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	gs.set("path", _real_settings)
	gs.call("load_file")
	_real_settings = ""


func _dmg_total() -> float:
	var sum := 0.0
	for v in DamageMeter.totals:
		sum += v
	return sum


func _screen() -> Node:
	return get_first_node_in_group(&"elite_screen")


func _cam() -> Node:
	return root.get_viewport().get_camera_2d()


## Invariante de todo quadro da entrada: nada pausa e o relógio da run anda.
func _no_pause(tag: String) -> void:
	_check(not paused, "%s: árvore pausada" % tag)
	_check(Engine.time_scale == 1.0, "%s: escala de tempo %s" % [tag, Engine.time_scale])
	var t := float(_run.get("time"))
	_check(t > _t_prev, "%s: o relógio da run parou (%s → %s)" % [tag, _t_prev, t])
	_t_prev = t
	_check(str(_run.get("state")) == "playing", "%s: estado %s" % [tag, _run.get("state")])
	var s: Node = _screen()
	if s != null:
		_check(float(s.get("flash")) <= 0.38 + 1e-4, "%s: clarão %s acima do pico" % [tag, s.get("flash")])
		_flash_full = maxf(_flash_full, float(s.get("flash")))


func _tick() -> void:
	match _step:
		"boot":
			_boot()
		"omen":
			_omen_frame()
		"scream":
			_scream_frame()
		"after":
			_after()
		"chase":
			_chase()
		"low":
			_low_frame()
		"arrow":
			_arrow()


func _boot() -> void:
	_run = get_first_node_in_group("run")
	_er = _run.get_node("Elite")
	_player = get_first_node_in_group("player") as Node2D
	_horde = get_first_node_in_group("horde")
	_combat = root.get_node("Combat")
	_scene.get_node("FaseFacil").process_mode = Node.PROCESS_MODE_DISABLED
	_horde.call("clear")
	_er.set("_next", 1.0e9)
	_run.set("xp_next", 1.0e9)
	_player.set("max_hp", 1.0e7)
	_player.set("hp", 1.0e7)
	_er.connect("scream_started", func(_e: Node2D) -> void: _screams += 1)
	var ids: Array[String] = ["trapper"]
	_check(bool(_er.call("herald", float(_run.get("time")), ids)), "herald não achou ponto")
	var pend: Array = _er.get("_pending")
	_check(pend.size() == 1, "um presságio em curso")
	if _fail != "":
		return
	_at = (pend[0] as Dictionary)["at"]
	_check(get_nodes_in_group("elite").is_empty(), "o elite já existe no presságio")
	var omen := _scene.find_child("EliteOmen", true, false)
	_check(omen != null and (omen as Node2D).global_position.distance_to(_at) < 0.5, "presságio no ponto")
	_omen_seen = omen != null
	var d := _at.distance_to(_player.global_position)
	_check(d > 280.0 and d < 330.0, "ponto a ~320 px do jogador: %s" % d)
	_place_targets()
	_p0 = _player.global_position
	_hp0 = float(_player.get("hp"))
	_dmg0 = _dmg_total()
	_t_prev = float(_run.get("time"))
	_key(KEY_D, true)
	_step = "omen"


## Selvagens da horda no raio (60, 130, 200 px em 4 direções) e um fora (300 px), parados; um que morde o jogador; nós de
## teste: comum, chefe, lendário, brilhante e outro elite (parados).
func _place_targets() -> void:
	var W := load("res://scripts/wild_enemy.gd")
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		for dist: float in [60.0, 130.0, 200.0]:
			var p := _at + dir * dist
			if not bool(W.call("can_step", p, false)) or not bool(W.call("can_step", p + dir * 40.0, false)):
				continue
			var ref := int(_horde.call("spawn", 0, p, 1.0e6))
			_horde.call("stun_for", int(_horde.call("index_of", ref)), 1000.0)
			_inside.append(ref)
			_inside_d0.append(dist)
	_check(_inside.size() >= 6, "poucos selvagens de teste no raio (%d)" % _inside.size())
	for dir: Vector2 in [Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
		var p := _at + dir.normalized() * 300.0
		if bool(W.call("can_step", p, false)) and _outside < 0:
			_outside = int(_horde.call("spawn", 0, p, 1.0e6))
			_horde.call("stun_for", int(_horde.call("index_of", _outside)), 1000.0)
			_outside_p = p
	_check(_outside >= 0, "sem lugar para o selvagem de fora")
	var biter := int(_horde.call("spawn", 0, _player.global_position + Vector2(10, 0), 1.0e6))
	_check(biter >= 0, "selvagem que morde o jogador")
	var E := load("res://scripts/elite.gd")
	var def: Dictionary = (load("res://scripts/shiny_wild.gd") as GDScript).call("def_of", null, 19, -1)
	var spots := {"common": Vector2(90, 30), "boss": Vector2(-90, 30), "legend": Vector2(30, -90), "shiny": Vector2(-30, 90), "elite": Vector2(-70, -70)}
	for k: String in spots:
		var p: Vector2 = _at + spots[k]
		var body: Node2D
		if k == "elite":
			var ids: Array[String] = ["siphon"]
			body = E.call("spawn", self, def, p, 1.0, 1.0, 1.0, ids)
		else:
			body = Node2D.new()
			body.set_script(W)
			_scene.add_child(body)
			body.global_position = p
			var info := def.duplicate(true)
			info["hp"] = 1.0e6
			body.call("setup", info)
			if k != "common":
				body.add_to_group(k)
		body.set("stun_t", 1000.0)
		_nodes[k] = body
		_node_p0[k] = p


func _omen_frame() -> void:
	_no_pause("presságio")
	var cam := _cam()
	if cam != null:
		_check(float(cam.get("shake_now")) < 4.0, "presságio treme alto demais: %s" % cam.get("shake_now"))
	if int(_er.call("pending")) > 0:
		_check(_screams == 0, "gritou antes da hora")
		_entr_frames += 1
		return
	# O elite surgiu neste quadro.
	_check(_entr_frames >= 60 and _entr_frames <= 80, "presságio durou %d quadros (~72)" % _entr_frames)
	for e in get_nodes_in_group("elite"):
		if e != _nodes["elite"]:
			_elite = e
	_check(_elite != null and _elite.global_position.distance_to(_at) < 0.5, "elite surgiu no ponto")
	_check(_screams == 1, "scream_started uma vez (%d)" % _screams)
	if _fail != "":
		return
	_check(_player.global_position.x - _p0.x > 30.0, "o jogador não andou no presságio (%s)" % (_player.global_position.x - _p0.x))
	_key(KEY_D, false)
	var hud := _scene.get_node("HUD")
	var piece: Node = hud.call("piece", "Elites")
	_check(float(piece.get("title_left")) > 0.0 and str(piece.get("title_name")) == str(_elite.get("mon_name")).to_upper(), "nome grande na HUD")
	# Jogador colado no elite: se o toque valesse, morderia agora.
	_player.global_position = _elite.global_position + Vector2(14, 0)
	_p0 = _player.global_position
	_elite_p = _elite.global_position
	_entr_frames = 0
	_step = "scream"


func _scream_frame() -> void:
	_no_pause("grito")
	var cam := _cam()
	if cam != null:
		_shake_full = maxf(_shake_full, float(cam.get("shake_now")))
	var cry := _elite.get_node_or_null("Entrance")
	if cry == null or not bool(cry.get("screaming")):
		_step = "after"
		return
	_entr_frames += 1
	_check(_elite.global_position.distance_to(_elite_p) < 0.01, "o elite andou no grito")
	_check(float(_elite.get("_touch_cd")) <= 0.0, "o elite feriu pelo toque no grito")
	_check(_player.global_position.distance_to(_p0) < 0.5, "o jogador foi empurrado")
	if _entr_frames == 30 and not _hurt_done:
		_hurt_done = true
		var hp := float(_elite.get("hp"))
		_elite.call("hurt", 50.0, "Teste")
		_check(float(_elite.get("hp")) < hp, "o elite não toma dano no grito")


func _after() -> void:
	_check(_entr_frames >= 90 and _entr_frames <= 100, "grito durou %d quadros (~96)" % _entr_frames)
	_check(_shake_full >= 5.0, "tremor do grito fraco: %s" % _shake_full)
	_check(_flash_full > 0.2 and _flash_full <= 0.38 + 1e-4, "clarão fora da faixa: %s" % _flash_full)
	_flash_hi = _flash_full
	var log: PackedFloat32Array = _screen().get("pulse_log")
	_check(log.size() == 1, "um pulso de clarão por grito (%d)" % log.size())
	_check(float(_player.get("hp")) < _hp0, "o jogador não levou dano na entrada")
	_check(_dmg_total() - 50.0 > _dmg0, "os golpes do jogador não feriram na entrada")
	# Empurrão: todos do raio mais longe do elite; quem estava mais perto andou mais.
	var moved_near := 0.0
	for k in _inside.size():
		var p: Vector2 = _combat.call("pos", _inside[k])
		var d := p.distance_to(_at)
		_check(d > _inside_d0[k] + 4.0, "selvagem a %d px não foi afastado (%s)" % [_inside_d0[k], d])
		if _inside_d0[k] == 60.0:
			moved_near = maxf(moved_near, d - 60.0)
	_check(moved_near > 40.0, "empurrão fraco perto do elite: %s" % moved_near)
	var po: Vector2 = _combat.call("pos", _outside)
	_check(po.distance_to(_outside_p) < 0.01, "selvagem fora do raio andou")
	for k: String in _nodes:
		var n: Node2D = _nodes[k]
		var moved := n.global_position.distance_to(_node_p0[k])
		if k == "common":
			_check(moved > 10.0 and n.global_position.distance_to(_at) > (_node_p0[k] as Vector2).distance_to(_at), "nó comum não foi afastado (%s)" % moved)
		else:
			_check(moved < 0.01, "%s foi empurrado (%s)" % [k, moved])
	# Visual: aura e poças abaixo dos sprites, ondas por cima.
	var fx: Node = _elite.get_node("Fx")
	var aura := fx.get_node("Aura") as CanvasItem
	_check(not aura.z_as_relative and aura.z_index < 0, "aura não está abaixo dos sprites")
	var pool := fx.get_node("Ground/Pool0") as CanvasItem
	_check(not pool.z_as_relative and pool.z_index < 0, "poça não está abaixo dos sprites")
	_check(_elite.z_index >= 1 and _player.z_index >= 0, "sprites acima do chão")
	# Persegue: jogador a 220 px; em 40 quadros o elite chega mais perto.
	_player.global_position = _elite.global_position + Vector2(220, 0)
	_chase_d0 = _player.global_position.distance_to(_elite.global_position)
	_wait = 0
	_step = "chase"


func _chase() -> void:
	_wait += 1
	if _wait < 40:
		return
	var d := _player.global_position.distance_to(_elite.global_position)
	_check(d < _chase_d0 - 20.0, "o elite não persegue depois do grito (%s → %s)" % [_chase_d0, d])
	# Opção de acessibilidade: Tremor forte desligado.
	var gs := root.get_node("GameSettings")
	_real_settings = str(gs.get("path"))
	gs.set("path", TEST_SETTINGS)
	gs.call("set_value", "strong_shake", false)
	_flash_full = 0.0
	var screen := _screen()
	screen.set("_flash_at", -99.0)
	var cam := _cam()
	cam.set("_rumble_left", 0.0)
	cam.set("_shake", 0.0)
	_wait = 0
	var ids: Array[String] = ["furious"]
	var e: Node2D = _er.call("summon", float(_run.get("time")), ids)
	_check(e != null and e.get_node_or_null("Entrance") != null, "summon direto cria já gritando")
	_t_prev = float(_run.get("time")) - 0.001
	_step = "low"


func _low_frame() -> void:
	_no_pause("grito reduzido")
	_shake_low = maxf(_shake_low, float(_cam().get("shake_now")))
	_wait += 1
	if _wait < 100:
		return
	_flash_low = _flash_full
	_check(_shake_low > 0.0 and _shake_low < _shake_full * 0.5, "tremor reduzido %s vs cheio %s" % [_shake_low, _shake_full])
	_check(_flash_low > 0.0 and _flash_low < 0.2, "clarão reduzido %s" % _flash_low)
	var log: PackedFloat32Array = _screen().get("pulse_log")
	for i in range(1, log.size()):
		_check(log[i] - log[i - 1] >= 0.5, "dois pulsos em menos de 0,5 s")
	_restore_settings()
	# A placa do 1º elite entra quando o nome grande dele some.
	var piece: Node = _scene.get_node("HUD").call("piece", "Elites")
	_check((piece.call("shown") as PackedStringArray).has(str(_elite.get("mon_name")).to_upper()), "placa do elite na HUD")
	_step = "arrow"


func _arrow() -> void:
	var hud := _scene.get_node("HUD")
	var arrows: Node = hud.call("piece", "EliteArrows")
	arrows.call("tick", DT)
	var before := int(arrows.call("arrow_count"))
	var E := load("res://scripts/elite.gd")
	var def: Dictionary = (load("res://scripts/shiny_wild.gd") as GDScript).call("def_of", null, 19, -1)
	var ids: Array[String] = ["blink"]
	var far: Node2D = E.call("spawn", self, def, _player.global_position + Vector2(900, 0), 1.0, 1.0, 1.0, ids)
	far.set("stun_t", 1000.0)
	arrows.set("_since", 99.0)
	arrows.call("tick", DT)
	var n := int(arrows.call("arrow_count"))
	_check(n == before + 1, "seta de borda para o elite fora da vista (%d → %d)" % [before, n])
	var right := false
	for i in n:
		right = right or (arrows.call("arrow_at", i) as Vector2).x > 1100.0
	_check(right, "seta na borda direita")
	_step = "done"
