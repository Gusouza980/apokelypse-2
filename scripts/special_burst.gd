extends Node2D

## Estouro das armadilhas e clarão do altar (plano 2026-12-08-altares-fontes-armadilhas, P3). VFX único: um nó curto
## por estouro (≤ 23 armadilhas e ≤ 9 altares por run, CLAUDE.md 1.1), que se apaga sozinho em LIFE[kind] s. Fica no
## ponto do efeito; o volume é shader (special_burst.gdshader e special_glow.gdshader, em camadas filhas: chão atrás
## de todos, ar na frente) e o miúdo vem do FxParticles em lote:
## - POISON: nuvem roxa que incha e se desfaz, bolhas que sobem e estouram, poeira roxa.
## - STICKY: poça verde viscosa que se espalha no chão e seca; gotas que saltam e respingam.
## - BLAST: clarão, onda de choque e marca queimada no chão, bola de fogo que vira fumaça; faíscas, brasas,
##   lascas e fumaça (o tremor de câmera é da lógica, trap.gd).
## - ALTAR: coluna de luz da cor do poder, anel no chão e clarão; faíscas e brasas subindo.
## O desenho cobre o raio de efeito da armadilha (Specials.trap_radius).

const FxParticles := preload("res://scripts/fx_particles.gd")
enum { POISON, STICKY, BLAST, ALTAR }
const LIFE := [1.5, 2.2, 1.15, 0.9]
const GROUND_Z := -2
const AIR_Z := 3
const FLAT := 0.55 ## achatado do chão (a perspectiva da clareira)

var kind := POISON
var color := Color.WHITE
var _t := 0.0
var _life := 1.0
var _layers: Array[Node2D] = []
var _rects: Array[Rect2] = []


## Cria o estouro `kind` em `at` (mundo) sob `host`, na cor `tint`. Devolve o nó (some sozinho).
static func spawn(host: Node, at: Vector2, burst_kind: int, tint: Color) -> Node2D:
	var fx := Node2D.new()
	fx.set_script(load("res://scripts/special_burst.gd"))
	fx.name = "SpecialBurst"
	host.add_child(fx)
	fx.global_position = at
	fx.call("setup", burst_kind, tint)
	return fx


func setup(burst_kind: int, tint: Color) -> void:
	kind = burst_kind
	color = tint
	_life = float(LIFE[kind])
	add_to_group("special_burst")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var r := Specials.trap_radius * 1.12
	match kind:
		POISON:
			_layer(AIR_Z, Rect2(-r, -r * 1.25, r * 2.0, r * 2.0), SpecialArt.burst_mat(0, Vector2(r * 2.0, r * 2.0)))
		STICKY:
			_layer(GROUND_Z, Rect2(-r, -r * FLAT, r * 2.0, r * 2.0 * FLAT), SpecialArt.burst_mat(1, Vector2(r * 2.0, r * 2.0 * FLAT)))
		BLAST:
			_layer(GROUND_Z, Rect2(-r, -r * FLAT, r * 2.0, r * 2.0 * FLAT), SpecialArt.burst_mat(2, Vector2(r * 2.0, r * 2.0 * FLAT)))
			_layer(AIR_Z, Rect2(-r * 0.8, -r * 1.5, r * 1.6, r * 1.7), SpecialArt.burst_mat(3, Vector2(r * 1.6, r * 1.7)))
			_layer(AIR_Z + 1, Rect2(-r * 0.9, -r * 1.2, r * 1.8, r * 1.8), SpecialArt.glow_mat(2))
		ALTAR:
			_layer(GROUND_Z, Rect2(-60.0, -60.0 * FLAT, 120.0, 120.0 * FLAT), SpecialArt.glow_mat(4))
			_layer(AIR_Z, Rect2(-10.0, -150.0, 20.0, 150.0), SpecialArt.glow_mat(3))
			_layer(AIR_Z + 1, Rect2(-36.0, -80.0, 72.0, 72.0), SpecialArt.glow_mat(2))
	_particles()


func _layer(z: int, rect: Rect2, mat: Material) -> void:
	var n := Node2D.new()
	n.z_index = z
	n.material = mat
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(n)
	n.draw.connect(_draw_layer.bind(_layers.size()))
	_layers.append(n)
	_rects.append(rect)


func _particles() -> void:
	var tree := get_tree()
	var at := global_position
	match kind:
		POISON:
			FxParticles.burst(tree, FxParticles.BUBBLE, at, 16, 70.0, -PI * 0.5, PI * 1.6, color, 3.0, 1.3)
			FxParticles.burst(tree, FxParticles.DUST, at, 10, 90.0, -PI * 0.5, TAU, Color(color.darkened(0.3), 0.7), 5.0, 1.1)
		STICKY:
			FxParticles.burst(tree, FxParticles.DROP, at - Vector2(0, 4), 18, 210.0, -PI * 0.5, PI * 1.1, color.darkened(0.1), 3.0, 0.9, at.y + 6.0)
			FxParticles.burst(tree, FxParticles.BUBBLE, at, 5, 30.0, -PI * 0.5, PI, color.lightened(0.3), 2.0, 1.2)
		BLAST:
			FxParticles.burst(tree, FxParticles.SPARK, at - Vector2(0, 10), 30, 360.0, -PI * 0.5, TAU, color.lightened(0.2), 2.0, 0.55, at.y + 8.0)
			FxParticles.burst(tree, FxParticles.EMBER, at - Vector2(0, 14), 14, 120.0, -PI * 0.5, PI * 1.4, color, 2.0, 1.0)
			FxParticles.burst(tree, FxParticles.DEBRIS, at - Vector2(0, 6), 10, 260.0, -PI * 0.5, PI * 1.2, Color("3a2e26"), 3.0, 0.8, at.y + 8.0)
			FxParticles.burst(tree, FxParticles.DUST, at - Vector2(0, 20), 12, 80.0, -PI * 0.5, TAU, Color(0.3, 0.27, 0.25, 0.75), 6.0, 1.2)
		ALTAR:
			FxParticles.burst(tree, FxParticles.SPARK, at - Vector2(0, 40), 20, 260.0, -PI * 0.5, PI * 1.6, color.lightened(0.3), 2.0, 0.5, at.y + 4.0)
			FxParticles.burst(tree, FxParticles.EMBER, at - Vector2(0, 30), 12, 70.0, -PI * 0.5, PI * 0.8, color.lightened(0.2), 2.0, 1.1)


func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		queue_free()
		return
	for n in _layers:
		n.queue_redraw()


func _draw_layer(i: int) -> void:
	_layers[i].draw_texture_rect(SpecialArt.white(), _rects[i], false, Color(color, clampf(_t / _life, 0.0, 0.999)))
