extends RefCounted

## Visual dos golpes de Dragão (plano docs/plans/2026-12-06-golpes-dragao.md, T6). Só desenho: cada função lança efeitos
## curtos no FireFx (camadas de shaders/fx_dragon_type.gdshader e luz LIGHT_DRAGON*) e partículas no Parts, a partir de
## posições que o golpe já calculou; nenhuma mexe em estado de jogo nem sorteia com a RNG da simulação. Identidade: energia
## de dragão em índigo, violeta, cobalto e ciano-elétrico, com escamas, raios que serpenteiam, cristais e toques dourados
## (olhos, pontas das garras). Sem laranja de fogo. As peças que duram (brasas do Sopro, meteoro caindo, fenda aberta, aura
## do Enfado, Muda e cansaço do jogador) são desenhadas a cada tique nas camadas vivas do AreaSystem, com o mesmo shader.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const LIFT := 12.0 ## o desenho fica um pouco acima do chão, como os tiros (AreaSystem.LIFT)
const FLAT := 0.8 ## achatamento do chão nos anéis e crateras
const VIOLET := Color(0.365, 0.318, 0.949) ## dr_col 3
const COBALT := Color(0.247, 0.553, 1.0) ## dr_col 4
const CYAN := Color(0.396, 0.847, 1.0) ## dr_col 5
const GOLD := Color(1.0, 0.831, 0.369) ## dr_col 12
const SCALE_BLUE := Color(0.388, 0.71, 1.0) ## dr_col 32
## Número de dano dos golpes de Dragão quando a regra do tipo passa de ×NUM_AT (type-status.js: violeta acima de ×1,15).
const NUM_COLOR := Color("a58bff")
const NUM_AT := 1.15
## Ferida (modo 50): quad 30 × 30 no corpo, 16 px acima dos pés; vive um pouco mais que a batida lenta dos indicadores
## (36 quadros) para não piscar.
const WOUND_SIZE := Vector2(30, 30)
const WOUND_LIFT := 16.0
const WOUND_LIFE := 0.62
## Tetos por tique de física (as brasas, os ramos, os estouros e os acertos podem vir às dezenas no mesmo quadro).
const HIT_PER_FRAME := 8
const POP_PER_FRAME := 4
const BURST_N := 3 ## estouros com teto próprio: brasa detonada, fragmento que explode, flecha que estoura
enum { HIT_PULSE, HIT_SCALE, HIT_DART, HIT_PUFF, HIT_SHARD }
enum { BURST_EMBER, BURST_FRAG, BURST_DART }

static var _frame := -1
static var _hits := 0
static var _bursts := PackedInt32Array([0, 0, 0])
static var _forks := 0
## Nome do golpe de Dragão → woundK (só para a cor do número; lido de data/moves.json uma vez).
static var _woundk := {}
static var _woundk_ready := false


static func _ground(r: float, pad: float) -> Vector2:
	return Vector2(r + pad, (r + pad) * FLAT) * 2.0


## Zera os contadores de teto no primeiro efeito de cada tique de física.
static func _tick() -> void:
	var f := Engine.get_physics_frames()
	if f != _frame:
		_frame = f
		_hits = 0
		_forks = 0
		_bursts[0] = 0
		_bursts[1] = 0
		_bursts[2] = 0


static func _burst_due(k: int) -> bool:
	_tick()
	if _bursts[k] >= POP_PER_FRAME:
		return false
	_bursts[k] += 1
	return true


# ---------------------------------------------------------------- Fúria do Dragão

## O raio: hélices violeta em volta do miolo ciano, escamas que correm e a mandíbula de energia na ponta.
static func rage_beam(tree: SceneTree, lip: Vector2, mid: Vector2, ang: float, span: float, w: float, evo: bool) -> void:
	Fx.spawn(tree, Fx.DR_BEAM, mid, Vector2(span + 24.0, w * 2.6), 0.36, 1.0 if evo else 0.0, ang)
	Fx.spawn(tree, Fx.L_STREAK, mid, Vector2(span, w * 2.4), 0.26, Fx.LIGHT_DRAGON, ang)
	Fx.spawn(tree, Fx.L_FLASH, lip, Vector2(64, 64), 0.2, Fx.LIGHT_DRAGON_CYAN)
	var tip := mid + Vector2.from_angle(ang) * span * 0.5
	Parts.burst(tree, Parts.SPARK, tip, 4, 140.0, ang, 1.6, CYAN, 2.0, 0.3, tip.y + LIFT + 4.0)
	Cam.kick_in(tree, 1.2 if evo else 0.8)


## Fúria evoluída: um ramo serpenteia do raio até o ferido (até 4 por tique).
static func fork(tree: SceneTree, a: Vector2, b: Vector2) -> void:
	_tick()
	if _forks >= POP_PER_FRAME:
		return
	_forks += 1
	var from := a - Vector2(0, LIFT)
	var to := b - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.DR_FORK, (from + to) * 0.5, Vector2(from.distance_to(to) + 12.0, 30.0), 0.4, 0.0, (to - from).angle())
	Fx.spawn(tree, Fx.L_FLASH, to, Vector2(40, 40), 0.22, Fx.LIGHT_DRAGON_CYAN, 0.0, null, 0.0, 0.1)


## Par Fúria + Sopro: a brasa que o raio toca explode.
static func ember_pop(tree: SceneTree, at: Vector2, r: float) -> void:
	if not _burst_due(BURST_EMBER):
		return
	var p := at - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.DR_EMBER_POP, p, Vector2.ONE * (r + 16.0) * 2.0, 0.45)
	Fx.spawn(tree, Fx.L_FLASH, p, Vector2.ONE * r * 2.4, 0.25, Fx.LIGHT_DRAGON)
	Cam.kick_in(tree, 0.8)


# ---------------------------------------------------------------- Sopro do Dragão

## Na boca: o leque de chama de dragão abre no arco do golpe.
static func breath_mouth(tree: SceneTree, at: Vector2, size: float, arc: float, aim: float) -> void:
	Fx.spawn(tree, Fx.DR_BREATH, at, Vector2(size, size), 0.34, arc, aim)
	Fx.spawn(tree, Fx.L_FLASH, at, Vector2(size, size) * 0.8, 0.22, Fx.LIGHT_DRAGON)


## A baforada que chega ao fim acende numa brasa que fica (Sopro evoluído).
static func ember_born(tree: SceneTree, at: Vector2) -> void:
	_tick()
	if _hits >= HIT_PER_FRAME:
		return
	_hits += 1
	Fx.spawn(tree, Fx.DR_EMBER_BORN, at - Vector2(0, 10), Vector2(28, 28), 0.3)


# ---------------------------------------------------------------- Garra e Cauda

## Três riscos de garra no arco; `rake` = o rasgo do bote.
static func claw(tree: SceneTree, origin: Vector2, aim: float, r: float, half: float, rake: bool) -> void:
	var at := origin - Vector2(0, LIFT * 0.5)
	Fx.spawn(tree, Fx.DR_CLAW, at, Vector2.ONE * (r + 16.0) * 2.0, 0.3, half + (10.0 if rake else 0.0), aim)
	var tip := at + Vector2.from_angle(aim) * r * 0.8
	Fx.spawn(tree, Fx.L_FLASH, tip, Vector2(48, 48), 0.16, Fx.LIGHT_DRAGON_CYAN)
	Parts.burst(tree, Parts.SPARK, tip, 3, 120.0, aim, 1.4, GOLD if rake else CYAN, 2.0, 0.25, origin.y + 4.0)
	Cam.kick_in(tree, 1.0 if rake else 0.5)


## Bote: vultos do dragão do ponto de saída até o pouso; `dance` = recarga curta pela Dança (par P5).
static func pounce(tree: SceneTree, from: Vector2, to: Vector2, dance: bool) -> void:
	var a := from - Vector2(0, LIFT)
	var b := to - Vector2(0, LIFT)
	if a.distance_squared_to(b) > 16.0:
		Fx.spawn(tree, Fx.DR_POUNCE, (a + b) * 0.5, Vector2(a.distance_to(b) + 30.0, 44.0), 0.35, 1.0 if dance else 0.0, (b - a).angle())
	Fx.spawn(tree, Fx.L_FLASH, b, Vector2(56, 56), 0.2, Fx.LIGHT_DRAGON)
	Parts.burst(tree, Parts.DUST, to, 2, 60.0, (a - b).angle(), 1.6, VIOLET, 8.0, 0.4)
	if dance:
		Parts.burst(tree, Parts.SPARK, b, 4, 110.0, -PI * 0.5, TAU, GOLD, 2.0, 0.35, to.y + 4.0)


## Cauda: a varrida de escamas; `back` = a volta pela frente (evoluída).
static func tail(tree: SceneTree, origin: Vector2, aim: float, r: float, half: float, back: bool) -> void:
	Fx.spawn(tree, Fx.DR_TAIL, origin - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 16.0) * 2.0, 0.38, half + (10.0 if back else 0.0), aim)
	var far := origin + Vector2.from_angle(aim) * r * 0.8
	Parts.burst(tree, Parts.DUST, far, 3, 80.0, aim, 1.4, VIOLET, 9.0, 0.45)
	Cam.kick_in(tree, 0.8 if back else 1.4)


# ---------------------------------------------------------------- Enfado

## Um golpe da fúria: o corte em anel mais forte a cada golpe (`k` 0..1); `pair` = o par Cauda somou Feridos.
static func outrage_hit(tree: SceneTree, origin: Vector2, r: float, cut: float, k: float, pair: bool) -> void:
	Fx.spawn(tree, Fx.DR_RAGE, origin - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 20.0) * 2.0, 0.28, clampf(k, 0.0, 1.0) + (10.0 if pair else 0.0), cut)
	if k > 0.5:
		Fx.spawn(tree, Fx.L_FLASH, origin - Vector2(0, LIFT), Vector2.ONE * r * 2.2, 0.18, Fx.LIGHT_DRAGON)
	Cam.kick_in(tree, 0.3 + 1.2 * k)


## Par Cauda + Enfado: chevrons sobem, um por Ferido.
static func cresc(tree: SceneTree, origin: Vector2, n: int) -> void:
	Fx.spawn(tree, Fx.DR_CRESC, origin - Vector2(0, 40), Vector2(48, 48), 0.5, float(clampi(n, 1, 4)))


## Rugido no fim da fúria evoluída.
static func roar(tree: SceneTree, origin: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.DR_ROAR, origin - Vector2(0, LIFT), Vector2.ONE * (r + 24.0) * 2.0, 0.55)
	Fx.spawn(tree, Fx.DR_ROAR_RING, origin, _ground(r, 12.0), 0.5)
	Fx.spawn(tree, Fx.L_FLASH, origin - Vector2(0, LIFT), Vector2.ONE * r * 1.4, 0.22, Fx.LIGHT_DRAGON)
	Parts.burst(tree, Parts.DUST, origin, 4, 90.0, -PI * 0.5, TAU, VIOLET, 10.0, 0.5)
	Cam.kick_in(tree, 3.0)


## Par Alma + Enfado: a alma encurtou o cansaço.
static func soul(tree: SceneTree, origin: Vector2) -> void:
	Fx.spawn(tree, Fx.DR_SOUL, origin - Vector2(0, LIFT + 4.0), Vector2(64, 64), 0.6)


# ---------------------------------------------------------------- Meteoro

## O meteoro cai: clarão, cristais, cratera acesa; `rift` = caiu na linha da fenda (par P2).
static func meteor_land(tree: SceneTree, at: Vector2, r: float, rift: bool) -> void:
	Fx.spawn(tree, Fx.DR_IMPACT, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 20.0) * 2.0, 0.6, 1.0 if rift else 0.0)
	Fx.spawn(tree, Fx.DR_CRATER, at, _ground(r * 0.8, 8.0), 1.4, 1.0 if rift else 0.0)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.6, 0.25, Fx.LIGHT_DRAGON_CYAN)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(r * 2.4, r * 1.2), 0.5, Fx.LIGHT_DRAGON)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, 6), 6, 180.0, -PI * 0.5, 2.6, CYAN, 2.0, 0.45, at.y + 4.0)
	Cam.kick_in(tree, 4.5 if rift else 3.5)


## Um fragmento voa do impacto até o ferido (chega em `fly` s, como na lógica).
static func shard(tree: SceneTree, from: Vector2, to: Vector2, fly: float) -> void:
	Fx.spawn(tree, Fx.DR_SHARD, from - Vector2(0, LIFT), Vector2(26, 26), fly, 0.0, 0.0, to - Vector2(0, LIFT), 18.0)


## ...e chega: estala no alvo ou, evoluído, explode em `r`.
static func shard_hit(tree: SceneTree, at: Vector2, r: float) -> void:
	if r <= 0.0:
		hit(tree, at, HIT_SHARD)
		return
	if not _burst_due(BURST_FRAG):
		return
	var p := at - Vector2(0, LIFT * 0.5)
	Fx.spawn(tree, Fx.DR_FRAG, p, Vector2.ONE * (r + 12.0) * 2.0, 0.4)
	Fx.spawn(tree, Fx.L_FLASH, p, Vector2.ONE * r * 1.4, 0.18, Fx.LIGHT_DRAGON_CYAN)


## Par Dracoflechas + Meteoro: o fragmento deixa a presa da flecha (marca na presa).
static func dodge(tree: SceneTree, at: Vector2) -> void:
	Fx.spawn(tree, Fx.DR_DODGE, at - Vector2(0, 30), Vector2(28, 28), 0.4)


# ---------------------------------------------------------------- Fenda Espacial

## A fenda se abre do meio para as pontas.
static func rift_open(tree: SceneTree, at: Vector2, ang: float, length: float) -> void:
	Fx.spawn(tree, Fx.DR_RIFT, at - Vector2(0, 6), Vector2(length + 40.0, 48.0), 0.3, 1.0, ang)
	Fx.spawn(tree, Fx.L_STREAK, at - Vector2(0, 6), Vector2(length, 36.0), 0.3, Fx.LIGHT_DRAGON, ang)


## ...e fecha com o corte.
static func rift_close(tree: SceneTree, at: Vector2, ang: float, length: float) -> void:
	Fx.spawn(tree, Fx.DR_RIFT, at - Vector2(0, 6), Vector2(length + 40.0, 48.0), 0.45, 0.0, ang)
	Fx.spawn(tree, Fx.L_STREAK, at - Vector2(0, 6), Vector2(length, 44.0), 0.25, Fx.LIGHT_DRAGON_CYAN, ang)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, 6), 6, 160.0, ang + PI * 0.5, PI * 2.0, CYAN, 2.0, 0.35, at.y + 4.0)
	Cam.kick_in(tree, 2.0)


## Par Fenda + Meteoro: a linha da fenda acende em ouro e chama o meteoro.
static func rift_call(tree: SceneTree, at: Vector2, ang: float, length: float) -> void:
	Fx.spawn(tree, Fx.DR_RIFT, at - Vector2(0, 6), Vector2(length + 40.0, 48.0), 0.7, 2.0, ang)


# ---------------------------------------------------------------- tiros: Pulso, Escamas, Dracoflechas, baforada

## Acerto pequeno de um tiro de Dragão (até HIT_PER_FRAME por tique).
static func hit(tree: SceneTree, at: Vector2, variant: int) -> void:
	_tick()
	if _hits >= HIT_PER_FRAME:
		return
	_hits += 1
	Fx.spawn(tree, Fx.DR_HIT, at - Vector2(0, LIFT), Vector2(36, 36), 0.3 if variant != HIT_PUFF else 0.4, float(variant))


## Pulso que salta para o próximo ferido; `muda` = salto a mais pela Muda (par P4).
static func leap(tree: SceneTree, from: Vector2, to: Vector2, muda: bool) -> void:
	var a := from - Vector2(0, LIFT)
	var b := to - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.DR_LEAP, (a + b) * 0.5, Vector2(a.distance_to(b) + 20.0, 40.0), 0.35, 1.0 if muda else 0.0, (b - a).angle())
	Fx.spawn(tree, Fx.L_FLASH, a, Vector2(44, 44), 0.18, Fx.LIGHT_DRAGON_CYAN)


## Dracoflecha evoluída: estoura ao virar.
static func dart_burst(tree: SceneTree, at: Vector2, r: float) -> void:
	if not _burst_due(BURST_DART):
		return
	var p := at - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.DR_DART_POP, p, Vector2.ONE * (r + 14.0) * 2.0, 0.4)
	Fx.spawn(tree, Fx.L_FLASH, p, Vector2.ONE * r * 1.3, 0.18, Fx.LIGHT_DRAGON_CYAN)


## Rajada de Escamas: escamas soltas do corpo a cada Muda (`n` acúmulos agora).
static func shed(tree: SceneTree, at: Vector2, n: int) -> void:
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, LIFT), 2 + n, 90.0, -PI * 0.5, 2.6, SCALE_BLUE, 2.0, 0.45, at.y + 2.0)
	if n >= 3:
		Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2(56, 56), 0.22, Fx.LIGHT_DRAGON_CYAN)


# ---------------------------------------------------------------- Ferida e número de dano

## Marca da Ferida sobre o corpo do inimigo.
static func wound(tree: SceneTree, feet: Vector2) -> void:
	Fx.spawn(tree, Fx.DR_WOUND, feet - Vector2(0, WOUND_LIFT), WOUND_SIZE, WOUND_LIFE)


## O número deste acerto sai violeta? Só golpes de Dragão (pelo nome) em que a regra do tipo passa de ×NUM_AT com a vida
## perdida `lost` (Ferida já somada) — a mesma conta de Combat.dragon_mul, refeita só para a cor; `lost_k` = Balance.dragon_lost_k
## (passado por quem chama: o Balance é autoload e este script também carrega antes dele, nos checks).
static func violet_num(nome: String, lost: float, lost_k: float) -> bool:
	if not _woundk_ready:
		_woundk_ready = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
		if parsed is Dictionary:
			for id: String in parsed:
				var m: Variant = parsed[id]
				if m is Dictionary and str(m.get("type", "")) == "dragon" and str(m.get("kind", "")) != "buff":
					_woundk[str(m.get("name", id))] = float(m.get("woundK", 1.0))
	var k: Variant = _woundk.get(nome)
	if k == null:
		return false
	return 1.0 + lost_k * float(k) * lost > NUM_AT
