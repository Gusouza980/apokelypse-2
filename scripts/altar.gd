extends Node2D

const CameraFollow := preload("res://scripts/camera_follow.gd")
const FxParticles := preload("res://scripts/fx_particles.gd")
const SpecialBurst := preload("res://scripts/special_burst.gd")

## Altar de poder (web world.js PROP.altar e interact.js usePower). Peça única do mapa, então é nó.
## Sólido (Obstacles, raio 9). Ao toque (a menos de max(30, raio + corpo + 14) px do pé) dá o poder da cor por
## Specials.power_time s e se apaga; um segundo altar troca o poder. Dentro da run só há quem toque: o jogador.
## Visual (P3): pedestal de pedra velha com a runa do poder (SpecialArt) e um orbe de cristal que flutua; aceso, o
## orbe, a runa e uma luz no chão respiram (luz somada, special_glow.gdshader, animada só pelo shader) e brasas da cor
## sobem; apagado, pedra e orbe escuros e sem luz. Tocado: coluna de luz, anel e clarão (special_burst.gd) e o aro
## do poder no jogador (power_ring.gd). Só anima perto da tela (SpecialArt.on_screen a cada VIS_EVERY s); o orbe
## redesenha só quando o balanço muda de pixel. Pé no fundo do tile: entra no y-sort como árvores e baús.

const PLAYER_R := 14.0

var variant := 0 ## cor/poder: 0 Fúria, 1 Raio, 2 Ímã, 3 Pressa
var tile := Vector2i.ZERO
var used := false
var _obstacle := 0
var _player: Node2D
var draws := 0 ## quantas vezes desenhou (checks)
var drawn_lit := false ## o último desenho foi o do altar aceso (checks)

const VIS_EVERY := 0.25
const VIS_MARGIN := 96.0
const ORB_Y := -50.0 ## meio do orbe, acima do pé
const BOB_AMP := 3.0
const BOB_SPEED := 2.2
const EMBER_EVERY := 0.32
const USED_TINT := Color(0.62, 0.62, 0.68)

var _floor: Node2D
var _glow: Node2D
var _seen := false
var _vis_t := 0.0
var _clock := 0.0
var _bob := 0.0
var _ember_t := 0.0


func setup(color_index: int, at_tile: Vector2i) -> void:
	variant = color_index
	tile = at_tile
	position = Vector2(float(at_tile.x * 32 + 16), float(at_tile.y * 32 + 28))
	add_to_group("special")
	add_to_group("altar")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_obstacle = Obstacles.add(position, Specials.altar_r)
	_clock = PmdHash.unit(at_tile.x, at_tile.y, 91) * TAU
	_floor = _light_layer(-2)
	_glow = _light_layer(0)
	queue_redraw()


## Camada filha de luz somada (z relativo: -2 fica no chão, atrás de quem pisa perto).
func _light_layer(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	n.material = SpecialArt.glow_mat(1)
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(n)
	n.draw.connect(_draw_light.bind(n))
	return n


func _exit_tree() -> void:
	if _obstacle != 0:
		Obstacles.remove(_obstacle)
		_obstacle = 0


func _physics_process(_delta: float) -> void:
	if used:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	if _player.get("down") == true:
		return
	var reach := maxf(Specials.altar_reach_min, Specials.altar_r + PLAYER_R + Specials.altar_reach_pad)
	if _player.global_position.distance_squared_to(global_position) < reach * reach:
		_use()


func _use() -> void:
	used = true
	Sfx.ui(Sfx.LEGEND) # interact.js usePower
	_player.call("add_power", variant)
	var color := Specials.power_color[variant]
	DamageNumbers.emit(get_tree(), _player.global_position + Vector2(-40.0, -48.0),
		"%s! %s" % [Specials.power_name[variant], Specials.power_desc[variant]], 14, color, true)
	CameraFollow.kick_in(get_tree(), 2.0)
	var host := get_parent()
	if host:
		SpecialBurst.spawn(host, global_position, SpecialBurst.ALTAR, color)
	PowerRing.of(_player).ignite()
	_refresh()


func _refresh() -> void:
	queue_redraw()
	if _glow:
		_glow.queue_redraw()
		_floor.queue_redraw()


func _process(delta: float) -> void:
	if used:
		return
	_vis_t -= delta
	if _vis_t <= 0.0:
		_vis_t = VIS_EVERY
		_seen = SpecialArt.on_screen(self, VIS_MARGIN)
	if not _seen:
		return
	_clock += delta
	var bob := roundf(sin(_clock * BOB_SPEED) * BOB_AMP / SpecialArt.PX) * SpecialArt.PX
	if bob != _bob:
		_bob = bob
		queue_redraw()
		_glow.queue_redraw()
	_ember_t -= delta
	if _ember_t <= 0.0:
		_ember_t = EMBER_EVERY
		var c := Specials.power_color[variant]
		FxParticles.burst(get_tree(), FxParticles.EMBER, global_position + Vector2(0.0, ORB_Y + _bob + 4.0), 1, 26.0,
			-PI * 0.5, 1.4, c.lightened(0.25), 2.0, 1.1)


func _draw() -> void:
	draws += 1
	drawn_lit = not used
	var color := Specials.power_color[variant]
	var tex := SpecialArt.altar(variant)
	var size := SpecialArt.size_of(tex)
	# Sombra no pé.
	draw_set_transform(Vector2(0, -1.0), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, size.x * 0.6, Color(0, 0, 0, 0.32))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var box := Rect2(-size.x * 0.5, -size.y, size.x, size.y)
	draw_texture_rect(tex, box, false, USED_TINT if used else Color.WHITE)
	# Runa pintada na cor do poder (apagado: só o entalhe escuro).
	if not used:
		draw_texture_rect(SpecialArt.rune(variant), box, false, color.darkened(0.15))
	var orb := SpecialArt.orb()
	var osz := SpecialArt.size_of(orb)
	var oy := ORB_Y + (0.0 if used else _bob)
	if used:
		# Orbe apagado: assentado na cuba, cinza-escuro, sem brilho.
		oy = -size.y - osz.y * 0.3
		draw_texture_rect(orb, Rect2(Vector2(-osz.x * 0.5, oy - osz.y * 0.5), osz), false, color.darkened(0.72).lerp(Color(0.25, 0.25, 0.28), 0.5))
		return
	# Sombra do orbe na cuba e o fio de luz entre os dois.
	draw_rect(Rect2(-4.0, -size.y + 2.0, 8.0, 2.0), Color(color.darkened(0.5), 0.7))
	draw_texture_rect(orb, Rect2(Vector2(-osz.x * 0.5, oy - osz.y * 0.5), osz), false, color.lightened(0.15))
	draw_rect(Rect2(-osz.x * 0.5 + 4.0, oy - osz.y * 0.5 + 4.0, 2.0, 2.0), Color(1, 1, 1, 0.95))


## Luz somada: no chão, a poça de luz do altar; em cima, o halo do orbe e o brilho da runa. Respira no shader.
func _draw_light(layer: Node2D) -> void:
	if used:
		return
	var color := Specials.power_color[variant]
	if layer == _floor:
		layer.draw_texture_rect(SpecialArt.glow(), Rect2(-48.0, -18.0, 96.0, 34.0), false, Color(color, 0.9))
		return
	var size := SpecialArt.size_of(SpecialArt.altar(variant))
	layer.draw_texture_rect(SpecialArt.rune(variant), Rect2(-size.x * 0.5, -size.y, size.x, size.y), false, Color(color.lightened(0.3), 0.8))
	layer.draw_texture_rect(SpecialArt.glow(), Rect2(-28.0, ORB_Y + _bob - 28.0, 56.0, 56.0), false, Color(color, 1.0))
	layer.draw_texture_rect(SpecialArt.glow(), Rect2(-12.0, -size.y - 6.0, 24.0, 10.0), false, Color(color, 0.5))
