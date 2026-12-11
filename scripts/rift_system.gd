extends Node

## Fenda, como no jogo antigo: a partir de 1:15, a cada 30 s, com chance
## que sobe (20% a 100%) se a anterior falhou. Não abre com chefe vivo
## nem nos 2 min antes do Mewtwo. Dura 45 s. Entrar leva à arena (150 s)
## contra um lendário de Kanto que não é o chefe da região.

const CHECK := 30.0
const CHANCE := 0.2
const TTL := 45.0
const FROM := 75.0
const CUT := 780.0
const ARENA_TIME := 150.0
const RETURN_GRACE := 1.5 ## s sem apanhar ao reaparecer no mapa
const ARENA_AT := Vector2(1280, 640)
const TILE := 32.0
## Meia-largura da zona sem peças do mapa em volta da arena (cobre a maior, a gruta do Articuno: 640 px).
const ARENA_PROPS_HALF := 704.0
const LEGENDS: Array[int] = [144, 145, 146, 151]
const Portal := preload("res://scripts/rift_portal.gd")
const ANNOUNCE_FOR := 4.5 ## s do aviso "Uma fenda se abriu!" na HUD
const RANGED := ["psychic", "electric", "ghost", "fairy", "fire", "water", "ice", "dragon"]
## O Mew tem arena e entrada próprias (docs/plans/2026-12-04-mew-jogo-da-imitacao.md): o Jardim das
## Pegadas no lugar da arena genérica e a cena "O Jogo da Imitação" antes da luta (fase "intro").
const MEW_DEX := 151
const MewGarden := preload("res://scripts/mew_garden.gd")
const MewIntro := preload("res://scripts/mew_intro.gd")
## O Moltres também (docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md): o Estádio das Cinzas e a
## cena "A Última Volta da Chama".
const MOLTRES_DEX := 146
const MoltresStadium := preload("res://scripts/moltres_stadium.gd")
const MoltresIntro := preload("res://scripts/moltres_intro.gd")
## O Articuno também (docs/plans/2026-12-11-articuno-pixel-art.md): a Câmara Funda das Ilhas Espuma e a cena
## "O Gelo que Respira".
const ARTICUNO_DEX := 144
const ArticunoGrotto := preload("res://scripts/articuno_grotto.gd")
const ArticunoIntro := preload("res://scripts/articuno_intro.gd")
## O Zapdos também (docs/plans/2026-12-11-correcoes-2.md, item 4): a Usina da Ilha do Trovão e a cena
## "A Carga do Raio".
const ZAPDOS_DEX := 145
const ZapdosStadium := preload("res://scripts/zapdos_stadium.gd")
const ZapdosIntro := preload("res://scripts/zapdos_intro.gd")

var _check := CHECK
var _misses := 0
var _portal: Node2D
var _ttl := 0.0
var _age := 0.0
var _phase := ""
var _swallow := 0.0
var _arena_t := 0.0
var _end := 0.0
var _down := 0.0
var _back := Vector2.ZERO
var _legend_name := ""
var _legend_dex := 0
## Captura do lendário vencido (LegendCapture, plano 2026-12-09-captura-de-lendarios): enquanto existe, a saída espera.
var _capture: LegendCapture
var _stashed: Array[Node] = []
var _dex_book: Array = []
var _sheets: Dictionary = {}
var _force_dex := 0 ## painel DEV: o próximo lendário sorteado é este
var _intro: Node
var _intro_mon: Dictionary = {}
var _intro_when := 0.0


func _ready() -> void:
	add_to_group("rift")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.name = "RiftHud"
	layer.layer = 8
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var hud := Control.new()
	hud.set_script(preload("res://scripts/rift_hud.gd"))
	layer.add_child(hud)


func busy() -> bool:
	return _phase != ""


## Fase da fenda ("", "swallow", "intro", "fight", "won", "lost").
func phase() -> String:
	return _phase


## Painel DEV: abre a fenda colada no jogador já com `dex` sorteado; a viagem começa no quadro seguinte.
func debug_force(dex: int) -> void:
	if _phase != "":
		return
	_force_dex = dex
	_close_portal()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	_open_near(player)
	if _portal and player:
		player.global_position = _portal.global_position + Vector2(0, -10)


func dismiss() -> void:
	if _phase != "":
		return
	_close_portal()


func debug_open() -> void:
	if _phase != "":
		return
	_close_portal()
	_open_near(get_tree().get_first_node_in_group("player") as Node2D)


## Tempo que resta na arena (s), ou -1 fora dela. O placar da HUD (hud_clock.gd) mostra no lugar do relógio.
func arena_left() -> float:
	if _phase == "fight":
		return maxf(0.0, ARENA_TIME - _arena_t)
	if _phase == "won" or _phase == "lost":
		return 0.0
	return -1.0


func paint(hud: Control) -> void:
	var box := hud.size
	if _phase == "swallow":
		var u := clampf(1.0 - _swallow / 1.15, 0.0, 1.0)
		hud.draw_rect(Rect2(Vector2.ZERO, box), Color(0.05, 0.0, 0.12, u * 0.92))
	if _portal == null or not is_instance_valid(_portal) or _phase != "":
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var cam := get_viewport().get_camera_2d()
	if player == null or cam == null:
		return
	# Acima do topo da fenda: o rótulo e a seta não cobrem o portal.
	var world := _portal.global_position + Vector2(0, -Portal.TOP)
	var screen := (world - cam.get_screen_center_position()) * cam.zoom + box * 0.5
	var beat := 0.5 + sin(_age * 7.0) * 0.5
	var off := screen.x < 0.0 or screen.y < 0.0 or screen.x > box.x or screen.y > box.y
	if off:
		# Margem que deixa a seta fora do cartão do Pokémon, do placar e do dock da HUD.
		var margin := Vector2(64, 140)
		var edge := Vector2(clampf(screen.x, margin.x, box.x - margin.x), clampf(screen.y, margin.y, box.y - margin.y))
		var dir := (screen - edge).normalized()
		hud.draw_circle(edge, 30.0 + beat * 8.0, Color(0.48, 0.22, 0.9, 0.22 + beat * 0.15))
		var tip := edge + dir * 36.0
		var side := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array([tip, edge - dir * 8.0 + side * 16.0, edge - dir * 8.0 - side * 16.0])
		hud.draw_colored_polygon(pts, Color("e2d0ff") if beat > 0.5 else Color("a06bff"))
		var meters := int(round(player.global_position.distance_to(_portal.global_position) / TILE))
		_text(hud, "FENDA · %d m · %d s" % [meters, int(ceil(_ttl))], edge - dir * 28.0, 10, Color("e2d0ff"))
	else:
		var bob := absf(sin(_age * 4.0)) * 10.0
		var at := screen + Vector2(0, -16.0 - bob)
		var pts2 := PackedVector2Array([at + Vector2(-15, -12), at + Vector2(15, -12), at + Vector2(0, 8)])
		hud.draw_colored_polygon(pts2, Color("e2d0ff") if beat > 0.5 else Color("a06bff"))
		_text(hud, "FENDA · %d s" % int(ceil(_ttl)), at + Vector2(0, -16), 10, Color("e2d0ff"))


func _process(delta: float) -> void:
	if _phase == "swallow":
		_tick_swallow(delta)
		return
	if _phase == "intro":
		# a cena do Mew corre sozinha (mew_intro.gd); o tempo da arena só conta na luta
		return
	if get_tree().paused:
		return
	if _phase == "fight" or _phase == "won" or _phase == "lost":
		_tick_arena(delta)
		return
	if _portal and is_instance_valid(_portal):
		_age += delta
		_ttl -= delta
		_portal.call("set_gate", _age, _ttl, 0.0)
		if _ttl <= 0.0:
			_close_portal()
		else:
			_try_enter()
		return
	var run := get_parent()
	if run == null or str(run.get("state")) != "playing":
		return
	var now := float(run.time)
	if now <= FROM or now >= CUT:
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = CHECK
	if _boss_up():
		return
	if Rng.rift.randf() < CHANCE * float(1 + _misses):
		_misses = 0
		_open_near(get_tree().get_first_node_in_group("player") as Node2D)
	else:
		_misses += 1


func _open_near(player: Node2D) -> void:
	if player == null:
		return
	var map := get_tree().get_first_node_in_group("clearing_map")
	var at := player.global_position + Vector2(440, 0)
	for _i in 24:
		var ang := Rng.rift.randf() * TAU
		var dist := Rng.rift.randf_range(380.0, 560.0)
		var try_at := player.global_position + Vector2(cos(ang) * dist, sin(ang) * dist * 0.85)
		if map and map.has_method("solid") and bool(map.call("solid", try_at)):
			continue
		at = try_at
		break
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		return
	_portal = Node2D.new()
	_portal.name = "RiftPortal"
	_portal.set_script(Portal)
	world.add_child(_portal)
	_portal.global_position = at
	_ttl = TTL
	_age = 0.0
	_portal.call("set_gate", 0.0, TTL, 0.0)
	var run := get_parent()
	if run and run.has_method("announce"):
		run.call("announce", "Uma fenda se abriu!\nSiga a flecha roxa: um lendário espera lá dentro", ANNOUNCE_FOR, "rift")


func _try_enter() -> void:
	var run := get_parent()
	if run == null or str(run.get("state")) != "playing":
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or bool(player.get("down")):
		return
	var mouth := _portal.global_position + Vector2(0, -10)
	if player.global_position.distance_to(mouth) > 30.0:
		return
	_phase = "swallow"
	Sfx.ui(Sfx.RIFT)
	_swallow = 1.15
	_back = player.global_position
	get_tree().paused = true


func _tick_swallow(delta: float) -> void:
	_swallow -= delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and _portal and is_instance_valid(_portal):
		var u := clampf(1.0 - _swallow / 1.15, 0.0, 1.0)
		player.global_position = player.global_position.lerp(_portal.global_position, 0.08 + u * 0.12)
		_portal.call("set_gate", _age, _ttl, u)
	if _swallow > 0.0:
		return
	_arrive()


func _arrive() -> void:
	var run := get_parent()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var world := get_tree().get_first_node_in_group("world")
	if player == null or world == null:
		_phase = ""
		get_tree().paused = false
		return
	_stash()
	_close_portal()
	var mon := _pick_legend()
	var dex := int(mon.get("dex", 145))
	_legend_dex = dex
	_legend_name = str(mon.get("name", "Zapdos"))
	var tint := _type_color(mon)
	var arena := Node2D.new()
	arena.name = "RiftArena"
	if dex == MEW_DEX:
		arena.set_script(MewGarden)
		world.add_child(arena)
		arena.global_position = ARENA_AT
		arena.call("mount")
	elif dex == MOLTRES_DEX:
		arena.set_script(MoltresStadium)
		world.add_child(arena)
		arena.global_position = ARENA_AT
		arena.call("mount")
	elif dex == ARTICUNO_DEX:
		arena.set_script(ArticunoGrotto)
		world.add_child(arena)
		arena.global_position = ARENA_AT
		arena.call("mount")
	elif dex == ZAPDOS_DEX:
		arena.set_script(ZapdosStadium)
		world.add_child(arena)
		arena.global_position = ARENA_AT
		arena.call("mount")
	else:
		arena.set_script(preload("res://scripts/rift_arena.gd"))
		world.add_child(arena)
		arena.global_position = ARENA_AT
		arena.tint = tint
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map and map.has_method("hold_disc"):
		map.call("hold_disc", ARENA_AT, 11.0 * TILE)
	# Sem altares, baús, fontes nem armadilhas do mapa dentro da arena (a gruta do Articuno é a maior: meia-largura 640).
	var props := get_tree().get_first_node_in_group("prop_stream")
	if props != null:
		props.call("hold", ARENA_AT, ARENA_PROPS_HALF)
	player.global_position = ARENA_AT + Vector2(0, TILE * 3.0)
	player.set("velocity", Vector2.ZERO)
	var face := player.get_node_or_null("Sprite")
	if face:
		face.set("facing", 4)
		if face.has_method("_apply_frame"):
			face.call("_apply_frame")
	if dex == MEW_DEX:
		_begin_mew(arena, mon, float(run.time) if run else 120.0)
		return
	if dex == MOLTRES_DEX:
		_begin_moltres(arena, mon, float(run.time) if run else 120.0)
		return
	if dex == ARTICUNO_DEX:
		_begin_articuno(arena, mon, float(run.time) if run else 120.0)
		return
	if dex == ZAPDOS_DEX:
		_begin_zapdos(arena, mon, float(run.time) if run else 120.0)
		return
	_spawn_legend(world, mon, dex, float(run.time) if run else 120.0)
	_phase = "fight"
	_arena_t = 0.0
	_down = 0.0
	_end = 0.0
	add_to_group("rift_hold")
	get_tree().paused = false
	if run and run.has_method("_banner"):
		run.call("_banner", "%s esperava você na fenda!" % _legend_name, "rift")
		run.set("_banner_left", 3.2)


## Entrada do Mew: a árvore continua pausada, sem chefe, HUD nem tempo de arena até o fim da cena.
func _begin_mew(garden: Node2D, mon: Dictionary, when: float) -> void:
	_phase = "intro"
	_intro_mon = mon
	_intro_when = when
	_intro = CanvasLayer.new()
	_intro.name = "MewIntro"
	_intro.set_script(MewIntro)
	add_child(_intro)
	_intro.finished.connect(_on_mew_intro)
	_intro.call("play", garden, _sheet(MEW_DEX))


## Entrada do Moltres: como a do Mew (árvore pausada, sem chefe, HUD nem tempo de arena até o fim).
func _begin_moltres(stadium: Node2D, mon: Dictionary, when: float) -> void:
	_phase = "intro"
	_intro_mon = mon
	_intro_when = when
	_intro = CanvasLayer.new()
	_intro.name = "MoltresIntro"
	_intro.set_script(MoltresIntro)
	add_child(_intro)
	_intro.finished.connect(_on_mew_intro)
	_intro.call("play", stadium)


## Entrada do Articuno: como as outras (árvore pausada, sem chefe, HUD nem tempo de arena até o fim).
func _begin_articuno(pass_: Node2D, mon: Dictionary, when: float) -> void:
	_phase = "intro"
	_intro_mon = mon
	_intro_when = when
	_intro = CanvasLayer.new()
	_intro.name = "ArticunoIntro"
	_intro.set_script(ArticunoIntro)
	add_child(_intro)
	_intro.finished.connect(_on_mew_intro)
	_intro.call("play", pass_)


## Entrada do Zapdos: como as outras (árvore pausada, sem chefe, HUD nem tempo de arena até o fim).
func _begin_zapdos(plant: Node2D, mon: Dictionary, when: float) -> void:
	_phase = "intro"
	_intro_mon = mon
	_intro_when = when
	_intro = CanvasLayer.new()
	_intro.name = "ZapdosIntro"
	_intro.set_script(ZapdosIntro)
	add_child(_intro)
	_intro.finished.connect(_on_mew_intro)
	_intro.call("play", plant)


## Fim de uma entrada (Mew, Moltres, Articuno ou Zapdos): o lendário nasce onde a cena o deixou e a luta começa.
func _on_mew_intro(at: Vector2) -> void:
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		_phase = ""
		get_tree().paused = false
		return
	_spawn_legend(world, _intro_mon, int(_intro_mon.get("dex", MEW_DEX)), _intro_when, at)
	_phase = "fight"
	_arena_t = 0.0
	_down = 0.0
	_end = 0.0
	add_to_group("rift_hold")
	get_tree().paused = false


## Cena do Mew em andamento (para os checks e a captura); null fora dela.
func intro() -> Node:
	return _intro if _intro and is_instance_valid(_intro) and bool(_intro.call("running")) else null


func _spawn_legend(world: Node, mon: Dictionary, dex: int, when: float, at := Vector2.INF) -> void:
	var book: Dictionary = _sheet(dex)
	var types: Array = mon.get("types", [])
	var ranged := false
	for typ in types:
		if RANGED.has(str(typ)):
			ranged = true
	var spd := clampf(48.0 + (float(mon.get("spd", 100)) - 78.0) * 0.6, 48.0, 105.0)
	var info := {
		"dex": dex,
		"name": _legend_name,
		"hp": int(round(3200.0 + when * 18.0)),
		"spd": spd,
		"dmg": int(round(36.0 + when / 20.0)),
		"xp": int(round(500.0 + when * 1.2)),
		"idle": book.get("Idle", {}),
		"walk": book.get("Walk", {}),
	}
	var body := Node2D.new()
	body.name = "RiftLegend"
	body.set_script(load("res://scripts/wild_enemy.gd"))
	world.add_child(body)
	body.global_position = at if at != Vector2.INF else ARENA_AT + Vector2(0, -TILE * 3.5)
	body.setup(info)
	body.add_to_group("boss")
	body.add_to_group("legend")
	body.set("legend_phase", 1)
	if ranged:
		var brain := Node.new()
		brain.name = "Brain"
		var power := float(int(round(18.0 + when / 40.0)))
		if LegendBrain.has_kit(dex):
			brain.set_script(load("res://scripts/legend_brain.gd"))
			body.add_child(brain)
			brain.call("setup", 0.9, power, dex, _type_color(mon), int(body.get("side")))
		else:
			brain.set_script(load("res://scripts/mewtwo_boss.gd"))
			body.add_child(brain)
			brain.call("setup", 0.9, power)


func _tick_arena(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	_keep(player)
	var legend := _legend()
	if legend:
		_keep(legend)
	if _phase == "fight":
		_arena_t += delta
		if player and bool(player.get("down")):
			_down += delta
		else:
			_down = 0.0
		if legend == null:
			_win()
		elif _down > 1.4 or _arena_t > ARENA_TIME:
			_lose()
		return
	if _capture != null:
		return
	_end -= delta
	if _end <= 0.0:
		_finish()


func _win() -> void:
	_phase = "won"
	Sfx.ui(Sfx.LEGEND)
	_end = 2.2
	_shelter()
	var journal := get_node_or_null("/root/Journal")
	if journal:
		journal.call("note_rift")
	var run := get_parent()
	if run and run.has_method("_banner"):
		run.call("_banner", "Você venceu %s!" % _legend_name, "rift")
		run.set("_banner_left", 3.2)
	# Os objetos que o lendário soltou voam para o jogador antes de a arena fechar (rift.js won: Pickups.pullAll).
	for node in get_tree().get_nodes_in_group("pickup"):
		node.set("pulled", true)
	_start_capture()


## A Pokébola no lendário vencido (rift.js won → captureStep): a cena pausa a run; a arena só fecha depois dela.
func _start_capture() -> void:
	if _legend_dex <= 0 or not bool(Stats.mon_of(_legend_dex).get("leg", false)):
		return
	# Captura trancada até vencer a Caverna Cerúlea (plano kanto, fatia K7): vence-se o lendário, sem a Pokébola.
	if not LegendCapture.unlocked(get_tree()):
		var run := get_parent()
		if run and run.has_method("_banner"):
			run.call("_banner", "Você venceu %s!\nA captura de lendários se libera ao vencer a Caverna Cerúlea." % _legend_name, "rift")
			run.set("_banner_left", 3.6)
		return
	_capture = LegendCapture.new()
	_capture.name = "LegendCapture"
	add_child(_capture)
	_capture.finished.connect(_on_capture_finished)
	_capture.begin(_legend_dex)


func _on_capture_finished(_captured: bool) -> void:
	if _capture != null:
		_capture.queue_free()
	_capture = null


## Captura em andamento (checks e painel DEV); null fora dela.
func capture() -> LegendCapture:
	return _capture


func _lose() -> void:
	_phase = "lost"
	_end = 1.2
	_shelter()
	var run := get_parent()
	if run and run.has_method("_banner"):
		run.call("_banner", "A fenda expulsou você…", "rift")
		run.set("_banner_left", 2.6)


## Decidida a luta, o jogador não apanha mais na arena (o lendário e os tiros seguem lá por um instante);
## quem caiu levanta com 30% da vida, como no web (rift.js finish -> revive(0.3)). Sem isso, um golpe na
## saída derrubava o jogador sem encerrar a run (player_fell ignora quedas com a fenda ocupada).
func _shelter() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	player.set("rift_safe", true)
	if bool(player.get("down")):
		player.set("down", false)
		player.set("hp", float(player.get("max_hp")) * 0.3)
		player.modulate = Color.WHITE


func _finish() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		player.global_position = _back
		player.set("velocity", Vector2.ZERO)
		player.set("rift_safe", false)
		player.call("grace", RETURN_GRACE)
	var legend := _legend()
	if legend:
		legend.queue_free()
	var world := get_tree().get_first_node_in_group("world")
	if world:
		var arena := world.get_node_or_null("RiftArena")
		if arena:
			arena.queue_free()
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map and map.has_method("release_disc"):
		map.call("release_disc")
	var props := get_tree().get_first_node_in_group("prop_stream")
	if props != null:
		props.call("release")
	for node in _stashed:
		if is_instance_valid(node):
			node.process_mode = Node.PROCESS_MODE_INHERIT
			node.visible = true
	_stashed.clear()
	var horde := Combat.horde()
	if horde:
		horde.set_stashed(false)
	if is_in_group("rift_hold"):
		remove_from_group("rift_hold")
	_phase = ""
	_arena_t = 0.0


func _stash() -> void:
	_stashed.clear()
	for node in Combat.enemy_nodes():
		if node.is_in_group("legend"):
			continue
		_stashed.append(node)
		node.process_mode = Node.PROCESS_MODE_DISABLED
		node.visible = false
	var horde := Combat.horde()
	if horde:
		horde.set_stashed(true)


func _keep(body: Node2D) -> void:
	if body == null:
		return
	var off := body.global_position - ARENA_AT
	var limit := (11.0 - 1.4) * TILE
	if off.length() > limit:
		body.global_position = ARENA_AT + off.normalized() * limit
	# obstáculos da arena (as colunas de gelo do Articuno): quem tiver `push_out` empurra o corpo para fora
	var world := get_tree().get_first_node_in_group("world")
	var arena := world.get_node_or_null("RiftArena") if world else null
	if arena and arena.has_method("push_out"):
		body.global_position = arena.call("push_out", body.global_position, 12.0)


func _legend() -> Node2D:
	for node in get_tree().get_nodes_in_group("legend"):
		if is_instance_valid(node) and float(node.get("hp")) > 0.0:
			return node as Node2D
	return null


func _close_portal() -> void:
	if _portal and is_instance_valid(_portal):
		_portal.queue_free()
	_portal = null
	_ttl = 0.0


func _boss_up() -> bool:
	for node in get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(node) and not node.is_in_group("legend"):
			return true
	return get_tree().get_first_node_in_group("finale") != null


func _pick_legend() -> Dictionary:
	_load()
	if _force_dex > 0:
		var forced := _find(_force_dex)
		_force_dex = 0
		if not forced.is_empty():
			return forced
	var pool: Array[Dictionary] = []
	for dex in LEGENDS:
		var mon := _find(dex)
		if not mon.is_empty():
			pool.append(mon)
	if pool.is_empty():
		return {"dex": 145, "name": "Zapdos", "types": ["electric", "flying"], "spd": 120}
	return pool[Rng.rift.randi() % pool.size()]


func _find(dex: int) -> Dictionary:
	for item in _dex_book:
		if item is Dictionary and int((item as Dictionary).get("dex", 0)) == dex:
			return item
	return {}


func _sheet(dex: int) -> Dictionary:
	_load()
	var row: Variant = _sheets.get(str(dex), {})
	return row if row is Dictionary else {}


func _load() -> void:
	if not _dex_book.is_empty():
		return
	var dex: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	if dex is Array:
		_dex_book = dex
	var sheets: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if sheets is Dictionary:
		_sheets = sheets


func _type_color(mon: Dictionary) -> Color:
	var types: Array = mon.get("types", [])
	var key := str(types[0]) if not types.is_empty() else "psychic"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/type_color.json"))
	if parsed is Dictionary and (parsed as Dictionary).has(key):
		return Color(str((parsed as Dictionary)[key]))
	return Color("b48aff")


func note_phase(body: Node, phase: int) -> void:
	var nome := str(body.get("mon_name"))
	var run := get_parent()
	if run == null or not run.has_method("_banner"):
		return
	if phase == 2:
		run.call("_banner", "%s concentra seu poder" % nome, "rift")
		run.set("_banner_left", 2.6)
	elif phase == 3:
		run.call("_banner", "%s perde o controle" % nome, "rift")
		run.set("_banner_left", 2.8)


## Rótulo da seta: Silkscreen com contorno, como a HUD (HudKit.text).
func _text(hud: Control, text: String, at: Vector2, font_size: int, color: Color) -> void:
	HudKit.text(hud, UiStyle.bold, at, text, font_size, color, 1, 4)
