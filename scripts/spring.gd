extends Node2D

## Fonte de cura (web world.js PROP.spring e interact.js spring). Chão plano, não bloqueia. Com o jogador a até
## spring_reach px do ponto (pé − 8) e abaixo da vida máxima, cura spring_heal × vida máx. por s e gasta a carga
## (spring_drain por s); a carga volta 1/spring_recharge por s. Esgotada (≤ spring_dry) não cura até recarregar.
## Visual (P3): bacia rasa de pedras no chão (SpecialArt) com a água do shader spring_water.gdshader, que recebe a
## carga: cheia = água azul com anéis, reflexo e cintilas; a carga baixando encolhe e turva a água; seca
## (< spring_show_full) fica baixa e opaca, sem brilho. A água anima sozinha no shader; a peça só redesenha quando a
## carga muda WATER_STEP e só perto da tela. Chão plano: fica atrás de quem pisa nela (z GROUND_Z).

const FxParticles := preload("res://scripts/fx_particles.gd")
const GROUND_Z := -2
const VIS_EVERY := 0.25
const VIS_MARGIN := 64.0
const WATER_STEP := 0.01
const MOTE_EVERY := 0.45

const SHOW_EVERY := 0.6

var tile := Vector2i.ZERO
var charge := 1.0
var _player: Node2D
var _heal_acc := 0.0
var _show_t := 0.0
var _dry_shown := false
var draws := 0 ## quantas vezes a água desenhou (checks)
var drawn_charge := -1.0 ## carga do último desenho da água
var _water: Node2D
var _shine: Node2D
var _seen := false
var _vis_t := 0.0
var _mote_t := 0.0
var _mote_n := 0


func setup(_variant: int, at_tile: Vector2i) -> void:
	tile = at_tile
	position = Vector2(float(at_tile.x * 32 + 16), float(at_tile.y * 32 + 28))
	add_to_group("special")
	add_to_group("spring")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = GROUND_Z
	_water = _layer(SpecialArt.water_mat())
	_shine = _layer(SpecialArt.glow_mat(1))
	queue_redraw()


func _layer(mat: Material) -> Node2D:
	var n := Node2D.new()
	n.material = mat
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(n)
	n.draw.connect(_draw_water.bind(n))
	return n


func _process(delta: float) -> void:
	_vis_t -= delta
	if _vis_t <= 0.0:
		_vis_t = VIS_EVERY
		_seen = SpecialArt.on_screen(self, VIS_MARGIN)
	if not _seen:
		return
	if absf(charge - drawn_charge) >= WATER_STEP or (charge >= 1.0 and drawn_charge < 1.0):
		_water.queue_redraw()
		_shine.queue_redraw()
	if charge >= Specials.spring_show_full:
		_mote_t -= delta
		if _mote_t <= 0.0:
			_mote_t = MOTE_EVERY / charge
			var w := SpecialArt.water_rect()
			_mote_n += 1
			var x := (PmdHash.unit(tile.x * 31 + _mote_n, tile.y, 5) - 0.5) * w.size.x * 0.6
			FxParticles.burst(get_tree(), FxParticles.EMBER, global_position + Vector2(x, -8.0), 1, 14.0, -PI * 0.5, 0.6,
				Color(0.75, 0.95, 1.0, 0.9), 2.0, 0.9)


func _physics_process(delta: float) -> void:
	var was_full := charge >= Specials.spring_show_full
	if charge < 1.0:
		charge = minf(1.0, charge + delta / Specials.spring_recharge)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	if was_full != (charge >= Specials.spring_show_full):
		queue_redraw() # a fonte cheia e a seca se desenham diferente
	var reach := Specials.spring_reach
	if _player.get("down") == true or charge <= Specials.spring_dry:
		return
	if _player.global_position.distance_squared_to(global_position - Vector2(0, 8.0)) > reach * reach:
		return
	var hp: float = _player.get("hp")
	var max_hp: float = _player.get("max_hp")
	if hp >= max_hp:
		return
	var healed := minf(max_hp - hp, max_hp * Specials.spring_heal * delta)
	_player.set("hp", hp + healed)
	_heal_acc += healed
	charge = maxf(0.0, charge - delta * Specials.spring_drain)
	_show_t -= delta
	if _show_t <= 0.0 and _heal_acc >= 1.0:
		_show_t = SHOW_EVERY
		DamageNumbers.emit(get_tree(), _player.global_position + Vector2(-8.0, -48.0), "+%d" % int(round(_heal_acc)), 13, Color("5fe08a"), true)
		_heal_acc = 0.0
		Sfx.ui(Sfx.XP) # interact.js spring
	if charge <= Specials.spring_dry and not _dry_shown:
		_dry_shown = true
		DamageNumbers.emit_notice(get_tree(), _player.global_position + Vector2(0.0, -58.0), "A fonte secou", Color("9fd8ff"))
	elif charge > Specials.spring_show_full:
		_dry_shown = false


func _draw() -> void:
	var tex := SpecialArt.spring()
	var size := SpecialArt.size_of(tex)
	draw_texture_rect(tex, Rect2(Vector2(-size.x * 0.5, -8.0 - size.y * 0.5), size), false)


## Água (shader, carga no alfa da cor) e o reflexo de luz somada por cima, que some com a fonte seca.
func _draw_water(layer: Node2D) -> void:
	var w := SpecialArt.water_rect()
	if layer == _water:
		draws += 1
		drawn_charge = charge
		layer.draw_texture_rect(SpecialArt.white(), w, false, Color(1, 1, 1, charge))
		return
	var glow := smoothstep(Specials.spring_show_full, 0.6, charge)
	if glow > 0.0:
		layer.draw_texture_rect(SpecialArt.glow(), w.grow_individual(-6.0, -2.0, -6.0, -4.0), false, Color(0.55, 0.85, 1.0, 0.35 * glow))
