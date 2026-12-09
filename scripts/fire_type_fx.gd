extends RefCounted

## Visual dos golpes de Fogo que o AreaSystem lança (plano 2026-12-09-fogo-no-sistema-comum; desenho de
## docs/plans/2026-11-29-vfx-fogo-golpes.md e das evoluções, antes no fire_cast.gd). Só desenho: cada função lança efeitos
## curtos no FireFx e partículas no Parts, a partir de posições que o golpe já calculou; nenhuma mexe em estado de jogo nem
## sorteia com a RNG da simulação. O que dura (jato, giro, fantasma, carga, roda nos pés e Nitro) são vistas próprias
## (flame_cone.gd, fire_spin.gd, fire_wisp.gd, overheat_fx.gd, fire_body.gd).

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const EMBER_HOT := Color(1.0, 0.55, 0.15)
const DUST := Color(0.77, 0.73, 0.66)
const DEBRIS := Color(0.35, 0.27, 0.22)
const HAZE_FADE := 0.12 ## s de sobreposição entre os trechos do ar em chamas (um trecho por tique)
const TORCH_ARC := 46.0 ## px que a tocha sobe no meio do voo (o sprite da horda vai junto, por `lift`)
const TORCH_BODY := 14.0 ## meio corpo do inimigo: o cometa envolve o sprite, não os pés
const LOOP_FLAMES := 24 ## colunas de chamas por laço fechado, no máximo


## Onda de Calor: anel que abre do jogador e luz no chão.
static func ring(tree: SceneTree, at: Vector2, radius: float) -> void:
	Fx.spawn(tree, Fx.WAVE, at + Vector2(0, -6), Vector2.ONE * radius * 2.2, 0.5)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(radius * 2.4, radius * 1.1), 0.55, Fx.LIGHT_HYPER)


## Roda de Fogo: poça de chamas no chão com luz, por `dur` s.
static func patch(tree: SceneTree, at: Vector2, radius: float, dur: float) -> void:
	var side := radius * 2.6
	Fx.spawn(tree, Fx.PATCH, at, Vector2(side, side), dur)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(side, side * 0.5) * 1.3, dur, Fx.LIGHT_HYPER)


## Ataque de Chamas: cópias fantasmas no caminho, poeira na largada, rastro de chamas, clarão e explosão pequena na chegada.
static func dash(tree: SceneTree, who: Node2D, start: Vector2, dest: Vector2, aim: float, width: float) -> void:
	if who.has_method("afterimage"):
		who.call("afterimage", start, dest, 3)
	Parts.burst(tree, Parts.DUST, start, 3, 50.0, aim + PI, 1.4, DUST, 10.0, 0.5)
	Cam.kick_in(tree, 2.0)
	var dir := Vector2.from_angle(aim)
	var reach := start.distance_to(dest)
	var lift := Vector2(0, -12)
	var span := reach + 30.0
	Fx.spawn(tree, Fx.STREAK, start + dir * (reach * 0.5 - 6.0) + lift, Vector2(span, width * 1.7), 0.38, span / (width * 1.7), aim)
	Fx.spawn(tree, Fx.FLARE, start + lift, Vector2.ONE * 48.0, 0.3)
	Fx.spawn(tree, Fx.BLAST, dest + lift, Vector2.ONE * 72.0, 0.4, 0.4)


## Soco de Fogo: arco, clarão e faíscas no punho, luz; o corpo vai no soco (pose 1 = LUNGE do charmander.gd).
static func punch(tree: SceneTree, who: Node2D, aim: float, radius: float) -> void:
	var at := who.global_position + Vector2(0, -14)
	var dir := Vector2.from_angle(aim)
	Fx.spawn(tree, Fx.SLASH, at, Vector2.ONE * (radius + 18.0) * 2.0, 0.24, 0.7, aim)
	Fx.spawn(tree, Fx.FLARE, at + dir * radius * 0.75, Vector2.ONE * 52.0, 0.28)
	if who.has_method("pose"):
		who.call("pose", 1, dir * 10.0, 0.22)
	var fist := at + dir * radius * 0.75
	Parts.burst(tree, Parts.SPARK, fist, 8, 160.0, aim, 1.6, EMBER_HOT, 2.0, 0.35, who.global_position.y)
	Fx.spawn(tree, Fx.L_FLASH, fist, Vector2(70, 70), 0.2, Fx.LIGHT_HYPER)


## Tique da tocha no inimigo em chamas.
static func torch(tree: SceneTree, at: Vector2) -> void:
	Fx.spawn(tree, Fx.FLARE, at + Vector2(0, -14), Vector2.ONE * 40.0, 0.4)


## Tocha lançada (Soco evoluído): o inimigo vira um cometa em arco com a sombra no chão.
static func throw_start(tree: SceneTree, from: Vector2, to: Vector2, flight: float) -> void:
	var body := Vector2(0, TORCH_BODY)
	Fx.spawn(tree, Fx.E_COMET, from - body, Vector2(84, 52), flight, 0.0, 0.0, to - body, TORCH_ARC)
	Fx.spawn(tree, Fx.E_SHADOW, from, Vector2(34, 14), flight, 0.0, 0.0, to)
	Parts.burst(tree, Parts.DUST, from, 2, 40.0, -PI * 0.5, 2.0, DUST, 9.0, 0.45)


## Brasa que a tocha solta no ar (a cada 3 quadros).
static func throw_trail(tree: SceneTree, at: Vector2, up: float) -> void:
	Parts.burst(tree, Parts.EMBER, at - Vector2(0, TORCH_BODY + up), 1, 30.0, 0.0, TAU, EMBER_HOT, 2.0, 0.4)


## Queda da tocha: explosão, coluna de chamas, chão queimado, detritos, luz e um tranco.
static func torch_land(tree: SceneTree, at: Vector2, r: float) -> void:
	Fx.spawn(tree, Fx.BLAST, at, Vector2.ONE * r * 2.4, 0.4, 0.6)
	Fx.spawn(tree, Fx.E_PILLAR, at - Vector2(0, 30), Vector2(46, 72), 0.6)
	Fx.spawn(tree, Fx.SCORCH, at, Vector2.ONE * r * 2.0, 3.0)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(r * 3.0, r * 1.5), 0.5, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 4), 5, 160.0, -PI * 0.5, 2.0, DEBRIS, 3.0, 0.6, at.y + 4.0)
	Parts.burst(tree, Parts.EMBER, at - Vector2(0, 10), 4, 80.0, -PI * 0.5, 2.0, EMBER_HOT, 2.0, 0.7)
	Cam.kick_in(tree, 1.5)


## Erupção: aviso no chão e a rocha em arco de quem lança até o alvo; a rocha sai `gap` s depois e voa `fall` s.
static func rock_throw(tree: SceneTree, from: Vector2, at: Vector2, r: float, fall: float, gap: float) -> void:
	Fx.spawn(tree, Fx.MARK, at, Vector2.ONE * r * 2.0, fall + gap)
	Fx.spawn(tree, Fx.ROCK, from + Vector2(0, -24), Vector2(72, 72), fall, 0.0, 0.0, at, 150.0, gap)


## Rocha gigante: aviso próprio, a rocha maior e mais alta e a luz no chão; sai em `depart` s e pousa em `wait` s.
static func giant_throw(tree: SceneTree, from: Vector2, at: Vector2, wide: float, wait: float, depart: float) -> void:
	Fx.spawn(tree, Fx.MARK, at, Vector2.ONE * wide * 2.0, wait)
	Fx.spawn(tree, Fx.E_GIANT, at, Vector2.ONE * wide * 2.3, wait)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(wide * 2.6, wide * 1.4), wait, Fx.LIGHT_HYPER)
	Fx.spawn(tree, Fx.ROCK, from + Vector2(0, -24), Vector2(220, 220), wait - depart, 0.0, 0.0, at, 280.0, depart)
	Cam.kick_in(tree, 1.0)


## Queda da rocha: explosão, chão queimado, tremor, luz, detritos e brasas; a gigante tem colunas de chamas em volta.
static func rock_land(tree: SceneTree, at: Vector2, r: float, giant: bool) -> void:
	if giant:
		_giant_land(tree, at, r)
	Fx.spawn(tree, Fx.BLAST, at, Vector2.ONE * r * 2.8, 0.7, 1.0)
	Fx.spawn(tree, Fx.SCORCH, at, Vector2.ONE * r * 2.2, 4.0)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(r * 3.0, r * 1.4), 0.6, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 6), 8, 200.0, -PI * 0.5, 2.2, DEBRIS, 3.0, 0.7, at.y + 4.0)
	Parts.burst(tree, Parts.EMBER, at - Vector2(0, 10), 6, 70.0, -PI * 0.5, 2.0, EMBER_HOT, 2.0, 0.8)
	Cam.kick_in(tree, 3.0)


static func _giant_land(tree: SceneTree, at: Vector2, hit_r: float) -> void:
	Fx.spawn(tree, Fx.BLAST, at - Vector2(0, 10), Vector2.ONE * hit_r * 2.6, 0.9, 1.0)
	Fx.spawn(tree, Fx.E_COMBUST, at - Vector2(0, hit_r * 0.3), Vector2.ONE * hit_r * 2.4, 0.8)
	Fx.spawn(tree, Fx.SCORCH, at, Vector2.ONE * hit_r * 2.6, 8.0)
	Fx.spawn(tree, Fx.N_SHOCK, at, Vector2(hit_r * 3.4, hit_r * 1.9), 0.6)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, 20), Vector2.ONE * hit_r * 3.4, 0.45, Fx.LIGHT_WARM)
	for k in 7:
		var p := at + Vector2.from_angle(float(k) * TAU / 7.0 + 0.3) * Vector2(hit_r * 0.75, hit_r * 0.45)
		Fx.spawn(tree, Fx.E_PILLAR, p - Vector2(0, 34), Vector2(44, 76), 0.9, 0.0, 0.0, null, 0.0, 0.04 * float(k))
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 8), 16, 280.0, -PI * 0.5, 2.6, DEBRIS, 4.0, 0.9, at.y + 4.0)
	Parts.burst(tree, Parts.EMBER, at - Vector2(0, 14), 12, 130.0, -PI * 0.5, 2.4, EMBER_HOT, 2.0, 1.1)
	Parts.burst(tree, Parts.DUST, at, 5, 90.0, -PI * 0.5, PI, DUST, 14.0, 0.8)
	Cam.kick_in(tree, 8.0)


## Superaquecimento: quem lança recua (pose 3 = RECOIL), a câmera treme e a boca acende.
static func overheat_blast(tree: SceneTree, who: Node2D, aim: float) -> void:
	var dir := Vector2.from_angle(aim)
	if who.has_method("pose"):
		who.call("pose", 3, -dir * 8.0, 0.3)
	Cam.kick_in(tree, 5.0)
	Fx.spawn(tree, Fx.L_FLASH, who.global_position + Vector2(0, -14) + dir * 20.0, Vector2(110, 110), 0.3, Fx.LIGHT_WARM)


## Língua de fogo do queimado (`from`, pés) até quem lança (`to`): sai do meio do corpo e chega no peito.
static func tongue(tree: SceneTree, from: Vector2, to: Vector2, k: int) -> void:
	var a := from - Vector2(0, 12)
	var b := to - Vector2(0, 16)
	var d := a.distance_to(b)
	if d < 8.0:
		return
	Fx.spawn(tree, Fx.E_TONGUE, (a + b) * 0.5, Vector2(d, 22.0), 0.5, 0.0, (b - a).angle(), null, 0.0, 0.012 * float(k % 6))


## Fecho da combustão em volta: clarão e brasa no peito de quem lança.
static func tongues_end(tree: SceneTree, at: Vector2) -> void:
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, 14), Vector2(130, 130), 0.4, Fx.LIGHT_WARM)
	Fx.spawn(tree, Fx.FLARE, at - Vector2(0, 14), Vector2.ONE * 60.0, 0.45)


## Ar em chamas: um trecho de `seconds` (o shader faz o pulso no começo quando `ignite` = 0), luz e brasas subindo.
static func haze(tree: SceneTree, at: Vector2, radius: float, seconds: float, ignite: float) -> void:
	Fx.spawn(tree, Fx.E_HAZE, at, Vector2.ONE * radius * 2.2, seconds, ignite)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(radius * 2.4, radius * 1.3), 0.5, Fx.LIGHT_HYPER)
	var embers := clampi(int(radius / 14.0), 4, 10)
	for k in embers:
		var p := at + Vector2.from_angle(float(k) * 2.39996) * radius * sqrt((float(k) + 0.5) / float(embers)) * 0.9
		Parts.burst(tree, Parts.EMBER, p, 1, 40.0, -PI * 0.5, 1.2, EMBER_HOT, 2.0, 0.9)


## O ar em chamas reaviva (outra onda no mesmo lugar).
static func haze_stoke(tree: SceneTree, at: Vector2) -> void:
	Parts.burst(tree, Parts.EMBER, at - Vector2(0, 6), 6, 70.0, -PI * 0.5, 2.6, EMBER_HOT, 2.0, 0.8)


## Laço fechado da Roda: colunas de chamas numa grade por dentro do polígono, acendendo do centro para a borda, com o chão
## queimado, luz e tremor.
static func loop(tree: SceneTree, poly: PackedVector2Array, center: Vector2, reach: float) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var step := maxf(26.0, sqrt(box.size.x * box.size.y / float(LOOP_FLAMES)))
	var placed := 0
	var y := box.position.y + step * 0.5
	var row := 0
	while y < box.end.y and placed < LOOP_FLAMES:
		var x := box.position.x + step * (0.25 if row % 2 == 0 else 0.75)
		while x < box.end.x and placed < LOOP_FLAMES:
			var p := Vector2(x, y)
			if Geometry2D.is_point_in_polygon(p, poly):
				var lag := clampf(p.distance_to(center) / maxf(reach, 1.0), 0.0, 1.0) * 0.22
				var tall := 52.0 + 24.0 * fmod(float(placed) * 0.618034, 1.0)
				Fx.spawn(tree, Fx.E_PILLAR, p - Vector2(0, tall * 0.5 - 4.0), Vector2(tall * 0.62, tall), 0.75, 0.0, 0.0, null, 0.0, lag)
				placed += 1
			x += step
		y += step * 0.87
		row += 1
	Fx.spawn(tree, Fx.SCORCH, center, Vector2.ONE * reach * 2.1, 3.0)
	Fx.spawn(tree, Fx.L_GROUND, center, Vector2(reach * 2.6, reach * 1.6), 0.9, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.EMBER, center - Vector2(0, 10), 10, 120.0, -PI * 0.5, 2.6, EMBER_HOT, 2.0, 1.0)
	Cam.kick_in(tree, 3.0)


## Fogo-fátuo nasce: clarão sobre o fantasma.
static func wisp_born(tree: SceneTree, at: Vector2) -> void:
	Fx.spawn(tree, Fx.FLARE, at + Vector2(0, -20), Vector2.ONE * 44.0, 0.3)
