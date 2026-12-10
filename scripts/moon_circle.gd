extends Node2D

## Desenho da Dança da Lua (plano docs/plans/2026-12-09-kanto.md, fatia K6): o círculo de luar no chão (moon_circle.gdshader,
## um quad) e os Clefairy dançando em roda (um PmdSprite com sombra por Clefairy: peças únicas, até 5). Só visual: quem decide
## (vida, dano, fim) é o MoonDance, que este nó lê (posições e vida). É uma luz da escuridão da caverna (grupo site_light:
## `light_r`, `light_tone` 2 = luar). `flee(i)`: o Clefairy assustado sai correndo e some; `outro(ok)`: na bênção eles pulam e
## somem num brilho rosa, senão o círculo só apaga.

const SHADER := preload("res://shaders/moon_circle.gdshader")
const Parts := preload("res://scripts/fx_particles.gd")
const OUTRO := 1.4
const FLEE := 0.8
const PINK := Color(1.0, 0.72, 0.92)

var light_r := 175.0
var light_tone := 2.0

var _event: MoonDance
var _n := 0
var _holders: Array[Node2D] = []
var _sprites: Array[PmdSprite] = []
var _flash := PackedFloat32Array()
var _flee := PackedFloat32Array()
var _flee_dir := PackedVector2Array()
var _quad: Polygon2D
var _mat: ShaderMaterial
var _outro := -1.0
var _ok := false
var _max_hp := 60.0


func setup(event: MoonDance, dex: int, n: int) -> void:
	_event = event
	_n = n
	light_r = event.light_r
	add_to_group("site_light")
	add_to_group(MoonDance.GROUP)
	y_sort_enabled = true
	_max_hp = event.dancer_hp[0] if event.dancer_hp.size() > 0 else 60.0
	var half := Vector2(float(event.get("_ring")) + 40.0, (float(event.get("_ring")) + 40.0) * 0.62)
	_quad = Polygon2D.new()
	_quad.name = "Moonlight"
	_quad.polygon = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	_quad.z_index = -3
	_quad.z_as_relative = false
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("ring_r", float(event.get("_ring")))
	_quad.material = _mat
	add_child(_quad)
	var book := SiteEvent.book(dex)
	_flash.resize(n)
	_flee.resize(n)
	_flee_dir.resize(n)
	for i in n:
		var holder := Node2D.new()
		holder.name = "Clefairy%d" % i
		var shadow := Polygon2D.new()
		shadow.color = Color(0, 0, 0, 0.3)
		shadow.polygon = PackedVector2Array([Vector2(-10, 0), Vector2(-7, -3), Vector2(0, -4), Vector2(7, -3), Vector2(10, 0), Vector2(7, 3), Vector2(0, 4), Vector2(-7, 3)])
		shadow.z_index = -1
		holder.add_child(shadow)
		var sprite := PmdSprite.new()
		sprite.name = "Sprite"
		holder.add_child(sprite)
		sprite.use_mon(dex, book.get("Idle", {}), book.get("Walk", {}))
		add_child(holder)
		_holders.append(holder)
		_sprites.append(sprite)
		holder.position = event.dancer_pos(i) - global_position
	Parts.burst(get_tree(), Parts.MOTE, global_position - Vector2(0, 10), 18, 110.0, -PI * 0.5, TAU, PINK, 2.0, 0.7)


func flash(i: int) -> void:
	_flash[i] = 0.12


## O Clefairy `i` ficou sem vida: sai correndo para fora da roda e some.
func flee(i: int) -> void:
	_flee[i] = FLEE
	var off := _holders[i].position
	_flee_dir[i] = off.normalized() if off.length_squared() > 1.0 else Vector2.RIGHT
	Parts.burst(get_tree(), Parts.MOTE, _holders[i].global_position - Vector2(0, 14), 8, 90.0, -PI * 0.5, PI, Color(0.8, 0.8, 1.0), 2.0, 0.5)


## Fim da dança: `ok` = bênção (pulam e somem num brilho rosa), senão o círculo só apaga.
func outro(ok: bool) -> void:
	_outro = OUTRO
	_ok = ok
	remove_from_group("site_light")
	if ok:
		for i in _n:
			if _event.dancer_hp[i] > 0.0:
				Parts.burst(get_tree(), Parts.MOTE, _holders[i].global_position - Vector2(0, 14), 10, 140.0, -PI * 0.5, 1.2, PINK, 2.0, 0.9)


func _process(delta: float) -> void:
	if _event == null:
		return
	var t := _event.clock
	if _outro >= 0.0:
		_outro -= delta
		var k := clampf(_outro / OUTRO, 0.0, 1.0)
		_mat.set_shader_parameter("fade", k)
		_mat.set_shader_parameter("flare", (1.0 - k) if _ok else 0.0)
		for i in _n:
			if _flee[i] > 0.0 or _event.dancer_hp[i] <= 0.0:
				_holders[i].visible = false
				continue
			# Na bênção sobem num pulo alto e somem; sem ela, só apagam.
			_sprites[i].set_pose(Vector2(0.0, -(1.0 - k) * 46.0) if _ok else Vector2.ZERO, Vector2.ONE)
			_holders[i].modulate = Color(1, 1, 1, k)
			_sprites[i].advance(delta)
		if _outro <= 0.0:
			queue_free()
		return
	_mat.set_shader_parameter("progress", clampf(_event.left / maxf(float(_event.get("_secs")), 0.01), 0.0, 1.0))
	for i in _n:
		var holder := _holders[i]
		var sprite := _sprites[i]
		if _flee[i] > 0.0:
			_flee[i] -= delta
			holder.position += _flee_dir[i] * 160.0 * delta
			holder.modulate = Color(1, 1, 1, clampf(_flee[i] / FLEE, 0.0, 1.0))
			sprite.facing = PmdSprite.dir_from_angle(_flee_dir[i].angle())
			sprite.loop("Walk", 1.8)
			sprite.advance(delta)
			if _flee[i] <= 0.0:
				holder.visible = false
			continue
		if _event.dancer_hp[i] <= 0.0:
			holder.visible = false
			continue
		holder.position = _event.dancer_pos(i) - global_position
		# Dança: a roda gira e cada um pula no seu tempo, de frente para o sentido da roda.
		var ang := float(i) / float(_n) * TAU + t * 0.7
		var hop := absf(sin(t * 5.0 + float(i) * 1.3))
		sprite.set_pose(Vector2(0.0, -hop * 8.0), Vector2(1.0 + (1.0 - hop) * 0.06, 1.0 - (1.0 - hop) * 0.06))
		sprite.facing = PmdSprite.dir_from_angle(ang + PI * 0.5)
		sprite.loop("Walk", 1.2)
		sprite.advance(delta)
		if _flash[i] > 0.0:
			_flash[i] -= delta
		sprite.modulate = Color(1.0, 0.5, 0.5) if _flash[i] > 0.0 else Color.WHITE
	queue_redraw()


## Barrinha de vida rosa acima de quem já levou dano.
func _draw() -> void:
	if _event == null or _outro >= 0.0:
		return
	for i in _n:
		var hp := _event.dancer_hp[i]
		if hp <= 0.0 or hp >= _max_hp or _flee[i] > 0.0:
			continue
		var at := _holders[i].position + Vector2(-10, -44)
		draw_rect(Rect2(at, Vector2(20, 3)), Color(0.1, 0.05, 0.1, 0.85))
		draw_rect(Rect2(at, Vector2(20.0 * hp / _max_hp, 3)), Color(1.0, 0.55, 0.85))
