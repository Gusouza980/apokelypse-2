class_name FrostMovesArt
extends Node2D

## Desenho dos GOLPES da arena na luta do Articuno (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3g). Filho da
## GymArena, criado por arena_frost.gd, que continua dona do estado, das formas e do dano; aqui só se lê (`mech`) e se guarda
## o que é de desenho: idades do golpe e do eco. O lugar (piso, poças, muralhas, neve, pegadas) é do FrostArenaArt.
## Camadas fixas, sem nó por golpe (z −2 com luz: por baixo de quem anda; z 5 na nevasca: por cima da névoa):
## - `_zero`: Zero Absoluto, chegada e saída da nevasca (um quad da vista, shaders/frost_zero.gdshader);
## - `_seam`: a junta das muralhas que vão subir (Muralha de Gelo), da folha assets/vfx/frost_signs.png;
## - `_gale`: a faixa da Rajada (um quad, shaders/frost_gale.gdshader);
## - `_top` (sempre z 5): escudos e setas do abrigo, batida na muralha e tontura.
## Os golpes do motor comum (lanças, investida, mergulho, onda, granizo) são do LegendHazardArt (gym_frost.gdshaderinc).
## A entrada (intro_frost.gd) usa os ganchos `show_*` da mecânica com a árvore parada: `staged` faz o passo vir do _process,
## e nada aqui precisa do corpo nem do jogador para a faixa, a junta e o abrigo.

const SIGNS := preload("res://assets/vfx/frost_signs.png")
const MOTIFS := preload("res://assets/vfx/frost_motifs.png")
const FERN := preload("res://assets/vfx/frost_fern.png")
const GALE_SHADER := preload("res://shaders/frost_gale.gdshader")
const ZERO_SHADER := preload("res://shaders/frost_zero.gdshader")
const FPS := 12.0
const CELL := 32.0
const POOLS := 5 ## = POOLS do shader
const GALE_S := 1.0 ## golpe (5 quadros) e eco da rajada
const ZERO_ACT := 0.5
const ZERO_ECHO := 0.8
const STORM_OUT := 1.1
const STORM_HOLD := 0.5 ## s que a frente da nevasca segura até a névoa da atmosfera chegar
const KNOCK_S := 0.9
const ARROW_PAD := Vector2(52, 112) ## px entre o sinal e a borda (a HUD ocupa em cima e embaixo)
const HOT := Color("fa5e24")
const HOT_L := Color("ffcc75")
const HOT_INK := Color("210808")
## Células de frost_signs.png (tools/make_frost_motifs.py --consts).
enum { S_SHIELD = 0, S_DIZZY = 3, S_CHIP = 5, S_SAFE = 8, S_POOL = 24, S_TOOTH = 40, S_BURST = 48 }

var mech: Node
var arena: GymArena
var staged := false ## a entrada está mostrando golpes: o passo vem do _process
var wall_tele := 1.2
var gale_tele := 0.95
var zero_tele := 3.8
var white_tele := 1.4
var _gale: Node2D
var _zero: Node2D
var _seam: Node2D
var _top: Node2D
var _gale_mat: ShaderMaterial
var _zero_mat: ShaderMaterial
var _gale_age := 99.0
var _gale_was := Vector4.ZERO ## a faixa que bateu: origem e rumo
var _gale_shape := Vector4.ZERO
var _zero_age := 99.0
var _storm_hold := 0.0
var _storm_out := 99.0
var _knock_at := Vector2.ZERO
var _knock_t := 0.0
var _clock := 0.0
var _battle: Node
var _busy := false ## havia algo desenhado no passo anterior
var _warm := 2
var _pool := PackedVector4Array()
var _quad := PackedVector2Array()
var _uv := PackedVector2Array()
var _col := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])


func setup(mechanic: Node, a: GymArena) -> void:
	mech = mechanic
	arena = a
	name = "FrostMovesArt"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_pool.resize(POOLS)
	_quad.resize(4)
	_uv.resize(4)
	_gale_mat = ShaderMaterial.new()
	_gale_mat.shader = GALE_SHADER
	_gale_mat.set_shader_parameter("motifs", MOTIFS)
	_zero_mat = ShaderMaterial.new()
	_zero_mat.shader = ZERO_SHADER
	_zero_mat.set_shader_parameter("fern", FERN)
	_zero = _layer("FrostZero", -2, _draw_zero, _zero_mat)
	_seam = _layer("FrostSeam", -2, _draw_seam, null)
	_gale = _layer("FrostGale", -2, _draw_gale, _gale_mat)
	_top = _layer("FrostSigns", 5, _draw_top, null)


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


# ---------------------------------------------------------------- o que a mecânica avisa

func stage(on: bool) -> void:
	staged = on
	set_process(on)
	if not on:
		clear()


## A rajada bateu: guarda a faixa deste instante.
func gust() -> void:
	_read_gale()
	_gale_age = 0.0


func zero_hit() -> void:
	_zero_age = 0.0


func knock(at: Vector2) -> void:
	_knock_at = at
	_knock_t = KNOCK_S


func storm(on: bool) -> void:
	if on:
		_storm_hold = STORM_HOLD
	else:
		_storm_out = 0.0


func clear() -> void:
	_gale_age = 99.0
	_zero_age = 99.0
	_storm_hold = 0.0
	_knock_t = 0.0
	_redraw()


## Um passo: no tique da mecânica na luta, no _process na entrada.
func step(delta: float) -> void:
	_clock = fposmod(_clock + delta, 600.0)
	_gale_age += delta
	_zero_age += delta
	_storm_out += delta
	_storm_hold = maxf(0.0, _storm_hold - delta)
	_knock_t = maxf(0.0, _knock_t - delta)
	var white := bool(mech.get("white"))
	var z := 5 if white else -2
	if _gale.z_index != z:
		_gale.z_index = z
		_zero.z_index = z
		_seam.z_index = z
	var on := _any()
	if on or _busy or _warm > 0:
		_redraw()
	_busy = on


func _process(delta: float) -> void:
	step(delta)


func _any() -> bool:
	if float(mech.get("_gale_t")) > 0.0 or float(mech.get("_zero_t")) > 0.0 or float(mech.get("_white_t")) > 0.0:
		return true
	if _gale_age < GALE_S or _zero_age < ZERO_ACT + ZERO_ECHO or _storm_hold > 0.0 or _storm_out < STORM_OUT or _knock_t > 0.0:
		return true
	for i in (mech.get("walls") as Array).size():
		if _seam_v(i) > 0.0:
			return true
	return _down() != null


func _redraw() -> void:
	_gale.queue_redraw()
	_zero.queue_redraw()
	_seam.queue_redraw()
	_top.queue_redraw()


func _body() -> Node2D:
	var b: Variant = mech.get("_body")
	return b as Node2D if is_instance_valid(b) else null


func _hero() -> Node2D:
	var p: Variant = mech.get("_player")
	return p as Node2D if is_instance_valid(p) else null


## O corpo, se está caído depois de bater numa muralha. Vem da luta: `_body` da mecânica só existe depois do primeiro
## golpe de arena, e ele pode cair antes.
func _down() -> Node2D:
	if _battle == null or not is_instance_valid(_battle):
		_battle = get_tree().get_first_node_in_group("gym_fight")
	var brain: Variant = _battle.get("brain") if _battle != null else null
	if not is_instance_valid(brain) or not (brain as GymMon).knocked:
		return null
	var b: Variant = (brain as GymMon).body
	return b as Node2D if is_instance_valid(b) else null


## A vista atual no mundo, com folga.
func _view() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	var size := get_viewport().get_visible_rect().size / (cam.zoom if cam != null else Vector2.ONE)
	var mid := cam.get_screen_center_position() if cam != null else arena.center
	return Rect2(mid - size * 0.5, size).grow(12.0)


## Na nevasca o desenho do piso passa por cima de quem anda: o shader deixa uma janela em volta do jogador.
func _window(mat: ShaderMaterial, z: int) -> void:
	var player := _hero()
	mat.set_shader_parameter("hero", Vector3(player.global_position.x, player.global_position.y - 14.0, 26.0) if player != null and z > 0 else Vector3.ZERO)


func _put(on: Node2D, slot: float) -> void:
	var o := on.global_position
	for k in 4:
		_quad[k] -= o
	_uv.fill(Vector2(slot, 0.0))
	on.draw_primitive(_quad, _col, _uv)


func _put_rect(on: Node2D, r: Rect2, slot: float) -> void:
	_quad[0] = r.position
	_quad[1] = Vector2(r.end.x, r.position.y)
	_quad[2] = r.end
	_quad[3] = Vector2(r.position.x, r.end.y)
	_put(on, slot)


## Aquecimento: 2 px que o shader descarta (slot 1), para ele compilar antes do primeiro aviso.
func _warm_up(on: Node2D) -> void:
	if _warm > 0:
		_warm -= 1
		_put_rect(on, Rect2(_view().get_center(), Vector2(2, 2)), 1.0)


# ---------------------------------------------------------------- rajada

func _read_gale() -> void:
	var from: Vector2 = mech.get("_gale_from")
	var dir: Vector2 = mech.get("_gale_dir")
	var reach := float(mech.get("_gale_len"))
	_gale_was = Vector4(from.x, from.y, dir.x, dir.y)
	_gale_shape = Vector4(float(mech.get("_gale_w")), reach, 1.0 if _stopper(from + dir * reach) >= 0 else 0.0, 0.0)


## A muralha de pé em que a faixa para (na entrada, a que o FrostArenaArt mostra). −1: nenhuma.
func _stopper(end: Vector2) -> int:
	var left: PackedFloat32Array = mech.get("wall_left")
	var boxes: Array = mech.get("wall_box")
	var shown: PackedInt32Array = (mech.get("art") as FrostArenaArt).wall_show
	for i in boxes.size():
		if (left[i] > 0.0 or shown[i] == FrostArenaArt.WHOLE or shown[i] == FrostArenaArt.CRACKED) and (boxes[i] as Rect2).grow(18.0).has_point(end):
			return i
	return -1


func _draw_gale() -> void:
	var t := float(mech.get("_gale_t"))
	var beat := Vector4(0.0, 0.0, _clock, 0.0)
	if t > 0.0:
		_read_gale()
		beat.y = clampf(1.0 - t / maxf(gale_tele, 0.01), 0.0, 1.0)
	elif _gale_age < GALE_S:
		beat.x = 1.0
		beat.y = _gale_age
	else:
		_warm_up(_gale)
		return
	_window(_gale_mat, _gale.z_index)
	_gale_mat.set_shader_parameter("lane", _gale_was)
	_gale_mat.set_shader_parameter("shape", _gale_shape)
	_gale_mat.set_shader_parameter("beat", beat)
	var a := Vector2(_gale_was.x, _gale_was.y)
	var d := Vector2(_gale_was.z, _gale_was.w)
	var side := d.orthogonal() * (_gale_shape.x * 0.5 + 56.0)
	var b := a + d * (_gale_shape.y + 16.0)
	a -= d * 6.0
	_quad[0] = a + side
	_quad[1] = b + side
	_quad[2] = b - side
	_quad[3] = a - side
	_put(_gale, 0.0)


# ---------------------------------------------------------------- Zero Absoluto e nevasca

func _draw_zero() -> void:
	var t := float(mech.get("_zero_t"))
	var white_t := float(mech.get("_white_t"))
	var beat := Vector4(0.0, 0.0, _clock, 1.0 if bool(mech.get("white")) else 0.0)
	var open := arena.radius - ArenaGrid.RING
	var body := _body()
	var at := body.global_position if body != null else arena.center + Vector2(arena.gym.enter * float(GymArena.TILE))
	if t > 0.0:
		beat.y = clampf(1.0 - t / maxf(zero_tele, 0.01), 0.0, 0.999)
		_read_pools()
	elif _zero_age < ZERO_ACT:
		beat.x = 1.0
		beat.y = _zero_age
	elif _zero_age < ZERO_ACT + ZERO_ECHO:
		beat.x = 2.0
		beat.y = (_zero_age - ZERO_ACT) / ZERO_ECHO
	elif white_t > 0.0 or _storm_hold > 0.0 or _storm_out < STORM_OUT:
		beat.x = 4.0 if _storm_out < STORM_OUT else 3.0
		beat.y = _storm_out / STORM_OUT if beat.x > 3.5 else clampf(1.0 - white_t / maxf(white_tele, 0.01), 0.0, 1.0)
		var player := _hero()
		at = player.global_position if player != null else arena.center
	else:
		_warm_up(_zero)
		return
	_window(_zero_mat, _zero.z_index)
	_zero_mat.set_shader_parameter("src", Vector4(at.x, at.y, open, 0.0))
	_zero_mat.set_shader_parameter("mid", arena.center)
	_zero_mat.set_shader_parameter("beat", beat)
	_put_rect(_zero, _view(), 0.0)


## As poças abertas de agora e o limite do abrigo de cada uma (a conta de arena_frost.shelter_of).
func _read_pools() -> void:
	var mids: PackedVector2Array = mech.get("pool_at")
	var rads: PackedFloat32Array = mech.get("pool_r")
	var reach := float(mech.get("_zero_reach"))
	var n := 0
	for k in mini(mids.size(), POOLS):
		if bool(mech.call("pool_open", k)):
			_pool[n] = Vector4(mids[k].x, mids[k].y, rads[k] + reach, 0.0)
			n += 1
	_zero_mat.set_shader_parameter("pool", _pool)
	_zero_mat.set_shader_parameter("pools", n)


# ---------------------------------------------------------------- muralha que vai subir

## Quanto do aviso da muralha `i` já passou (0: sem aviso). Na entrada, o valor que ela pôs na GymArena.
func _seam_v(i: int) -> float:
	var left := (mech.get("wall_warn") as PackedFloat32Array)[i]
	if left > 0.0:
		return clampf(1.0 - left / maxf(wall_tele, 0.01), 0.02, 1.0)
	return arena.warn_of((mech.get("walls") as Array)[i]) if staged else 0.0


## A junta se abre: o contorno exato da área que fecha, em traços de brasa, e dentes de gelo que rompem o basalto do meio
## para as pontas, em quatro alturas.
func _draw_seam() -> void:
	var boxes: Array = mech.get("wall_box")
	var o := _seam.global_position
	var fr := int(_clock * FPS)
	for i in boxes.size():
		var v := _seam_v(i)
		if v <= 0.0:
			continue
		var box: Rect2 = boxes[i]
		var hot := v > 0.72 and fr % 2 == 0
		_dashes(box, HOT_L if hot else HOT, fr)
		var lying := box.size.x > box.size.y
		var span := box.size.x if lying else box.size.y
		var n := int(span / 40.0)
		for k in n:
			var far := absf(float(k) + 0.5 - float(n) * 0.5) / (float(n) * 0.5)
			var h := clampi(int((v * 1.7 - far * 0.7) * 4.0), 0, 3)
			var along := (float(k) + 0.5) * span / float(n)
			var jig := 2.0 if h > 0 and fr % 4 == k % 4 else 0.0
			for row in (2 if not lying else 1): # de pé a junta tem duas fileiras, desencontradas
				var p := box.position + (Vector2(along, box.size.y * 0.5) if lying else Vector2(box.size.x * (0.3 if row == 0 else 0.72), along + float(row) * 18.0 - 9.0))
				_sign(_seam, p + Vector2(jig, -14.0), S_TOOTH + h + (4 if (k + row) % 2 == 1 else 0), o)


func _dashes(r: Rect2, c: Color, fr: int) -> void:
	var o := _seam.global_position
	var x := r.position.x
	while x < r.end.x:
		var w := minf(16.0, r.end.x - x)
		for y: float in [r.position.y, r.end.y - 4.0]:
			_seam.draw_rect(Rect2(Vector2(x, y) - o - Vector2(2, 2), Vector2(w - 2.0, 8.0)), HOT_INK)
			_seam.draw_rect(Rect2(Vector2(x + (2.0 if fr % 4 < 2 else 0.0), y) - o, Vector2(w - 6.0, 4.0)), c)
		x += 20.0
	var y0 := r.position.y
	while y0 < r.end.y:
		var h := minf(16.0, r.end.y - y0)
		for x0: float in [r.position.x, r.end.x - 4.0]:
			_seam.draw_rect(Rect2(Vector2(x0, y0) - o - Vector2(2, 2), Vector2(8.0, h - 2.0)), HOT_INK)
			_seam.draw_rect(Rect2(Vector2(x0, y0 + (2.0 if fr % 4 < 2 else 0.0)) - o, Vector2(4.0, h - 6.0)), c)
		y0 += 20.0


# ---------------------------------------------------------------- sinais por cima

## Célula `cell` centrada em `at` (mundo), presa à grade de arte.
func _sign(on: Node2D, at: Vector2, cell: int, o: Vector2) -> void:
	var p := (at / 2.0).floor() * 2.0 - o
	on.draw_texture_rect_region(SIGNS, Rect2(p - Vector2(CELL, CELL), Vector2(CELL, CELL) * 2.0),
			Rect2(float(cell % 8) * CELL, float(cell / 8) * CELL, CELL, CELL))


static func _dir16(d: Vector2) -> int:
	return posmod(roundi(d.angle() / (TAU / 16.0)), 16)


func _draw_top() -> void:
	var fr := int(_clock * FPS)
	var o := _top.global_position
	# A muralha que segura a rajada leva o escudo: atrás dela é abrigo.
	if float(mech.get("_gale_t")) > 0.0 and _gale_shape.z > 0.5:
		var end := Vector2(_gale_was.x, _gale_was.y) + Vector2(_gale_was.z, _gale_was.w) * (_gale_shape.y + 34.0)
		_sign(_top, end + Vector2(0.0, -46.0 - (2.0 if fr % 8 < 4 else 0.0)), S_SHIELD + (1 if fr % 8 < 2 else 0), o)
	if float(mech.get("_zero_t")) > 0.0:
		_draw_shelter(fr, o)
	if _knock_t > 0.0:
		_draw_knock(o)
	var down := _down()
	if down != null:
		_draw_dizzy(down, fr, o)


## Zero Absoluto: um escudo em cada poça aberta. Sem abrigo, a seta em volta do jogador leva à mais perto, e a gota na borda
## da tela a mostra quando está fora da vista; abrigado, o escudo com o visto fica sobre ele.
func _draw_shelter(fr: int, o: Vector2) -> void:
	var mids: PackedVector2Array = mech.get("pool_at")
	var view := _view().grow(-12.0)
	var inner := view.grow_individual(-30.0, -110.0, -30.0, -90.0)
	var player := _hero()
	var safe := int(mech.call("shelter_of", player.global_position)) if player != null else -1
	var rads: PackedFloat32Array = mech.get("pool_r")
	var best := -1
	var best_d := INF
	for k in mids.size():
		if not bool(mech.call("pool_open", k)):
			continue
		if player != null:
			var d := player.global_position.distance_to(mids[k]) - rads[k]
			if d < best_d:
				best_d = d
				best = k
		if k != safe:
			_sign(_top, mids[k] + Vector2(0.0, -4.0 if fr % 8 < 4 else 0.0), S_SHIELD + (1 if fr % 8 < 2 else 0), o)
	if player == null or staged:
		return
	if safe >= 0:
		_sign(_top, player.global_position + Vector2(0.0, -86.0), S_SHIELD + 2, o)
		return
	if best < 0:
		return
	var to := mids[best] - player.global_position
	_sign(_top, player.global_position + Vector2(0.0, -20.0) + to.normalized() * (62.0 + (6.0 if fr % 6 < 3 else 0.0)), S_SAFE + _dir16(to), o)
	if not inner.has_point(mids[best]):
		var away := mids[best] - view.get_center()
		var lim := view.size * 0.5 - ARROW_PAD
		var at := view.get_center() + away * minf(1.0, minf(lim.x / maxf(absf(away.x), 1.0), lim.y / maxf(absf(away.y), 1.0)))
		_sign(_top, at + away.normalized() * (4.0 if fr % 6 < 3 else 0.0), S_POOL + _dir16(away), o)


## A batida na muralha: a estrela, a coroa de lascas e os blocos em arco.
func _draw_knock(o: Vector2) -> void:
	var age := KNOCK_S - _knock_t
	var hit := _knock_at - Vector2(0.0, 34.0)
	for k in 9:
		var a := TAU * float(k) / 9.0 + 0.4
		var r := 30.0 + 120.0 * age
		_sign(_top, hit + Vector2(cos(a) * r, sin(a) * r * 0.6 - sin(minf(age / 0.7, 1.0) * PI) * 50.0 + 34.0 * age), S_CHIP + k % 2, o)
	if age < 0.34:
		_sign(_top, hit, S_BURST + mini(3, int(age * FPS)), o)


## Caído: três estrelas rodam sobre a cabeça e blocos de gelo ficam em volta do corpo.
func _draw_dizzy(b: Node2D, fr: int, o: Vector2) -> void:
	var feet := b.global_position
	for k in 4:
		_sign(_top, feet + Vector2([-46.0, -20.0, 30.0, 52.0][k], [2.0, 14.0, 12.0, -4.0][k]), S_CHIP + k % 2, o)
	for k in 3:
		var a := TAU * (float(k) / 3.0 + float(fr % 18) / 18.0)
		_sign(_top, feet + Vector2(cos(a) * 40.0, -112.0 + sin(a) * 12.0), S_DIZZY + (1 if (fr / 2 + k) % 3 == 0 else 0), o)
