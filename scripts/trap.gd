extends Node2D

const CameraFollow := preload("res://scripts/camera_follow.gd")

## Armadilha de chão (web world.js PROP.trap e interact.js trapEffect). Não bloqueia. Estoura uma vez quando o
## jogador chega a menos de 13 px do ponto (pé − 8) ou um inimigo terrestre chega a menos de 3 px, e afeta tudo no
## raio de 74 px: inimigos (veneno, lentidão ou dano) e o jogador a menos de 0,7 × 74 px (sem invulnerabilidade).
## Visual (P3): placa discreta no chão (SpecialArt: esporos, gosma ou placa de pressão com runa) e o glifo em luz
## somada que respira devagar no shader (nenhum redesenho por quadro). Chão plano: fica atrás de quem pisa (z
## GROUND_Z). O estouro é special_burst.gd.

const KNOCK_TIME := 0.1 ## empurrão (px) = knock do web (px/s) × isto
const BUFFER := 512
const ARM_NEAR := 720.0 ## só olha por inimigos quando o jogador está perto (web: specialsNear)
const NAME := "Armadilha"
const SpecialBurst := preload("res://scripts/special_burst.gd")
const GROUND_Z := -2
const GLYPH_ALPHA := 0.5 ## glifo discreto: o jogador vê, mas não chama mais atenção que o resto do mapa

static var _buf := PackedInt32Array()

var variant := 0 ## 0 veneno, 1 pegajosa, 2 explosiva
var tile := Vector2i.ZERO
var armed := true
var _player: Node2D
var _check_t := 0.0
var draws := 0 ## quantas vezes desenhou (checks)


func setup(kind_index: int, at_tile: Vector2i) -> void:
	variant = kind_index
	tile = at_tile
	position = Vector2(float(at_tile.x * 32 + 16), float(at_tile.y * 32 + 28))
	add_to_group("special")
	add_to_group("trap")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _buf.is_empty():
		_buf.resize(BUFFER)
	z_index = GROUND_Z
	var glyph := Node2D.new()
	glyph.material = SpecialArt.glow_mat(1)
	glyph.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(glyph)
	glyph.draw.connect(_draw_glyph.bind(glyph))
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if not armed:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	var at := global_position - Vector2(0, Specials.trap_lift)
	var near := _player.global_position.distance_squared_to(at)
	if near > ARM_NEAR * ARM_NEAR:
		return
	if _player.get("down") != true and near < Specials.trap_player_reach * Specials.trap_player_reach:
		_go_off(at)
		return
	var n := Combat.each_in_circle(at, Specials.trap_enemy_reach, _buf, false)
	for k in n:
		if _grounded(_buf[k]):
			_go_off(at)
			return


func _grounded(ref: int) -> bool:
	if ref >= 0:
		var h := Combat.horde()
		var i := h.index_of(ref) if h else -1
		return i >= 0 and (h.flags[i] & HordeSystem.FLAG_HOVERS) == 0
	var node := Combat.node_of(ref)
	return node != null and node.get("hovers") != true


func _go_off(at: Vector2) -> void:
	armed = false
	var k := variant
	Sfx.at(Sfx.BOSS if k == 2 else Sfx.SURGE, at) # interact.js trapEffect
	var level := 1
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.get("level") != null:
		level = int(run.get("level"))
	var dmg := Specials.trap_dmg_base[k] + Specials.trap_dmg_level[k] * float(level)
	var n := Combat.each_in_circle(at, Specials.trap_radius, _buf, false)
	for j in n:
		var ref := _buf[j]
		if Specials.trap_poison[k] > 0:
			Combat.poison(ref, Specials.trap_poison[k])
		if Specials.trap_slow_time[k] > 0.0:
			Combat.slow(ref, minf(Balance.slow_hit_cap, Specials.trap_slow[k]), Specials.trap_slow_time[k])
		if Specials.trap_knock[k] > 0.0:
			var away := Combat.pos(ref) - at
			if away.length_squared() > 0.01:
				Combat.displace(ref, away.normalized() * Specials.trap_knock[k] * KNOCK_TIME)
		Combat.hurt(ref, dmg, NAME)
	_hurt_player(at, k)
	if k == 2:
		CameraFollow.kick_in(get_tree(), 8.0)
	_burst(at, k)
	queue_free()


func _hurt_player(at: Vector2, k: int) -> void:
	if _player == null or _player.get("down") == true:
		return
	var reach := Specials.trap_radius * Specials.trap_player_frac
	if _player.global_position.distance_squared_to(at) >= reach * reach:
		return
	if Specials.trap_hurt_frac[k] > 0.0:
		_player.set("_hurt_cd", 0.0) # interact.js: invuln = 0
		_player.call("hurt", float(_player.get("max_hp")) * Specials.trap_hurt_frac[k], NAME)
	else:
		_player.set("slow_t", Specials.trap_player_slow_time)
		DamageNumbers.emit_notice(get_tree(), _player.global_position + Vector2(0.0, -52.0), "Pegajoso!", Color("b6f27a"))


## Estouro (special_burst.gd): nuvem de veneno, poça pegajosa ou explosão, no ponto do gatilho.
func _burst(at: Vector2, k: int) -> void:
	var host := get_parent()
	if host == null:
		return
	SpecialBurst.spawn(host, at, k, Specials.trap_color[k])


func _plate_rect() -> Rect2:
	var size := SpecialArt.size_of(SpecialArt.trap(variant))
	return Rect2(Vector2(-size.x * 0.5, -Specials.trap_lift - size.y * 0.5), size)


func _draw() -> void:
	draws += 1
	draw_texture_rect(SpecialArt.trap(variant), _plate_rect(), false)


func _draw_glyph(layer: Node2D) -> void:
	layer.draw_texture_rect(SpecialArt.trap_glyph(variant), _plate_rect(), false, Color(Specials.trap_color[variant], GLYPH_ALPHA))
