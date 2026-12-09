extends RefCounted

## Visual dos golpes de Fada (plano docs/plans/2026-12-07-golpes-fada.md, T6). Só desenho: cada função lança efeitos curtos no
## FireFx (camadas de shaders/fx_fairy_type.gdshader e luzes LIGHT_FAIRY*) e partículas no Parts, a partir de posições que o golpe
## já calculou; nenhuma mexe em estado de jogo nem sorteia com a RNG da simulação. Identidade: encanto em rosa, prata e lavanda,
## com brilhos de quatro pontas, corações e purpurina; desenho liso e luz somada (não as células de 2 px do web). Sem laranja de
## fogo. As peças que duram (lua caindo e o alvo, fechadura armada, Névoa Encantada) são desenhadas a cada tique nas camadas vivas
## do AreaSystem, com o mesmo shader; os tiros (pétala, beijo, coração do Encanto, lasca da lua, nuvem rolando) são looks 60–64 do
## shot_blob.gdshader.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const LIFT := 12.0 ## o desenho fica um pouco acima do chão, como os tiros (AreaSystem.LIFT)
const FLAT := 0.8 ## achatamento do chão nos anéis
const PAD := 1.2 ## fx_fairy_type.gdshader FY_PAD: quad de chão = 2 × raio × PAD
const PINK := Color(1.0, 0.62, 0.82)
const ROSE := Color(1.0, 0.36, 0.66)
const BLUSH := Color(1.0, 0.87, 0.94)
const SILVER := Color(0.86, 0.89, 0.97)
const LAVENDER := Color(0.74, 0.62, 1.0)
const MINT := Color(0.55, 1.0, 0.78)
const DUST := Color(0.9, 0.82, 0.88)
## Fraqueza (modo 50): quad 40 × 40 com o centro 12 px acima dos pés (anel no pé, purpurina que cai); vive um pouco mais que a
## batida lenta dos indicadores (36 quadros) para não piscar.
const WEAK_SIZE := Vector2(40, 40)
const WEAK_LIFT := 12.0
const WEAK_LIFE := 0.62
## Selo do Encanto: acima da cabeça.
const SEAL_LIFT := 40.0
## Tetos por tique de física (acertos, atordoados e corações do eco podem vir às dezenas no mesmo quadro).
const HIT_PER_FRAME := 8
const POP_PER_FRAME := 4
enum { HIT_PETAL, HIT_KISS, HIT_HEART, HIT_MOON, HIT_CLOUD, HIT_DAZZLED, HIT_MAX }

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


# ---------------------------------------------------------------- Vento de Fada

## A nova de pétalas sai do Pokémon num redemoinho; `twin` (evoluída) abre como uma flor de duas camadas.
static func wind(tree: SceneTree, at: Vector2, twin: bool) -> void:
	var p := at - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.FY_BLOOM, p, Vector2.ONE * (110.0 if twin else 90.0), 0.45, 1.0 if twin else 0.0)
	Fx.spawn(tree, Fx.L_FLASH, p, Vector2.ONE * (70.0 if twin else 50.0), 0.22, Fx.LIGHT_FAIRY)


## P1 Vento + Brilho: as pétalas no raio do clarão acendem.
static func glint(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.FY_GLINT, at - Vector2(0, LIFT * 0.5), _ground(r), 0.45)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 2.0, 0.25, Fx.LIGHT_FAIRY)


# ---------------------------------------------------------------- Brilho Deslumbrante

## Um pulso da aura: anel de cintilância prateada; `flash` = o 4.º pulso (clarão de estrela), `dazzle` = evoluído.
static func gleam(tree: SceneTree, at: Vector2, r: float, flash: bool, dazzle: bool) -> void:
	var p := at - Vector2(0, LIFT * 0.5)
	if not flash:
		Fx.spawn(tree, Fx.FY_GLEAM, p, _ground(r), 0.42, 0.0)
		return
	Fx.spawn(tree, Fx.FY_GLEAM, p, _ground(r * 1.1), 0.6, 2.0 if dazzle else 1.0)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.4, 0.25, Fx.LIGHT_FAIRY_SILVER)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(r * 2.0, r * 1.0), 0.4, Fx.LIGHT_FAIRY)
	Parts.burst(tree, Parts.EMBER, at - Vector2(0, LIFT), 8, r * 1.6, -PI * 0.5, TAU, BLUSH, 2.0, 0.55)
	Cam.kick_in(tree, 1.6 if dazzle else 1.0)


## Clarão evoluído: estrelinhas prateadas giram sobre quem ficou atordoado (até HIT_PER_FRAME por tique).
static func dazzled(tree: SceneTree, feet: Vector2) -> void:
	hit(tree, feet - Vector2(0, 26.0), HIT_DAZZLED, 0.5)


# ---------------------------------------------------------------- Beijo Drenante

## O beijo acerta e deixa a marca do beijo.
static func kiss_mark(tree: SceneTree, at: Vector2) -> void:
	hit(tree, at, HIT_KISS)


## O beijo volta e cura: flor de luz verde-rosada com corações; `k` 0..1 = tamanho da cura; `moon` = par com o Luar (P2).
static func heal(tree: SceneTree, at: Vector2, k: float, moon: bool) -> void:
	var p := at - Vector2(0, LIFT + 2.0)
	var side := 72.0 + 24.0 * k + (16.0 if moon else 0.0)
	Fx.spawn(tree, Fx.FY_HEAL, p - Vector2(0, 6), Vector2.ONE * side, 0.65, clampf(k, 0.0, 1.0) + (10.0 if moon else 0.0))
	Fx.spawn(tree, Fx.L_FLASH, p, Vector2.ONE * (56.0 + 30.0 * k), 0.3, Fx.LIGHT_LIFE)
	if moon:
		Fx.spawn(tree, Fx.L_FLASH, p - Vector2(0, 18), Vector2(48, 48), 0.35, Fx.LIGHT_FAIRY_SILVER)


## Beijo evoluído com a vida cheia: sai de novo do Pokémon contra outro inimigo.
static func relaunch(tree: SceneTree, from: Vector2, to: Vector2) -> void:
	var p := from - Vector2(0, LIFT)
	Fx.spawn(tree, Fx.FY_RELAUNCH, p, Vector2(72, 72), 0.32, 0.0, (to - from).angle())
	Fx.spawn(tree, Fx.L_FLASH, p, Vector2(52, 52), 0.2, Fx.LIGHT_FAIRY)


# ---------------------------------------------------------------- Brincadeira Brutal

## Um golpe da briga: nuvem de poeira com estrelinhas e o soco saindo para o lado sorteado; `swell` = anéis da Voz (P3).
static func brawl(tree: SceneTree, origin: Vector2, aim: float, r: float, step: int, swell: int) -> void:
	var at := origin - Vector2(0, LIFT * 0.5)
	Fx.spawn(tree, Fx.FY_BRAWL, at, Vector2.ONE * (r + 16.0) * 2.0, 0.32, float(step % 10) + (10.0 if swell > 0 else 0.0), aim)
	var tip := at + Vector2.from_angle(aim) * r * 0.9
	Fx.spawn(tree, Fx.L_FLASH, tip, Vector2(40, 40), 0.14, Fx.LIGHT_FAIRY)
	Parts.burst(tree, Parts.DUST, origin + Vector2.from_angle(aim) * r * 0.5, 2, 60.0, aim, 1.6, DUST, 8.0, 0.4)
	Cam.kick_in(tree, 0.4 + 0.2 * float(mini(swell, 3)))


## Brincadeira evoluída: a nuvem sai rolando (o corpo é o look 64 do tiro).
static func roll_start(tree: SceneTree, at: Vector2, aim: float) -> void:
	Parts.burst(tree, Parts.DUST, at, 4, 90.0, aim + PI, 1.4, DUST, 10.0, 0.5)
	Cam.kick_in(tree, 0.8)


# ---------------------------------------------------------------- Voz Desarmante

## Um anel do eco (`idx` de `n`); `evo` = Voz evoluída (corações no anel em vez de notas).
static func echo_ring(tree: SceneTree, at: Vector2, r: float, idx: int, n: int, evo: bool) -> void:
	Fx.spawn(tree, Fx.FY_ECHO, at - Vector2(0, LIFT * 0.4), _ground(r), 0.38, float(idx) / float(maxi(n, 1)) + (10.0 if evo else 0.0))
	if idx == 0:
		Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.4, 0.2, Fx.LIGHT_FAIRY_SILVER)
	Cam.kick_in(tree, 0.5)


## Voz evoluída: quem levou os 3 anéis fica com a Fraqueza no teto (coração que estoura; teto por tique).
static func charm_max(tree: SceneTree, feet: Vector2) -> void:
	hit(tree, feet, HIT_MAX)


# ---------------------------------------------------------------- Explosão Lunar

## A lua pousa: clarão de luar, anel no chão e a purpurina rosa da Fraqueza; `lock` = caiu numa fechadura (P4).
static func moon_land(tree: SceneTree, at: Vector2, r: float, lock: bool) -> void:
	Fx.spawn(tree, Fx.FY_MOON, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 20.0) * 2.0, 0.65, 1.0 if lock else 0.0)
	Fx.spawn(tree, Fx.FY_CRATER, at, _ground(r * 0.9), 1.3, 1.0 if lock else 0.0)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.2, 0.25, Fx.LIGHT_FAIRY_SILVER)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(r * 2.6, r * 1.3), 0.55, Fx.LIGHT_FAIRY)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, 8), 6, 170.0, -PI * 0.5, 2.6, SILVER, 2.0, 0.45, at.y + 4.0)
	Cam.kick_in(tree, 3.0 if lock else 2.4)


# ---------------------------------------------------------------- Fechadura de Fada

## A fechadura salta: as fadas do anel se fecham, o cadeado acende e o anel prende por `secs` s; `pull` = evoluída (puxa antes,
## num raio `pull_r`); sem `trig` (acabou o tempo) só se desfaz.
static func lock_pop(tree: SceneTree, at: Vector2, r: float, trig: bool, pull: bool, pull_r: float, secs: float) -> void:
	if not trig:
		Fx.spawn(tree, Fx.FY_LOCK_SNAP, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 16.0) * 2.0, 0.4, 2.0)
		return
	Fx.spawn(tree, Fx.FY_LOCK_SNAP, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 16.0) * 2.0, 0.6, 0.0)
	Fx.spawn(tree, Fx.FY_LOCK_HOLD, at, _ground(r), maxf(secs, 0.3))
	if pull:
		Fx.spawn(tree, Fx.FY_LOCK_PULL, at, _ground(pull_r), 0.32)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r * 1.6, 0.25, Fx.LIGHT_FAIRY)
	Parts.burst(tree, Parts.EMBER, at - Vector2(0, 6), 5, 60.0, -PI * 0.5, TAU, PINK, 2.0, 0.6)
	Cam.kick_in(tree, 1.2)


## P4/P5: uma fechadura disparada por fora (a lua que cai nela, `moon`, ou a investida e o inimigo lançado).
static func lock_cross(tree: SceneTree, at: Vector2, moon: bool) -> void:
	if not _pop_due():
		return
	Fx.spawn(tree, Fx.FY_LOCK_CROSS, at - Vector2(0, LIFT), Vector2(64, 64), 0.4, 1.0 if moon else 0.0)


# ---------------------------------------------------------------- Quebra Espiritual

## A investida: rastro espiritual lavanda com vultos, de `from` a `to`.
static func spirit_dash(tree: SceneTree, from: Vector2, to: Vector2) -> void:
	var a := from - Vector2(0, LIFT)
	var b := to - Vector2(0, LIFT)
	if a.distance_squared_to(b) > 16.0:
		Fx.spawn(tree, Fx.FY_SPIRIT, (a + b) * 0.5, Vector2(a.distance_to(b) + 40.0, 48.0), 0.36, 0.0, (b - a).angle())
	Fx.spawn(tree, Fx.L_FLASH, b, Vector2(56, 56), 0.2, Fx.LIGHT_FAIRY_SILVER)
	Parts.burst(tree, Parts.EMBER, b, 3, 70.0, (a - b).angle(), 1.6, LAVENDER, 2.0, 0.4)


## O soco no último cruzado e o voo dele de `a` a `b` (sem voo: `a` == `b`).
static func bowl(tree: SceneTree, a: Vector2, b: Vector2) -> void:
	var pa := a - Vector2(0, LIFT)
	var pb := b - Vector2(0, LIFT)
	var len_ := pa.distance_to(pb)
	var ang := (pb - pa).angle() if len_ > 1.0 else 0.0
	Fx.spawn(tree, Fx.FY_BOWL, (pa + pb) * 0.5, Vector2(len_ + 30.0, 40.0), 0.42, 0.0, ang)
	Fx.spawn(tree, Fx.L_FLASH, pa, Vector2(60, 60), 0.18, Fx.LIGHT_FAIRY)
	if len_ > 1.0:
		Parts.burst(tree, Parts.DUST, b, 2, 50.0, ang + PI, 1.4, DUST, 9.0, 0.45)
	Cam.kick_in(tree, 1.6)


## Quebra evoluída: o salto de volta ao ponto de partida.
static func spirit_back(tree: SceneTree, from: Vector2, to: Vector2) -> void:
	var a := from - Vector2(0, LIFT)
	var b := to - Vector2(0, LIFT)
	if a.distance_squared_to(b) > 16.0:
		Fx.spawn(tree, Fx.FY_SPIRIT, (a + b) * 0.5, Vector2(a.distance_to(b) + 40.0, 40.0), 0.3, 1.0, (b - a).angle())


# ---------------------------------------------------------------- Encanto

## O coração acerta: estouro de coração e o selo do encanto sobre o alvo enquanto dura o atordoamento; `geo` = par com o
## Geocontrol (P6: selo maior, com brilho dourado).
static func charm_seal(tree: SceneTree, feet: Vector2, secs: float, geo: bool) -> void:
	hit(tree, feet, HIT_HEART)
	Fx.spawn(tree, Fx.FY_SEAL, feet - Vector2(0, SEAL_LIFT), Vector2.ONE * (56.0 if geo else 44.0), maxf(secs, 0.3), 1.0 if geo else 0.0)


## Encanto Duplo: o coração rebate de um forte a outro (instantâneo na lógica; o desenho voa 0,22 s).
static func charm_hop(tree: SceneTree, from: Vector2, to: Vector2) -> void:
	if not _pop_due():
		return
	Fx.spawn(tree, Fx.FY_CHARM_HOP, from - Vector2(0, LIFT), Vector2(28, 28), 0.22, 0.0, 0.0, to - Vector2(0, LIFT), 22.0)


# ---------------------------------------------------------------- Névoa Encantada

## P7 Névoa + Brilho: o clarão acende a Fraqueza em quem está na névoa (onda rosa pela névoa).
static func mist_glow(tree: SceneTree, at: Vector2, r: float) -> void:
	if not _pop_due():
		return
	Fx.spawn(tree, Fx.FY_MIST_GLOW, at, _ground(r), 0.5)


## Névoa Densa: ao se dissipar, a névoa estoura.
static func mist_burst(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.FY_MIST_BURST, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 40.0) * 2.0, 0.55)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, LIFT), Vector2.ONE * r, 0.24, Fx.LIGHT_FAIRY)
	Cam.kick_in(tree, 1.4)


# ---------------------------------------------------------------- acertos e Fraqueza

## Acerto pequeno de Fada (até HIT_PER_FRAME por tique). `at` = pés (o desenho sobe LIFT).
static func hit(tree: SceneTree, at: Vector2, variant: int, life: float = 0.3) -> void:
	_tick()
	if _hits >= HIT_PER_FRAME:
		return
	_hits += 1
	Fx.spawn(tree, Fx.FY_HIT, at - Vector2(0, LIFT), Vector2(40, 40), life, float(variant))


## Marca da Fraqueza: anel rosa-prata no pé, com 1 a 6 pontos acesos, e purpurina que escorre do corpo.
static func weak(tree: SceneTree, feet: Vector2, stacks: int) -> void:
	Fx.spawn(tree, Fx.FY_WEAK, feet - Vector2(0, WEAK_LIFT), WEAK_SIZE, WEAK_LIFE, float(clampi(stacks, 1, 6)))
