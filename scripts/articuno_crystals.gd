extends Node2D

## O chamariz da entrada do Articuno (docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md, revisão do
## dono): um rastro de cristais de gelo no ar, em lote (struct-of-arrays, um `_draw` para os cristais,
## um para o brilho aditivo e um para as sombras no chão; nunca um nó por cristal). Os cristais seguem um
## ponto-guia ao longo do roteiro (cada um com um atraso: o rastro é o caminho que o guia fez) e derivam
## devagar para leste, contra o vento — o detalhe estranho que os denuncia. No fim o guia chega ao
## Articuno e os cristais se juntam em volta do corpo, girando, e se apagam (nenhuma cauda falsa).
## Tudo é função de `t` (pular a cena cai no estado certo).

const Cue := preload("res://scripts/articuno_cue.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const GLOW_TEX := preload("res://assets/vfx/glow.png")
const N := 44
const SEED := 145

var t := 0.0
## Centro do corpo do Articuno (tela, local à arena), preenchido pelo diretor; INF antes de existir.
var bird_at := Vector2.INF
## O nó da estaca mais próxima (onde o rastro aparece) e o ponto do abrigo, preenchidos pela arena.
var knot := Vector2.ZERO

var shadow: Node2D
var _glow: Node2D
var _lag := PackedFloat32Array()
var _side := PackedFloat32Array()
var _depth := PackedFloat32Array()
var _size := PackedFloat32Array()
var _spin := PackedFloat32Array()
var _roll := PackedFloat32Array()
var _ph := PackedFloat32Array()
# estado por quadro
var _pos := PackedVector2Array()
var _z := PackedFloat32Array()
var _alpha := PackedFloat32Array()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for i in N:
		_lag.append(0.03 + float(i) * 0.047 + rng.randf_range(-0.015, 0.015))
		_side.append(rng.randf_range(-1.0, 1.0))
		_depth.append(rng.randf_range(0.6, 1.3))
		_size.append(rng.randf_range(6.5, 14.0))
		_spin.append(rng.randf_range(0.0, TAU))
		_roll.append(rng.randf_range(0.6, 1.6) * (-1.0 if rng.randf() < 0.5 else 1.0))
		_ph.append(rng.randf_range(0.0, TAU))
	_pos.resize(N)
	_z.resize(N)
	_alpha.resize(N)
	_glow = Node2D.new()
	_glow.name = "Glow"
	_glow.material = FireVfx.add_blend()
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	shadow = Node2D.new()
	shadow.name = "CrystalShadows"
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shadow.draw.connect(_draw_shadow)


## O ponto-guia em `at` (tela + altura): junto ao nó, vai ao paredão, volta quase tocando o parceiro,
## leva-o ao abrigo, sobe e corre pelo caminho comprido até o Articuno.
func leader(at: float) -> Vector3:
	var keys: Array = [
		[Cue.BLUE0 - 0.4, knot + Vector2(40, -14), 60.0], [Cue.BLUE0, knot + Vector2(-2, 2), 48.0],
		[Cue.BLUE0 + 0.55, knot + Vector2(-12, -6), 50.0], [Cue.BLUE_GO, knot + Vector2(-16, -2), 46.0],
		[Cue.BLUE_STOP, Vector2(-262, -12), 40.0], [Cue.BLUE_BACK, Vector2(-256, -8), 42.0],
		[Cue.BLUE_BACK + 0.3, Vector2(-176, 20), 34.0], [Cue.STEPS[2] + 0.1, Vector2(-262, -58), 40.0],
		[Cue.RISE0, Vector2(-266, -64), 44.0], [Cue.RISE0 + 0.55, Vector2(-246, -150), 130.0],
		[Cue.LOOK_UP + 0.25, Vector2(-150, -250), 200.0], [Cue.RISE1, Vector2(-40, -380), 260.0],
	]
	if at <= float(keys[0][0]):
		return Vector3(keys[0][1].x, keys[0][1].y, float(keys[0][2]))
	for i in keys.size() - 1:
		var t0 := float(keys[i][0])
		var t1 := float(keys[i + 1][0])
		if at < t1:
			var k := Kit.smooth((at - t0) / maxf(t1 - t0, 0.001))
			var p := (keys[i][1] as Vector2).lerp(keys[i + 1][1], k)
			return Vector3(p.x, p.y, lerpf(float(keys[i][2]), float(keys[i + 1][2]), k))
	# depois: o guia vai até o Articuno (que já desce na tempestade)
	var last: Vector2 = keys[keys.size() - 1][1]
	var goal := bird_at if bird_at != Vector2.INF else last + Vector2(200, -60)
	var k2 := Kit.smooth((at - Cue.RISE1) / 0.5)
	var p2 := last.lerp(goal, k2)
	return Vector3(p2.x, p2.y, 260.0 + 40.0 * k2)


func set_time(now: float) -> void:
	t = now
	var rise := Kit.smooth((now - Cue.RISE0) / (Cue.RISE1 - Cue.RISE0))
	var reach := lerpf(1.4, 2.1, rise) # quantos segundos de rastro se veem
	var merge := Kit.smooth((now - Cue.MERGE0) / (Cue.MERGE1 - Cue.MERGE0))
	var gone := 1.0 - Kit.smooth((now - Cue.MERGE1 + 0.15) / 0.45)
	for i in N:
		var lag := _lag[i] * (1.0 - merge)
		var born := now - _lag[i] - Cue.BLUE0
		var a := Kit.smooth(born / 0.35) * (1.0 - Kit.smooth((_lag[i] - reach + 0.3) / 0.3)) * gone
		if now < Cue.BLUE0 - 0.4 or a <= 0.001:
			_alpha[i] = 0.0
			continue
		var l := leader(now - lag)
		var p := Vector2(l.x, l.y)
		# o rastro deriva para leste (contra o vento) e ondula devagar
		p += Vector2(lag * 85.0, -lag * 22.0) * (1.0 - 0.7 * rise)
		p += Vector2(sin(now * 1.3 + _ph[i]) * 7.0, cos(now * 1.1 + _ph[i] * 1.7) * 5.0) * (0.5 + lag)
		p += Vector2(0, _side[i] * 14.0 * (0.4 + lag))
		var z := l.z + _side[i] * 6.0
		if merge > 0.0 and bird_at != Vector2.INF:
			# em volta do corpo, girando, cada vez mais perto, até se apagar
			var ang := _ph[i] + now * (1.6 + 0.4 * _depth[i])
			var r := lerpf(110.0, 34.0, merge) * (0.7 + 0.3 * _depth[i])
			var orbit := bird_at + Vector2(cos(ang) * r, sin(ang) * r * 0.55)
			p = p.lerp(orbit, merge)
		_pos[i] = p # (as chaves do guia já estão em tela; z só serve para a sombra)
		_z[i] = z
		_alpha[i] = a
	queue_redraw()
	_glow.queue_redraw()
	shadow.queue_redraw()


## Quantos cristais aparecem e onde está o meio deles (para os checks).
func visible_count() -> int:
	var n := 0
	for i in N:
		if _alpha[i] > 0.05:
			n += 1
	return n


func centroid() -> Vector2:
	var c := Vector2.ZERO
	var n := 0
	for i in N:
		if _alpha[i] > 0.05:
			c += _pos[i]
			n += 1
	return c / float(n) if n > 0 else Vector2.INF


func highest() -> float:
	var y := INF
	for i in N:
		if _alpha[i] > 0.05:
			y = minf(y, _pos[i].y)
	return y


func _draw() -> void:
	for i in N:
		var a := _alpha[i]
		if a <= 0.001:
			continue
		var d := _depth[i]
		var s := _size[i] * d
		var c := _pos[i]
		# cristal facetado: bipirâmide hexagonal girando (a largura encolhe com o giro: volume)
		var turn := cos(t * _roll[i] + _spin[i])
		var w := s * (0.35 + 0.3 * absf(turn))
		var h := s * 1.25
		var rot := _spin[i] + t * 0.4 * _roll[i]
		var up := Vector2(sin(rot), -cos(rot))
		var rt := Vector2(-up.y, up.x)
		var top := c + up * h
		var bot := c - up * h
		var ur := c + up * h * 0.35 + rt * w
		var lr := c - up * h * 0.35 + rt * w
		var ul := c + up * h * 0.35 - rt * w
		var ll := c - up * h * 0.35 - rt * w
		var far := 1.0 - 0.35 * (1.3 - d)
		var lit := Color(0.9, 0.97, 1.0, a * far)
		var mid := Color(0.55, 0.78, 0.98, a * far)
		var dark := Color(0.26, 0.45, 0.82, a * far)
		var face_l := dark if turn > 0.0 else mid
		var face_r := lit if turn > 0.0 else mid
		draw_colored_polygon(PackedVector2Array([top, ul, ll, bot, c]), face_l)
		draw_colored_polygon(PackedVector2Array([top, c, bot, lr, ur]), face_r)
		draw_line(top, bot, Color(1, 1, 1, 0.8 * a * far), 1.0, true)
		draw_polyline(PackedVector2Array([top, ur, lr, bot, ll, ul, top]), Color(0.18, 0.32, 0.7, 0.85 * a * far), 1.0, true)


func _draw_glow() -> void:
	for i in N:
		var a := _alpha[i]
		if a <= 0.001:
			continue
		var c := _pos[i]
		var s := _size[i] * _depth[i]
		_glow.draw_texture_rect(GLOW_TEX, Rect2(c - Vector2(s, s) * 2.2, Vector2(s, s) * 4.4), false, Color(0.45, 0.75, 1.0, 0.42 * a))
		# cintilação: uma estrela de quatro pontas de vez em quando
		var tw := maxf(0.0, sin(t * 2.7 + _ph[i] * 3.0) - 0.82) * 5.5
		if tw > 0.01:
			var r := s * (1.6 + 1.4 * tw)
			var col := Color(0.9, 0.97, 1.0, a * tw)
			_glow.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), col, 1.4, true)
			_glow.draw_line(c - Vector2(0, r), c + Vector2(0, r), col, 1.4, true)


func _draw_shadow() -> void:
	for i in N:
		var a := _alpha[i]
		if a <= 0.001:
			continue
		var z := _z[i]
		var k := a * (1.0 - clampf(z / 260.0, 0.0, 1.0))
		if k <= 0.01:
			continue
		var g := _pos[i] + Vector2(-z * 0.2, z)
		var s := _size[i] * _depth[i] * 1.3
		shadow.draw_texture_rect(GLOW_TEX, Rect2(g - Vector2(s, s * 0.4), Vector2(s * 2.0, s * 0.8)), false, Color(0.1, 0.16, 0.32, 0.35 * k))
