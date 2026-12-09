extends RefCounted

## Visual dos golpes de Fantasma (plano docs/plans/2026-12-07-golpes-fantasma.md, T6). Só desenho: cada função lança efeitos curtos no
## FireFx (camadas de shaders/fx_ghost_type.gdshader e luzes LIGHT_GHOST/LIGHT_GHOST_GREEN) e partículas no Parts, a partir de posições
## que o golpe já calculou; nenhuma mexe em estado de jogo nem sorteia com a RNG da simulação. Identidade: translúcido (etéreo), azul-
## fantasma, verde-espectral e roxo pálido, fiapos de ectoplasma, chamas frias, rostos que gemem e correntes etéreas. A Maldição é uma
## chama fria por acúmulo sobre a cabeça do inimigo; o preso pelo Laço leva uma algema etérea. Os tiros (Bola, Sombra Furtiva, Osso e
## Laço) são os looks 71 a 74 do shot_blob.gdshader; o Vento Sinistro e o Rancor, que vivem segundos, são desenhados na camada viva do
## AreaSystem (_draw_ghost); os potenciadores são um nó único no jogador (GhostAura), que lê os acúmulos a cada quadro.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const SHADER := preload("res://shaders/fx_ghost_type.gdshader")
const LIFT := 12.0 ## o desenho fica um pouco acima do chão, como os tiros (AreaSystem.LIFT)
const FLAT := 0.8 ## achatamento do chão
const PAD := 1.2 ## fx_ghost_type.gdshader GH_PAD: quad de chão = 2 × raio × PAD
const HEX_QUAD_H := 56.0
const HEX_EYE := 60.0
const THIEF_FOOT := 14.0 ## modo 6: o chão fica 14 px acima da borda de baixo do quad
const CONE_BACK := 15.0 ## modo 7: a origem fica 15 px dentro da borda de trás
const CONE_QUAD := Vector2(155, 190)
const BIRTH_QUAD := Vector2(60, 90)
const BIRTH_FOOT := 40.0
const SUMMON_QUAD := Vector2(50, 70)
const SUMMON_FOOT := 28.0
const WIND_AIR_FOOT := 30.0 ## modo 61: pés 30 px abaixo do centro
const GRUDGE_AIR_FOOT := 20.0 ## modo 63
const TONGUE := Color(0.86, 0.4, 0.72)
const CYAN := Color(0.58, 0.9, 1.0)
const GREEN := Color(0.3, 1.0, 0.68)
const LAV := Color(0.74, 0.62, 1.0)
const BONE := Color(0.84, 0.88, 0.98)
## Maldição (modo 50): quad 48 × 64 com o centro 30 px acima dos pés; vive um pouco mais que a batida lenta dos indicadores (36 quadros)
## para não piscar. Preso (modo 51): quad 56 × 56, centro 14 px acima dos pés, vive o tempo da lentidão.
const CURSE_SIZE := Vector2(48, 64)
const CURSE_LIFT := 30.0
const CURSE_LIFE := 0.66
const BIND_SIZE := Vector2(56, 56)
const BIND_LIFT := 14.0
## Tetos por tique de física (acertos, algemas e tiques da Maldição podem vir às dezenas no mesmo quadro).
const HIT_PER_FRAME := 8
const POP_PER_FRAME := 4
enum { HIT_PASS, HIT_SLIME, HIT_BONE, HIT_FLAME, HIT_SPLASH, HIT_CURSE }

static var _frame := -1
static var _hits := 0
static var _pops := 0


## Zera os contadores de teto no primeiro efeito de cada tique de física.
static func _tick() -> void:
	var f := Engine.get_physics_frames()
	if f != _frame:
		_frame = f
		_hits = 0
		_pops = 0


static func _pop_due() -> bool:
	_tick()
	if _pops >= POP_PER_FRAME:
		return false
	_pops += 1
	return true


static func _ground(r: float) -> Vector2:
	return Vector2(r * PAD * 2.0, r * PAD * 2.0 * FLAT)


# ---------------------------------------------------------------- Lambida

## Uma chicotada da língua espectral: sai da boca e varre o arco (`half` = meia abertura); `step` alterna o lado; `evo` = a evoluída.
static func lick(tree: SceneTree, origin: Vector2, aim: float, r: float, half: float, step: int, evo: bool) -> void:
	var at := origin - Vector2(0, LIFT * 0.5)
	var par := clampf(half, 0.2, 3.14) + 4.0 * float(step % 3) + (20.0 if evo else 0.0)
	Fx.spawn(tree, Fx.GH_LICK, at, Vector2.ONE * (r + 16.0) * 2.0, 0.36, par, aim)
	var tip := at + Vector2.from_angle(aim) * r * 0.8
	Fx.spawn(tree, Fx.L_FLASH, tip, Vector2(50, 50), 0.16, Fx.LIGHT_GHOST_GREEN if evo else Fx.LIGHT_GHOST, 0.0, null, 0.0, 0.08)
	Parts.burst(tree, Parts.DROP, tip, 2, 70.0, -PI * 0.5, 2.0, TONGUE, 2.0, 0.45, origin.y + 6.0)
	Cam.kick_in(tree, 0.35)


# ---------------------------------------------------------------- Bola Sombria e Vento Sinistro

## Bola Sombria evoluída: uma das explosões no fim do alcance (já no instante do estouro).
static func ball_pop(tree: SceneTree, at: Vector2, r: float) -> void:
	var a := at - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.GH_BALL_POP, a, Vector2.ONE * (r + 18.0) * 2.0, 0.5)
	Fx.spawn(tree, Fx.GH_RING, at, _ground(r), 0.6, 0.0)
	Fx.spawn(tree, Fx.L_FLASH, a, Vector2.ONE * r * 2.2, 0.22, Fx.LIGHT_GHOST)
	Parts.burst(tree, Parts.MOTE, a, 4, 90.0, -PI * 0.5, 2.6, LAV, 2.0, 0.5)
	Cam.kick_in(tree, 0.7)


## Vento Sinistro evoluído: o estouro final (raio `r`, `held` presos).
static func wind_end(tree: SceneTree, at: Vector2, r: float, held: int) -> void:
	var a := at - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.GH_WIND_END, a, Vector2.ONE * (r + 30.0) * 2.0, 0.7, float(clampi(held, 0, 14)))
	Fx.spawn(tree, Fx.GH_RING, at, _ground(r), 0.8, 0.0)
	Fx.spawn(tree, Fx.L_FLASH, a, Vector2.ONE * r * 2.0, 0.3, Fx.LIGHT_GHOST)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(r * 2.4, r * 1.2), 0.5, Fx.LIGHT_GHOST)
	Parts.burst(tree, Parts.MOTE, a, 8, 160.0, 0.0, TAU, CYAN, 2.0, 0.6)
	Cam.kick_in(tree, 1.6 + 0.1 * float(clampi(held, 0, 14)))


# ---------------------------------------------------------------- Feitiço

## Um salto do Feitiço de `a` até `b` (pés), `delay` s depois do lançamento: fios de maldição trançados e o olho que abre no alvo;
## `evo` = a evoluída (verde, Maldição que arde).
static func hex(tree: SceneTree, a: Vector2, b: Vector2, delay: float, evo: bool) -> void:
	var a2 := a - Vector2(0, LIFT)
	var b2 := b - Vector2(0, LIFT)
	var len_ := a2.distance_to(b2)
	if len_ > 4.0:
		Fx.spawn(tree, Fx.GH_HEX, (a2 + b2) * 0.5, Vector2(len_ + 40.0, HEX_QUAD_H), 0.42, 1.0 if evo else 0.0, (b2 - a2).angle(), null, 0.0, delay)
	Fx.spawn(tree, Fx.GH_HEX_EYE, b2 - Vector2(0, 6), Vector2.ONE * HEX_EYE, 0.5, 1.0 if evo else 0.0, 0.0, null, 0.0, delay + 0.1)
	Fx.spawn(tree, Fx.L_FLASH, b2, Vector2(56, 56), 0.22, Fx.LIGHT_GHOST_GREEN if evo else Fx.LIGHT_GHOST, 0.0, null, 0.0, delay + 0.1)


# ---------------------------------------------------------------- Ladrão Espectral

## A corrida como sombra de `from` até `to` e o salto em baixo do alvo (`centre`, raio `r`).
static func thief(tree: SceneTree, from: Vector2, to: Vector2, centre: Vector2, r: float) -> void:
	var a := from - Vector2(0, LIFT)
	var b := to - Vector2(0, LIFT)
	var len_ := a.distance_to(b)
	if len_ > 4.0:
		Fx.spawn(tree, Fx.GH_THIEF, (a + b) * 0.5, Vector2(len_ + 60.0, 18.0 + 50.0), 0.42, 0.0, (b - a).angle())
	thief_pop(tree, centre, r, false, 0.08)


## O salto em baixo do alvo: sombra no chão e mãos que sobem; `twin` = a cópia sombria (verde, espelhada), lançada no instante dela.
static func thief_pop(tree: SceneTree, centre: Vector2, r: float, twin: bool, delay: float = 0.0) -> void:
	var side := (r + 20.0) * 2.0
	Fx.spawn(tree, Fx.GH_POOL, centre, _ground(r), 0.7, 1.0 if twin else 0.0, 0.0, null, 0.0, delay)
	Fx.spawn(tree, Fx.GH_THIEF_POP, centre - Vector2(0, side * 0.5 - THIEF_FOOT), Vector2(side, side), 0.55, 1.0 if twin else 0.0,
		0.0, null, 0.0, delay)
	Fx.spawn(tree, Fx.L_FLASH, centre - Vector2(0, LIFT), Vector2.ONE * r * 1.8, 0.22, Fx.LIGHT_GHOST_GREEN if twin else Fx.LIGHT_GHOST,
		0.0, null, 0.0, delay + 0.06)
	if delay <= 0.0:
		Cam.kick_in(tree, 1.1)


# ---------------------------------------------------------------- Osso Sombrio e Laço Espiritual

## Osso Sombrio evoluído: as lascas voam em cone a partir de quem levou o osso (`ang` = rumo do osso).
static func bone_cone(tree: SceneTree, from: Vector2, ang: float) -> void:
	var a := from - Vector2(0, LIFT)
	var c := a + Vector2.from_angle(ang) * (CONE_QUAD.x * 0.5 - CONE_BACK)
	Fx.spawn(tree, Fx.GH_BONE_CONE, c, CONE_QUAD, 0.45, 0.0, ang)
	Cam.kick_in(tree, 0.5)


## Laço Espiritual evoluído: a corrente liga o alvo `a` ao vizinho `b` (pés).
static func shackle_link(tree: SceneTree, a: Vector2, b: Vector2) -> void:
	var a2 := a - Vector2(0, BIND_LIFT)
	var b2 := b - Vector2(0, BIND_LIFT)
	var len_ := a2.distance_to(b2)
	if len_ < 4.0:
		return
	Fx.spawn(tree, Fx.GH_LINK, (a2 + b2) * 0.5, Vector2(len_ + 30.0, 36.0), 0.6, 0.0, (b2 - a2).angle())


## O Laço prendeu alguém agora: algema etérea por `secs` s (até POP_PER_FRAME por tique).
static func bind(tree: SceneTree, feet: Vector2, secs: float) -> void:
	if not _pop_due():
		return
	Fx.spawn(tree, Fx.GH_BIND, feet - Vector2(0, BIND_LIFT), BIND_SIZE, maxf(secs, 0.3))


# ---------------------------------------------------------------- Rancor e Últimas Honras

## Rancor evoluído: a alma sobe de quem morreu na névoa e a névoa filha (raio `r`) nasce ali.
static func grudge_birth(tree: SceneTree, spot: Vector2, r: float) -> void:
	if not _pop_due():
		return
	Fx.spawn(tree, Fx.GH_BIRTH, spot - Vector2(0, BIRTH_FOOT), BIRTH_QUAD, 0.9)
	Fx.spawn(tree, Fx.GH_RING, spot, _ground(r), 0.6, 1.0)


## Últimas Honras: névoa de túmulo onde cada fantasma nasce.
static func summon(tree: SceneTree, at: Vector2) -> void:
	Fx.spawn(tree, Fx.GH_SUMMON, at - Vector2(0, SUMMON_FOOT), SUMMON_QUAD, 0.6)


# ---------------------------------------------------------------- acertos e marcas

## Acerto pequeno de Fantasma (até HIT_PER_FRAME por tique). `at` = pés (o desenho sobe LIFT).
static func hit(tree: SceneTree, at: Vector2, variant: int, life: float = 0.3) -> void:
	_tick()
	if _hits >= HIT_PER_FRAME:
		return
	_hits += 1
	Fx.spawn(tree, Fx.GH_HIT, at - Vector2(0, LIFT), Vector2(44, 44), life, float(variant))


## A Maldição ardeu agora em quem está em `feet` (até POP_PER_FRAME por tique).
static func curse_tick(tree: SceneTree, feet: Vector2) -> void:
	if not _pop_due():
		return
	Fx.spawn(tree, Fx.GH_HIT, feet - Vector2(0, CURSE_LIFT), Vector2(44, 44), 0.45, float(HIT_CURSE))


## Marca da Maldição (1 a 4 acúmulos) no inimigo; `to` = onde os pés devem estar no fim da vida (a marca acompanha quem anda).
static func status(tree: SceneTree, feet: Vector2, n: int, to: Vector2) -> void:
	Fx.spawn(tree, Fx.GH_CURSE, feet - Vector2(0, CURSE_LIFT), CURSE_SIZE, CURSE_LIFE, float(clampi(n, 1, 4)), 0.0,
		to - Vector2(0, CURSE_LIFT))


# ---------------------------------------------------------------- potenciadores

## Lançamento: selo que se fecha (Maldição) ou véu que gira (Passo Fantasma), e o nó da aura no jogador.
static func cast(host: Node2D, phantom: bool) -> void:
	if host == null:
		return
	var tree := host.get_tree()
	Fx.spawn(tree, Fx.GH_CAST, host.global_position - Vector2(0, 16), Vector2(84, 84), 0.5, 1.0 if phantom else 0.0)
	buff_aura(host)


## Chamas e véu dos potenciadores: garante o nó no jogador (um só, criado uma vez).
static func buff_aura(host: Node2D) -> void:
	if host == null or host.has_node("GhostAura"):
		return
	var node := GhostAura.new()
	node.name = "GhostAura"
	host.add_child(node)


## Chamas da Maldição e véu do Passo Fantasma em volta do corpo, enquanto houver acúmulo (lidos por id a cada quadro). Dois quads atrás
## do sprite e dois na frente, num MultiMesh cada, com o mesmo shader dos golpes (modos 70 e 71). Com o Passo Fantasma e andando, deixa
## pegadas fantasmas no chão (FireFx).
class GhostAura:
	extends Node2D

	const SIZE := Vector2(76, 76)
	const BODY := Vector2(0, -16) ## meio do corpo, acima dos pés
	const STEP_EVERY := 0.2 ## s entre duas pegadas
	const STEP_MIN := 4.0 ## px andados no intervalo para deixar pegada
	const STEP_SIZE := Vector2(20, 12)
	const STEP_LIFE := 1.1

	var _back: MultiMesh
	var _front: MultiMesh
	var _back_node: MultiMeshInstance2D
	var _front_node: MultiMeshInstance2D
	var _buf := PackedFloat32Array()
	var _clock := 0.0
	var _step_t := 0.0
	var _step_side := 0
	var _last := Vector2.ZERO

	func _ready() -> void:
		_buf.resize(24)
		_back = _mm()
		_front = _mm()
		_back_node = _node(_back, -1)
		_front_node = _node(_front, 1)
		for k in 2:
			var o := k * 12
			_buf[o] = SIZE.x / Fx.QUAD_PX
			_buf[o + 3] = BODY.x
			_buf[o + 5] = SIZE.y / Fx.QUAD_PX
			_buf[o + 7] = BODY.y
			_buf[o + 9] = 0.5
			_buf[o + 11] = 70.0 + float(k)

	func _mm() -> MultiMesh:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_custom_data = true
		mm.mesh = Fx.quad_mesh()
		mm.instance_count = 2
		mm.visible_instance_count = 2
		return mm

	func _node(mm: MultiMesh, z: int) -> MultiMeshInstance2D:
		var n := MultiMeshInstance2D.new()
		n.multimesh = mm
		var material := ShaderMaterial.new()
		material.shader = SHADER
		n.material = material
		n.z_index = z
		n.visible = false
		add_child(n)
		return n

	func _process(delta: float) -> void:
		var b: Variant = get_parent().get("buffs")
		var curses := 0
		var steps := 0
		if b != null:
			curses = mini(6, int((b as Object).call("stacks_of", &"curse")))
			steps = mini(6, int((b as Object).call("stacks_of", &"phantom-force")))
		var on := curses > 0 or steps > 0
		_back_node.visible = on
		_front_node.visible = on
		if not on:
			return
		_clock += delta
		_put(_back, curses, steps, 0.0)
		_put(_front, curses, steps, 10.0)
		if steps > 0:
			_footsteps(delta)

	func _footsteps(delta: float) -> void:
		_step_t -= delta
		if _step_t > 0.0:
			return
		_step_t = STEP_EVERY
		var at := global_position
		var moved := at - _last
		_last = at
		if moved.length_squared() < STEP_MIN * STEP_MIN:
			return
		_step_side = 1 - _step_side
		var side := Vector2(-moved.y, moved.x).normalized() * (3.0 if _step_side == 1 else -3.0)
		Fx.spawn(get_tree(), Fx.GH_STEP, at + side, STEP_SIZE, STEP_LIFE, float(_step_side), moved.angle())

	func _put(mm: MultiMesh, curses: int, steps: int, front: float) -> void:
		# Sem acúmulo, o quad fica de tamanho zero (a instância continua no buffer).
		_buf[0] = SIZE.x / Fx.QUAD_PX if curses > 0 else 0.0
		_buf[5] = SIZE.y / Fx.QUAD_PX if curses > 0 else 0.0
		_buf[12] = SIZE.x / Fx.QUAD_PX if steps > 0 else 0.0
		_buf[17] = SIZE.y / Fx.QUAD_PX if steps > 0 else 0.0
		_buf[8] = _clock
		_buf[10] = float(maxi(curses, 1)) + front
		_buf[20] = _clock
		_buf[22] = float(maxi(steps, 1)) + front
		RenderingServer.multimesh_set_buffer(mm.get_rid(), _buf)
