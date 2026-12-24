class_name PlantMovesArt
extends Node2D

## Desenho dos GOLPES da rede na luta final da Usina (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S1g). Filho da
## GymArena, criado por arena_plant.gd, que continua dona do estado, das formas e do dano; aqui só se lê (`mech`) e se
## guarda o que é de desenho: os ecos, a direção da corrente e as batidas. O repouso é do PlantArenaArt.
## Duas camadas fixas, sem nó por golpe:
## - `_grid` (z −2 com luz: o piso reage por baixo de quem anda; z 5 no escuro: aparece por cima do breu): cabos, faixas da
##   Polaridade, Descarga Total e o breu que fecha no Apagão. Quads com shaders/plant_grid.gdshader e plant_blast.gdshader.
## - `_top` (z 5): sinais retos na grade, da folha assets/vfx/plant_volt_signs.png: seta de borda, olhos, escudos, batida no
##   pilar, lâmpadas que estouram, o losango do pilar que vai carregar e o curto no corpo derrubado.
## Os golpes do motor comum (mergulho, broca, raio, penas, trovão) são do LegendHazardArt (shaders/gym_plant.gdshaderinc).

const SIGNS := preload("res://assets/vfx/plant_volt_signs.png")
const MOTIFS := preload("res://assets/vfx/plant_volt_motifs.png")
const GRID_SHADER := preload("res://shaders/plant_grid.gdshader")
const BLAST_SHADER := preload("res://shaders/plant_blast.gdshader")
const FPS := 12.0
const CELL := 32.0
const CABLES := 18 ## = CABLES do shader
const KIND_LINK := 32.0
const KIND_POLE := 64.0
const PILLAR := 32.0 ## meio lado do pilar
const FULL := 0.9
const CABLE_ECHO := 0.5
const BLAST_ACT := 0.5
const BLAST_ECHO := 0.7
const LINK_S := 0.7
const KNOCK_S := 0.9
const HOLD_S := 0.5
const PYLON := preload("res://assets/arena/plant/pylon.png")
const PYLON_PX := Vector2(32, 80) ## quadro do pilar inteiro na folha, em px de arte
const POP_GAP := 0.09 ## s entre uma lâmpada estourada e a próxima
const ARROW_PAD := Vector2(52, 112) ## px entre o sinal e a borda (a HUD ocupa em cima e embaixo)
## Células de plant_volt_signs.png (tools/make_plant_volt_motifs.py --consts).
enum { S_ARROW = 0, S_EYES = 16, S_SHIELD = 21, S_SAFE = 24, S_BURST = 40, S_SHARD = 44, S_POP = 46, S_CHARGE = 49, S_SHORT = 51, S_SMOKE = 54 }
const EYE_UP := 26.5 ## altura dos olhos no sprite parado, em px de arte
const EYE_X: PackedFloat32Array = [1.0, 6.0, 8.0, 5.0, 0.0, -5.0, -8.0, -6.0] ## desvio por lado do sprite (0 baixo, 2 direita…)

var mech: Node
var arena: GymArena
## Escrito pela mecânica.
var cable_rev := PackedByteArray() ## 1: a corrente vai de cable_b para cable_a
var blackout_len := 1.4

var _grid: Node2D
var _blast_node: Node2D
var _top: Node2D
var _grid_mat: ShaderMaterial
var _blast_mat: ShaderMaterial
var _seg := PackedVector4Array()
var _cst := PackedVector4Array()
var _total := PackedFloat32Array()
var _echo := PackedFloat32Array()
var _was_live := PackedByteArray()
var _lane := PackedVector4Array()
var _lanes := 0
var _lane_seen := PackedVector4Array() ## só as sombras na vista: o shader testa cada uma por pixel
var _inside := -1
var _src := Vector2.ZERO
var _blast_age := 99.0
var _pol_age := 99.0
var _pol_last := 0
var _link := Vector4.ZERO
var _link_t := 0.0
var _knock_at := Vector2.ZERO
var _knock_t := 0.0
var _hold := 0.0 ## s que o breu do Apagão segura até a escuridão da atmosfera chegar
var _was_fall := false
var _lit := false ## a batida da Descarga Total acendeu a arena
var _trail := PackedVector2Array([Vector2.INF, Vector2.INF, Vector2.INF])
var _trail_fr := -1
var _quad := PackedVector2Array()
var _uv := PackedVector2Array()
var _col := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])


func setup(mechanic: Node, a: GymArena) -> void:
	mech = mechanic
	arena = a
	name = "PlantMovesArt"
	var n: int = (mech.get("cable_a") as PackedInt32Array).size()
	assert(n <= CABLES)
	cable_rev.resize(n)
	_total.resize(n)
	_echo.resize(n)
	_was_live.resize(n)
	_seg.resize(CABLES)
	_cst.resize(CABLES)
	_lane.resize(10)
	_lane_seen.resize(10)
	_quad.resize(4)
	_uv.resize(4)
	_grid_mat = ShaderMaterial.new()
	_grid_mat.shader = GRID_SHADER
	_grid_mat.set_shader_parameter("motifs", MOTIFS)
	_grid_mat.set_shader_parameter("half_w", float(mech.get("_cable_w")) * 0.5)
	_blast_mat = ShaderMaterial.new()
	_blast_mat.shader = BLAST_SHADER
	_blast_mat.set_shader_parameter("motifs", MOTIFS)
	_blast_node = _layer("PlantBlast", -2, _draw_blast, _blast_mat)
	_grid = _layer("PlantGrid", -2, _draw_grid, _grid_mat)
	_top = _layer("PlantSigns", 5, _draw_top, null)


func _layer(node_name: String, z: int, fn: Callable, mat: Material) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.z_as_relative = false
	n.z_index = z
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.material = mat
	n.draw.connect(fn)
	add_child(n)
	return n


## Entrada (árvore parada, no breu): o cabo mudou; desenha por cima do escuro.
func refresh_cable(e: int) -> void:
	_total[e] = FULL
	_height(5)
	_grid.queue_redraw()


func arm(e: int, warn: float, rev: bool) -> void:
	_total[e] = warn
	cable_rev[e] = 1 if rev else 0
	_echo[e] = 0.0


func link(from: Vector2, to: Vector2) -> void:
	_link = Vector4(from.x, from.y, to.x, to.y)
	_link_t = LINK_S


func knock(at: Vector2) -> void:
	_knock_at = at
	_knock_t = KNOCK_S


func pole_hit(side: int) -> void:
	_pol_age = 0.0
	_pol_last = side


## A Descarga Total bate: guarda as sombras deste instante (o pilar que abrigou queima logo depois).
func blast() -> void:
	_read_lanes()
	_blast_age = 0.0


func clear() -> void:
	_echo.fill(0.0)
	_was_live.fill(0)
	_blast_age = 99.0
	_pol_age = 99.0
	_link_t = 0.0
	_knock_t = 0.0
	_hold = 0.0
	_was_fall = false
	_flash(false)
	_grid.queue_redraw()
	_blast_node.queue_redraw()
	_top.queue_redraw()


## Um passo, no fim do tique da mecânica.
func step(delta: float) -> void:
	var live: PackedFloat32Array = mech.get("cable_live")
	for e in _echo.size():
		if live[e] > 0.0:
			_was_live[e] = 1
		elif _was_live[e] != 0:
			_was_live[e] = 0
			_echo[e] = CABLE_ECHO
		_echo[e] = maxf(0.0, _echo[e] - delta)
	_blast_age += delta
	_pol_age += delta
	_link_t = maxf(0.0, _link_t - delta)
	_knock_t = maxf(0.0, _knock_t - delta)
	var falling := float(mech.get("_dark_t")) > 0.0
	_hold = HOLD_S if _was_fall and not falling and bool(mech.get("dark")) else maxf(0.0, _hold - delta)
	_was_fall = falling
	# A batida acende a arena inteira por um instante, piscando como relâmpago; depois o breu volta.
	var f := int(_blast_age * FPS)
	_flash(bool(mech.get("dark")) and _blast_age < BLAST_ACT and f != 4)
	_height(5 if bool(mech.get("dark")) and not _lit else -2)
	_window()
	_grid.queue_redraw()
	_blast_node.queue_redraw()
	_top.queue_redraw()


## Some com a camada de escuridão da atmosfera enquanto o raio ilumina (só o desenho; `dark` da mecânica não muda).
func _flash(on: bool) -> void:
	if on == _lit:
		return
	_lit = on
	var air := get_tree().get_first_node_in_group("atmosphere") if is_inside_tree() else null
	var veil := air.get("_dark") as CanvasItem if air != null else null
	if veil != null:
		veil.visible = not on


func _exit_tree() -> void:
	_flash(false)


func _height(z: int) -> void:
	if _grid.z_index != z:
		_grid.z_index = z
		_blast_node.z_index = z


## No escuro o desenho do piso passa por cima de quem anda: o shader deixa uma janela em volta do jogador.
func _window() -> void:
	var player := mech.get("_player") as Node2D
	var at := Vector3.ZERO
	if player != null and _grid.z_index > 0:
		at = Vector3(player.global_position.x, player.global_position.y - 14.0, 26.0)
	_grid_mat.set_shader_parameter("hero", at)
	_blast_mat.set_shader_parameter("hero", at)


func _clock() -> float:
	return fposmod(float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second), 600.0)


func _body() -> Node2D:
	var b: Variant = mech.get("_body")
	return b as Node2D if is_instance_valid(b) else null


## A vista atual no mundo, com folga.
func _view() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	var size := get_viewport().get_visible_rect().size / (cam.zoom if cam != null else Vector2.ONE)
	var mid := cam.get_screen_center_position() if cam != null else arena.center
	return Rect2(mid - size * 0.5, size).grow(12.0)


# ---------------------------------------------------------------- piso

func _put_rect(on: Node2D, r: Rect2, slot: float) -> void:
	var o := on.global_position
	_quad[0] = r.position - o
	_quad[1] = Vector2(r.end.x, r.position.y) - o
	_quad[2] = r.end - o
	_quad[3] = Vector2(r.position.x, r.end.y) - o
	_uv.fill(Vector2(slot, 0.0))
	on.draw_primitive(_quad, _col, _uv)


## Faixa de meia-largura `w` de `a` a `b`.
func _put_strip(on: Node2D, a: Vector2, b: Vector2, w: float, slot: float) -> void:
	var o := on.global_position
	var side := (b - a).normalized().orthogonal() * w
	_quad[0] = a + side - o
	_quad[1] = b + side - o
	_quad[2] = b - side - o
	_quad[3] = a - side - o
	_uv.fill(Vector2(slot, 0.0))
	on.draw_primitive(_quad, _col, _uv)


func _draw_grid() -> void:
	var at: PackedVector2Array = mech.get("pillar_at")
	var ca: PackedInt32Array = mech.get("cable_a")
	var cb: PackedInt32Array = mech.get("cable_b")
	var warn: PackedFloat32Array = mech.get("cable_warn")
	var live: PackedFloat32Array = mech.get("cable_live")
	var half := float(mech.get("_cable_w")) * 0.5
	var any := false
	for e in ca.size():
		if warn[e] <= 0.0 and live[e] <= 0.0 and _echo[e] <= 0.0:
			continue
		any = true
		var a := at[cb[e] if cable_rev[e] != 0 else ca[e]]
		var b := at[ca[e] if cable_rev[e] != 0 else cb[e]]
		var d := (b - a).normalized() * PILLAR
		a += d
		b -= d
		_seg[e] = Vector4(a.x, a.y, b.x, b.y)
		_cst[e] = Vector4(warn[e], live[e], _echo[e], _total[e])
		_put_strip(_grid, a, b, half + 4.0, float(e))
	if _link_t > 0.0:
		any = true
		_grid_mat.set_shader_parameter("link", _link)
		_put_strip(_grid, Vector2(_link.x, _link.y), Vector2(_link.z, _link.w), 14.0, KIND_LINK)
	var left := int(mech.get("_pol_left"))
	if left > 0 or _pol_age < 0.8:
		any = true
		var open := arena.radius - ArenaGrid.RING
		var dir: Vector2 = mech.get("_pol_dir")
		var u := 1.0 - clampf(float(mech.get("_pol_t")) / maxf(float(mech.get("_pol_tele")), 0.01), 0.0, 1.0)
		_grid_mat.set_shader_parameter("pole", Vector4(arena.center.x, arena.center.y, open, float(mech.get("_pol_w"))))
		_grid_mat.set_shader_parameter("pole_d", Vector4(dir.x, dir.y, float(int(mech.get("_pol_side"))), float(left)))
		_grid_mat.set_shader_parameter("pole_t", Vector4(u, _pol_age, float(_pol_last), 0.0))
		var r := _view().intersection(Rect2(arena.center - Vector2(open, open), Vector2(open, open) * 2.0))
		if r.has_area():
			_put_rect(_grid, r, KIND_POLE)
	if any:
		_grid_mat.set_shader_parameter("seg", _seg)
		_grid_mat.set_shader_parameter("cst", _cst)
		_grid_mat.set_shader_parameter("clock", _clock())


## As sombras seguras de agora (arena_plant.shelter_of): pilares inteiros, do lado oposto ao chefe.
func _read_lanes() -> void:
	var b := _body()
	_lanes = 0
	_inside = -1
	if b == null:
		return
	_src = b.global_position
	var at: PackedVector2Array = mech.get("pillar_at")
	var st: PackedInt32Array = mech.get("pillar_state")
	var player := mech.get("_player") as Node2D
	var safe := int(mech.call("shelter_of", player.global_position)) if player != null else -1
	for i in at.size():
		var away := at[i] - _src
		if st[i] == PlantArenaArt.BURNT or away.length_squared() < 1.0:
			continue
		away = away.normalized()
		if i == safe:
			_inside = _lanes
		_lane[_lanes] = Vector4(at[i].x, at[i].y, away.x, away.y)
		_lanes += 1


func _draw_blast() -> void:
	var t := float(mech.get("_blast_t"))
	var fall := float(mech.get("_dark_t"))
	var beat := Vector4(0.0, 0.0, _clock(), 1.0 if bool(mech.get("dark")) else 0.0)
	if t > 0.0:
		_read_lanes()
		beat.y = 1.0 - t / maxf(float(mech.get("_blast_tele")), 0.01)
	elif _blast_age < BLAST_ACT:
		beat.x = 1.0
		beat.y = _blast_age
	elif _blast_age < BLAST_ACT + BLAST_ECHO:
		beat.x = 2.0
		beat.y = (_blast_age - BLAST_ACT) / BLAST_ECHO
	elif fall > 0.0 or _hold > 0.0:
		beat.x = 3.0
		beat.y = 1.0 - fall / maxf(blackout_len, 0.01) if fall > 0.0 else 0.8 + 0.2 * _hold / HOLD_S
		var player := mech.get("_player") as Node2D
		if player != null:
			_src = player.global_position
	else:
		return
	var open := arena.radius - ArenaGrid.RING
	var deep := PILLAR + float(mech.get("_blast_len"))
	var near := _view().grow(float(mech.get("_blast_w")) * 0.5 + 40.0)
	var seen := 0
	var mine := -1
	for k in _lanes:
		var l := _lane[k]
		var a := Vector2(l.x, l.y)
		if near.intersects(Rect2(a, Vector2(l.z, l.w) * deep).abs()):
			if k == _inside:
				mine = seen
			_lane_seen[seen] = l
			seen += 1
	_blast_mat.set_shader_parameter("lane", _lane_seen)
	_blast_mat.set_shader_parameter("lanes", seen)
	_blast_mat.set_shader_parameter("inside", mine)
	_blast_mat.set_shader_parameter("shape", Vector4(float(mech.get("_blast_w")), deep, 0.0, 0.0))
	_blast_mat.set_shader_parameter("src", Vector4(_src.x, _src.y, open, 0.0))
	_blast_mat.set_shader_parameter("mid", arena.center)
	_blast_mat.set_shader_parameter("beat", beat)
	_put_rect(_blast_node, _view(), 0.0)


# ---------------------------------------------------------------- sinais por cima

## Célula `cell` centrada em `at` (mundo), presa à grade de arte.
func _sign(at: Vector2, cell: int, tint := Color.WHITE) -> void:
	var p := (at / 2.0).floor() * 2.0 - _top.global_position
	_top.draw_texture_rect_region(SIGNS, Rect2(p - Vector2(CELL, CELL), Vector2(CELL, CELL) * 2.0),
			Rect2(float(cell % 8) * CELL, float(cell / 8) * CELL, CELL, CELL), tint)


## Ponto da borda da tela no rumo de `to` (a partir do meio da vista).
func _edge(view: Rect2, to: Vector2) -> Vector2:
	var lim := view.size * 0.5 - ARROW_PAD
	return view.get_center() + to * minf(lim.x / maxf(absf(to.x), 1.0), lim.y / maxf(absf(to.y), 1.0))


static func _dir16(d: Vector2) -> int:
	return posmod(roundi(d.angle() / (TAU / 16.0)), 16)


func _draw_top() -> void:
	var fr := int(_clock() * FPS)
	var b := _body()
	var view := _view().grow(-12.0)
	var at: PackedVector2Array = mech.get("pillar_at")
	# O fim do circuito: este pilar vai carregar.
	var end := int(mech.get("_end_pillar"))
	if end >= 0 and int((mech.get("pillar_state") as PackedInt32Array)[end]) != PlantArenaArt.BURNT:
		_sign(at[end] + Vector2(0.0, -96.0 - (2.0 if fr % 6 < 3 else 0.0)), S_CHARGE + (1 if fr % 4 < 1 else 0))
	# Apagão: as lâmpadas dos pilares estouram em sequência.
	var fall := float(mech.get("_dark_t"))
	if fall > 0.0:
		var t := blackout_len - fall
		for i in at.size():
			var age := t - 0.2 - POP_GAP * float((i * 7) % 10)
			if age >= 0.0 and age < 0.36:
				_sign(at[i] + Vector2(18.0, 18.0), S_POP + int(age / 0.12))
	_draw_shelter(fr, view)
	if _knock_t > 0.0:
		_draw_knock()
	if b == null or not b.visible:
		_trail.fill(Vector2.INF)
		return
	_draw_body(b, fr)
	# Chefe fora da tela: seta na borda, no rumo dele. Na Descarga Total ela pulsa.
	var to := b.global_position - view.get_center()
	if absf(to.x) > view.size.x * 0.5 or absf(to.y) > view.size.y * 0.5:
		var charging := float(mech.get("_blast_t")) > 0.0
		var tint := Color.WHITE if not charging or fr % 2 == 0 else Color(1.0, 0.62, 0.5)
		_sign(_edge(view, to) + to.normalized() * (4.0 if charging and fr % 4 < 2 else 0.0), S_ARROW + _dir16(to), tint)


## Descarga Total: um escudo em cada sombra segura; se nenhuma está à vista, a seta verde-água leva à mais perto.
func _draw_shelter(fr: int, view: Rect2) -> void:
	if float(mech.get("_blast_t")) <= 0.0:
		return
	var player := mech.get("_player") as Node2D
	if player == null:
		return
	var deep := PILLAR + float(mech.get("_blast_len"))
	var best := Vector2.ZERO
	var best_d := INF
	var seen := false
	var inner := view.grow_individual(-30.0, -110.0, -30.0, -90.0)
	for k in _lanes:
		var l := _lane[k]
		if bool(mech.get("dark")): # o pilar que protege aparece no breu
			_top.draw_texture_rect_region(PYLON, Rect2(Vector2(l.x - PILLAR, l.y + PILLAR - PYLON_PX.y * 2.0) - _top.global_position, PYLON_PX * 2.0), Rect2(Vector2.ZERO, PYLON_PX))
		var mid := Vector2(l.x, l.y) + Vector2(l.z, l.w) * (PILLAR + deep) * 0.5
		var d := mid.distance_squared_to(player.global_position)
		if d < best_d:
			best_d = d
			best = mid
		seen = seen or inner.has_point(mid)
		if k == _inside:
			_sign(player.global_position + Vector2(0.0, -86.0), S_SHIELD + 2) # em cima do jogador: está seguro
		else:
			_sign(mid + Vector2(0.0, -4.0 if fr % 8 < 4 else 0.0), S_SHIELD + (1 if fr % 8 < 2 else 0))
	if _inside < 0 and best_d < INF:
		var to := best - player.global_position
		_sign(player.global_position + Vector2(0.0, -20.0) + to.normalized() * (62.0 + (6.0 if fr % 6 < 3 else 0.0)), S_SAFE + _dir16(to))
		if not seen:
			var away := best - view.get_center()
			_sign(_edge(view, away), S_SHIELD + (1 if fr % 4 < 2 else 0))


## Batida no pilar carregado: a estrela, os cacos de porcelana em arco e a fumaça.
func _draw_knock() -> void:
	var age := KNOCK_S - _knock_t
	var hit := _knock_at - Vector2(0.0, 40.0)
	if age < 0.34:
		_sign(hit, S_BURST + mini(3, int(age * FPS)))
	for k in 7:
		var a := TAU * float(k) / 7.0 + 0.4
		var r := 40.0 + 90.0 * age
		var p := hit + Vector2(cos(a) * r, sin(a) * r * 0.6 - sin(minf(age / 0.7, 1.0) * PI) * 46.0 + 30.0 * age)
		_sign(p, S_SHARD + k % 2)
	if age > 0.2:
		for k in 3:
			_sign(_knock_at + Vector2(-26.0 + 26.0 * float(k), -50.0 - (age - 0.2) * 60.0 - float(k % 2) * 14.0), S_SMOKE + mini(2, int((age - 0.2) * 4.5)))


## O corpo: no escuro, os olhos (com o rastro deles e faíscas no contorno); derrubado, o curto que corre por ele.
func _draw_body(b: Node2D, fr: int) -> void:
	var brain := b.get_node_or_null("Gym") as GymMon
	var down := brain != null and brain.knocked
	var feet := b.global_position
	var lean := float(brain.get("_la_face")) if brain != null else 1.0
	if down:
		if fr % 4 < 3:
			_sign(feet + Vector2(lean * (20.0 + 18.0 * float(fr % 3)), -30.0 - float((fr * 5) % 4) * 12.0), S_SHORT + fr % 3)
		_sign(feet + Vector2(lean * 40.0, -80.0 - float(fr % 12) * 4.0), S_SMOKE + (fr % 12) / 4)
	if not bool(mech.get("dark")):
		return
	var spr := b.get_node_or_null("Sprite") as PmdSprite
	var px := absf(spr.scale.y) if spr != null else 4.2
	var side := spr.facing if spr != null else 0
	var eye := feet + Vector2(EYE_X[side] * px, -EYE_UP * px)
	if spr != null:
		eye = spr.to_global((spr.get("_anchor") as Vector2) + Vector2(EYE_X[side], -EYE_UP)) # segue a pose do golpe
	if down:
		eye = feet + Vector2(0.0, -46.0)
	# rastro dos olhos quando ele corre
	if fr != _trail_fr:
		_trail_fr = fr
		_trail[2] = _trail[1]
		_trail[1] = _trail[0]
		_trail[0] = eye
	var cell := S_EYES + (0 if fr % 14 < 9 else 1)
	if down:
		cell = S_EYES + 4
	elif fr % 41 < 1:
		cell = S_EYES + 3
	elif side == 2 or side == 6:
		cell = S_EYES + 2
	for k in [2, 1]:
		if _trail[k] != Vector2.INF and _trail[k].distance_squared_to(eye) > 100.0:
			_sign(_trail[k], S_EYES + 3)
	_sign(eye, cell)
	# faíscas soltas dizem o tamanho do corpo no breu
	if fr % 5 < 2 and not down:
		var rad := float(b.get("radius"))
		_sign(feet + Vector2((rad if fr % 10 < 5 else -rad) * 0.9, -rad - float((fr * 7) % 5) * 8.0), S_SHORT + (fr / 5) % 3)
