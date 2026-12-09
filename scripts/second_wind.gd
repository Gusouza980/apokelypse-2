extends Node

## Segundo Fôlego (bônus de conjunto de 4 insígnias; plano docs/plans/2026-12-09-kanto.md, K4). Uma vez por run, ao cair,
## o jogador levanta com parte da vida e uma onda de choque sai dele: em `wave_time` s o anel cresce até `wave_r` px e
## empurra para fora quem ainda está dentro dele (quem está perto vai mais longe, até `wave_push` px), sem nó por inimigo:
## a horda em lote e os nós vêm da mesma consulta de sempre (Combat.each_in_circle) e saem pelo Combat.displace. Chefes
## não se movem nem ficam atordoados (Combat.is_heavy). Um nó só, que some ao fim da onda (VFX único, CLAUDE.md 1.1).
## Os números vêm de data/regions.json (`badge_sets`); quem decide gastar o bônus é RunDirector.player_fell.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
## Teto de alvos por tique (o resto do lote fica para o tique seguinte, se ainda estiver dentro do anel).
const BUFFER := 512
const LIFT := 12.0 ## altura do corpo do jogador para o clarão
const GOLD := Color("ffe27a")
const WHITE := Color("fff8e0")

var _set: Regions.BadgeSet
var _origin := Vector2.ZERO
var _t := 0.0
var _buf := PackedInt32Array()
## Quantos alvos a onda empurrou e atordoou (checks).
var pushed := 0
var stunned := 0


## Levanta o jogador e começa a onda. `player` é o Charmander caído (down = true).
func begin(player: Node2D, wind: Regions.BadgeSet) -> void:
	_set = wind
	_origin = player.global_position
	_buf.resize(BUFFER)
	player.set("down", false)
	player.set("hp", float(player.get("max_hp")) * wind.revive_hp)
	player.modulate = Color.WHITE
	player.call("grace", wind.grace_s)
	Combat.clear_shots(_origin, wind.wave_r)
	var n := Combat.each_in_circle(_origin, wind.wave_r, _buf, false)
	for k in n:
		var ref := _buf[k]
		if wind.wave_stun > 0.0 and Combat.is_alive(ref) and not Combat.is_heavy(ref):
			Combat.stun(ref, wind.wave_stun)
			stunned += 1
	_burst()


func _physics_process(delta: float) -> void:
	if _set == null:
		return
	_t += delta
	var span := maxf(0.05, _set.wave_time)
	var front := _set.wave_r * minf(1.0, _t / span)
	var step := _set.wave_push * delta / span
	var n := Combat.each_in_circle(_origin, front, _buf, false)
	for k in n:
		var ref := _buf[k]
		if not Combat.is_alive(ref) or Combat.is_heavy(ref):
			continue
		var away := Combat.pos(ref) - _origin
		var d2 := away.length_squared()
		if d2 > front * front:
			continue
		if d2 < 0.01:
			away = Vector2.RIGHT
		Combat.displace(ref, away.normalized() * step)
		pushed += 1
	if _t >= span:
		queue_free()


## O que se vê: clarão dourado, dois anéis no chão (o segundo um pouco depois), poeira e faíscas para fora e tremor.
func _burst() -> void:
	var tree := get_tree()
	var r := _set.wave_r
	var body := _origin - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.L_FLASH, body, Vector2(r * 1.3, r * 1.3), 0.35, Fx.LIGHT_LIFE)
	Fx.spawn(tree, Fx.L_GROUND, _origin, Vector2(r * 2.2, r * 1.1), 0.6, Fx.LIGHT_SUN)
	Fx.spawn(tree, Fx.NE_WAVE, _origin, Vector2(r * 2.0, r), _set.wave_time + 0.25, 1.0)
	Fx.spawn(tree, Fx.NE_WAVE, _origin, Vector2(r * 1.4, r * 0.7), _set.wave_time + 0.2, 1.0, 0.0, null, 0.0, 0.12)
	Fx.spawn(tree, Fx.N_SHOCK, _origin, Vector2(r * 0.9, r * 0.5), 0.5)
	Parts.burst(tree, Parts.DUST, _origin, 14, 260.0, 0.0, TAU, Color(0.85, 0.78, 0.6, 0.8), 12.0, 0.6, _origin.y + 6.0)
	Parts.burst(tree, Parts.SPARK, body, 18, 340.0, 0.0, TAU, GOLD, 3.0, 0.5)
	Parts.burst(tree, Parts.EMBER, body, 10, 120.0, -PI * 0.5, 1.6, WHITE, 2.5, 0.9)
	Cam.kick_in(tree, 6.0)
	Sfx.ui(Sfx.LEVELUP)
