class_name WhirlTide
extends SiteEvent

## Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, J14; números em data/site_themes.json events.whirl_tide; terreno em
## WhirlLayout). Dura a run toda, fora do calendário comum:
## - os redemoinhos: um por gruta. O emblema e a cor na água dizem a que gruta ele leva. Entrar no olho leva para lá em menos de um
##   segundo, sem dano e com folga ao chegar; a beira só puxa de leve, e quem anda para longe sempre vence. A horda também é
##   levada. Quem chega abre uma onda que afasta a horda em volta;
## - a maré: de tempos em tempos os redemoinhos perdem força, param (parados não levam ninguém) e voltam a girar para o outro lado,
##   ligando outros pares. O painel mostra as ligações e quanto falta;
## - as três penas das aves de Kanto (os itens que abrem o local) giram, uma por vez, num redemoinho. Quem viaja por ele a apanha:
##   ela limpa a chegada e fica acesa para a luta (`feathers`, lido por arena_whirl.gd). O da Boca do Mar leva sempre até ela;
## - a virada: a tempestade. Os raios que voltam à Boca alagam por turnos (metade de cada vez, com aviso) e a corrente deles empurra
##   para fora; os redemoinhos passam a dar a volta nas grutas, uma depois da outra, sempre para a frente.

const GROUP := "whirl_tide"
const SITE := WhirlLayout.SITE
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const ChestScript := preload("res://scripts/chest.gd")
const FOAM := Color("dceaf4")
const OUTER := 6
## Para onde cada redemoinho leva em cada maré; na tempestade, o último.
const PAIRS: Array[Array] = [[3, 4, 5, 0, 1, 2], [5, 2, 1, 4, 3, 0]]
const CHAIN: PackedInt32Array = [1, 2, 3, 4, 5, 0]
const FEATHER_NAMES: Array[String] = ["PENA DA TEMPESTADE", "PENA DA GEADA", "PENA DA CHAMA"]
const FEATHER_HUES: Array[Color] = [Color("ffe45e"), Color("a9ecff"), Color("ff9a4d")]
const EVEN := 0b010101 ## raios das grutas 0, 2 e 4
const ODD := 0b101010
enum { RUN, FADE, STILL }

## Penas apanhadas nesta run, na ordem (a arena lê).
static var feathers: Array[int] = []

var to := PackedInt32Array([3, 4, 5, 0, 1, 2, 0]) ## gruta de destino de cada redemoinho
var part := RUN
var left := 0.0 ## s que faltam da parte em curso
var turn := 0
var storm := false
var angle := 0.0 ## giro acumulado (rad)
var riding := -1 ## redemoinho em que o jogador está sendo levado
var ride_t := 0.0
var feather := -1 ## pena no ar
var feather_at := -1 ## e o redemoinho em que ela gira
var dry_mask := 0 ## raios alagados agora
var next_mask := 0
var flood_left := 0.0 ## s até a água mudar de raio (só na tempestade)
var flood_warn := 0.0 ## 0 a 1: o aviso
var pushed := false ## a corrente levando o jogador
var marks: WhirlMarks
## Checks.
var rides := 0
var foe_rides := 0
var swaps := 0
var floods := 0
var washes := 0

var _c: Dictionary = {}
var _w: Dictionary = {}
var _s: Dictionary = {}
var _f: Dictionary = {}
var _hud: WhirlHud
var _stopped := false
var _tick := 0
var _cool := 0.0
var _feather_t := 0.0
var _goal := Vector2.ZERO
var _wet := Vector2.ZERO
var _spots := PackedVector4Array()
var _told := false
var _out_room := -1
var _out := Vector2.ZERO


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_c = c
	_w = c["whirl"]
	_s = c["storm"]
	_f = c["feather"]
	feathers.clear()
	left = float(_w["first_s"])
	_feather_t = float(_f["first_s"])
	_spots.resize(7)
	_hud = WhirlHud.new()
	_hud.name = "WhirlHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if host == null or _stopped:
		return
	marks = WhirlMarks.new()
	marks.name = "WhirlMarks"
	host.add_child(marks)
	marks.setup(self)
	var chest := Node2D.new()
	chest.set_script(ChestScript)
	host.add_child(chest)
	chest.call("setup", ChestScript.BIG, WhirlLayout.tile_of(WhirlLayout.CHEST))
	_show()


## O final começou (GymBattle): tudo que era das ilhas sai do mapa. As penas ficam para a arena.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	riding = -1
	pushed = false
	feather = -1
	if is_instance_valid(marks):
		marks.queue_free()
	marks = null
	_hud.visible = false
	flood_warn = 0.0
	dry_mask = 0
	WhirlLayout.set_flooded(0)
	_wet = Vector2.ZERO
	_show()


func playing() -> bool:
	return not _stopped and marks != null and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		return
	_tick += 1
	_cool = maxf(0.0, _cool - delta)
	if not _told and float(_run.get("time")) > 4.0:
		_told = true
		_announce("O SÍMBOLO NA ÁGUA mostra a gruta aonde o redemoinho leva", 4.2)
	_turn_tick(delta)
	_storm_tick(delta)
	_feather_tick(delta)
	_player_tick(delta, player)
	_horde_tick(player.global_position)
	_show()


# ---------------------------------------------------------------- os redemoinhos

## 0 a 1: a força do giro agora.
func power() -> float:
	match part:
		FADE:
			return clampf(left / float(_w["fade_s"]), 0.0, 1.0)
		STILL:
			return 0.0
	return 1.0


## s até a troca de pares (na tempestade não há mais troca).
func until_swap() -> float:
	if storm:
		return INF
	return left + (float(_w["fade_s"]) + float(_w["still_s"]) if part == RUN else (float(_w["still_s"]) if part == FADE else 0.0))


## Sentido do giro: muda a cada maré.
func way() -> float:
	return 1.0 if storm or turn % 2 == 0 else -1.0


func live() -> bool:
	return part != STILL


## Gruta para onde o redemoinho `k` vai levar depois da troca em curso.
func next_of(k: int) -> int:
	if k == WhirlLayout.MOUTH:
		return to[k]
	var coming := storm or float(_run.get("time")) >= float(_s["at"])
	return CHAIN[k] if coming else PAIRS[(turn + 1) % 2][k]


func _turn_tick(delta: float) -> void:
	angle = fposmod(angle + delta * float(_w["spin"]) * power() * way(), TAU * 100.0)
	if part == RUN and storm:
		return
	left -= delta
	var late := float(_run.get("time")) >= float(_s["at"])
	if part == RUN and late and left > 0.0:
		left = 0.0 # a tempestade não espera a maré
	if left > 0.0:
		return
	part = (part + 1) % 3
	match part:
		FADE:
			left = float(_w["fade_s"])
			_announce("A TEMPESTADE CHEGOU às ilhas!" if late else "Os redemoinhos vão parar e trocar de destino", 2.6, "boss" if late else "")
			Sfx.ui(Sfx.QUAKE if late else Sfx.CONFIRM)
		STILL:
			left = float(_w["still_s"])
		RUN:
			_swap(late)


func _swap(late: bool) -> void:
	swaps += 1
	turn += 1
	storm = late
	left = float(_w["run_s"])
	for k in OUTER:
		to[k] = CHAIN[k] if storm else PAIRS[turn % 2][k]
	if feather < 0:
		to[WhirlLayout.MOUTH] = turn % OUTER
	if storm:
		flood_left = float(_s["warn_s"])
		next_mask = EVEN
		_announce("A VOLTA VAI ALAGAR! Os redemoinhos agora só levam adiante", 4.6, "boss")
		Cam.rumble_in(get_tree(), 1.6, 0.6)
		Sfx.ui(Sfx.LAND)


# ---------------------------------------------------------------- a tempestade

func _storm_tick(delta: float) -> void:
	if not storm:
		return
	flood_left -= delta
	var warn := float(_s["warn_s"])
	flood_warn = clampf(1.0 - flood_left / warn, 0.02, 1.0) if flood_left < warn else 0.0
	if flood_left < warn and flood_left + delta >= warn and floods > 0:
		_announce("A corrente vai mudar de galeria", 2.2)
		Sfx.ui(Sfx.CONFIRM)
	if flood_left <= 0.0:
		floods += 1
		dry_mask = next_mask
		WhirlLayout.set_flooded(dry_mask)
		next_mask = ODD if dry_mask == EVEN else EVEN
		flood_left = float(_s["hold_s"])
		flood_warn = 0.0
		Sfx.ui(Sfx.LAND)
	_wet = _wet.move_toward(Vector2(1.0 if dry_mask & EVEN else 0.0, 1.0 if dry_mask & ODD else 0.0), delta * 1.4)


func swims(player: Node2D) -> bool:
	var types := player.call("types_now") as Array
	return types.has("water") or MapFx.is_airborne(int(player.get("species")), types)


# ---------------------------------------------------------------- as penas

func _feather_tick(delta: float) -> void:
	if feather >= 0 or feathers.size() >= 3 or riding >= 0:
		return
	_feather_t -= delta
	if _feather_t > 0.0:
		return
	feather = feathers.size()
	# Num redemoinho de fora, longe do jogador: há o que atravessar.
	var here := WhirlLayout.room(_player().global_position)
	feather_at = Rng.elite.randi_range(0, OUTER - 1)
	while feather_at == here:
		feather_at = (feather_at + 2) % OUTER
	to[WhirlLayout.MOUTH] = feather_at
	_announce("A %s gira no redemoinho: %s" % [FEATHER_NAMES[feather], WhirlLayout.NAMES[feather_at]], 4.4, "boss")
	Sfx.ui(Sfx.LEVELUP)


func _take_feather(at: Vector2) -> void:
	var k := feather
	feathers.append(k)
	feather = -1
	feather_at = -1
	_feather_t = float(_f["every_s"])
	_hud.stamp(k)
	SiteBoon.grant("", 0.0, float(_f["boon"]), float(_f["boon_s"]), FEATHER_NAMES[k])
	_announce("%s (%d de 3)! Ela já vale na luta, e o Lugia perde %d%% de vida" % [FEATHER_NAMES[k], feathers.size(), int(float(_f["boss_k"]) * 100.0) * feathers.size()], 4.6, "boss")
	Sfx.ui(Sfx.SHINY)
	marks.burst(k, at)
	var horde := _horde()
	if horde == null:
		return
	var r := float(_f["r"])
	for i in range(horde.count - 1, -1, -1):
		if horde.pos[i].distance_squared_to(at) < r * r and (horde.flags[i] & HordeSystem.FLAG_DEAD) == 0:
			horde.stun_for(i, float(_f["stun_s"]))
			horde.hurt(i, horde.max_hp[i] * float(_f["foe_k"]), "Pena")


# ---------------------------------------------------------------- o jogador

func _player_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	if riding >= 0:
		_ride_tick(delta, player)
		return
	if pushed:
		_push_tick(delta, player)
		return
	if WhirlLayout.is_flooded(p) and not swims(player):
		pushed = true
		washes += 1
		_goal = WhirlLayout.bed_end(WhirlLayout.bed_at(p))
		player.call("grace", 0.8 + p.distance_to(_goal) / float(_s["px"]))
		_announce("A CORRENTE te leva adiante", 1.8)
		Sfx.ui(Sfx.LAND)
		return
	if not live() or _cool > 0.0:
		return
	var r := float(_w["pull_r"])
	for k in 7:
		var off := WhirlLayout.WHIRLS[k] - p
		var d2 := off.length_squared()
		if d2 > r * r:
			continue
		var d := sqrt(d2)
		if d < float(_w["core_r"]):
			_begin_ride(k, player)
		elif d > 1.0: # puxa e arrasta de lado; andar para longe sempre vence
			var u := 1.0 - d / r
			var dir := off / d
			player.global_position = p + (dir * float(_w["pull_px"]) + Vector2(dir.y, -dir.x) * way() * float(_w["drag_px"])) * u * power() * delta
		return


func _begin_ride(k: int, player: Node2D) -> void:
	riding = k
	ride_t = 0.0
	rides += 1
	var whole := float(_w["ride_s"])
	player.call("grace", whole + 1.6)
	player.set("daze_t", whole + 0.1)
	Sfx.ui(Sfx.LAND)


## Gira para dentro do olho e some; do outro lado, sai na gruta do emblema.
func _ride_tick(delta: float, player: Node2D) -> void:
	var whole := float(_w["ride_s"])
	var before := ride_t
	ride_t += delta
	var c := WhirlLayout.WHIRLS[riding]
	if ride_t < whole:
		var u := ride_t / whole
		player.global_position = c + Vector2.from_angle(angle * 2.0 + u * 9.0 * way()) * (1.0 - u) * float(_w["core_r"])
		player.set("velocity", Vector2.ZERO)
		return
	if before < whole:
		ScreenFade.play(get_tree(), 0.14, 0.12, 0.26, _arrive.bind(riding, to[riding]))
	player.global_position = c


func _arrive(from: int, room: int) -> void:
	riding = -1
	_cool = 0.5
	var player := _player()
	if player == null or _stopped:
		return
	var at := WhirlLayout.exit_of(room)
	player.global_position = at
	player.set("velocity", Vector2.ZERO)
	player.call("grace", float(_w["grace_s"]) + 0.3)
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null:
		map.call("warp_to", at)
	var props := get_tree().get_first_node_in_group("world")
	if props != null:
		PropStream.of(props).refresh_now()
	Sfx.ui(Sfx.CONFIRM)
	Parts.burst(get_tree(), Parts.SPARK, at, 16, 260.0, -PI * 0.5, TAU, FOAM, 6.0, 0.6)
	marks.wave(at)
	var horde := _horde()
	if horde != null: # a onda da chegada abre espaço
		var r := float(_w["out_r"])
		for i in range(horde.count - 1, -1, -1):
			if horde.pos[i].distance_squared_to(at) < r * r and (horde.flags[i] & HordeSystem.FLAG_DEAD) == 0:
				horde.stun_for(i, float(_w["out_stun_s"]))
				horde.hurt(i, horde.max_hp[i] * float(_w["out_k"]), "Onda")
	if feather >= 0 and feather_at == from:
		_take_feather(at)


## A corrente do raio alagado: leva para fora, sem dano, e larga na gruta.
func _push_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position
	var next := p.move_toward(_goal, float(_s["px"]) * delta)
	player.global_position = next
	player.set("velocity", Vector2.ZERO)
	if _tick % 4 == 0:
		Parts.burst(get_tree(), Parts.SPARK, next, 3, 120.0, (p - _goal).angle(), 1.4, FOAM, 5.0, 0.4)
	if next.distance_squared_to(_goal) < 4.0:
		pushed = false
		player.call("grace", 0.8)


# ---------------------------------------------------------------- a horda

## A horda perto do redemoinho mais próximo do jogador também gira e é levada. Cada passada anda por um quarto dela.
func _horde_tick(p: Vector2) -> void:
	if not live():
		return
	var horde := _horde()
	if horde == null:
		return
	var k := 0
	for q in range(1, 7):
		if WhirlLayout.WHIRLS[q].distance_squared_to(p) < WhirlLayout.WHIRLS[k].distance_squared_to(p):
			k = q
	var c := WhirlLayout.WHIRLS[k]
	if c.distance_squared_to(p) > 900.0 * 900.0:
		return
	var r2 := pow(float(_w["pull_r"]), 2.0)
	var core2 := pow(float(_w["core_r"]), 2.0)
	var step := float(_w["foe_px"]) * power() * 4.0 / 60.0
	var spin := way() * 0.8
	if to[k] != _out_room: # a saída só é procurada quando o destino muda
		_out_room = to[k]
		_out = WhirlLayout.exit_of(_out_room)
	for i in range(_tick % 4, horde.count, 4):
		var off := c - horde.pos[i]
		var d2 := off.length_squared()
		if d2 > r2 or (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		if d2 < core2:
			foe_rides += 1
			horde.pos[i] = _out + Vector2(float(i % 7 - 3) * 14.0, float(i / 7 % 5 - 2) * 14.0)
			horde.stun_for(i, float(_w["foe_stun_s"]))
			continue
		var dir := off / maxf(1.0, sqrt(d2))
		horde.pos[i] += (dir + Vector2(dir.y, -dir.x) * spin) * step


func _show() -> void:
	var map := get_tree().get_first_node_in_group("clearing_map") if is_inside_tree() else null
	if map == null:
		return
	var on := live() and not _stopped
	for k in 7:
		_spots[k] = Vector4(WhirlLayout.WHIRLS[k].x * 0.5, WhirlLayout.WHIRLS[k].y * 0.5, float(to[k]), 1.0 if on else 0.0)
	map.call("set_tower", &"wl_spot", _spots)
	map.call("set_tower", &"wl_turn", angle)
	map.call("set_tower", &"wl_wet", _wet)
	var coming := Vector2(1.0 if next_mask & EVEN else 0.0, 1.0 if next_mask & ODD else 0.0)
	map.call("set_tower", &"wl_warn", coming * flood_warn)
	var player := _player()
	if player != null:
		map.call("set_tower", &"wl_foot", Vector4(player.global_position.x * 0.5, player.global_position.y * 0.5, 0.75, 0.0))
