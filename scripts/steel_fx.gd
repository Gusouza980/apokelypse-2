extends RefCounted

## Visual dos golpes de Aço (plano docs/plans/2026-12-07-golpes-aco.md, T6). Só desenho: cada função lança efeitos curtos no FireFx
## (camadas de shaders/fx_steel_type.gdshader e luzes LIGHT_STEEL/LIGHT_MAGNET) e partículas no Parts, a partir de posições que o golpe
## já calculou; nenhuma mexe em estado de jogo nem sorteia com a RNG da simulação. Identidade: aço azul-acinzentado e prata, reflexo
## cromado, brilho frio, faíscas de esmeril, engrenagens e placas; o Ímã em azul-elétrico e magenta frio com linhas de campo; a
## Armadura rota com rachaduras e lascas. As peças que duram (punho caindo e a mira, estrepe armado, trilho, canteiro e bomba grudada)
## são desenhadas a cada tique nas camadas vivas do AreaSystem; os tiros (espelho e bomba) são os looks 65 e 66 do shot_blob.gdshader;
## os potenciadores (placas e engrenagens) são um nó único no jogador (SteelAura), que lê os acúmulos a cada quadro.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const SHADER := preload("res://shaders/fx_steel_type.gdshader")
const LIFT := 12.0 ## o desenho fica um pouco acima do chão, como os tiros (AreaSystem.LIFT)
const FLAT := 0.8 ## achatamento do chão nos anéis
const PAD := 1.2 ## fx_steel_type.gdshader ST_PAD: quad de chão = 2 × raio × PAD
const GYRO_FLAT := 0.5 ## o anel da Girobola é mais deitado que o chão (fica na cintura sem cobrir o corpo)
const GYRO_LIFT := 10.0
const STEEL := Color(0.5, 0.57, 0.67)
const SILVER := Color(0.88, 0.92, 0.97)
const ICE := Color(0.78, 0.9, 1.0)
const SPARK := Color(1.0, 0.95, 0.78)
const MAGNET := Color(0.32, 0.56, 1.0)
const MAGNET_PINK := Color(0.86, 0.38, 1.0)
const DUST := Color(0.7, 0.7, 0.72)
## Ímã e Armadura rota (modo 50): quad 48 × 56 com o centro 18 px acima dos pés; vive um pouco mais que a batida lenta dos
## indicadores (36 quadros) para não piscar.
const MARK_SIZE := Vector2(48, 56)
const MARK_LIFT := 18.0
const MARK_LIFE := 0.62
## Tetos por tique de física (acertos e Ímãs que pegam podem vir às dezenas no mesmo quadro).
const HIT_PER_FRAME := 8
const POP_PER_FRAME := 4
enum { HIT_SPARK, HIT_GLINT, HIT_STUN, HIT_MAGNET }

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


# ---------------------------------------------------------------- Garra de Metal e Soco Bala

## Três talhos de aço varrem o arco (`half` = meio arco); `second` = o 2.º talho da evoluída, que varre do outro lado.
static func claw(tree: SceneTree, origin: Vector2, aim: float, r: float, half: float, second: bool) -> void:
	var at := origin - Vector2(0, LIFT * 0.5)
	Fx.spawn(tree, Fx.ST_CLAW, at, Vector2.ONE * (r + 16.0) * 2.0, 0.34, clampf(half, 0.3, 3.0) + (10.0 if second else 0.0), aim)
	var tip := at + Vector2.from_angle(aim) * r * 0.8
	Fx.spawn(tree, Fx.L_FLASH, tip, Vector2(48, 48), 0.14, Fx.LIGHT_STEEL)
	Parts.burst(tree, Parts.SPARK, tip, 4, 150.0, aim, 1.6, SPARK, 2.0, 0.25, origin.y + 4.0)
	Cam.kick_in(tree, 0.5)


## Um soco da rajada: o punho de aço dispara com rastro e estala na ponta; `stun` = o último soco da evoluída (atordoa).
static func punch(tree: SceneTree, origin: Vector2, aim: float, r: float, step: int, stun: bool) -> void:
	var at := origin - Vector2(0, LIFT * 0.5)
	Fx.spawn(tree, Fx.ST_PUNCH, at, Vector2.ONE * (r + 16.0) * 2.0, 0.3 if not stun else 0.38, float(step % 10) + (10.0 if stun else 0.0), aim)
	var tip := at + Vector2.from_angle(aim) * r * 0.9
	Fx.spawn(tree, Fx.L_FLASH, tip, Vector2.ONE * (56.0 if stun else 36.0), 0.12, Fx.LIGHT_STEEL)
	if stun:
		Parts.burst(tree, Parts.SPARK, tip, 6, 170.0, aim, 2.4, SPARK, 2.0, 0.3, origin.y + 4.0)
	Cam.kick_in(tree, 0.9 if stun else 0.35)


## Soco Bala evoluído: engrenagenzinha sobre quem ficou atordoado (até HIT_PER_FRAME por tique).
static func stunned(tree: SceneTree, feet: Vector2) -> void:
	hit(tree, feet - Vector2(0, 28.0), HIT_STUN, 0.4)


# ---------------------------------------------------------------- Canhão de Clarão

## O feixe da boca até a ponta (`lip` = boca, `mid` = meio, já no ar); `evo` = hélice de Ímã forte (o trilho é camada viva).
static func cannon(tree: SceneTree, lip: Vector2, mid: Vector2, ang: float, span: float, w: float, evo: bool) -> void:
	Fx.spawn(tree, Fx.ST_BEAM, mid, Vector2(span, w * 2.4), 0.34, 1.0 if evo else 0.0, ang)
	Fx.spawn(tree, Fx.ST_FLARE, lip, Vector2(72, 72), 0.3, 0.0, 0.0)
	var tip := lip + (mid - lip) * 2.0
	Fx.spawn(tree, Fx.ST_FLARE, tip, Vector2(56, 56), 0.26, 1.0, 0.0)
	Fx.spawn(tree, Fx.L_STREAK, mid, Vector2(span, w * 1.8), 0.24, Fx.LIGHT_STEEL, ang)
	Fx.spawn(tree, Fx.L_FLASH, lip, Vector2(56, 56), 0.18, Fx.LIGHT_STEEL)
	Cam.kick_in(tree, 1.4 if evo else 1.0)


# ---------------------------------------------------------------- Soco Meteoro

## O punho pousa: clarão, estilhaços e anel frio, e a cratera no chão; `crush` = vai esmagar (tons de Ímã).
static func meteor_land(tree: SceneTree, at: Vector2, r: float, crush: bool) -> void:
	Fx.spawn(tree, Fx.ST_METEOR, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 24.0) * 2.0, 0.55, 1.0 if crush else 0.0)
	Fx.spawn(tree, Fx.ST_CRATER, at, _ground(r * 0.9), 1.3, 1.0 if crush else 0.0)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.4, 0.24, Fx.LIGHT_STEEL)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(r * 2.6, r * 1.3), 0.5, Fx.LIGHT_MAGNET if crush else Fx.LIGHT_STEEL)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, 6), 8, 200.0, -PI * 0.5, 2.8, SPARK, 2.0, 0.4, at.y + 4.0)
	Parts.burst(tree, Parts.DUST, at, 3, 60.0, -PI * 0.5, 2.6, DUST, 10.0, 0.5)
	Cam.kick_in(tree, 2.6)


## Soco Meteoro evoluído: o campo puxa os marcados (`pull_r`), implode e dá a segunda onda.
static func crush(tree: SceneTree, at: Vector2, pull_r: float) -> void:
	Fx.spawn(tree, Fx.ST_CRUSH, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (pull_r + 20.0) * 2.0, 0.6)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * pull_r * 1.2, 0.3, Fx.LIGHT_MAGNET, 0.0, null, 0.0, 0.22)
	Cam.kick_in(tree, 1.8)


# ---------------------------------------------------------------- Girobola

## Uma volta: anel de engrenagem cromada girando na cintura (segue quem lançou); `heavy` = a última volta da evoluída.
static func gyro(tree: SceneTree, origin: Vector2, r: float, heavy: bool, life: float) -> void:
	Fx.spawn(tree, Fx.ST_GYRO, origin - Vector2(0, GYRO_LIFT), Vector2(r * PAD * 2.0, r * PAD * 2.0 * GYRO_FLAT), maxf(life, 0.16),
		1.0 if heavy else 0.0)
	if heavy:
		Parts.burst(tree, Parts.DUST, origin, 4, 120.0, 0.0, TAU, DUST, 10.0, 0.5)
		Parts.burst(tree, Parts.SPARK, origin - Vector2(0, GYRO_LIFT), 8, 260.0, 0.0, TAU, SPARK, 2.0, 0.3, origin.y + 4.0)
		Cam.kick_in(tree, 2.0)
	else:
		Cam.kick_in(tree, 0.3)


# ---------------------------------------------------------------- Espinhos de Aço

## A mina estoura: espinhos cromados rompem o chão; `trig` = alguém pisou (sem ele, venceu o tempo e sai menor).
static func spikes_pop(tree: SceneTree, at: Vector2, r: float, trig: bool) -> void:
	Fx.spawn(tree, Fx.ST_SPIKES, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 16.0) * 2.0, 0.5, 1.0 if trig else 0.0)
	if trig:
		Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.1, 0.18, Fx.LIGHT_STEEL)
		Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 2), 4, 150.0, -PI * 0.5, 1.8, STEEL, 2.0, 0.45, at.y + 4.0)
		Cam.kick_in(tree, 0.8)


# ---------------------------------------------------------------- Cabeçada de Ferro

## A investida: cunha de aço com rastro cromado de `from` a `to`; `second` = a 2.ª cabeçada da evoluída (eco frio).
static func dash(tree: SceneTree, from: Vector2, to: Vector2, w: float, second: bool) -> void:
	var a := from - Vector2(0, LIFT)
	var b := to - Vector2(0, LIFT)
	var len_ := a.distance_to(b)
	var ang := (b - a).angle() if len_ > 1.0 else 0.0
	Fx.spawn(tree, Fx.ST_DASH, (a + b) * 0.5, Vector2(len_ + 50.0, w + 28.0), 0.38 if not second else 0.32, 1.0 if second else 0.0, ang)
	Fx.spawn(tree, Fx.L_FLASH, b, Vector2(64, 64), 0.2, Fx.LIGHT_STEEL)
	Parts.burst(tree, Parts.SPARK, b, 5 if second else 4, 180.0, ang, 1.6, SPARK, 2.0, 0.3, to.y + 4.0)
	Cam.kick_in(tree, 1.6 if second else 1.2)


# ---------------------------------------------------------------- Corpo Pesado

## A queda: anel de choque, poeira e lascas, e o chão rachado; `k` = lastro 0..1 (mais alto e mais largo).
static func slam(tree: SceneTree, origin: Vector2, r: float, k: float) -> void:
	Fx.spawn(tree, Fx.ST_SLAM, origin - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 20.0) * 2.0, 0.6, k)
	Fx.spawn(tree, Fx.ST_CRACK, origin, _ground(r), 1.4, k)
	Fx.spawn(tree, Fx.L_FLASH, origin - Vector2(0, LIFT), Vector2(64, 64), 0.18, Fx.LIGHT_STEEL)
	Parts.burst(tree, Parts.DEBRIS, origin - Vector2(0, 3), 5 + roundi(k * 4.0), 170.0, -PI * 0.5, 2.2, STEEL, 2.5, 0.55, origin.y + 4.0)
	Parts.burst(tree, Parts.DUST, origin, 3 + roundi(k * 3.0), 70.0, -PI * 0.5, 2.8, DUST, 12.0, 0.6)
	Cam.kick_in(tree, 2.4 + 1.6 * k)


## Corpo Pesado evoluído: o aviso da onda de choque (anel tracejado na borda) enquanto ela carrega `life` s.
static func shock_warn(tree: SceneTree, origin: Vector2, r_out: float, life: float) -> void:
	Fx.spawn(tree, Fx.ST_SHOCK_WARN, origin, _ground(r_out), maxf(life, 0.05))


## A onda de choque corre do raio do golpe até `r_out`.
static func shock(tree: SceneTree, origin: Vector2, r_out: float) -> void:
	Fx.spawn(tree, Fx.ST_SHOCK, origin, _ground(r_out), 0.5)
	Parts.burst(tree, Parts.DUST, origin, 4, r_out * 1.5, 0.0, TAU, DUST, 10.0, 0.5)
	Cam.kick_in(tree, 1.6)


# ---------------------------------------------------------------- Tiro Espelhado e Bomba Ímã

## Tiro Espelhado evoluído: no último salto, as lascas de espelho voam (`r` = raio dos estilhaços).
static func shards(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.ST_SHARDS, at - Vector2(0, LIFT), Vector2.ONE * (r + 20.0) * 2.0, 0.5)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 2.0, 0.2, Fx.LIGHT_STEEL)
	Cam.kick_in(tree, 0.6)


## A Bomba Ímã estoura (`evo` = depois de grudar).
static func bomb_boom(tree: SceneTree, at: Vector2, r: float, evo: bool) -> void:
	Fx.spawn(tree, Fx.ST_BOMB, at - Vector2(0, LIFT), Vector2.ONE * (r + 20.0) * 2.0, 0.5, 1.0 if evo else 0.0)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.8, 0.24, Fx.LIGHT_MAGNET)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, LIFT), 6, 190.0, 0.0, TAU, SILVER, 2.0, 0.35, at.y + 4.0)
	Cam.kick_in(tree, 1.6 if evo else 1.1)


# ---------------------------------------------------------------- potenciadores

## Lançamento: placas que se fecham (Defesa de Ferro) ou a engrenagem que engata (Troca de Marcha), e o nó da aura no jogador.
static func cast(host: Node2D, gear: bool) -> void:
	if host == null:
		return
	var tree := host.get_tree()
	Fx.spawn(tree, Fx.ST_CAST, host.global_position - Vector2(0, 16), Vector2(84, 84), 0.45, 1.0 if gear else 0.0)
	buff_aura(host)


## Placas e engrenagens dos potenciadores: garante o nó no jogador (um só, criado uma vez).
static func buff_aura(host: Node2D) -> void:
	if host == null or host.has_node("SteelAura"):
		return
	var node := SteelAura.new()
	node.name = "SteelAura"
	host.add_child(node)


# ---------------------------------------------------------------- acertos, Ímã e Armadura rota

## Acerto pequeno de Aço (até HIT_PER_FRAME por tique). `at` = pés (o desenho sobe LIFT).
static func hit(tree: SceneTree, at: Vector2, variant: int, life: float = 0.26) -> void:
	_tick()
	if _hits >= HIT_PER_FRAME:
		return
	_hits += 1
	Fx.spawn(tree, Fx.ST_HIT, at - Vector2(0, LIFT), Vector2(40, 40), life, float(variant))


## O trilho do Canhão imanta quem cruza (até POP_PER_FRAME por tique).
static func magnet_pop(tree: SceneTree, feet: Vector2) -> void:
	if not _pop_due():
		return
	Fx.spawn(tree, Fx.ST_HIT, feet - Vector2(0, 16.0), Vector2(40, 40), 0.32, float(HIT_MAGNET))


## Marca do Ímã (laços de campo e 0 a 4 pontos acesos) e da Armadura rota (0 a 6 rachaduras) no inimigo.
static func status(tree: SceneTree, feet: Vector2, magnet: int, brk: int) -> void:
	Fx.spawn(tree, Fx.ST_MARK, feet - Vector2(0, MARK_LIFT), MARK_SIZE, MARK_LIFE, float(clampi(magnet, 0, 4) + 10 * clampi(brk, 0, 6)))


## Placas da Defesa de Ferro e engrenagens da Troca de Marcha em volta do corpo, enquanto houver acúmulo (lidos por id a cada
## quadro). Dois quads atrás do sprite e dois na frente, num MultiMesh cada, com o mesmo shader dos golpes (modos 70 e 71).
class SteelAura:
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
		var plates := 0
		var gears := 0
		if b != null:
			plates = mini(6, int((b as Object).call("stacks_of", &"iron-defense")))
			gears = mini(6, int((b as Object).call("stacks_of", &"shift-gear")))
		var on := plates > 0 or gears > 0
		_back_node.visible = on
		_front_node.visible = on
		if not on:
			return
		_clock += delta
		_put(_back, plates, gears, 0.0)
		_put(_front, plates, gears, 10.0)

	func _put(mm: MultiMesh, plates: int, gears: int, front: float) -> void:
		# Sem acúmulo, o quad fica de tamanho zero (a instância continua no buffer).
		_buf[0] = SIZE.x / Fx.QUAD_PX if plates > 0 else 0.0
		_buf[5] = SIZE.y / Fx.QUAD_PX if plates > 0 else 0.0
		_buf[12] = SIZE.x / Fx.QUAD_PX if gears > 0 else 0.0
		_buf[17] = SIZE.y / Fx.QUAD_PX if gears > 0 else 0.0
		_buf[8] = _clock
		_buf[10] = float(maxi(plates, 1)) + front
		_buf[20] = _clock
		_buf[22] = float(maxi(gears, 1)) + front
		RenderingServer.multimesh_set_buffer(mm.get_rid(), _buf)
