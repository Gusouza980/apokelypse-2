extends RefCounted

## Visual dos golpes de Gelo (plano docs/plans/2026-12-08-golpes-gelo.md, T6). Só desenho: cada função lança efeitos curtos no FireFx
## (camadas de shaders/fx_ice_type.gdshader e luzes LIGHT_ICE/LIGHT_AURORA) e partículas no Parts, a partir de posições que o golpe já
## calculou; nenhuma mexe em estado de jogo nem sorteia com a RNG da simulação. Identidade: branco-azulado, azul-glacial e ciano, cristais
## facetados que refratam, geada que se espalha, neblina fria, estilhaços e sopro de vapor; a aurora em verde-ciano a violeta. O Frio é
## geada e cristais no corpo do inimigo (mais forte com os acúmulos), o quebradiço são rachaduras claras e o congelado, um bloco de gelo.
## Os tiros (Estilhaço, Lança, Nevasca e Sopro) são os looks 75 a 78 do shot_blob.gdshader; o Granizo caindo e o campo de gelo do Alude,
## que vivem enquanto o golpe dura, são desenhados na camada viva do AreaSystem (_draw_ice); os potenciadores são um nó único no jogador
## (IceAura), que lê os acúmulos a cada quadro.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const SHADER := preload("res://shaders/fx_ice_type.gdshader")
const LIFT := 12.0 ## o desenho fica um pouco acima do chão, como os tiros (AreaSystem.LIFT)
const FLAT := 0.8 ## achatamento do chão
const PAD := 1.2 ## fx_ice_type.gdshader IC_PAD: quad de chão = 2 × raio × PAD
const BEAM_PAD := Vector2(40, 56) ## modo 0: (comprimento + 40) × (2 × largura + 56)
const AURORA_PAD := Vector2(40, 70) ## modo 1
const SNOW_PAD := 22.0 ## modo 2: 2 × (raio + 22)
const HAIL_PAD := 24.0 ## modo 3
const HAIL_FOOT := 8.0
const CRYSTAL_QUAD := Vector2(64, 96) ## modo 4: chão 12 px acima da borda de baixo
const CRYSTAL_FOOT := 36.0
const SHATTER_PAD := 30.0 ## modo 5
const SHATTER_FOOT := 10.0
const DRY_PAD := Vector2(60, 90) ## modo 6: (2 × raio + 60) × (2 × raio + 90), chão 20 px abaixo do centro
const DRY_FOOT := 20.0
const BLIZZ_PAD := 30.0 ## modo 7
const BREATH_BACK := 15.0 ## modo 8: a origem fica 15 px dentro da borda de trás
const AVAL_PAD := 40.0 ## modo 9
const AVAL_FOOT := 10.0
const CAST_QUAD := Vector2(96, 96)
const CONE_QUAD := Vector2(150, 130) ## modo 11
const CONE_BACK := 15.0
const HIT_QUAD := Vector2(44, 44)
const SNAP_QUAD := Vector2(56, 56)
## Granizo na camada viva do AreaSystem (modos 60 e 61): a pedra cai de HAIL_DROP px de altura, vinda de HAIL_SLANT px ao lado.
const HAIL_DROP := 120.0
const HAIL_SLANT := 34.0
const HAIL_TRAIL := 34.0
const ICE := Color(0.78, 0.93, 1.0)
const CYAN := Color(0.55, 0.92, 1.0)
const BLUE := Color(0.36, 0.62, 0.95)
const SNOW := Color(0.94, 0.97, 1.0)
const MIST := Color(0.8, 0.88, 0.96)
## Frio (modo 50): quad 52 × 64 com o centro 26 px acima dos pés; vive um pouco mais que a batida lenta dos indicadores (36 quadros)
## para não piscar. Congelado (modo 51): quad 60 × 72, mesmo centro, vive o tempo do congelamento.
const COLD_SIZE := Vector2(52, 64)
const COLD_LIFT := 26.0
const COLD_LIFE := 0.66
const BRITTLE_FLAG := 16.0
const FROZEN_SIZE := Vector2(60, 72)
## Tetos por tique de física (acertos, estalos, lascas e blocos de gelo podem vir às dezenas no mesmo quadro).
const HIT_PER_FRAME := 8
const POP_PER_FRAME := 4
const FREEZE_PER_FRAME := 6
enum { HIT_SHARD, HIT_SNOW, HIT_SPEAR, HIT_SNAP, HIT_AURORA, HIT_BLOOM }
enum { BURST_CRYSTAL, BURST_POLAR, BURST_AVALANCHE }

static var _frame := -1
static var _hits := 0
static var _pops := 0
static var _freezes := 0


## Zera os contadores de teto no primeiro efeito de cada tique de física.
static func _tick() -> void:
	var f := Engine.get_physics_frames()
	if f != _frame:
		_frame = f
		_hits = 0
		_pops = 0
		_freezes = 0


static func _pop_due() -> bool:
	_tick()
	if _pops >= POP_PER_FRAME:
		return false
	_pops += 1
	return true


static func _ground(r: float) -> Vector2:
	return Vector2(r * PAD * 2.0, r * PAD * 2.0 * FLAT)


# ---------------------------------------------------------------- raios

## Raio de Gelo: o raio de `lip` (boca, já no ar) até a ponta, centro `mid`, rumo `ang`, comprimento `span`, largura `w` dos dados.
static func beam(tree: SceneTree, lip: Vector2, mid: Vector2, ang: float, span: float, w: float, evo: bool) -> void:
	Fx.spawn(tree, Fx.IC_BEAM, mid, Vector2(span + BEAM_PAD.x, w * 2.0 + BEAM_PAD.y), 0.55, 1.0 if evo else 0.0, ang)
	Fx.spawn(tree, Fx.L_STREAK, mid, Vector2(span, w * 2.0), 0.3, Fx.LIGHT_ICE, ang)
	Fx.spawn(tree, Fx.L_FLASH, lip, Vector2(48, 48), 0.18, Fx.LIGHT_ICE)
	var tip := mid + Vector2.from_angle(ang) * span * 0.5
	Parts.burst(tree, Parts.SPARK, tip, 4, 110.0, ang + PI, 2.4, ICE, 2.0, 0.3, tip.y + LIFT + 4.0)
	Parts.burst(tree, Parts.FEATHER, tip, 3, 40.0, -PI * 0.5, 2.6, SNOW, 2.0, 0.9)
	Cam.kick_in(tree, 0.6)


## Raio Aurora: cortinas de aurora ao longo do raio (mesmos parâmetros do Raio de Gelo).
static func aurora(tree: SceneTree, lip: Vector2, mid: Vector2, ang: float, span: float, w: float, evo: bool) -> void:
	Fx.spawn(tree, Fx.IC_AURORA, mid, Vector2(span + AURORA_PAD.x, w * 2.0 + AURORA_PAD.y), 0.65, 1.0 if evo else 0.0, ang)
	Fx.spawn(tree, Fx.L_STREAK, mid, Vector2(span, w * 3.5), 0.35, Fx.LIGHT_AURORA, ang)
	Fx.spawn(tree, Fx.L_FLASH, lip, Vector2(56, 56), 0.2, Fx.LIGHT_AURORA)
	Cam.kick_in(tree, 0.4)


## Ventisca: o cristal que brota na ponta do raio e espera `delay` s até estourar (o estouro é `burst`).
static func crystal(tree: SceneTree, at: Vector2, delay: float) -> void:
	Fx.spawn(tree, Fx.IC_CRYSTAL, at - Vector2(0, CRYSTAL_FOOT), CRYSTAL_QUAD, maxf(delay, 0.1))
	Fx.spawn(tree, Fx.L_HOLD, at - Vector2(0, 26), Vector2(90, 90), maxf(delay, 0.1), Fx.LIGHT_ICE)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 4), 3, 90.0, -PI * 0.5, 1.6, ICE, 2.0, 0.5, at.y + 3.0)


## Estouro de gelo em `at` (raio `r`): o cristal da Ventisca, o congelado do Frio Polar ou a avalanche menor do par.
static func burst(tree: SceneTree, at: Vector2, r: float, variant: int) -> void:
	Fx.spawn(tree, Fx.IC_SHATTER, at - Vector2(0, SHATTER_FOOT), Vector2.ONE * (r + SHATTER_PAD) * 2.0, 0.7, float(variant))
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.6, 0.2, Fx.LIGHT_ICE)
	var tint := SNOW if variant == BURST_AVALANCHE else ICE
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 8), 5, 150.0, -PI * 0.5, 2.0, tint, 2.0, 0.6, at.y + 4.0)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, 10), 5, 160.0, -PI * 0.5, TAU, CYAN, 2.0, 0.35)
	if variant == BURST_POLAR:
		Parts.burst(tree, Parts.DUST, at - Vector2(0, 6), 2, 30.0, -PI * 0.5, 1.4, MIST, 10.0, 0.7)
	Cam.kick_in(tree, 1.2 if variant == BURST_CRYSTAL else 0.8)


# ---------------------------------------------------------------- Neve em Pó, Granizo e Liofilização

## Um pulso da Neve em Pó em volta do Pokémon (raio `r`).
static func snow(tree: SceneTree, origin: Vector2, r: float, evo: bool) -> void:
	Fx.spawn(tree, Fx.IC_SNOW, origin - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + SNOW_PAD) * 2.0, 0.55, 1.0 if evo else 0.0)
	Parts.burst(tree, Parts.FEATHER, origin - Vector2(0, 30), 2, 50.0, 0.0, TAU, SNOW, 2.0, 1.0)


## Vento Gelado: a onda de frio que corre até `wr`.
static func frost_wave(tree: SceneTree, origin: Vector2, wr: float) -> void:
	Fx.spawn(tree, Fx.IC_WAVE, origin, _ground(wr), 0.7)
	Parts.burst(tree, Parts.FEATHER, origin - Vector2(0, 20), 5, 120.0, 0.0, TAU, SNOW, 2.0, 0.9)
	Cam.kick_in(tree, 0.5)


## Granizo: a bola cai e estoura em `at` (raio `r`); `field` = deixa o campo de gelo (Alude).
static func hail_land(tree: SceneTree, at: Vector2, r: float, field: bool) -> void:
	Fx.spawn(tree, Fx.IC_HAIL_POP, at - Vector2(0, HAIL_FOOT), Vector2.ONE * (r + HAIL_PAD) * 2.0, 0.6, 1.0 if field else 0.0)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.2, 0.15, Fx.LIGHT_ICE)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 6), 3, 120.0, -PI * 0.5, 1.8, ICE, 2.0, 0.5, at.y + 3.0)
	Cam.kick_in(tree, 0.35)


## Liofilização: o aviso no chão enquanto espera `life` s.
static func dry_warn(tree: SceneTree, at: Vector2, r: float, life: float) -> void:
	Fx.spawn(tree, Fx.IC_DRY_WARN, at, _ground(r), maxf(life, 0.05))


## Liofilização: os espinhos rompem o chão, o vapor sobe e a geada fica.
static func dry_burst(tree: SceneTree, at: Vector2, r: float, evo: bool) -> void:
	Fx.spawn(tree, Fx.IC_DRY, at - Vector2(0, DRY_FOOT), Vector2(r * 2.0 + DRY_PAD.x, r * 2.0 + DRY_PAD.y), 0.9, 1.0 if evo else 0.0)
	Fx.spawn(tree, Fx.IC_FROST, at, _ground(r), 1.4)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.5, 0.2, Fx.LIGHT_ICE)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(r * 2.2, r * 1.1), 0.5, Fx.LIGHT_ICE)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, 10), 7, 150.0, -PI * 0.5, 2.8, ICE, 2.0, 0.4, at.y + 6.0)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 8), 4, 130.0, -PI * 0.5, 2.0, BLUE, 2.0, 0.6, at.y + 6.0)
	Parts.burst(tree, Parts.DUST, at - Vector2(0, 8), 2, 30.0, -PI * 0.5, 1.6, MIST, 10.0, 0.7)
	Cam.kick_in(tree, 1.2)


# ---------------------------------------------------------------- Nevasca, Sopro Gélido, Avalanche e Carambano

## Nevasca: a tempestade sai do Pokémon e corre até `reach` (os flocos-tiros seguem por conta própria).
static func blizzard(tree: SceneTree, from: Vector2, reach: float, evo: bool) -> void:
	Fx.spawn(tree, Fx.IC_BLIZZ, from - Vector2(0, LIFT * 0.5), Vector2.ONE * (reach + BLIZZ_PAD) * 2.0, 0.8, 1.0 if evo else 0.0)
	Fx.spawn(tree, Fx.L_FLASH, from - Vector2(0, LIFT), Vector2(80, 80), 0.2, Fx.LIGHT_ICE)
	Parts.burst(tree, Parts.FEATHER, from - Vector2(0, 16), 8, 160.0, 0.0, TAU, SNOW, 2.0, 1.0)
	Cam.kick_in(tree, 1.0)


## Sopro Gélido: o cone de vapor sai da boca `from` no rumo `aim`, até `reach`, abertura `arc`.
static func breath(tree: SceneTree, from: Vector2, aim: float, reach: float, arc: float, evo: bool) -> void:
	var size := Vector2(reach + 40.0, clampf(2.0 * reach * sin(minf(arc * 0.5, 1.2)) + 50.0, 60.0, 260.0))
	var dir := Vector2.from_angle(aim)
	var at := from - Vector2(0, LIFT) + dir * (size.x * 0.5 - BREATH_BACK)
	Fx.spawn(tree, Fx.IC_BREATH, at, size, 0.5, arc + (10.0 if evo else 0.0), aim)
	Fx.spawn(tree, Fx.L_FLASH, from - Vector2(0, LIFT) + dir * 10.0, Vector2(54, 54), 0.18, Fx.LIGHT_ICE)
	Parts.burst(tree, Parts.FEATHER, from - Vector2(0, LIFT) + dir * 20.0, 3, 120.0, aim, arc * 0.5, SNOW, 2.0, 0.8)


## Avalanche: a muralha de neve corre até `r` em volta do Pokémon.
static func avalanche(tree: SceneTree, origin: Vector2, r: float, evo: bool) -> void:
	Fx.spawn(tree, Fx.IC_AVALANCHE, origin - Vector2(0, AVAL_FOOT), Vector2.ONE * (r + AVAL_PAD) * 2.0, 0.75, 1.0 if evo else 0.0)
	Fx.spawn(tree, Fx.L_GROUND, origin, Vector2(r * 1.8, r * 0.9), 0.4, Fx.LIGHT_ICE)
	for k in 6:
		var a := float(k) * TAU / 6.0 + 0.4
		var p := origin + Vector2(cos(a), sin(a) * 0.6) * r * 0.7
		Parts.burst(tree, Parts.DEBRIS, p - Vector2(0, 6), 1, 140.0, a, 0.6, SNOW if k % 2 == 0 else ICE, 3.0, 0.6, p.y + 4.0)
	Parts.burst(tree, Parts.DUST, origin, 3, 60.0, -PI * 0.5, 2.6, SNOW, 12.0, 0.6)
	Cam.kick_in(tree, 2.4 if evo else 1.8)


## Carambano: o estilhaço que acertou em `from` se parte em lascas em cone no rumo `ang` (até POP_PER_FRAME por tique).
static func shard_cone(tree: SceneTree, from: Vector2, ang: float) -> void:
	if not _pop_due():
		return
	var a := from - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.IC_CONE, a + Vector2.from_angle(ang) * (CONE_QUAD.x * 0.5 - CONE_BACK), CONE_QUAD, 0.45, 0.0, ang)
	Cam.kick_in(tree, 0.3)


# ---------------------------------------------------------------- acertos e marcas

## Acerto pequeno de Gelo (até HIT_PER_FRAME por tique). `at` = pés (o desenho sobe LIFT).
static func hit(tree: SceneTree, at: Vector2, variant: int, life: float = 0.3) -> void:
	_tick()
	if _hits >= HIT_PER_FRAME:
		return
	_hits += 1
	Fx.spawn(tree, Fx.IC_HIT, at - Vector2(0, LIFT), HIT_QUAD, life, float(variant))


## O quebradiço foi gasto agora em quem está em `feet`: o gelo estala (até POP_PER_FRAME por tique).
static func brittle_snap(tree: SceneTree, feet: Vector2) -> void:
	if not _pop_due():
		return
	Fx.spawn(tree, Fx.IC_HIT, feet - Vector2(0, 14), SNAP_QUAD, 0.4, float(HIT_SNAP))
	Parts.burst(tree, Parts.SPARK, feet - Vector2(0, 14), 3, 120.0, -PI * 0.5, TAU, ICE, 2.0, 0.3)


## Congelou agora quem está em `feet`, por `secs` s: o bloco de gelo (até FREEZE_PER_FRAME por tique).
static func freeze(tree: SceneTree, feet: Vector2, secs: float) -> void:
	_tick()
	if _freezes >= FREEZE_PER_FRAME:
		return
	_freezes += 1
	Fx.spawn(tree, Fx.IC_FROZEN, feet - Vector2(0, COLD_LIFT), FROZEN_SIZE, maxf(secs, 0.2))


## Marca do Frio (0 a 8 acúmulos) e do quebradiço no inimigo; `to` = onde os pés devem estar no fim da vida (a marca acompanha quem anda).
static func status(tree: SceneTree, feet: Vector2, cold: int, brittle: bool, to: Vector2) -> void:
	Fx.spawn(tree, Fx.IC_COLD, feet - Vector2(0, COLD_LIFT), COLD_SIZE, COLD_LIFE,
		float(clampi(cold, 0, 8)) + (BRITTLE_FLAG if brittle else 0.0), 0.0, to - Vector2(0, COLD_LIFT))


# ---------------------------------------------------------------- potenciadores

## Lançamento: floco-selo e espiral de flocos (Paisagem Nevada) ou cortinas de aurora (Velo Aurora), e o nó da aura no jogador.
static func cast(host: Node2D, veil: bool) -> void:
	if host == null:
		return
	var tree := host.get_tree()
	Fx.spawn(tree, Fx.IC_CAST, host.global_position - Vector2(0, 16), CAST_QUAD, 0.6, 1.0 if veil else 0.0)
	buff_aura(host)


## Flocos e véu dos potenciadores: garante o nó no jogador (um só, criado uma vez).
static func buff_aura(host: Node2D) -> void:
	if host == null or host.has_node("IceAura"):
		return
	var node := IceAura.new()
	node.name = "IceAura"
	host.add_child(node)


## Flocos da Paisagem Nevada e véu do Velo Aurora em volta do corpo, enquanto houver acúmulo (lidos por id a cada quadro). Dois quads atrás
## do sprite e dois na frente, num MultiMesh cada, com o mesmo shader dos golpes (modos 70 e 71).
class IceAura:
	extends Node2D

	const SIZE := Vector2(80, 80)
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
		var snow_n := 0
		var veil_n := 0
		if b != null:
			snow_n = mini(6, int((b as Object).call("stacks_of", &"snowscape")))
			veil_n = mini(6, int((b as Object).call("stacks_of", &"aurora-veil")))
		var on := snow_n > 0 or veil_n > 0
		_back_node.visible = on
		_front_node.visible = on
		if not on:
			return
		_clock += delta
		_put(_back, snow_n, veil_n, 0.0)
		_put(_front, snow_n, veil_n, 10.0)

	func _put(mm: MultiMesh, snow_n: int, veil_n: int, front: float) -> void:
		# Sem acúmulo, o quad fica de tamanho zero (a instância continua no buffer).
		_buf[0] = SIZE.x / Fx.QUAD_PX if snow_n > 0 else 0.0
		_buf[5] = SIZE.y / Fx.QUAD_PX if snow_n > 0 else 0.0
		_buf[12] = SIZE.x / Fx.QUAD_PX if veil_n > 0 else 0.0
		_buf[17] = SIZE.y / Fx.QUAD_PX if veil_n > 0 else 0.0
		_buf[8] = _clock
		_buf[10] = float(maxi(snow_n, 1)) + front
		_buf[20] = _clock
		_buf[22] = float(maxi(veil_n, 1)) + front
		RenderingServer.multimesh_set_buffer(mm.get_rid(), _buf)
