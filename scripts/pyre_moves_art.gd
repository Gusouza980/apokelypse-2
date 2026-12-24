class_name PyreMovesArt
extends Node2D

## Desenho dos GOLPES da arena na luta do Moltres (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S4g) e dos sinais do
## corpo dele. Filho da GymArena, criado por arena_pyre.gd, que continua dona do estado, das regras e do dano; aqui só se lê
## (`mech`) e se guarda o que é de desenho: idades do golpe e do eco. O chão (aviso, fogo, cinza, colunas, sombra e luz do
## Sol, onda do Incêndio, brasa) é do PyreArenaArt.
## - Trilha de Fogo: três avezinhas de fogo nascem no peito dele e correm as trilhas; onde passam, a célula acende;
## - Colunas de Lava: uma pena por coluna, em leque sobre ele; cada uma voa e crava no encaixe quando a coluna sobe;
## - Vento das Asas: rajadas em seta na direção do empurrão, divisas do jogador até a coluna e a área dela que queima;
## - Incêndio: ele sobe puxando as brasas da arena, cresce em labaredas e bate no chão;
## - Sol Descendente: o sol (assets/vfx/pyre_sun.png) desce em cima do sol de cobre;
## - Exposto: asas apagadas (shaders/pyre_body.gdshader), corpo no chão, fumaça e mira; Renascido: fogo violeta.
## Camadas fixas, sem nó por golpe: `_low` (z −2) embaixo de quem anda, `_back` (z 0) atrás dele, `_air` e `_sky` (z 5) por
## cima, `_marks` (z −2) e `_top` (z 5) sem shader. Um carimbo é um draw_primitive com os dados no vértice (pyre_stamp).
## Os golpes do motor comum (voo, lâminas, mergulho, onda, chuva) são do LegendHazardArt (gym_pyre.gdshaderinc).

const MOTIFS := preload("res://assets/vfx/pyre_motifs.png")
const SIGNS := preload("res://assets/vfx/pyre_signs.png")
const SUN := preload("res://assets/vfx/pyre_sun.png")
const STAMP_SHADER := preload("res://shaders/pyre_stamp.gdshader")
const SHEET_SHADER := preload("res://shaders/pyre_sheet.gdshader")
const BODY_SHADER := preload("res://shaders/pyre_body.gdshader")
const FPS := 12.0
const CELL := 32.0
const SUN_CELL := 200.0
const SUN_SIZES := 5
const SUN_HIGH := 380.0 ## px acima do centro em que o sol aparece, se couber na tela
const SUN_TOP := 170.0 ## ele nasce pelo menos isto abaixo do alto da tela (a HUD fica em cima)
const SUN_LOW := 90.0
const SUN_ECHO := 0.6
const ARROW_PAD := Vector2(52, 112) ## px entre o sinal e a borda (a HUD ocupa em cima e embaixo)
const FLIGHT_S := 0.62 ## voo da pena até o encaixe
const RELIGHT_S := 0.5 ## fim do Exposto: as asas reacendem do peito para as pontas
const GUSTS := 26
const GUST_GAP := 46.0
const EMBERS := 44
const BEAT_S := 0.5 ## entre dois tapas de asa do vento
const LIFT_INFERNO := 44.0
const LIFT_SUN := 26.0
const SAFE_EVERY := 6 ## tiques entre duas buscas da cinza mais perto
const C_INK := Color("1a0c14")
const C_HOT := Color("fa4894")
const C_HOT_L := Color("ffe6f2")
const C_AIM := Color("ffffff")
## Células do atlas (tools/make_pyre_motifs.py --consts) e rampas de pyre_moves_common.gdshaderinc.
enum { POW = 8, POW_O = 11, BIRD = 44, CHICK = 46, CUT = 51, PLUME = 55, CINDER = 64, CINDER_S = 65, GUST = 66, CHEV = 68, WINGBEAT = 69,
	FLAME = 72, RAY = 74, SMOKE = 75, SPARK = 78, PLUME_S = 79, MOTE = 80 }
enum { FIRE, WARN, WIND, COAL, SURGE, FUME, VIOLET }
enum { FULL, GHOST, BRIGHT, SHADE }
## Células de pyre_signs.png.
enum { S_ASH = 0, S_SHADE = 2, S_SAFE = 4, S_ARROW = 8, S_EDGE_ASH = 24, S_EDGE_SHADE = 40 }

var mech: Node
var arena: GymArena
## Checks.
var wings_out := false ## asas apagadas agora
var reborn_look := false
var _low: Node2D
var _back: Node2D
var _air: Node2D
var _sky: Node2D
var _marks: Node2D
var _top: Node2D
var _warm_node: Node2D
var _sky_mat: ShaderMaterial
var _body_mat: ShaderMaterial
var _body_of: Node2D
var _run: Node
var _sprite: PmdSprite
var _clock := 0.0
var _busy := false
var _warm := 3
# Trilha de Fogo
var _tr_age := 99.0
var _tr_from := Vector2.ZERO
var _tr_ang := PackedFloat32Array([0, 0, 0, 0, 0])
var _tr_n := 0
var _tr_tele := 1.0
var _tr_len := 0.0
var _tr_speed := 900.0
# Colunas: quanto falta para a pena de cada encaixe chegar (≤ 0: nenhuma) e o eco da cravada
var _pl_left := PackedFloat32Array()
var _pl_hit := PackedFloat32Array()
var _pl_rank := PackedInt32Array()
# Vento
var _gale_tele := 0.8
var _gale_i := -1
var _gale_age := 99.0
var _gale_beat := 0.0
# Incêndio e Sol
var _inf_tele := 3.2
var _inf_n := 0
var _inf_age := 99.0
var _sun_tele := 3.8
var _sun_n := 0
var _sun_age := 99.0
var _safe_at := Vector2.INF
var _safe_wait := 0
var _quad := PackedVector2Array()
var _uv := PackedVector2Array()
var _col := PackedColorArray()


func setup(mechanic: Node, a: GymArena) -> void:
	mech = mechanic
	arena = a
	name = "PyreMovesArt"
	process_mode = Node.PROCESS_MODE_ALWAYS # o fim da corrida para a árvore com o golpe no meio
	_quad.resize(4)
	_uv.resize(4)
	_col.resize(4)
	var n := (mech.get("columns") as Array).size()
	_pl_left.resize(n)
	_pl_hit.resize(n)
	_pl_hit.fill(99.0)
	_pl_rank.resize(n)
	var stamp := ShaderMaterial.new()
	stamp.shader = STAMP_SHADER
	stamp.set_shader_parameter("motifs", MOTIFS)
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SHEET_SHADER
	_marks = _layer("PyreMarks", -2, _draw_marks, null)
	_low = _layer("PyreLow", -2, _draw_low, stamp)
	_back = _layer("PyreBack", 0, _draw_back, stamp)
	_sky = _layer("PyreSky", 5, _draw_sky, _sky_mat)
	_air = _layer("PyreAir", 5, _draw_air, stamp)
	_top = _layer("PyreSigns", 5, _draw_top, null)
	# O shader do corpo compila aqui, na montagem da arena, e não quando as asas apagam pela primeira vez.
	var warm := ShaderMaterial.new()
	warm.shader = BODY_SHADER
	_warm_node = _layer("PyreWarm", -3, _draw_warm, warm)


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

func wildfire(from: Vector2, aim: float, mv: Gyms.Move, tele: float) -> void:
	_tr_age = 0.0
	_tr_from = from
	_tr_n = clampi(mv.n, 1, _tr_ang.size())
	for k in _tr_n:
		_tr_ang[k] = aim + (float(k) - float(_tr_n - 1) * 0.5) * mv.spread
	_tr_tele = tele
	_tr_len = mv.len
	_tr_speed = maxf(mv.speed, 1.0)


## A coluna `i` vai subir em `secs` s: a pena dela sai do leque e chega junto.
func call_column(i: int, secs: float, rank: int) -> void:
	_pl_left[i] = secs
	_pl_rank[i] = rank


func gale(i: int, tele: float) -> void:
	_gale_i = i
	_gale_tele = tele
	_gale_age = 0.0
	_gale_beat = 0.0


func inferno(tele: float) -> void:
	_inf_tele = tele
	_safe_wait = 0


func sunfall(tele: float) -> void:
	_sun_tele = tele


## Tira tudo o que é de golpe e devolve o corpo (brasa, vitória, derrota).
func clear() -> void:
	_tr_age = 99.0
	_gale_age = 99.0
	_inf_age = 99.0
	_sun_age = 99.0
	_pl_left.fill(0.0)
	_pl_hit.fill(99.0)
	_inf_n = int(mech.get("infernos"))
	_sun_n = int(mech.get("suns"))
	_wings(false, 0.0)
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.look_lock = -1
	var brain := _brain()
	if brain != null:
		brain.art_lift = 0.0
	_redraw()


## Nada de golpe em cena? (checks)
func idle() -> bool:
	return not visible or (not _any() and not wings_out)


## Vitória ou derrota: os golpes saem de cena de vez (a mecânica pode ter parado no meio de um).
func _process(_delta: float) -> void:
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run")
		return
	if bool(_run.get("won")) or str(_run.get("state")) == "over":
		clear()
		visible = false
		set_process(false)


func step(delta: float) -> void:
	if not visible:
		return
	_clock = fposmod(_clock + delta, 600.0)
	_tr_age += delta
	_gale_age += delta
	_inf_age += delta
	_sun_age += delta
	for i in _pl_left.size():
		_pl_hit[i] += delta
		if _pl_left[i] > 0.0:
			_pl_left[i] -= delta
			if _pl_left[i] <= 0.0:
				_pl_hit[i] = 0.0
	if int(mech.get("infernos")) != _inf_n:
		_inf_n = int(mech.get("infernos"))
		_inf_age = 0.0
	if int(mech.get("suns")) != _sun_n:
		_sun_n = int(mech.get("suns"))
		_sun_age = 0.0
	_body_step(delta)
	if float(mech.get("inferno_t")) > 0.0:
		_safe_wait -= 1
		if _safe_wait <= 0:
			_safe_wait = SAFE_EVERY
			_find_ash()
	var on := _any() or wings_out or reborn_look
	if on or _busy or _warm > 0:
		_redraw()
	_busy = on


func _any() -> bool:
	if _tr_age < _tr_tele + _tr_len / _tr_speed + 0.4 or _inf_age < 0.5 or _sun_age < SUN_ECHO:
		return true
	if float(mech.get("gale_t")) > 0.0 or float(mech.get("inferno_t")) > 0.0 or float(mech.get("sun_t")) > 0.0:
		return true
	for i in _pl_left.size():
		if _pl_left[i] > 0.0 or _pl_hit[i] < 0.4:
			return true
	var brain := _brain()
	return brain != null and brain._dash_phase == 2


func _redraw() -> void:
	_marks.queue_redraw()
	_low.queue_redraw()
	_back.queue_redraw()
	_air.queue_redraw()
	_sky.queue_redraw()
	_top.queue_redraw()


func _brain() -> GymMon:
	var b: Variant = mech.get("_brain")
	return b as GymMon if is_instance_valid(b) else null


func _body() -> Node2D:
	var b: Variant = mech.get("_body")
	return b as Node2D if is_instance_valid(b) else null


func _hero() -> Node2D:
	var p: Variant = mech.get("_player")
	return p as Node2D if is_instance_valid(p) else null


# ---------------------------------------------------------------- o corpo dele

func _body_step(delta: float) -> void:
	var body := _body()
	var brain := _brain()
	if body == null or brain == null:
		return
	if body != _body_of:
		_body_of = body
		_dress(body)
	var ember := float(mech.get("ember")) > 0.0
	reborn_look = bool(mech.get("reborn")) and not ember and float(body.get("hp")) > 0.0
	brain.rage_tint = not reborn_look
	var out := brain.exposed() and not ember
	_wings(out, clampf(1.0 - brain._op_t / RELIGHT_S, 0.0, 1.0) if out else 0.0)
	if _sprite != null and is_instance_valid(_sprite): # olha para onde voa, não para o jogador que ficou para trás
		if brain._dash_phase != 0:
			_sprite.look_lock = PmdSprite.dir_from_angle(brain._dash_dir.angle())
		elif not out:
			_sprite.look_lock = -1
	var lift := 0.0
	var t := float(mech.get("inferno_t"))
	if t > 0.0:
		lift = floorf(clampf((1.0 - t / _inf_tele) * 1.4, 0.0, 1.0) * 6.0) / 6.0 * LIFT_INFERNO
	elif float(mech.get("sun_t")) > 0.0:
		lift = floorf(clampf((1.0 - float(mech.get("sun_t")) / _sun_tele) * 4.0, 0.0, 1.0) * 4.0) / 4.0 * LIFT_SUN
	brain.art_lift = snappedf(lift, 2.0)
	if float(mech.get("gale_t")) > 0.0 and float(mech.get("gale_warn")) <= 0.0:
		_gale_beat -= delta
		if _gale_beat <= 0.0:
			_gale_beat = BEAT_S
			body.call("play_attack", "Shoot", 1.8)


## Troca só o shader do material que o sprite já tem: os parâmetros de profundidade ficam.
func _dress(body: Node2D) -> void:
	_sprite = body.get_node_or_null("Sprite") as PmdSprite
	if _sprite == null:
		return
	_body_mat = _sprite.material as ShaderMaterial
	if _body_mat == null:
		_body_mat = ShaderMaterial.new()
		_sprite.material = _body_mat
		_body_mat.set_shader_parameter("above", true)
	_body_mat.shader = BODY_SHADER


func _wings(out: bool, relight: float) -> void:
	if _sprite == null or not is_instance_valid(_sprite) or _body_mat == null:
		wings_out = false
		return
	if out != wings_out:
		wings_out = out
		if out:
			_sprite.hold_frame("Idle", 3) # asas caídas em volta do corpo
		else:
			_sprite.release_frame()
	_body_mat.set_shader_parameter("mode", 1 if out else (2 if reborn_look else 0))
	_body_mat.set_shader_parameter("reborn", reborn_look)
	_body_mat.set_shader_parameter("relight", floorf(relight * 6.0) / 6.0)
	_body_mat.set_shader_parameter("frame", floorf(_clock * FPS))


# ---------------------------------------------------------------- carimbo

func _view() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	var size := get_viewport().get_visible_rect().size / (cam.zoom if cam != null else Vector2.ONE)
	var mid := cam.get_screen_center_position() if cam != null else arena.center
	return Rect2(mid - size * 0.5, size)


## Motivo `id` centrado em `at` (mundo), apontado para `ang`, na rampa `ramp`; `gone` 0..1 o desfaz em pontilhado.
func _stamp(on: Node2D, at: Vector2, ang: float, id: int, ramp: int, mode := FULL, gone := 0.0) -> void:
	var p := at - on.global_position
	_quad[0] = p + Vector2(-92, -92)
	_quad[1] = p + Vector2(92, -92)
	_quad[2] = p + Vector2(92, 92)
	_quad[3] = p + Vector2(-92, 92)
	_uv.fill(p)
	_col.fill(Color(fposmod(ang / TAU, 1.0), float(id) / 128.0, float(ramp + 8 * mode) / 32.0, gone))
	on.draw_primitive(_quad, _col, _uv)


## Aquecimento: um carimbo que o shader descarta inteiro, na montagem da arena.
func _warm_up(on: Node2D) -> void:
	if _warm > 0:
		_warm -= 1
		_stamp(on, _view().get_center(), 0.0, SPARK, FIRE, FULL, 1.0)


func _draw_warm() -> void:
	_warm_node.draw_texture_rect_region(SIGNS, Rect2(_view().get_center() - _warm_node.global_position, Vector2(2, 2)), Rect2(168, 0, 2, 2))


func _fr() -> int:
	return int(_clock * FPS)


static func _h(a: int, b: int) -> float:
	return PmdHash.unit(a, b, 977)


# ---------------------------------------------------------------- embaixo de quem anda

func _draw_low() -> void:
	_warm_up(_low)
	var fr := _fr()
	var body := _body()
	var brain := _brain()
	if body != null and brain != null:
		# a sombra dele no chão: no voo rasante, embaixo do corpo; no ar, menor conforme sobe
		if brain._dash_phase == 2:
			_stamp(_low, body.global_position, brain._dash_dir.angle(), BIRD + (fr & 1), FIRE, SHADE)
		elif brain.art_lift > 6.0:
			_stamp(_low, body.global_position + Vector2(0, 8), PI * 0.5, BIRD + ((fr / 2) & 1), FIRE, SHADE)
	if float(mech.get("inferno_t")) > 0.0 and body != null:
		_draw_inhale(body, fr)
	if float(mech.get("gale_t")) > 0.0:
		_draw_wind(fr)


## Incêndio: as brasas da arena correm em espiral para ele, cada vez mais.
func _draw_inhale(body: Node2D, _fr_now: int) -> void:
	var u := 1.0 - float(mech.get("inferno_t")) / _inf_tele
	var q := floorf(_clock * FPS) / FPS
	var mid := body.global_position - Vector2(0.0, 40.0 + _brain_lift())
	for k in int(float(EMBERS) * clampf(u * 1.6, 0.25, 1.0)):
		var ph := fposmod(_h(k, 1) + q * (0.45 + 0.35 * _h(k, 2)), 1.0)
		var r := 480.0 * (1.0 - ph) + 40.0
		var a := TAU * _h(k, 3) + ph * 1.5
		_stamp(_low, mid + Vector2(cos(a) * r, sin(a) * r * 0.8), a + PI + 0.5, MOTE, FIRE, FULL, 0.45 if ph < 0.12 else 0.0)


func _brain_lift() -> float:
	var brain := _brain()
	return brain.art_lift if brain != null else 0.0


## Vento: rajadas em seta na tela inteira, na direção do empurrão. No aviso, só o contorno delas, devagar.
func _draw_wind(fr: int) -> void:
	var dir: Vector2 = mech.get("gale_dir")
	var side := dir.orthogonal()
	var ang := dir.angle()
	var blow := float(mech.get("gale_warn")) <= 0.0
	var end := float(mech.get("gale_t")) < 0.2
	var q := floorf(_clock * FPS) / FPS
	var mid := _view().get_center()
	var along_l := 1700.0
	var wide := GUST_GAP * float(GUSTS)
	for k in GUSTS:
		if not blow and k % 3 != 0:
			continue
		var x := fposmod(_h(k, 11) * along_l + q * (820.0 if blow else 260.0) * (0.85 + 0.3 * _h(k, 12)) - mid.dot(dir), along_l) - along_l * 0.5
		var y := fposmod(float(k) * GUST_GAP + _h(k, 13) * 24.0 - mid.dot(side), wide) - wide * 0.5
		_stamp(_low, mid + dir * x + side * y, ang, GUST + (k & 1), WIND, FULL if blow else GHOST, 0.5 if end else 0.0)
	var player := _hero()
	if player == null:
		return
	var p := player.global_position
	# do jogador até a coluna: para onde ele vai se não andar contra
	if _gale_i >= 0:
		var box: Rect2 = (mech.get("col_box") as Array)[_gale_i]
		var dist := p.distance_to(box.get_center()) - 62.0
		var x := 58.0 + float(fr % 4) * 12.0
		var n := 0
		while x < dist and n < 12:
			_stamp(_low, p + dir * x, ang, CHEV, WARN, (BRIGHT if (n + fr / 2) % 3 == 0 else FULL) if blow else GHOST)
			x += 48.0
			n += 1
	if blow: # os pés dele arrastam: dois sulcos e a poeira que sobra
		_stamp(_low, p - dir * 44.0 - side * 9.0, ang + PI, CUT, WIND)
		_stamp(_low, p - dir * 44.0 + side * 9.0, ang + PI, CUT, WIND)
		for k in 2:
			var ph := (fr + k * 3) % 6
			_stamp(_low, p - dir * (24.0 + float(ph) * 14.0) + side * (8.0 if k == 0 else -8.0), 0.0, SMOKE + ph / 2, FUME, FULL, float(ph) / 9.0)


# ---------------------------------------------------------------- atrás dele

func _draw_back() -> void:
	var body := _body()
	if body == null or not body.visible:
		return
	var fr := _fr()
	var foot := body.global_position - Vector2(0.0, _brain_lift())
	var inf := float(mech.get("inferno_t"))
	if inf > 0.0:
		# as labaredas crescem atrás dele, do corpo para as pontas das asas
		var u := floorf((1.0 - inf / _inf_tele) * 6.0) / 6.0
		var ramp := VIOLET if reborn_look else FIRE
		for k in 13:
			var a := -PI * 0.5 + (float(k) - 6.0) * 0.27
			var r := 0.45 + 0.55 * u + (0.08 if (fr + k * 2) % 4 < 2 else 0.0)
			_stamp(_back, foot + Vector2(cos(a) * 134.0 * r, -62.0 + sin(a) * 94.0 * r), a, FLAME + ((fr / 2 + k) & 1), ramp)
	elif reborn_look and not wings_out:
		for k in 5:
			var x := float(k) - 2.0
			var ph := (fr + k * 5) % 9
			_stamp(_back, foot + Vector2(x * 44.0, -42.0 - absf(x) * 10.0 - float(ph) * 8.0), -PI * 0.5 + x * 0.1, FLAME + ((fr / 2 + k) & 1), VIOLET, FULL, float(ph) / 10.0)


# ---------------------------------------------------------------- por cima

func _draw_air() -> void:
	_warm_up(_air)
	var fr := _fr()
	var body := _body()
	_draw_trail(fr)
	_draw_plumes(body, fr)
	if float(mech.get("gale_t")) > 0.0 and body != null:
		_draw_beats(body)
	if _inf_age < 0.5 and body != null:
		_draw_slam(body.global_position)
	if float(mech.get("sun_t")) > 0.0 and body != null:
		_draw_feed(body, fr)
	if _sun_age < SUN_ECHO:
		_draw_sunburst()
	if wings_out and body != null:
		# fumaça das duas asas: é o que resta do fogo
		for k in 6:
			var ph := (fr + k * 5) % 14
			var x := (float(k) - 2.5) * 40.0
			_stamp(_air, body.global_position + Vector2(x + sin(float(ph) * 0.8 + float(k)) * 6.0, -64.0 - float(ph) * 9.0), 0.0, SMOKE + mini(2, ph / 4), FUME, FULL, maxf(0.0, float(ph - 7) / 9.0))


## Trilha de Fogo: as avezinhas no peito dele (faísca, contorno, ave) e depois na frente de cada trilha.
func _draw_trail(fr: int) -> void:
	var run := _tr_age - _tr_tele
	var secs := _tr_len / _tr_speed
	if run > secs + 0.4:
		return
	var from := _tr_from - Vector2(0.0, 10.0)
	for k in _tr_n:
		var d := Vector2.from_angle(_tr_ang[k])
		if run < 0.0:
			var u := floorf(_tr_age / _tr_tele * 6.0) / 6.0
			var at := from + d * (118.0 - (16.0 * maxf(0.0, u - 0.5) * 2.0)) + Vector2(0.0, 2.0 if (fr + k) % 4 < 2 else 0.0)
			if u < 0.3:
				_stamp(_air, at, _tr_ang[k], SPARK, FIRE)
			else:
				_stamp(_air, at, _tr_ang[k], CHICK + (fr & 1), FIRE, GHOST if u < 0.45 else (BRIGHT if u > 0.8 and fr % 2 == 0 else FULL))
			continue
		var x := minf(maxf(run * _tr_speed, 102.0), _tr_len) # sai de onde pairava; o fogo a alcança
		var at := _tr_from + d * x
		var stopped := x >= _tr_len or at.distance_to(arena.center) > arena.radius - 40.0
		if stopped:
			var stop := _tr_len
			for q in 15: # onde a borda da arena a segurou
				if (_tr_from + d * float(q) * 60.0).distance_to(arena.center) > arena.radius - 40.0:
					stop = minf(stop, float(q) * 60.0)
					break
			var gone := run - stop / _tr_speed
			if gone < 0.35:
				_stamp(_air, _tr_from + d * stop - Vector2(0.0, 20.0), -PI * 0.5, FLAME + (fr & 1), FIRE, FULL, clampf(gone / 0.35, 0.0, 1.0))
			continue
		_stamp(_air, at, _tr_ang[k], CHICK + (fr & 1), FIRE, BRIGHT if run < 0.09 else FULL)
		for q in 3:
			_stamp(_air, at - d * (52.0 + 30.0 * float(q)) + d.orthogonal() * (10.0 if (fr + q) % 2 == 0 else -10.0), _tr_ang[k], SPARK, FIRE, FULL, 0.2 * float(q))


## Colunas: o leque de penas sobre ele e o voo de cada uma até o encaixe.
func _draw_plumes(body: Node2D, fr: int) -> void:
	var boxes: Array = mech.get("col_box")
	for i in _pl_left.size():
		var at: Vector2 = (boxes[i] as Rect2).get_center()
		if _pl_hit[i] < 0.4:
			_stamp(_air, at, 0.0, POW + 1 if _pl_hit[i] < 0.17 else POW_O + 1, FIRE, BRIGHT if _pl_hit[i] < 0.09 else FULL, clampf((_pl_hit[i] - 0.17) * 3.0, 0.0, 1.0))
		var left := _pl_left[i]
		if left <= 0.0 or body == null:
			continue
		var fan := float(_pl_rank[i]) - 1.5
		var rest := body.global_position + Vector2(fan * 40.0, -158.0 + absf(fan) * 12.0)
		if left > FLIGHT_S:
			_stamp(_air, rest + Vector2(0.0, 4.0 if (fr + i) % 6 < 3 else 0.0), -PI * 0.5 + fan * 0.3, PLUME, FIRE, BRIGHT if left < FLIGHT_S + 0.2 else FULL)
			continue
		var u := 1.0 - left / FLIGHT_S
		var arc := minf(150.0, 60.0 + rest.distance_to(at) * 0.2)
		var pos := rest.lerp(at, u) - Vector2(0.0, sin(u * PI) * arc)
		var vel := (at - rest) - Vector2(0.0, cos(u * PI) * PI * arc)
		_stamp(_air, pos, vel.angle(), PLUME, FIRE)
		_stamp(_air, pos - vel.normalized() * 50.0, vel.angle(), SPARK, FIRE)


## O tapa de ar de cada batida de asa, na direção do empurrão.
func _draw_beats(body: Node2D) -> void:
	var dir: Vector2 = mech.get("gale_dir")
	var mid := body.global_position - Vector2(0.0, 40.0)
	if float(mech.get("gale_warn")) > 0.0:
		# as asas puxam o ar: os arcos fecham para dentro
		var u := floorf(_gale_age / _gale_tele * 5.0) / 5.0
		_stamp(_air, mid - dir * (70.0 - 60.0 * u), dir.angle(), WINGBEAT, WIND, GHOST)
		return
	for k in 2:
		var age := floorf(fposmod(_gale_age - _gale_tele + BEAT_S * 0.5 * float(k), BEAT_S) * FPS) / FPS
		_stamp(_air, mid + dir * (60.0 + age * 420.0), dir.angle(), WINGBEAT, WIND, BRIGHT if age < 0.09 else FULL, clampf(age / BEAT_S - 0.35, 0.0, 1.0))


## Incêndio, a batida: as duas asas no chão e a roda de labaredas que abre a onda da arena.
func _draw_slam(foot: Vector2) -> void:
	var f := floorf(_inf_age * FPS)
	var gone := clampf(f / 6.0 - 0.3, 0.0, 1.0)
	for k in 12:
		var a := TAU * (float(k) + 0.5) / 12.0
		_stamp(_air, foot + Vector2(cos(a), sin(a) * 0.8) * (80.0 + f * 34.0), a, FLAME + (k & 1), VIOLET if reborn_look else SURGE, BRIGHT if f < 1.0 else FULL, gone)


## Sol: ele alimenta o sol com as próprias penas.
func _draw_feed(body: Node2D, fr: int) -> void:
	var from := body.global_position - Vector2(0.0, 90.0 + _brain_lift())
	var to := _sun_at()
	var ang := (to - from).angle()
	for k in 7:
		var ph := fposmod(float(k) / 7.0 + floorf(_clock * FPS) / FPS * 0.9, 1.0)
		var bow := (to - from).orthogonal().normalized() * sin(ph * PI) * (34.0 if k % 2 == 0 else -34.0)
		_stamp(_air, from.lerp(to, ph * 0.86) + bow, ang, PLUME_S if (k + fr / 3) % 3 == 0 else SPARK, VIOLET if reborn_look else FIRE)


func _sun_u() -> float:
	return clampf(1.0 - float(mech.get("sun_t")) / _sun_tele, 0.0, 1.0)


func _sun_at() -> Vector2:
	var u := _sun_u()
	var high := clampf(arena.center.y - _view().position.y - SUN_TOP, SUN_LOW, SUN_HIGH)
	return arena.center - Vector2(0.0, snappedf(high * (1.0 - u * (0.45 + 0.55 * u)), 4.0))


## O sol: cinco tamanhos na descida; no impacto encosta no sol de cobre, clareia e se desfaz.
func _draw_sky() -> void:
	var fr := _fr()
	var player := _hero()
	_sky_mat.set_shader_parameter("hero", Vector3(player.global_position.x, player.global_position.y - 14.0, 26.0) if player != null else Vector3.ZERO)
	if _warm > 0: # canto vazio da folha: compila o shader sem mostrar nada
		_sky.draw_texture_rect_region(SUN, Rect2(_view().get_center() - _sky.global_position, Vector2(2, 2)), Rect2(0, 0, 2, 2))
	if float(mech.get("sun_t")) > 0.0:
		var u := _sun_u()
		var born := clampf(u * 14.0, 0.15, 1.0)
		_sun_put(_sun_at(), mini(SUN_SIZES - 1, int(u * float(SUN_SIZES))), (fr / 2) % 4, Color(1.0 if u > 0.88 and fr % 2 == 0 else 0.0, 0, 0, born))
	elif _sun_age < SUN_ECHO:
		var f := floorf(_sun_age * FPS)
		_sun_put(arena.center, SUN_SIZES - 1, int(f) % 4, Color(1.0 if f < 2.0 else 0.0, 0, 0, clampf(1.25 - f / 8.0, 0.0, 1.0)))


func _sun_put(at: Vector2, size: int, frame: int, c: Color) -> void:
	var p := (at / 2.0).floor() * 2.0 - _sky.global_position
	_sky.draw_texture_rect_region(SUN, Rect2(p - Vector2(SUN_CELL, SUN_CELL), Vector2(SUN_CELL, SUN_CELL) * 2.0),
			Rect2(float(size) * SUN_CELL, float(frame) * SUN_CELL, SUN_CELL, SUN_CELL), c)


## Os dezesseis raios do sol se soltam e voam; a poeira de brasa cai.
func _draw_sunburst() -> void:
	var f := floorf(_sun_age * FPS)
	for k in 16:
		var a := TAU * float(k) / 16.0
		_stamp(_air, arena.center + Vector2.from_angle(a) * (130.0 + f * 38.0), a, RAY, FIRE, BRIGHT if f < 1.0 else FULL, clampf(f / 7.0 - 0.25, 0.0, 1.0))
		if f > 1.0 and k % 2 == 0:
			var b := a + 0.2
			_stamp(_air, arena.center + Vector2(cos(b), sin(b)) * (60.0 + f * 20.0) - Vector2(0.0, sin(minf(f / 7.0, 1.0) * PI) * 60.0), b, CINDER, COAL, FULL, clampf(f / 7.0 - 0.4, 0.0, 1.0))


# ---------------------------------------------------------------- sinais

## No vento, a área da coluna que queima quem encosta (a conta de arena_pyre: caixa + jogador + `col_pad`).
func _draw_marks() -> void:
	if float(mech.get("gale_t")) <= 0.0 or _gale_i < 0 or (mech.get("col_left") as PackedFloat32Array)[_gale_i] <= 0.0:
		return
	var box: Rect2 = ((mech.get("col_box") as Array)[_gale_i] as Rect2).grow(12.0 + float(mech.get("_col_pad")))
	var fr := _fr()
	var c := C_HOT_L if fr % 4 < 2 else C_HOT
	var o := _marks.global_position
	_corners(_marks, box.get_center() - o, box.size * 0.5, 30.0, 6.0, c)


## Quatro cantos de mira em volta de `mid` (local), com contorno.
func _corners(on: Node2D, mid: Vector2, half: Vector2, long: float, thick: float, c: Color) -> void:
	for k in 4:
		var s := Vector2(-1.0 if k % 2 == 0 else 1.0, -1.0 if k < 2 else 1.0)
		var at := ((mid + half * s) / 2.0).floor() * 2.0
		var a := Rect2(at, Vector2(-long * s.x, -thick * s.y)).abs()
		var b := Rect2(at, Vector2(-thick * s.x, -long * s.y)).abs()
		on.draw_rect(a.grow(2.0), C_INK)
		on.draw_rect(b.grow(2.0), C_INK)
		on.draw_rect(a, c)
		on.draw_rect(b, c)


func _sign(at: Vector2, cell: int) -> void:
	var p := (at / 2.0).floor() * 2.0 - _top.global_position
	_top.draw_texture_rect_region(SIGNS, Rect2(p - Vector2(CELL, CELL), Vector2(CELL, CELL) * 2.0), Rect2(float(cell % 8) * CELL, float(cell / 8) * CELL, CELL, CELL))


static func _dir16(d: Vector2) -> int:
	return posmod(roundi(d.angle() / (TAU / 16.0)), 16)


func _draw_top() -> void:
	var fr := _fr()
	var body := _body()
	if wings_out and body != null:
		_draw_aim(body.global_position + Vector2(0.0, -36.0), fr)
	if float(mech.get("inferno_t")) > 0.0:
		var player := _hero()
		_draw_shelter(player != null and bool(mech.call("ashen", player.global_position)), _safe_at, S_ASH, S_EDGE_ASH, fr)
	elif float(mech.get("sun_t")) > 0.0:
		_draw_shade(fr)


## Exposto: quatro cantos de mira brancos que abrem e fecham em volta dele (os mesmos da brasa).
func _draw_aim(at: Vector2, fr: int) -> void:
	var half := Vector2(150.0, 84.0) + Vector2.ONE * (8.0 if fr % 6 < 3 else 0.0)
	_corners(_top, at - _top.global_position, half, 26.0, 4.0, C_AIM)


## A célula de cinza mais perto do jogador.
func _find_ash() -> void:
	_safe_at = Vector2.INF
	var player := _hero()
	if player == null:
		return
	var ash: PackedFloat32Array = mech.get("ash")
	var best := INF
	for j in ash.size():
		if ash[j] > 0.0:
			var at: Vector2 = mech.call("cell_at", j)
			var d := at.distance_squared_to(player.global_position)
			if d < best:
				best = d
				_safe_at = at


## Sol: um escudo na sombra de cada coluna, de pé ou subindo.
func _draw_shade(fr: int) -> void:
	var player := _hero()
	if player == null:
		return
	var left: PackedFloat32Array = mech.get("col_left")
	var warn: PackedFloat32Array = mech.get("col_warn")
	var boxes: Array = mech.get("col_box")
	var safe := int(mech.call("shelter_of", player.global_position))
	var best := Vector2.INF
	var best_d := INF
	for i in boxes.size():
		if left[i] <= 0.0 and warn[i] <= 0.0:
			continue
		var mid := (boxes[i] as Rect2).get_center()
		var at := mid + (mid - arena.center).normalized() * 116.0
		var d := at.distance_squared_to(player.global_position)
		if d < best_d:
			best_d = d
			best = at
		if i != safe:
			_sign(at + Vector2(0.0, -4.0 if fr % 8 < 4 else 0.0), S_SHADE + (1 if fr % 8 < 2 else 0))
	_draw_shelter(safe >= 0, best, -1, S_EDGE_SHADE, fr)


## Abrigado: o escudo com o visto sobre o jogador. Fora: a seta em volta dele até o abrigo mais perto (`at`), o escudo
## `shield` lá e, se está fora da vista, a placa na borda da tela.
func _draw_shelter(safe: bool, at: Vector2, shield: int, edge: int, fr: int) -> void:
	var player := _hero()
	if player == null:
		return
	if safe:
		_sign(player.global_position + Vector2(0.0, -86.0), S_SAFE)
		return
	if at == Vector2.INF:
		return
	if shield >= 0:
		_sign(at + Vector2(0.0, -4.0 if fr % 8 < 4 else 0.0), shield + (1 if fr % 8 < 2 else 0))
	var to := at - player.global_position
	if to.length_squared() > 130.0 * 130.0:
		_sign(player.global_position + Vector2(0.0, -20.0) + to.normalized() * (62.0 + (6.0 if fr % 6 < 3 else 0.0)), S_ARROW + _dir16(to))
	var view := _view()
	if view.grow_individual(-30.0, -110.0, -30.0, -90.0).has_point(at):
		return
	var away := at - view.get_center()
	var lim := view.size * 0.5 - ARROW_PAD
	var pos := view.get_center() + away * minf(1.0, minf(lim.x / maxf(absf(away.x), 1.0), lim.y / maxf(absf(away.y), 1.0)))
	_sign(pos + away.normalized() * (4.0 if fr % 6 < 3 else 0.0), edge + _dir16(away))
