class_name PlantBall
extends Node2D

## Pokébola largada no apagão da Usina (peça única, 10 por run; plano 2026-12-22-kanto-mapas-secretos, 6.1). A verdadeira
## solta moedas ou cura; a falsa é um Voltorb: pisca os olhos `blink` s a cada `blink_every` s e, se o jogador encosta, o
## pavio acende (`fuse` s) e ela explode em quem estiver em `boom_r`, jogador e horda.
## As duas usam o mesmo sprite fechado (assets/maps/power_plant.png): só o piscar dos olhos denuncia a falsa.

const GROUP := "plant_ball"
const Pickups := preload("res://scripts/pickups.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const ART := preload("res://assets/maps/power_plant.png")
const CELL := 24 ## px de arte; o centro da bola fica no meio da célula
const ART_Y := 160 ## linha do atlas em que as bolas começam
enum Look { SHUT, EYES, FUSE_A, FUSE_B, SHADOW }
const LIVE := Color("ffe04f")
const EMBER := Color("ff5a2c")

var fake := false
var fuse := -1.0
var exploded := false
var _t := 0.0
var _cfg_blink := 0.22
var _cfg_every := 2.0
var _near := 30.0
var _fuse_s := 0.6
var _boom_r := 92.0
var _boom_dmg := 26.0
var _coins := 12
var _open := false


func setup(is_fake: bool, c: Dictionary, dmg_k: float) -> void:
	fake = is_fake
	_cfg_blink = float(c["blink"])
	_cfg_every = float(c["blink_every"])
	_near = float(c["near"])
	_fuse_s = float(c["fuse"])
	_boom_r = float(c["boom_r"])
	_boom_dmg = float(c["boom_dmg"]) * dmg_k
	_coins = int(c["coins"])
	_t = Rng.elite.randf() * _cfg_every # cada uma pisca no seu tempo
	add_to_group(GROUP)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 5 # acima do escuro: a bola se vê, o olho denuncia


func blinking() -> bool:
	return fake and _t < _cfg_blink


func _physics_process(delta: float) -> void:
	var was := blinking()
	_t = fmod(_t + delta, _cfg_every)
	if was != blinking() or fuse >= 0.0:
		queue_redraw()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	if fuse >= 0.0:
		fuse -= delta
		if fuse <= 0.0:
			_boom(player)
		return
	if player.global_position.distance_squared_to(global_position) > _near * _near:
		return
	if fake:
		fuse = _fuse_s
		Sfx.at(Sfx.SHAKE, global_position)
		queue_redraw()
	else:
		_give()


func _give() -> void:
	var host := get_parent()
	var heal := Rng.elite.randf() < 0.4
	var drop := Pickups.new()
	host.add_child(drop)
	drop.global_position = global_position
	drop.value = _coins
	drop.setup("heal" if heal else "coin")
	Sfx.at(Sfx.BALL, global_position)
	queue_free()


func _boom(player: Node2D) -> void:
	exploded = true
	Sfx.at(Sfx.BREAK, global_position)
	Cam.kick_in(get_tree(), 1.6)
	Parts.burst(get_tree(), Parts.SPARK, global_position, 18, 260.0, 0.0, TAU, Color("ffe45a"), 3.0, 0.4)
	var lim := _boom_r + 12.0
	if player.global_position.distance_squared_to(global_position) < lim * lim and player.has_method("hurt"):
		player.call("hurt", _boom_dmg, "Voltorb", Stats.SPECIAL)
	var horde := get_tree().get_first_node_in_group("horde") as HordeSystem
	if horde != null and horde.run_cast != null:
		var run := get_tree().get_first_node_in_group("run")
		Combat.hit_circle(global_position, _boom_r, 60.0 * horde.run_cast.hp_mul(float(run.get("time")) if run != null else 0.0), "Voltorb")
	queue_free()


func _draw() -> void:
	var hot := fuse >= 0.0
	var beat := int(maxf(fuse, 0.0) / 0.08)
	if hot:
		# Alcance da explosão em traços, na grade de 2 px; alterna de cor com o clarão da bola.
		for k in 96:
			if k % 6 > 2:
				continue
			var p := (Vector2.from_angle(TAU * float(k) / 96.0) * _boom_r / 2.0).round() * 2.0
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color("2c150e"))
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), LIVE if (beat & 1) == 0 else EMBER)
	_put(Look.SHADOW, Vector2.ZERO)
	if hot:
		# Treme 1 px de arte para os lados até estourar.
		_put(Look.FUSE_A if (beat & 1) == 0 else Look.FUSE_B, Vector2(2.0 if (beat & 2) == 0 else -2.0, 0))
	else:
		_put(Look.EYES if blinking() else Look.SHUT, Vector2.ZERO)


func _put(look: Look, off: Vector2) -> void:
	var half := float(CELL)
	draw_texture_rect_region(ART, Rect2(off - Vector2(half, half), Vector2(half, half) * 2.0), Rect2(look * CELL, ART_Y, CELL, CELL))
