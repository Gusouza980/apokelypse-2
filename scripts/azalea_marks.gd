class_name AzaleaMarks
extends Node2D

## Avisos das teias do Ginásio de Azalea (dois nós para tudo): no chão, o estouro de seda; por cima da horda, a mira do
## estilingue, a seda em volta de quem está preso, os fios da ninhada e o alvo no casulo maduro. Só lê o estado de quem o criou:
## AzaleaWebs na estufa e arena_azalea.gd na arena do Bugsy (que só tem `sling`).

const STEPS := 12.0
const INK := Color(0.05, 0.08, 0.10, 0.85)
const WHITE_ := Color("f2fbff")
const LILAC := Color("c987ff")
const DEW := Color("9af4f0")
const SILKS: Array[Color] = [Color("596682"), Color("b8c6d6"), Color("ffffff")]
const BLAST_S := 0.45
const LASH_S := 0.35

var _w: Node
var _s: AzaleaSling
var _over: Node2D
var _clock := 0.0
var _beat := -1
var _blast_at := PackedVector2Array()
var _blast_r := PackedFloat32Array()
var _blast_t := PackedFloat32Array()
var _lash_a := PackedVector2Array()
var _lash_b := PackedVector2Array()
var _lash_t := PackedFloat32Array()


func setup(webs: Node) -> void:
	_w = webs
	_s = webs.get("sling")
	z_as_relative = false
	z_index = -2
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_as_relative = false
	_over.z_index = 3
	_over.draw.connect(_draw_over)
	add_child(_over)


func burst_at(at: Vector2, r: float) -> void:
	_blast_at.append(at)
	_blast_r.append(r)
	_blast_t.append(BLAST_S)


func lash(a: Vector2, b: Vector2) -> void:
	_lash_a.append(a)
	_lash_b.append(b)
	_lash_t.append(LASH_S)


func _process(delta: float) -> void:
	_clock += delta
	for i in range(_blast_t.size() - 1, -1, -1):
		_blast_t[i] -= delta
		if _blast_t[i] <= 0.0:
			_blast_t.remove_at(i)
			_blast_at.remove_at(i)
			_blast_r.remove_at(i)
	for i in range(_lash_t.size() - 1, -1, -1):
		_lash_t[i] -= delta
		if _lash_t[i] <= 0.0:
			_lash_t.remove_at(i)
			_lash_a.remove_at(i)
			_lash_b.remove_at(i)
	var beat := int(_clock * STEPS)
	if beat == _beat and _s.held < 0 and not _s.flying:
		return
	_beat = beat
	queue_redraw()
	_over.queue_redraw()


func _draw() -> void:
	# Estouro: raios de seda que correm para fora, com a trama entre eles.
	for i in _blast_t.size():
		var u := 1.0 - _blast_t[i] / BLAST_S
		var r := _blast_r[i] * (0.35 + 0.65 * sqrt(u))
		for k in 14:
			var d := Vector2.from_angle(TAU * k / 14.0 + 0.2) * Vector2(1.0, 0.8)
			var e := Vector2.from_angle(TAU * (k + 1) / 14.0 + 0.2) * Vector2(1.0, 0.8)
			strand(self, _blast_at[i] + d * r * 0.45, _blast_at[i] + d * r, SILKS[1 if u > 0.6 else 2], 4)
			strand(self, _blast_at[i] + d * r * 0.8, _blast_at[i] + e * r * 0.8, SILKS[1], 2)


func _draw_over() -> void:
	if not bool(_w.call("playing")):
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	if "prey" in _w:
		_draw_prey(player.global_position)
	for i in _lash_t.size():
		strand(_over, _lash_a[i], _lash_b[i], LILAC, 6)
		strand(_over, _lash_a[i], _lash_b[i], WHITE_, 2)
	if _s.held >= 0:
		_draw_aim(player.global_position)
	elif _s.flying:
		var back := -_s.fly_dir
		var n := Vector2(-back.y, back.x)
		var ran := minf(180.0, player.global_position.distance_to(_s.fly_from))
		for k in 5:
			var off := n * float(k - 2) * 11.0 + Vector2(0, -12)
			strand(_over, player.global_position + off + back * 16.0, player.global_position + off + back * (ran * (0.95 - absf(k - 2) * 0.22)), WHITE_ if k == 2 else DEW, 4 if k % 2 == 0 else 2)
	if _w.has_method("alert") and bool(_w.call("alert")):
		_draw_target(_w.call("alert_at"), float(_w.call("alert_k")))


## Seda enrolada em quem está preso: três voltas, só em volta do corpo.
func _draw_prey(p: Vector2) -> void:
	var prey: PackedInt32Array = _w.get("prey")
	var left: PackedFloat32Array = _w.get("prey_t")
	var at: PackedVector2Array = _w.get("prey_at")
	for k in prey.size():
		if prey[k] < 0 or left[k] <= 0.0 or absf(at[k].x - p.x) > 760.0 or absf(at[k].y - p.y) > 470.0:
			continue
		var c := (at[k] * 0.5).round() * 2.0
		var pull := 2.0 if (_beat + k) % 6 < 2 else 0.0
		for q in 3:
			var y := c.y - 6.0 - q * 10.0
			_over.draw_rect(Rect2(c.x - 16.0 - pull, y + 2.0, 32.0 + pull * 2.0, 2), INK)
			_over.draw_rect(Rect2(c.x - 16.0 - pull, y, 32.0 + pull * 2.0, 2), SILKS[2 if q != 1 else 1])
			_over.draw_rect(Rect2(c.x - 18.0 - pull, y - 4.0, 2, 4), SILKS[1])
			_over.draw_rect(Rect2(c.x + 16.0 + pull, y - 4.0, 2, 4), SILKS[1])


## Mira: gomos em seta do jogador até o ponto de queda, e nele um alvo de oito riscos. Curta e cinza até dar para soltar.
func _draw_aim(p: Vector2) -> void:
	var d := _s.aim
	if d == Vector2.ZERO:
		return
	var ok := _s.ready_
	var from := p + AzaleaSling.LIFT
	var run := int(_clock * 16.0) % 4
	var n := int((_s.aim_len - 34.0) / 26.0) if ok else 3
	for k in n:
		chevron(_over, from + d * (34.0 + k * 26.0), d, (WHITE_ if k % 4 == run else LILAC) if ok else SILKS[0], 4.0 if ok else 2.0)
	if ok:
		var at := (((_s.lure + AzaleaSling.LIFT if _s.locked else from + d * _s.aim_len)) * 0.5).round() * 2.0
		for k in 8:
			var a := Vector2.from_angle(TAU * k / 8.0 + (PI / 8.0 if _beat % 8 < 4 else 0.0))
			strand(_over, at + a * Vector2(16, 12), at + a * Vector2(32, 24), INK, 8)
			strand(_over, at + a * Vector2(18, 13), at + a * Vector2(30, 22), WHITE_ if k % 2 == 0 else LILAC, 4)
	# Régua do puxão ao lado do corpo: quatro dentes.
	for k in 4:
		var c := (p + Vector2(28, -8 - k * 9)).round()
		_over.draw_rect(Rect2(c - Vector2(2, 2), Vector2(16, 9)), INK)
		_over.draw_rect(Rect2(c, Vector2(12, 5)), (WHITE_ if k == 3 else LILAC) if _s.stretch * 4.0 > float(k) + 0.25 else SILKS[0])


## Casulo maduro: quatro cantoneiras que se fecham conforme o tempo acaba e uma seta por cima, à vista mesmo com a horda na frente.
func _draw_target(at: Vector2, k: float) -> void:
	var r := roundf((44.0 + 34.0 * k) * 0.5) * 2.0
	var c := (at * 0.5).round() * 2.0
	var light := WHITE_ if _beat % (4 if k < 0.4 else 8) < 2 else LILAC
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var q := c + Vector2(sx * r, sy * r)
			_box(_over, q, Vector2(-sx * 22.0, -sy * 6.0), light)
			_box(_over, q, Vector2(-sx * 6.0, -sy * 22.0), light)
	var top := c + Vector2(0, -r - 40.0 + (4.0 if _beat % 8 < 4 else 0.0))
	for q in 7:
		_over.draw_rect(Rect2(top.x - 22.0 + q * 3.0, top.y + q * 4.0 - 2.0, 44.0 - q * 6.0, 6.0), INK)
	for q in 5:
		_over.draw_rect(Rect2(top.x - 16.0 + q * 3.0, top.y + q * 4.0, 32.0 - q * 6.0, 4.0), light)


func _box(on: CanvasItem, at: Vector2, size: Vector2, c: Color) -> void:
	var r := Rect2(at, size).abs()
	on.draw_rect(r.grow(2.0), INK)
	on.draw_rect(r, c)


## Fio reto em quadradinhos de `t` px, na grade de 2 px.
static func strand(on: CanvasItem, a: Vector2, b: Vector2, c: Color, t: int) -> void:
	var n := maxi(1, int(a.distance_to(b) / float(maxi(t, 3))))
	for k in n + 1:
		var q := (a.lerp(b, float(k) / float(n)) * 0.5).round() * 2.0
		on.draw_rect(Rect2(q - Vector2(t, t) * 0.5, Vector2(t, t)), c)


## Gomo em seta, com contorno escuro.
static func chevron(on: CanvasItem, at: Vector2, d: Vector2, c: Color, thick := 4.0) -> void:
	var n := Vector2(-d.y, d.x)
	for pass_ in 2:
		for e in range(-4, 5):
			var q := ((at - d * absf(e) * 2.6 + n * e * 3.4) * 0.5).round() * 2.0
			var s := thick + (4.0 if pass_ == 0 else 0.0)
			on.draw_rect(Rect2(q - Vector2(s, s) * 0.5, Vector2(s, s)), INK if pass_ == 0 else c)
