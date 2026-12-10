extends Node2D

## O Marowak fantasma (plano docs/plans/2026-12-09-kanto.md, fatia K6): desenho e movimento do vulto do MarowakEvent. Peça
## única, fora do Combat (não toma dano). Flutua até o jogador atravessando tudo, com o shader de fantasma no sprite
## (ghost_marowak.gdshader), uma sombra fria no chão e os ossos restantes desenhados acima da cabeça (quantos toques ela
## ainda aguenta antes de não se acalmar). `blink_to`: some (dissolve), o anel violeta avisa onde ela volta e ela reaparece.
## `vanish(peace)`: na paz sobe numa luz clara e some; na raiva some num grito vermelho.

const SHADER := preload("res://shaders/ghost_marowak.gdshader")
const Parts := preload("res://scripts/fx_particles.gd")
const VIOLET := Color(0.7, 0.55, 1.0)
const BONE := Color(0.94, 0.9, 0.8)
const HOVER := 10.0 ## px: flutua acima da sombra
const DISSOLVE := 0.3

var strikes_left := 3
var strikes_max := 3
## Aviso do salto: para onde e quanto falta (0 = sem salto).
var warn_at := Vector2.ZERO
var warn_t := 0.0
var _warn_s := 0.6
var _sprite: PmdSprite
var _mat: ShaderMaterial
var _presence := 0.0
var _out := -1.0
var _peace := false
var _clock := 0.0


func setup(dex: int, strikes: int) -> void:
	strikes_max = strikes
	strikes_left = strikes
	add_to_group("marowak_ghost")
	var shadow := Polygon2D.new()
	shadow.color = Color(0.2, 0.1, 0.35, 0.3)
	shadow.polygon = PackedVector2Array([Vector2(-14, 0), Vector2(-10, -4), Vector2(0, -5), Vector2(10, -4), Vector2(14, 0), Vector2(10, 4), Vector2(0, 5), Vector2(-10, 4)])
	shadow.z_index = -1
	add_child(shadow)
	_sprite = PmdSprite.new()
	_sprite.name = "Sprite"
	add_child(_sprite)
	var bk := SiteEvent.book(dex)
	_sprite.use_mon(dex, bk.get("Idle", {}), bk.get("Walk", {}))
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_sprite.material = _mat
	_presence = 0.0
	Parts.burst(get_tree(), Parts.MOTE, global_position - Vector2(0, 20), 16, 90.0, -PI * 0.5, TAU, VIOLET, 2.0, 0.8)


## Some e volta em `to` depois de `warn` s (o anel violeta avisa).
func blink_to(to: Vector2, warn: float) -> void:
	warn_at = to
	warn_t = warn
	_warn_s = warn
	Parts.burst(get_tree(), Parts.MOTE, global_position - Vector2(0, 20), 10, 80.0, -PI * 0.5, TAU, VIOLET, 2.0, 0.5)


func blinking() -> bool:
	return warn_t > 0.0


func vanish(peace: bool) -> void:
	_out = 1.2
	_peace = peace
	warn_t = 0.0
	remove_from_group("marowak_ghost")
	if peace:
		Parts.burst(get_tree(), Parts.MOTE, global_position - Vector2(0, 24), 24, 120.0, -PI * 0.5, 0.9, Color(1.0, 0.97, 0.85), 2.0, 1.1)
	else:
		Parts.burst(get_tree(), Parts.MOTE, global_position - Vector2(0, 24), 20, 200.0, -PI * 0.5, TAU, Color(1.0, 0.35, 0.4), 2.0, 0.6)


## Um passo do vulto até `target` a `spd` px/s (a lógica fica no MarowakEvent).
func drift(target: Vector2, spd: float, delta: float) -> void:
	var off := target - global_position
	if off.length_squared() > 4.0:
		global_position += off.limit_length(spd * delta)
	_sprite.facing = PmdSprite.dir_from_angle(off.angle())


func _process(delta: float) -> void:
	_clock += delta
	if _out >= 0.0:
		_out -= delta
		_presence = clampf(_out / 1.2, 0.0, 1.0)
		_sprite.set_pose(Vector2(0.0, -HOVER - (1.0 - _presence) * (40.0 if _peace else 0.0)), Vector2.ONE)
		_mat.set_shader_parameter("presence", _presence)
		_mat.set_shader_parameter("rage", 0.0 if _peace else 1.0)
		if _out <= 0.0:
			queue_free()
		queue_redraw()
		return
	if warn_t > 0.0:
		warn_t -= delta
		# Some no começo do aviso e volta no fim, já no lugar novo.
		_presence = maxf(0.0, _presence - delta / DISSOLVE)
		if warn_t <= 0.0:
			global_position = warn_at
			Parts.burst(get_tree(), Parts.MOTE, global_position - Vector2(0, 20), 12, 100.0, -PI * 0.5, TAU, VIOLET, 2.0, 0.5)
	else:
		_presence = minf(1.0, _presence + delta / DISSOLVE)
	_sprite.set_pose(Vector2(0.0, -HOVER + sin(_clock * 2.4) * 3.0), Vector2.ONE)
	_sprite.loop("Walk", 0.8)
	_sprite.advance(delta)
	_mat.set_shader_parameter("presence", _presence)
	_mat.set_shader_parameter("rage", 1.0 - float(strikes_left) / float(maxi(strikes_max, 1)))
	queue_redraw()


func _draw() -> void:
	# Anel violeta onde ela vai voltar.
	if warn_t > 0.0:
		var at := warn_at - global_position
		var k := 1.0 - warn_t / maxf(_warn_s, 0.01)
		draw_arc(at, 26.0 - k * 8.0, 0.0, TAU, 24, Color(VIOLET, 0.4 + 0.5 * k), 2.0)
		draw_arc(at, 10.0, 0.0, TAU, 16, Color(VIOLET, 0.25 + 0.4 * k), 1.0)
	if _out >= 0.0:
		return
	# Ossos acima da cabeça: quantos toques ela ainda aguenta.
	for i in strikes_max:
		var x := (float(i) - float(strikes_max - 1) * 0.5) * 10.0
		var col := Color(BONE, _presence) if i < strikes_left else Color(0.35, 0.2, 0.3, 0.6 * _presence)
		var c := Vector2(x, -76.0)
		draw_line(c - Vector2(3, 0), c + Vector2(3, 0), col, 2.0)
		draw_circle(c - Vector2(4, 0), 1.6, col)
		draw_circle(c + Vector2(4, 0), 1.6, col)
