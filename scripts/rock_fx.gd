extends RefCounted

## Visual dos golpes de Pedra (plano docs/plans/2026-12-06-golpes-pedra.md, T5). Só desenho: cada função lança efeitos curtos
## no FireFx (camadas de shaders/fx_rock_type.gdshader) e partículas no Parts, a partir de posições que o golpe já calculou;
## nenhuma mexe em estado de jogo nem sorteia com a RNG da simulação. Identidade: golpes pesados que racham — rocha facetada
## cinza-areia, lascas pontudas, poeira de pedra em torrões, estilhaços que caem com gravidade; rubi na Gema do Poder e
## branco-lilás nos diamantes. As peças que duram (pedras furtivas, rochas em órbita, rocha caindo, carga da Detonação) são
## desenhadas a cada tique nas camadas vivas do AreaSystem, com o mesmo shader.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const LIFT := 12.0 ## o desenho fica um pouco acima do chão, como os tiros (AreaSystem.LIFT)
const FLAT := 0.8 ## achatamento do chão nos anéis e crateras
const DUST := Color(0.83, 0.78, 0.66) ## rk_col 13
const STONE := Color(0.57, 0.5, 0.4) ## rk_col 3
const STONE_DARK := Color(0.42, 0.36, 0.28) ## rk_col 2
const RUBY := Color(0.93, 0.42, 0.58) ## rk_col 23
## Pilar da Cabeçada (modo 1): quad 40 × 76 com o chão 10 px acima da base.
const PILLAR_SIZE := Vector2(40, 76)
const PILLAR_FLOOR := 10.0
## Lâminas do Gume de Pedra (modo 4): quad 56 × 84 com o chão 10 px acima da base.
const EDGE_SIZE := Vector2(56, 84)
const EDGE_FLOOR := 10.0
## Estouro das Astilhas (modo 40): quad de 2 × (55 + 12) px, centro 10 px acima dos pés; no máximo SHATTER_PER_FRAME por tique
## de física (a cadeia pode estourar dezenas no mesmo quadro numa horda cheia).
const SHATTER_PX := 134.0
const SHATTER_LIFT := 10.0
const SHATTER_PER_FRAME := 6
## Indicador do Fragmentado e das pedras cravadas (modo 50): quad 40 × 52, centro 30 px acima dos pés; vive um pouco mais
## que a batida lenta dos indicadores (36 quadros) para não piscar.
const SHAT_SIZE := Vector2(40, 52)
const SHAT_LIFT := 30.0
const SHAT_LIFE := 0.62
enum { CHIP_ROCK, CHIP_GEM, CHIP_DIAMOND, CHIP_PEBBLE }

static var _shat_frame := -1
static var _shat_n := 0


static func _ground(r: float, pad: float) -> Vector2:
	return Vector2(r + pad, (r + pad) * FLAT) * 2.0


## Lasca pequena no acerto (pedrinha da Rajada, lasca da Pedra Afiada, gema, diamante).
static func chip(tree: SceneTree, at: Vector2, kind: int) -> void:
	Fx.spawn(tree, Fx.RK_CHIP, at - Vector2(0, LIFT), Vector2(30, 30), 0.32, float(kind))


## Pedra que acerta ou bate no muro (Arremesso de Pedra, matacão do Rolamento): estalo, poeira e lascas que voam e quicam.
static func impact(tree: SceneTree, at: Vector2, r: float, force: float) -> void:
	var s := r * 1.6 + 6.0
	Fx.spawn(tree, Fx.RK_BURST, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (s + 16.0) * 2.0, 0.5, clampf(force, 0.0, 1.0))
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, LIFT), 2, 120.0, -PI * 0.5, 2.2, STONE, 2.0, 0.45, at.y + 4.0)
	Cam.kick_in(tree, 0.3 + force * 0.8)


## Deslize de Pedras: a rocha que caiu racha o chão, espalha lascas e levanta um anel de poeira.
static func slide_land(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.RK_CRATER, at, _ground(r * 0.7, 8.0), 1.0, 0.0)
	Fx.spawn(tree, Fx.RK_BURST, at - Vector2(0, 4), Vector2.ONE * (r * 0.75 + 16.0) * 2.0, 0.55, 0.7)
	Fx.spawn(tree, Fx.RK_RING, at, _ground(r, 12.0), 0.5)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 6), 4, 160.0, -PI * 0.5, 2.2, STONE, 3.0, 0.55, at.y + 4.0)
	Parts.burst(tree, Parts.DUST, at, 2, 50.0, -PI * 0.5, 2.6, DUST, 11.0, 0.55)
	Cam.kick_in(tree, 1.8)


## Armadilha de Pedras: o entulho fica no chão a vida toda do terreno (`r` = raio do terreno).
static func rubble(tree: SceneTree, at: Vector2, r: float, secs: float) -> void:
	var w := (r + 6.0) * 2.0
	Fx.spawn(tree, Fx.RK_RUBBLE, at - Vector2(0, 12), Vector2(w, w * FLAT + 24.0), secs)


## ...e a rachadura no fim: cratera funda, estouro de lascas e anel de poeira.
static func crack(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.RK_CRATER, at, _ground(r, 8.0), 1.2, 1.0)
	Fx.spawn(tree, Fx.RK_BURST, at - Vector2(0, 4), Vector2.ONE * (r * 0.8 + 16.0) * 2.0, 0.55, 1.0)
	Fx.spawn(tree, Fx.RK_RING, at, _ground(r, 12.0), 0.5)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 6), 6, 180.0, -PI * 0.5, 2.4, STONE_DARK, 3.0, 0.6, at.y + 4.0)
	Cam.kick_in(tree, 2.2)


## Tumba de Rochas: as lajes rompem o chão em volta do alvo e ficam enquanto dura o atordoamento.
static func tomb(tree: SceneTree, at: Vector2, r: float, secs: float) -> void:
	var w := (r + 14.0) * 2.0
	Fx.spawn(tree, Fx.RK_TOMB, at - Vector2(0, 20), Vector2(w, w * FLAT + 40.0), maxf(0.6, secs))


## Cabeçada: um pilar que sobe e fica até a jaula estourar.
static func cage_pillar(tree: SceneTree, at: Vector2, secs: float) -> void:
	Fx.spawn(tree, Fx.RK_PILLAR, at - Vector2(0, PILLAR_SIZE.y * 0.5 - PILLAR_FLOOR), PILLAR_SIZE, secs + 0.04)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 4), 3, 120.0, -PI * 0.5, 2.0, STONE, 2.0, 0.45, at.y + 3.0)


## ...e o pilar que estoura para fora do centro da jaula.
static func cage_pop(tree: SceneTree, at: Vector2, center: Vector2, blast: float) -> void:
	var out := (at - center).angle()
	Fx.spawn(tree, Fx.RK_PILLAR_POP, at - Vector2(0, 10), Vector2.ONE * (blast + 16.0) * 2.0, 0.6, out)
	Fx.spawn(tree, Fx.RK_RING, at, _ground(blast, 12.0), 0.45)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 12), 4, 170.0, out, 1.2, STONE, 3.0, 0.55, at.y + 4.0)
	Cam.kick_in(tree, 1.6)


## Gume de Pedra: as lâminas brotam onde a onda bate; a fenda corre do passo anterior até aqui. `variant`: 0 comum, 1 último
## gume da evoluída (atordoa), 2 linha lateral.
static func edge(tree: SceneTree, spot: Vector2, aim: float, step: float, variant: int) -> void:
	var k := 0.8 if variant == 2 else 1.0
	Fx.spawn(tree, Fx.RK_EDGE, spot - Vector2(0, EDGE_SIZE.y * 0.5 - EDGE_FLOOR), EDGE_SIZE * k, 0.75, float(variant))
	var dir := Vector2.from_angle(aim)
	Fx.spawn(tree, Fx.RK_FISSURE, spot - dir * step * 0.5, Vector2(step + 16.0, 20.0), 0.9, 0.2, aim)
	Parts.burst(tree, Parts.DEBRIS, spot - Vector2(0, 8), 2, 130.0, -PI * 0.5, 2.0, STONE, 2.0, 0.5, spot.y + 4.0)
	Cam.kick_in(tree, 1.8 if variant == 1 else (0.3 if variant == 2 else 0.7))


## Detonação Rochosa: o matacão cai no ponto e estoura (o segundo estouro da evoluída, `redo`, só rompe o chão em lascas).
static func wreck_boom(tree: SceneTree, spot: Vector2, r: float, redo: bool) -> void:
	Fx.spawn(tree, Fx.RK_WRECK, spot - Vector2(0, 6), Vector2.ONE * (r + 20.0) * 2.0, 0.55 if redo else 0.8, 1.0 if redo else 0.0)
	var land := 0.0 if redo else 0.11
	Fx.spawn(tree, Fx.RK_CRATER, spot, _ground(r * 0.8, 8.0), 1.4, 2.0 if not redo else 1.0, 0.0, null, 0.0, land)
	Fx.spawn(tree, Fx.RK_RING, spot, _ground(r, 12.0), 0.6, 0.0, 0.0, null, 0.0, land)
	Parts.burst(tree, Parts.DUST, spot, 3 if redo else 6, 70.0, -PI * 0.5, 2.8, DUST, 14.0, 0.7)
	Cam.kick_in(tree, 2.5 if redo else 5.0)


## Gema do Poder evoluída: o anel de cristal no último acerto.
static func gem_ring(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.RK_GEM_RING, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 12.0) * 2.0, 0.55)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, LIFT), 6, 150.0, -PI * 0.5, TAU, RUBY, 2.0, 0.35, at.y + 4.0)
	Cam.kick_in(tree, 1.5)


## Par P4: a gema toca uma rocha em órbita e ganha um ricochete.
static func gem_touch(tree: SceneTree, at: Vector2) -> void:
	Fx.spawn(tree, Fx.RK_TOUCH, at - Vector2(0, LIFT), Vector2(34, 34), 0.3)


## Pedra furtiva que estoura (`trig`: alguém pisou; senão acabou o tempo).
static func stone_pop(tree: SceneTree, at: Vector2, r: float, trig: bool) -> void:
	Fx.spawn(tree, Fx.RK_CRUMBLE, at - Vector2(0, 6), Vector2.ONE * (r + 10.0) * 2.0, 0.5, 1.0 if trig else 0.0)
	if trig:
		Cam.kick_in(tree, 0.8)


## Campo Rochoso: a pedra pisada racha em duas.
static func field_split(tree: SceneTree, at: Vector2) -> void:
	Fx.spawn(tree, Fx.RK_SPLIT, at - Vector2(0, 14), Vector2(48, 48), 0.45)


## Par P1: o meteoro do Deslize cai numa pedra furtiva e a detona.
static func detonate(tree: SceneTree, at: Vector2) -> void:
	Fx.spawn(tree, Fx.RK_DETONATE, at - Vector2(0, 12), Vector2(64, 64), 0.45)


## Par P2: o matacão engole a pedra furtiva (ela corre até ele e some).
static func eat(tree: SceneTree, stone: Vector2, boulder: Vector2) -> void:
	var from := stone - Vector2(0, 14)
	var to := boulder - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.RK_EAT, from, Vector2(24, 24), 0.18, 0.0, (to - from).angle(), to)
	Parts.burst(tree, Parts.DUST, stone, 1, 40.0, -PI * 0.5, 2.0, DUST, 9.0, 0.4)


## Rajada Dupla: as quatro pedrinhas cravadas estouram (`r` = raio do estouro).
static func stick_pop(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.RK_STICK_POP, at - Vector2(0, 2), Vector2.ONE * (r + 12.0) * 2.0, 0.5)
	Cam.kick_in(tree, 1.2)


## Par P3: a Detonação arranca `n` pedrinhas cravadas do alvo.
static func rip(tree: SceneTree, at: Vector2, n: int) -> void:
	Fx.spawn(tree, Fx.RK_RIP, at - Vector2(0, 20), Vector2(56, 56), 0.5, float(n))


## Avalanche: o matacão estoura no fim da corrida.
static func roll_burst(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.RK_ROLL_BOOM, at - Vector2(0, 6), Vector2.ONE * (r + 16.0) * 2.0, 0.65)
	Fx.spawn(tree, Fx.RK_CRATER, at, _ground(r * 0.55, 8.0), 1.0, 0.0)
	Parts.burst(tree, Parts.DUST, at, 4, 60.0, -PI * 0.5, 2.8, DUST, 13.0, 0.6)
	Cam.kick_in(tree, 3.0)


## Estouro das Astilhas: o alvo racha e os estilhaços voam até o raio (`depth` = nível da cadeia). Com a Tempestade de Areia
## do jogador ativa (par P5), grãos dourados giram junto. No máximo SHATTER_PER_FRAME por tique de física.
static func shatter(tree: SceneTree, at: Vector2, depth: int) -> void:
	var frame := Engine.get_physics_frames()
	if frame != _shat_frame:
		_shat_frame = frame
		_shat_n = 0
	if _shat_n >= SHATTER_PER_FRAME or tree == null:
		return
	_shat_n += 1
	var sand := 0.0
	var combat := tree.root.get_node_or_null(^"Combat")
	if combat:
		var buffs: Object = combat.get("_buffs")
		if buffs and int(buffs.call("stacks_of", &"sandstorm")) > 0:
			sand = 10.0
	Fx.spawn(tree, Fx.RK_SHATTER, at - Vector2(0, SHATTER_LIFT), Vector2.ONE * SHATTER_PX, 0.4 if depth > 0 else 0.5,
		float(mini(depth, 1)) + sand)


## Indicador do Fragmentado (`shat` acúmulos) e das pedras cravadas (`stuck`) sobre o inimigo.
static func status(tree: SceneTree, at: Vector2, shat: int, stuck: int, life: float) -> void:
	Fx.spawn(tree, Fx.RK_SHAT, at - Vector2(0, SHAT_LIFT), SHAT_SIZE, life, float(mini(shat, 6) + 10 * mini(stuck, 4)))
