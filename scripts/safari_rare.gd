class_name SafariRare
extends StunnedMon

## Raro da Zona Safari (peça única, até `max` vivos; plano 2026-12-22-kanto-mapas-secretos, 6.2; números em
## data/site_themes.json events.safari_hunt). É um capturável do AllyCapture (tecla C), mas acordado: o capim mexe
## `rustle_s` s, ele sai, pasta devagar e foge quando o tempo acaba. Chegar perto sem isca nem pedra gasta esse tempo mais
## rápido. Isca: come parado, o tempo não corre. Pedra: atordoado; ao acordar pode fugir na hora.

signal fled(mon: SafariRare)

enum { RUSTLE, GRAZE, EATING, STUNNED, FLEEING }

var hunt: SafariHunt
var mode := RUSTLE
var mode_t := 0.0
var hurried := false ## a pressa está gastando o tempo (o desenho avisa)
var _bait_bonus := 0.0
var _rock_bonus := 0.0
var _dir := Vector2.RIGHT
var _turn := 0.0


func start(h: SafariHunt, species: int, display_name: String) -> void:
	hunt = h
	setup(species, display_name, h.stay_s)
	mode_t = h.rustle_s
	_sprite.visible = false # a moita que mexe é do desenho (safari_rare_view.gd)
	_sprite.use_relief()


func _new_view() -> Node2D:
	return (load("res://scripts/safari_rare_view.gd") as GDScript).new()


func catchable() -> bool:
	return mode != RUSTLE and mode != FLEEING


func eat(secs: float, add: float) -> void:
	mode = EATING
	mode_t = secs
	_bait_bonus = maxf(_bait_bonus, add)
	_sprite.facing = PmdSprite.dir_from_angle(SafariBait.SIDE.angle()) # o monte fica ao lado (safari_bait.gd)
	bonus = _bait_bonus + _rock_bonus


func daze(secs: float, add: float) -> void:
	mode = STUNNED
	mode_t = secs
	_rock_bonus = maxf(_rock_bonus, add)
	bonus = _bait_bonus + _rock_bonus


func spend_ball() -> bool:
	return catchable() and hunt != null and hunt.take_ball()


func _physics_process(delta: float) -> void:
	if in_capture:
		return
	mode_t -= delta
	hurried = false
	match mode:
		RUSTLE:
			if mode_t <= 0.0:
				_sprite.visible = true
				mode = GRAZE
				hunt.on_shown(self)
			return
		EATING:
			if mode_t <= 0.0:
				mode = GRAZE
		STUNNED:
			if mode_t <= 0.0:
				mode = GRAZE
				if Rng.elite.randf() < hunt.rock_flee_p:
					flee()
		GRAZE:
			_graze(delta)
		FLEEING:
			global_position += _dir * hunt.flee_spd * delta
			_sprite.facing = PmdSprite.dir_from_angle(_dir.angle())
			if mode_t <= 0.0:
				queue_free()
	_sprite.advance(delta)


func _graze(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	hurried = player != null and player.global_position.distance_squared_to(global_position) < hunt.hurry_r * hunt.hurry_r
	left -= delta * (hunt.hurry_k if hurried else 1.0)
	if left <= 0.0:
		flee()
		return
	_turn -= delta
	if _turn <= 0.0:
		_turn = Rng.elite.randf_range(0.8, 1.8)
		_dir = Vector2.from_angle(Rng.elite.randf() * TAU)
	var to := global_position + _dir * hunt.walk * delta
	if hunt.solid(to + _dir * radius):
		_turn = 0.0
		return
	global_position = to
	_sprite.facing = PmdSprite.dir_from_angle(_dir.angle())


## Sai correndo para longe do jogador; conta como fuga (o último que foge é o chefe final).
func flee() -> void:
	if mode == FLEEING:
		return
	mode = FLEEING
	mode_t = hunt.flee_s
	near = false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and player.global_position.distance_squared_to(global_position) > 1.0:
		_dir = player.global_position.direction_to(global_position)
	fled.emit(self)
