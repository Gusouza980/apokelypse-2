class_name VioletRide
extends FallMarks

## O jogador na corrente de ar do Ginásio de Violet, comum ao mapa (VioletWind) e à arena do Falkner (ArenaViolet), e a queda de quem
## fica sem ela. Na corrente acesa, sobre o vão, uma pena gigante leva o jogador até o piso seguinte: ele só escolhe de que lado
## da corrente vai, e quem já embarcou chega mesmo que o vento pare. No piso, a corrente empurra fraco. Sem corrente, o vão derruba:
## perde uma fração da vida e volta ao último piso seguro. Quem voa não cai.
## O dono diz o que há num ponto (`cell`: 0 fechado, 1 piso, 2 vão) e quanto sopra cada corrente (`gust`: −1 a 1, com o rumo).

const FEATHER := preload("res://assets/maps/violet_feather.png") ## dois quadros de 64 × 64: deitada e em pé
const PLAYER_R := 12.0
const EDGE := 20.0 ## folga lateral dentro da corrente, em px
const Parts := preload("res://scripts/fx_particles.gd")

signal fell
signal boarded(lane: int)

var lanes: Array[Rect2] = [] ## px de mundo
var axes: Array[int] = [] ## VioletLayout.H ou V
var riding := -1
var carry := Vector2.ZERO ## rumo de quem está voando
var push := Vector2.ZERO ## px/s que a corrente deu ao jogador neste passo
var falling := false
var safe := Vector2.ZERO
var rides := 0 ## checks
var falls := 0 ## checks

var _host: Object
var _v_ride := 330.0
var _v_floor := 95.0
var _v_fly := 150.0
var _fall_pct := 0.08
var _tick := 0
var _trail := 0.0


func setup(host: Object, c: Dictionary, rects: Array[Rect2], ax: Array[int], start: Vector2) -> void:
	_host = host
	lanes = rects
	axes = ax
	safe = start
	_v_ride = float(c["ride"])
	_v_floor = float(c["floor"])
	_v_fly = float(c["flier"])
	_fall_pct = float(c["fall_pct"])
	tint = Color(0.62, 0.74, 0.94)


static func flies(player: Node2D) -> bool:
	return bool(player.get("hovers")) or MapFx.is_airborne(int(player.get("species")), player.call("types_now") as Array)


func lane_at(p: Vector2) -> int:
	for i in lanes.size():
		if lanes[i].has_point(p):
			return i
	return -1


func reset() -> void:
	riding = -1
	carry = Vector2.ZERO
	push = Vector2.ZERO


## Um passo da corrente sobre o jogador.
func step(delta: float, player: Node2D) -> void:
	push = Vector2.ZERO
	if falling:
		return
	_tick += 1
	var p := player.global_position
	var here := int(_host.call("cell", p))
	if riding >= 0:
		_fly_on(delta, player, p, here)
		return
	var l := lane_at(p)
	var g := float(_host.call("gust", axes[l])) if l >= 0 else 0.0
	var d := Vector2(signf(g), 0) if l >= 0 and axes[l] == VioletLayout.H else Vector2(0, signf(g))
	if here == 2:
		if flies(player):
			push = d * _v_fly * absf(g)
			player.global_position = p + push * delta
		elif absf(g) > 0.1:
			riding = l
			carry = d
			rides += 1
			boarded.emit(l)
			Parts.burst(get_tree(), Parts.DUST, p, 9, 130.0, d.angle(), 1.4, Color(1, 1, 1, 0.85), 6.0, 0.45)
			_fly_on(delta, player, p, here)
		else:
			_fall(player)
		return
	if g != 0.0:
		push = d * _v_floor * absf(g)
		var map := get_tree().get_first_node_in_group("clearing_map")
		player.global_position = map.call("push_out", p + push * delta, PLAYER_R)
	elif here == 1 and _tick % 6 == 0:
		for q: Vector2 in [Vector2(40, 0), Vector2(-40, 0), Vector2(0, 40), Vector2(0, -40)]:
			if int(_host.call("cell", p + q)) != 1:
				return
		if l < 0:
			safe = p


func _fly_on(delta: float, player: Node2D, p: Vector2, here: int) -> void:
	var r := lanes[riding]
	push = carry * _v_ride
	var to := p + push * delta
	if axes[riding] == VioletLayout.H:
		to.y = clampf(to.y, r.position.y + EDGE, r.end.y - EDGE)
	else:
		to.x = clampf(to.x, r.position.x + EDGE, r.end.x - EDGE)
	player.global_position = to
	_trail += delta
	if _trail > 0.06:
		_trail = 0.0
		Parts.burst(get_tree(), Parts.DUST, p - carry * 26.0, 2, 60.0, (-carry).angle(), 0.8, Color(1, 1, 1, 0.7), 5.0, 0.4)
	# Pousa quando o corpo inteiro já está no piso.
	if here == 1 and int(_host.call("cell", to - carry * PLAYER_R)) == 1:
		riding = -1
		Sfx.at(Sfx.LAND, to)
		Parts.burst(get_tree(), Parts.DUST, to, 8, 110.0, carry.angle(), 2.2, Color(1.0, 0.95, 0.82, 0.85), 6.0, 0.4)


func _fall(player: Node2D) -> void:
	falling = true
	falls += 1
	fall(int(player.get("species")), player.global_position, Vector2.DOWN)
	player.visible = false
	player.call("hurt_area", float(player.get("max_hp")) * _fall_pct, "Queda")
	player.call("grace", 1.4) # depois do dano: a graça barra qualquer golpe
	fell.emit()
	ScreenFade.play(get_tree(), 0.32, 0.12, 0.3, back)


## Volta ao último piso seguro.
func back() -> void:
	falling = false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	player.visible = true
	player.global_position = safe
	player.set("velocity", Vector2.ZERO)


func _busy() -> bool:
	return riding >= 0


func _draw() -> void:
	if riding >= 0:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			var bob := roundf(sin(Time.get_ticks_msec() * 0.008) * 2.0) * 2.0
			var at := ((player.global_position + Vector2(0, 8 + bob)) * 0.5).round() * 2.0
			var flat := carry.x != 0.0
			var back_ := carry.x < 0.0 or carry.y < 0.0
			draw_set_transform(at, 0.0, Vector2(-1 if flat and back_ else 1, -1 if not flat and back_ else 1))
			draw_texture_rect_region(FEATHER, Rect2(-64, -64, 128, 128), Rect2(0 if flat else 64, 0, 64, 64))
			draw_set_transform(Vector2.ZERO)
	super()
