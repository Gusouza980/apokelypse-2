extends RefCounted

## Visual dos golpes de Sombrio (plano docs/plans/2026-12-07-golpes-sombrio.md, T6). Só desenho: cada função lança efeitos curtos no
## FireFx (camadas de shaders/fx_dark_type.gdshader e luzes LIGHT_DARK/LIGHT_FEAR) e partículas no Parts, a partir de posições que o
## golpe já calculou; nenhuma mexe em estado de jogo nem sorteia com a RNG da simulação. Identidade: sombra preto-azulada que cobre,
## roxo-noite e magenta-escuro nas bordas, olhos que acendem no escuro, presas e garras de sombra, fumaça que escorre; o Medo em lilás
## pálido com gotas de suor (e o inimigo tremendo, em horde_render.gd); a Anticura como um selo de espinhos no chão que acende um por
## acúmulo. Os tiros (Pulso, Soco Enganador, Rosnado e Ladrão) são os looks 67 a 70 do shot_blob.gdshader; os potenciadores (selos e
## garras) são um nó único no jogador (DarkAura), que lê os acúmulos a cada quadro.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const SHADER := preload("res://shaders/fx_dark_type.gdshader")
const LIFT := 12.0 ## o desenho fica um pouco acima do chão, como os tiros (AreaSystem.LIFT)
const FLAT := 0.8 ## achatamento do chão
const PAD := 1.2 ## fx_dark_type.gdshader DK_PAD: quad de chão = 2 × raio × PAD
const SLASH_FLAT := 0.62 ## a lâmina do Talho gira deitada, na cintura
const SLASH_LIFT := 10.0
const SHADE_FOOT := 24.0 ## modo 3: os pés ficam 24 px abaixo do centro do quad
const PULSE_R := 64.0 ## a onda desenhada no corpo (os tiros seguem até o alcance)
const LEAP_TAIL := 0.3 ## a segunda mordida ainda se desfaz 0,3 s depois de fechar
const LEAP_QUAD := Vector2(120, 130)
const LEAP_BODY := 20.0 ## centro do quad acima dos pés
const INK := Color(0.08, 0.04, 0.14)
const SMOKE := Color(0.2, 0.12, 0.3)
const VIOLET := Color(0.55, 0.25, 0.85)
const MAGENTA := Color(0.85, 0.25, 0.65)
const LILAC := Color(0.8, 0.72, 1.0)
const BLOOD := Color(0.9, 0.2, 0.35)
## Anticura (modo 50): quad 64 × 60 com o centro 18 px acima dos pés; vive um pouco mais que a batida lenta dos indicadores (36
## quadros) para não piscar. Medo (modo 51): quad 44 × 64, centro 30 px acima dos pés; renovado a cada 12 quadros.
const CURSE_SIZE := Vector2(64, 60)
const CURSE_LIFT := 18.0
const CURSE_LIFE := 0.66
const FEAR_SIZE := Vector2(44, 64)
const FEAR_LIFT := 30.0
const FEAR_LIFE := 0.24
## Tetos por tique de física (acertos, sustos e almas podem vir às dezenas no mesmo quadro).
const HIT_PER_FRAME := 8
const POP_PER_FRAME := 4
const SOUL_PER_CAST := 4
enum { HIT_SHADOW, HIT_FANG, HIT_SHIELD, HIT_GEM, HIT_SCARE }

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


# ---------------------------------------------------------------- Mordida

## As fauces de sombra avançam e fecham à frente (`ring` = 360°, a evoluída: anel de presas que se fecha em volta).
static func bite(tree: SceneTree, origin: Vector2, aim: float, r: float, ring: bool) -> void:
	var at := origin - Vector2(0, LIFT * 0.5)
	Fx.spawn(tree, Fx.DK_BITE, at, Vector2.ONE * (r + 16.0) * 2.0, 0.42 if not ring else 0.46, 1.0 if ring else 0.0, aim)
	var tip := at + (Vector2.ZERO if ring else Vector2.from_angle(aim) * r * 0.75)
	Fx.spawn(tree, Fx.L_FLASH, tip, Vector2.ONE * (r * 2.2 if ring else 56.0), 0.18, Fx.LIGHT_DARK, 0.0, null, 0.0, 0.08)
	Cam.kick_in(tree, 0.9 if ring else 0.5)


## Mordida evoluída: a sombra com olhos cai sobre quem fugiu (`feet` = pés dele) e fecha `snap_in` s depois (o instante do acerto).
static func leap(tree: SceneTree, feet: Vector2, r: float, snap_in: float) -> void:
	var life := snap_in + LEAP_TAIL
	var at := clampf(snap_in / life, 0.05, 0.95)
	Fx.spawn(tree, Fx.DK_LEAP, feet - Vector2(0, LEAP_BODY), LEAP_QUAD, life, at)
	Fx.spawn(tree, Fx.DK_SHADOW, feet, _ground(maxf(r, 22.0)), life, at)


## A segunda mordida fecha: luz e tranco (o desenho das fauces já está no ar).
static func leap_hit(tree: SceneTree, feet: Vector2) -> void:
	Fx.spawn(tree, Fx.L_FLASH, feet - Vector2(0, LIFT), Vector2(72, 72), 0.2, Fx.LIGHT_DARK)
	hit(tree, feet, HIT_FANG, 0.32)
	Cam.kick_in(tree, 0.8)


# ---------------------------------------------------------------- Pulso Sombrio e Rosnado

## A onda sai do corpo (os tiros são o look 67); `echo` = a segunda onda da evoluída, `delay` s depois.
static func pulse(tree: SceneTree, from: Vector2, echo: bool, delay: float = 0.0) -> void:
	var at := from - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.DK_PULSE, at, Vector2.ONE * (PULSE_R + 20.0) * 2.0, 0.42, 1.0 if echo else 0.0, 0.0, null, 0.0, delay)
	Fx.spawn(tree, Fx.L_FLASH, at, Vector2(80, 80), 0.22, Fx.LIGHT_FEAR if echo else Fx.LIGHT_DARK, 0.0, null, 0.0, delay)
	if delay <= 0.0:
		Cam.kick_in(tree, 0.5)


## O bafo do Rosnado abre em leque na boca (os rosnados são o look 69); `reach` = alcance, `arc` = abertura.
static func snarl(tree: SceneTree, from: Vector2, aim: float, reach: float, arc: float, evo: bool) -> void:
	var dir := Vector2.from_angle(aim)
	var span := reach + 30.0
	var wide := 2.0 * reach * sin(minf(arc, 3.0) * 0.5) + 60.0
	Fx.spawn(tree, Fx.DK_SNARL, from + dir * span * 0.5 - Vector2(0, LIFT), Vector2(span, wide), 0.5, arc + (10.0 if evo else 0.0), aim)
	Cam.kick_in(tree, 0.6)


# ---------------------------------------------------------------- Sombra Noturna

## Um pulso da Sombra: poça no chão e fiapos no ar, seguindo quem lançou (`life` ≈ a recarga, para emendar com o próximo); `steal` =
## a evoluída (rouba).
static func shade(tree: SceneTree, origin: Vector2, r: float, life: float, steal: bool) -> void:
	var z := 1.0 if steal else 0.0
	Fx.spawn(tree, Fx.DK_POOL, origin, _ground(r), life, z)
	Fx.spawn(tree, Fx.DK_SHADE, origin - Vector2(0, SHADE_FOOT), Vector2(r * PAD * 2.0, r * PAD * 2.0 * FLAT + SHADE_FOOT * 2.0), life, z)


## Sombra evoluída: a alma de quem caiu dentro voa até o jogador (a Trama que ela rouba).
static func soul(tree: SceneTree, from: Vector2, to: Vector2) -> void:
	var a := from - Vector2(0, LIFT + 6.0)
	var b := to - Vector2(0, LIFT + 6.0)
	Fx.spawn(tree, Fx.DK_SOUL, a, Vector2(36, 22), 0.38, 0.0, (b - a).angle(), b)


# ---------------------------------------------------------------- Talho Noturno

## Uma volta: a lâmina de sombra gira na cintura a partir de `start` (rad), seguindo quem lançou.
static func slash(tree: SceneTree, origin: Vector2, r: float, start: float, life: float) -> void:
	var side := (r + 16.0) * 2.0
	Fx.spawn(tree, Fx.DK_SLASH, origin - Vector2(0, SLASH_LIFT), Vector2(side, side * SLASH_FLAT), maxf(life, 0.18), fposmod(start, TAU))
	Cam.kick_in(tree, 0.25)


## Talho evoluído: o corte em cruz da última volta (`xr` = raio do corte).
static func xslash(tree: SceneTree, origin: Vector2, xr: float) -> void:
	var at := origin - Vector2(0, LIFT * 0.5)
	Fx.spawn(tree, Fx.DK_XSLASH, at, Vector2.ONE * (xr + 20.0) * 2.0, 0.5)
	Fx.spawn(tree, Fx.L_FLASH, at, Vector2.ONE * xr * 1.4, 0.24, Fx.LIGHT_DARK, 0.0, null, 0.0, 0.12)
	Parts.burst(tree, Parts.EMBER, at, 6, 160.0, 0.0, TAU, MAGENTA, 2.0, 0.35)
	Cam.kick_in(tree, 1.4)


# ---------------------------------------------------------------- Perseguição

enum { DASH_RUN, DASH_SECOND, DASH_BACK }

## A corrida de sombra de `from` a `to` (vultos, olhos e garras); `variant` = DASH_SECOND (a 2.ª corrida da evoluída) ou DASH_BACK (a volta).
static func dash(tree: SceneTree, from: Vector2, to: Vector2, w: float, variant: int) -> void:
	var a := from - Vector2(0, LIFT)
	var b := to - Vector2(0, LIFT)
	var len_ := a.distance_to(b)
	var ang := (b - a).angle() if len_ > 1.0 else 0.0
	var life := 0.42 if variant == DASH_RUN else (0.36 if variant == DASH_SECOND else 0.26)
	Fx.spawn(tree, Fx.DK_DASH, (a + b) * 0.5, Vector2(len_ + 60.0, w + 44.0), life, float(variant), ang)
	if variant == DASH_BACK:
		return
	Fx.spawn(tree, Fx.L_FLASH, b, Vector2(60, 60), 0.18, Fx.LIGHT_FEAR if variant == DASH_SECOND else Fx.LIGHT_DARK)
	Parts.burst(tree, Parts.DUST, to, 3, 70.0, ang + PI, 1.2, SMOKE, 9.0, 0.45)
	Cam.kick_in(tree, 1.2 if variant == DASH_SECOND else 1.0)


# ---------------------------------------------------------------- Derrubar e Retaliação

## A patada pesada varre o arco e bate na frente (`evo` = evoluída).
static func knock(tree: SceneTree, origin: Vector2, aim: float, r: float, evo: bool) -> void:
	var at := origin - Vector2(0, LIFT * 0.5)
	Fx.spawn(tree, Fx.DK_KNOCK, at, Vector2.ONE * (r + 20.0) * 2.0, 0.5, 1.0 if evo else 0.0, aim)
	var front := at + Vector2.from_angle(aim) * r * 0.8
	Fx.spawn(tree, Fx.L_FLASH, front, Vector2(72, 72), 0.2, Fx.LIGHT_DARK, 0.0, null, 0.0, 0.07)
	Parts.burst(tree, Parts.DUST, origin + Vector2.from_angle(aim) * r * 0.8, 3, 80.0, aim, 1.6, SMOKE, 10.0, 0.5)
	Cam.kick_in(tree, 1.8 if evo else 1.4)


## Derrubar arrancou o escudo de quem acertou (até HIT_PER_FRAME por tique).
static func shield_break(tree: SceneTree, feet: Vector2) -> void:
	hit(tree, feet, HIT_SHIELD, 0.45)


## Retaliação: espinhos de sombra rompem o chão em volta; `k` 0..1 = quanto do dano veio do que o jogador sofreu (mais alto e rubro).
static func payback(tree: SceneTree, origin: Vector2, r: float, k: float) -> void:
	Fx.spawn(tree, Fx.DK_PAYBACK, origin - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 24.0) * 2.0, 0.6, k)
	Fx.spawn(tree, Fx.DK_CRACK, origin, _ground(r), 1.2, k)
	Fx.spawn(tree, Fx.L_FLASH, origin - Vector2(0, LIFT), Vector2.ONE * r * 1.4, 0.24, Fx.LIGHT_DARK)
	Fx.spawn(tree, Fx.L_GROUND, origin, Vector2(r * 2.4, r * 1.2), 0.5, Fx.LIGHT_DARK)
	Parts.burst(tree, Parts.DEBRIS, origin - Vector2(0, 3), 5 + roundi(k * 4.0), 170.0, -PI * 0.5, 2.4, INK, 2.5, 0.55, origin.y + 4.0)
	Parts.burst(tree, Parts.EMBER, origin - Vector2(0, LIFT), 4 + roundi(k * 4.0), 140.0, -PI * 0.5, 2.6, BLOOD.lerp(MAGENTA, 1.0 - k), 2.0, 0.5)
	Cam.kick_in(tree, 1.6 + 1.6 * k)


# ---------------------------------------------------------------- acertos, Anticura e Medo

## Acerto pequeno de Sombrio (até HIT_PER_FRAME por tique). `at` = pés (o desenho sobe LIFT).
static func hit(tree: SceneTree, at: Vector2, variant: int, life: float = 0.28) -> void:
	_tick()
	if _hits >= HIT_PER_FRAME:
		return
	_hits += 1
	Fx.spawn(tree, Fx.DK_HIT, at - Vector2(0, LIFT), Vector2(44, 44), life, float(variant))


## Ladrão: a gema extra salta de quem foi roubado.
static func steal_gem(tree: SceneTree, feet: Vector2) -> void:
	hit(tree, feet - Vector2(0, 10.0), HIT_GEM, 0.5)


## O inimigo se assustou agora (Medo): estalo lilás sobre a cabeça (até POP_PER_FRAME por tique).
static func scared(tree: SceneTree, feet: Vector2) -> void:
	if not _pop_due():
		return
	Fx.spawn(tree, Fx.DK_HIT, feet - Vector2(0, FEAR_LIFT), Vector2(44, 44), 0.4, float(HIT_SCARE))


## Marca da Anticura (1 a 8 acúmulos) no inimigo; `to` = onde os pés devem estar no fim da vida (a marca acompanha quem anda).
static func status(tree: SceneTree, feet: Vector2, curse: int, to: Vector2) -> void:
	Fx.spawn(tree, Fx.DK_CURSE, feet - Vector2(0, CURSE_LIFT), CURSE_SIZE, CURSE_LIFE, float(clampi(curse, 1, 8)), 0.0,
		to - Vector2(0, CURSE_LIFT))


## Marca do Medo no inimigo que foge; `to` = onde os pés devem estar no fim da vida.
static func fear(tree: SceneTree, feet: Vector2, to: Vector2) -> void:
	Fx.spawn(tree, Fx.DK_FEAR, feet - Vector2(0, FEAR_LIFT), FEAR_SIZE, FEAR_LIFE, 0.0, 0.0, to - Vector2(0, FEAR_LIFT))


# ---------------------------------------------------------------- potenciadores

## Lançamento: selo que se fecha (Trama Maldosa) ou garras que raspam (Afiar Garras), e o nó da aura no jogador.
static func cast(host: Node2D, claws: bool) -> void:
	if host == null:
		return
	var tree := host.get_tree()
	Fx.spawn(tree, Fx.DK_CAST, host.global_position - Vector2(0, 16), Vector2(84, 84), 0.5, 1.0 if claws else 0.0)
	buff_aura(host)


## Selos e garras dos potenciadores: garante o nó no jogador (um só, criado uma vez).
static func buff_aura(host: Node2D) -> void:
	if host == null or host.has_node("DarkAura"):
		return
	var node := DarkAura.new()
	node.name = "DarkAura"
	host.add_child(node)


## Selos da Trama Maldosa e garras do Afiar Garras em volta do corpo, enquanto houver acúmulo (lidos por id a cada quadro). Dois quads
## atrás do sprite e dois na frente, num MultiMesh cada, com o mesmo shader dos golpes (modos 70 e 71).
class DarkAura:
	extends Node2D

	const SIZE := Vector2(76, 76)
	const BODY := Vector2(0, -16) ## meio do corpo, acima dos pés

	var _back: MultiMesh
	var _front: MultiMesh
	var _back_node: MultiMeshInstance2D
	var _front_node: MultiMeshInstance2D
	var _buf := PackedFloat32Array()
	var _clock := 0.0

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
		var plots := 0
		var claws := 0
		if b != null:
			plots = mini(6, int((b as Object).call("stacks_of", &"nasty-plot")))
			claws = mini(6, int((b as Object).call("stacks_of", &"hone-claws")))
		var on := plots > 0 or claws > 0
		_back_node.visible = on
		_front_node.visible = on
		if not on:
			return
		_clock += delta
		_put(_back, plots, claws, 0.0)
		_put(_front, plots, claws, 10.0)

	func _put(mm: MultiMesh, plots: int, claws: int, front: float) -> void:
		# Sem acúmulo, o quad fica de tamanho zero (a instância continua no buffer).
		_buf[0] = SIZE.x / Fx.QUAD_PX if plots > 0 else 0.0
		_buf[5] = SIZE.y / Fx.QUAD_PX if plots > 0 else 0.0
		_buf[12] = SIZE.x / Fx.QUAD_PX if claws > 0 else 0.0
		_buf[17] = SIZE.y / Fx.QUAD_PX if claws > 0 else 0.0
		_buf[8] = _clock
		_buf[10] = float(maxi(plots, 1)) + front
		_buf[20] = _clock
		_buf[22] = float(maxi(claws, 1)) + front
		RenderingServer.multimesh_set_buffer(mm.get_rid(), _buf)
