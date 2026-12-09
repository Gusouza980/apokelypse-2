extends RefCounted

## Visual dos golpes de Lutador (plano docs/plans/2026-12-06-golpes-lutador.md, T5). Só desenho: cada função lança efeitos
## curtos no FireFx (camadas de shaders/fx_fight.gdshader) e partículas no Parts, a partir de posições que o golpe já
## calculou; nenhuma mexe em estado de jogo nem sorteia com a RNG da simulação. Identidade: corpo a corpo pesado e seco,
## punho de energia na cor do tipo, onda de choque com poeira em torrões, estrela de impacto; aura azul-clara e ki dourado.
## A defesa baixa do Combate Corpo a Corpo é um nó único no jogador (RushAura), que lê `rush_t` a cada quadro.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const SHADER := preload("res://shaders/fx_fight.gdshader")
const LIFT := 12.0 ## o desenho fica um pouco acima do chão, como os tiros (AreaSystem.LIFT)
const FLAT := 0.8 ## achatamento do chão nos anéis e crateras
const PEBBLE := Color(0.47, 0.4, 0.33)
const SPARK := Color(1.0, 0.72, 0.5)
const AURA := Color(0.55, 0.82, 1.0)
const KI := Color(1.0, 0.83, 0.4)
## Brick (fx_fight.gdshader modo 2): quad 64 × 120 com o chão 16 px acima da base.
const BRICK_SIZE := Vector2(64, 120)
const BRICK_FLOOR := 16.0
## Chute descendente (modo 4): quad 64 × 110 com o chão 14 px acima da base.
const AXE_SIZE := Vector2(64, 110)
const AXE_FLOOR := 14.0
## Pulso do potenciador (modo 14): quad 64 × 72 com o chão 10 px acima da base.
const FEED_SIZE := Vector2(64, 72)
const FEED_FLOOR := 10.0
## Estrelas (modo 20).
enum { STAR_HIT, STAR_AURA_CRIT, STAR_BREAK, STAR_STUN_CRIT, STAR_AURA_POP, STAR_ROCK }


static func _ground(r: float, pad: float) -> Vector2:
	return Vector2(r + pad, (r + pad) * FLAT) * 2.0


## Golpe de Caratê: a mão em cutelo varre o arco. `step` ímpar varre ao contrário (o golpe duplo evoluído vai e volta).
static func chop(tree: SceneTree, origin: Vector2, aim: float, r: float, half: float, step: int) -> void:
	var sg := -1.0 if step % 2 == 1 else 1.0
	Fx.spawn(tree, Fx.FT_CHOP, origin - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 14.0) * 2.0, 0.3, half * sg, aim)


## Corte Cruzado: o X risca o ar na saída das duas ondas.
static func cross(tree: SceneTree, origin: Vector2, aim: float) -> void:
	Fx.spawn(tree, Fx.FT_CROSS, origin + Vector2.from_angle(aim) * 30.0 - Vector2(0, LIFT), Vector2(64, 64), 0.3, 0.0, aim)


## Soco Crescente (e o Soco Poderoso evoluído, `power`).
static func punch(tree: SceneTree, origin: Vector2, aim: float, r: float, power: bool) -> void:
	Fx.spawn(tree, Fx.FT_PUNCH, origin - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 14.0) * 2.0, 0.55 if power else 0.3,
		1.0 if power else 0.0, aim)
	if power:
		var tip := origin + Vector2.from_angle(aim) * r * 0.7
		Fx.spawn(tree, Fx.FT_SHOCK, tip, _ground(r * 0.55, 12.0), 0.55, 10.7, 0.0, null, 0.0, 0.06)
		Parts.burst(tree, Parts.DEBRIS, tip - Vector2(0, 4), 5, 150.0, -PI * 0.5, 2.2, PEBBLE, 2.0, 0.5, tip.y + 4.0)
		Cam.kick_in(tree, 2.6)


## Quebra-Telha: a mão desce sobre o ponto do golpe, racha o chão e levanta poeira.
static func brick(tree: SceneTree, origin: Vector2, aim: float, r: float) -> void:
	var spot := origin + Vector2.from_angle(aim) * r * 0.55
	Fx.spawn(tree, Fx.FT_BRICK, spot - Vector2(0, BRICK_SIZE.y * 0.5 - BRICK_FLOOR), BRICK_SIZE, 0.45)
	var land := 0.08
	Fx.spawn(tree, Fx.FT_CRACK, spot, _ground(r * 0.55, 8.0), 1.2, 0.0, 0.0, null, 0.0, land)
	Fx.spawn(tree, Fx.FT_SHOCK, spot, _ground(r * 0.75, 12.0), 0.6, 0.8, 0.0, null, 0.0, land)
	Parts.burst(tree, Parts.DEBRIS, spot - Vector2(0, 4), 6, 170.0, -PI * 0.5, 2.0, PEBBLE, 3.0, 0.6, spot.y + 4.0)
	Cam.kick_in(tree, 3.0)


## Onda Quebradora: a fenda corre no chão na frente da onda (`run` = s que a onda anda; `life` do desenho).
static func rift(tree: SceneTree, origin: Vector2, aim: float, length: float, run: float, life: float) -> void:
	var dir := Vector2.from_angle(aim)
	Fx.spawn(tree, Fx.FT_RIFT, origin + dir * length * 0.5, Vector2(length + 16.0, 34.0), life, run / life, aim)


## Estalo no alvo: quebra do Vulnerável (`STAR_BREAK`), crítico da aura, crítico em atordoado, acerto comum.
static func star(tree: SceneTree, at: Vector2, kind: int, size: float = 40.0) -> void:
	Fx.spawn(tree, Fx.FT_STAR, at - Vector2(0, LIFT), Vector2.ONE * size, 0.45 if kind == STAR_BREAK else 0.32, float(kind))


## Chute Giratório: a perna gira uma volta a partir de `start` (rad).
static func spin_kick(tree: SceneTree, origin: Vector2, r: float, start: float, gap: float) -> void:
	Fx.spawn(tree, Fx.FT_KICK, origin - Vector2(0, LIFT * 0.5), Vector2(r + 12.0, (r + 12.0) * 0.7) * 2.0, gap * 1.7, start)


## Patada Salto Alta: anel de choque de cada volta.
static func spin_ring(tree: SceneTree, origin: Vector2, big: float) -> void:
	Fx.spawn(tree, Fx.FT_SHOCK, origin, _ground(big, 12.0), 0.5, 0.45)


## ...e o chute descendente final no centro: a perna crava, o chão afunda e a poeira sobe.
static func axe_kick(tree: SceneTree, origin: Vector2, rad: float) -> void:
	Fx.spawn(tree, Fx.FT_AXE, origin - Vector2(0, AXE_SIZE.y * 0.5 - AXE_FLOOR), AXE_SIZE, 0.5)
	var land := 0.1
	Fx.spawn(tree, Fx.FT_CRACK, origin, _ground(rad, 8.0), 1.1, 1.0, 0.0, null, 0.0, land)
	Fx.spawn(tree, Fx.FT_SHOCK, origin, _ground(rad * 1.3, 12.0), 0.6, 1.0, 0.0, null, 0.0, land)
	Parts.burst(tree, Parts.DEBRIS, origin - Vector2(0, 4), 7, 180.0, -PI * 0.5, 2.2, PEBBLE, 3.0, 0.6, origin.y + 4.0)
	Cam.kick_in(tree, 3.5)


## Onda de Vácuo: soco no ar e onda de pressão.
static func vacuum_wave(tree: SceneTree, origin: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.FT_PRESS, origin - Vector2(0, 4), Vector2(r + 10.0, (r + 10.0) * FLAT) * 2.0, 0.5)
	Cam.kick_in(tree, 1.0)


## Vácuo e Estouro: a fase de puxão (linhas de vento para o centro), durante `life` s.
static func vacuum_pull(tree: SceneTree, at: Vector2, reach: float, life: float) -> void:
	Fx.spawn(tree, Fx.FT_SUCK, at - Vector2(0, 4), Vector2(reach + 10.0, (reach + 10.0) * FLAT) * 2.0, life)


## ...e o estouro: anel de choque forte e poeira.
static func vacuum_burst(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.FT_BURST, at - Vector2(0, 4), Vector2(r + 16.0, (r + 16.0) * FLAT) * 2.0, 0.6)
	Fx.spawn(tree, Fx.FT_SHOCK, at, _ground(r, 12.0), 0.6, 1.0)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 4), 6, 200.0, -PI * 0.5, 3.0, PEBBLE, 2.0, 0.55, at.y + 4.0)
	Cam.kick_in(tree, 4.0)


## Soco Mach: rastro do arranque e o punho na ponta; o último soco da rajada solta a onda que atordoa.
static func mach(tree: SceneTree, from: Vector2, to: Vector2, w: float, last: bool) -> void:
	var d := to - from
	var length := d.length()
	var aim := d.angle() if length > 0.5 else 0.0
	Fx.spawn(tree, Fx.FT_DASH, (from + to) * 0.5 - Vector2(0, LIFT), Vector2(length + 48.0, w + 24.0), 0.32, 1.0 if last else 0.0, aim)
	Fx.spawn(tree, Fx.FT_STAR, from - Vector2(0, 2), Vector2(30, 30), 0.3, float(STAR_ROCK))
	if last:
		Fx.spawn(tree, Fx.FT_SHOCK, to, _ground(w * 0.7, 12.0), 0.5, 10.5)
		Cam.kick_in(tree, 2.0)


## Combate Corpo a Corpo: uma leva de punhos no cone à frente (um por tique do jato).
static func barrage(tree: SceneTree, mouth: Vector2, aim: float, length: float, w: float, life: float) -> void:
	var dir := Vector2.from_angle(aim)
	Fx.spawn(tree, Fx.FT_FISTS, mouth + dir * length * 0.5 - Vector2(0, LIFT), Vector2(length + 24.0, w + 24.0), life, 0.0, aim)


## Último Soco: o punho enorme estoura na frente.
static func last_punch(tree: SceneTree, mouth: Vector2, aim: float, length: float, w: float) -> void:
	var dir := Vector2.from_angle(aim)
	Fx.spawn(tree, Fx.FT_LAST, mouth + dir * length * 0.5 - Vector2(0, LIFT), Vector2(length + 60.0, w * 1.3 + 60.0), 0.55, 0.0, aim)
	var tip := mouth + dir * length
	Fx.spawn(tree, Fx.FT_SHOCK, tip, _ground(w * 0.8, 12.0), 0.6, 11.0, 0.0, null, 0.0, 0.1)
	Parts.burst(tree, Parts.DEBRIS, tip - Vector2(0, 4), 6, 190.0, -PI * 0.5, 2.4, PEBBLE, 3.0, 0.55, tip.y + 4.0)
	Cam.kick_in(tree, 4.5)


## Explosão Focal: o anel de ki se fecha sobre o corpo durante a carga.
static func focus_charge(tree: SceneTree, body: Vector2, life: float) -> void:
	Fx.spawn(tree, Fx.FT_CHARGE, body - Vector2(0, LIFT), Vector2(104, 104), life)


## ...e a explosão da bola.
static func focus_boom(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.FT_BOOM, at - Vector2(0, LIFT * 0.5), Vector2(r + 16.0, (r + 16.0) * 0.85) * 2.0, 0.6)
	Fx.spawn(tree, Fx.FT_SHOCK, at, _ground(r, 12.0), 0.6, 0.9)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, LIFT), 8, 180.0, -PI * 0.5, TAU, KI, 2.0, 0.35, at.y + 4.0)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 4), 5, 170.0, -PI * 0.5, 2.4, PEBBLE, 2.0, 0.55, at.y + 4.0)
	Cam.kick_in(tree, 3.5)


## Par P4: a esfera engolida escorre para dentro da bola.
static func siphon(tree: SceneTree, from: Vector2, to: Vector2) -> void:
	var d := to - from
	Fx.spawn(tree, Fx.FT_SIPHON, from - Vector2(0, LIFT), Vector2(28, 14), 0.16, 0.0, d.angle(), to - Vector2(0, LIFT))
	Fx.spawn(tree, Fx.FT_STAR, to, Vector2(34, 34), 0.25, float(STAR_AURA_POP))


## Par P3: o Soco Crescente alimenta o potenciador.
static func feed(tree: SceneTree, body: Vector2) -> void:
	Fx.spawn(tree, Fx.FT_FEED, body - Vector2(0, FEED_SIZE.y * 0.5 - FEED_FLOOR), FEED_SIZE, 0.75)


## Megasoco: aviso no lugar do segundo impacto e o estouro dele.
static func twin_warn(tree: SceneTree, at: Vector2, r: float, life: float) -> void:
	Fx.spawn(tree, Fx.FT_TWIN_WARN, at, _ground(r, 8.0), life)


static func twin_burst(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.FT_CRACK, at, _ground(r, 8.0), 1.3, 2.0)
	Fx.spawn(tree, Fx.FT_SHOCK, at, _ground(r * 1.15, 12.0), 0.6, 11.0)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 4), 8, 200.0, -PI * 0.5, 2.2, PEBBLE, 3.0, 0.6, at.y + 4.0)
	Cam.kick_in(tree, 3.5)


## Defesa baixa do Combate Corpo a Corpo: garante o nó no jogador (um só, criado uma vez).
static func rush_aura(player: Node2D) -> void:
	if player == null or player.has_node("RushAura"):
		return
	var node := RushAura.new()
	node.name = "RushAura"
	player.add_child(node)


## Aura vermelha enquanto a defesa do Combate Corpo a Corpo está baixa (Charmander.rush_t > 0); some quando ela volta.
## Um quad num MultiMesh de uma instância, com o mesmo shader dos efeitos (modo 50).
class RushAura:
	extends Node2D

	const SIZE := Vector2(64, 76)
	const BODY := Vector2(0, -16) ## meio do corpo, acima dos pés

	var _mm: MultiMesh
	var _node: MultiMeshInstance2D
	var _buf := PackedFloat32Array()
	var _clock := 0.0

	func _ready() -> void:
		_buf.resize(12)
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_2D
		_mm.use_custom_data = true
		_mm.mesh = Fx.quad_mesh()
		_mm.instance_count = 1
		_mm.visible_instance_count = 1
		_node = MultiMeshInstance2D.new()
		_node.multimesh = _mm
		var material := ShaderMaterial.new()
		material.shader = SHADER
		_node.material = material
		# Atrás do sprite: a aura aparece em volta do corpo; o escudo fica acima da cabeça.
		z_index = -1
		_node.visible = false
		add_child(_node)
		_buf[0] = SIZE.x / Fx.QUAD_PX
		_buf[3] = BODY.x
		_buf[5] = SIZE.y / Fx.QUAD_PX
		_buf[7] = BODY.y
		_buf[9] = 0.37
		_buf[11] = 50.0

	func _process(delta: float) -> void:
		var left := float(get_parent().get("rush_t"))
		_node.visible = left > 0.0
		if left <= 0.0:
			return
		_clock += delta
		_buf[8] = _clock
		_buf[10] = left
		RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buf)
