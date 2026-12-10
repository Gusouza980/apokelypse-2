extends Node2D

## Usina da Ilha do Trovão: a arena do Zapdos na fenda (roteiro "Zapdos — A Carga do Raio", plano
## docs/plans/2026-12-11-correcoes-2.md, item 4). Substitui o rift_arena.gd só para o dex 145 (mesmo nome
## de nó "RiftArena": a limpeza do rift_system._finish vale igual). Mesmo raio de movimento da arena
## genérica (rift_system._keep); nada aqui tem colisão.
##
## Pixel art no padrão do jogo: 1 px de arte = 2 px de mundo em tudo (arte, shaders, raios, faíscas,
## luzes); cores só da paleta da arena (tools/gen_zapdos_art.py) mais as duas luzes (amarelo elétrico e
## branco-azulado) e o vermelho das lâmpadas de aviso; brilho por dither de xadrez, nunca por textura
## borrada; clarões e níveis de luz em degraus. A arte estática sai de tools/gen_zapdos_art.py (seed 145):
## a ilha, a sala de turbinas, a laje, a grelha, a fiação morta e o altar (plant.png), a fiação para o
## shader (circuit.png), o pára-raios (rod.png) e a esfera (orb.png).
##
## Camadas (o nó fica em z −1, como as outras arenas; o que precisa ficar acima do jogador usa z
## absoluto — o jogador para em 9,6 tiles do centro, aquém dos pára-raios):
## - Sky: o mar de nuvens lá embaixo, com paralaxe (shaders/zapdos_sky.gdshader, mascarado por plant.png);
## - Plant, Circuit (shaders/zapdos_circuit.gdshader: a carga correndo, o emblema, a onda de choque, o
##   fosco da luta), RodsBack (norte, leste, oeste), Orb e GroundFx (sombra, poeira no chão);
## - RodSouth (acima do jogador), ZapdosActor, Bolts (raios, arcos, faíscas, luzes de aviso) e Storm
##   (chuva e nuvens girando: shaders/zapdos_storm.gdshader).
## Tudo o que se mexe na cena é função do tempo `t` (zapdos_cue.gd): pular cai no estado certo.
## Também é dona da música do Zapdos (bus Music) e da chuva da luta.

const Cue := preload("res://scripts/zapdos_cue.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const ActorScript := preload("res://scripts/zapdos_actor.gd")
const SKY_SHADER := preload("res://shaders/zapdos_sky.gdshader")
const CIRCUIT_SHADER := preload("res://shaders/zapdos_circuit.gdshader")
const STORM_SHADER := preload("res://shaders/zapdos_storm.gdshader")
const ART_DIR := "res://assets/arena/zapdos/%s.png"
const THEME_PATH := "res://assets/audio/zapdos/zapdos_theme.wav"
const THEME_META := "res://assets/audio/zapdos/zapdos_theme.json"
const RAIN_PATH := "res://assets/audio/zapdos/rain.wav"

## 1 px de arte = 2 px de mundo (PmdSprite.ART, PX do web).
const ART := PmdSprite.ART
const TILE := 32.0
const RADIUS := 11.0 * TILE
## Geometria (px de mundo, local à arena; "tela" = y − altura). Igual a tools/gen_zapdos_art.py.
const PLANT_HALF := 640.0
const PLAT_R := 352.0
const ROD_R := 340.0
## Pára-raios nos pontos cardeais (N, L, S, O): pé da base. O do sul fica acima do jogador.
const RODS: Array[Vector2] = [Vector2(0, -340), Vector2(340, 0), Vector2(0, 340), Vector2(-340, 0)]
const ROD_ANCHOR := Vector2(8, 59) ## pé da base em rod.png (texels)
const ROD_TIP := Vector2(-2, -118) ## ponta da haste, a partir do pé
const ROD_COIL := Vector2(0, -76) ## meio da bobina
const ROD_LAMP := Rect2(-4, -50, 8, 6) ## a lâmpada de aviso, a partir do pé
const ALTAR_AT := Vector2.ZERO
const ORB_FRAME_AT := Vector2(-14, -26) ## canto do quadro de orb.png (14 × 14 texels) no tampo do altar
const ORB_AT := Vector2(0, -13) ## centro da esfera
const PERCH := Vector2(0, -6) ## pés do Zapdos empoleirado no altar
const PARTNER_FROM := Vector2(-80, 476) ## o parceiro entra pela passarela do sul…
const PARTNER_GATE := Vector2(-80, 330) ## …sobe para a laje…
const PARTNER_AT := Vector2(0, 120) ## …e para ao sul do altar
const ZAPDOS_END := Vector2(0, -112) ## onde o Zapdos paira quando a luta começa
const EMERGENCY_AT := Vector2(-150, -492) ## lâmpada de emergência na fachada da sala de turbinas
const SPARK_AT: Array[Vector2] = [Vector2(362, 168), Vector2(-358, 190)] ## pontas dos cabos soltos
const HALL_CENTER := Vector2(0, -470)
## O mergulho em ângulos retos (pés no chão, tela) e a altura de voo em cada canto.
const DIVE: Array[Vector2] = [Vector2(0, -6), Vector2(-176, -6), Vector2(-176, 178), Vector2(190, 178), Vector2(318, -48)]
const DIVE_LIFT: Array[float] = [0.0, 30.0, 26.0, 26.0, 30.0]
const LEG_FOR := 0.28 ## s de cada um dos dois primeiros trocos (depois, um instante parado no canto)
const N_DUST := 36
const SEED := 145

## Paleta das luzes (as mesmas dos shaders).
const C_WHITE := Color("#e8f4ff")
const C_YELLOW := Color("#ffe14d")
const C_COPPER := Color("#c07a3e")
const C_RED := Color("#e0402c")
const C_RED_DIM := Color("#8e4c2c")
const C_CONC := Color("#676b74")
const C_CONC0 := Color("#4b4f58")
const C_VOID := Color("#0e1220")

var t := -1.0
var _cine := false
## Onde o diretor pôs o parceiro (local à arena): as faíscas de estática sobem dele.
var partner_at := PARTNER_AT
## Sombra do Zapdos no chão: (x, y do chão, altura) e se aparece.
var actor_shadow := Vector3.ZERO
var actor_shadow_on := false

var _sky: Node2D
var _sky_mat: ShaderMaterial
var _plant: Node2D
var _circuit: Node2D
var _circuit_mat: ShaderMaterial
var _rods_back: Node2D
var _rod_south: Node2D
var _orb: Node2D
var _ground: Node2D
var _actor: Node2D
var _bolts: Node2D
var _storm: Node2D
var _storm_mat: ShaderMaterial
var _music: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _atmosphere: CanvasItem ## o ar da clareira (pólen, folhas, fachos): some enquanto a usina existe
var _tex: Dictionary = {}

# estado por quadro (função de t)
var _light := 1.0
var _orb_level := 0
var _orb_jit := Vector2.ZERO
var _settle := -1.0
var _power := 1.0
var _shock := -1.0
var _fight_t := 0.0 ## relógio da luta (faíscas dos cabos, pulso, relâmpagos no mar de nuvens)

# rasterização dos raios: vértices e texels de arte (buffers fixos, sem alocar por quadro)
const MAX_VERTS := 96
const MAX_PTS := 3072
var _verts := PackedVector2Array()
var _pts := PackedVector2Array()
var _np := 0

# poeira de concreto da descarga (struct-of-arrays, seed): direção, velocidade, tamanho, cor
var _dust_dir := PackedVector2Array()
var _dust_v := PackedFloat32Array()
var _dust_s := PackedInt32Array()
var _dust_c := PackedInt32Array()


func _ready() -> void:
	z_index = -1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_verts.resize(MAX_VERTS)
	_pts.resize(MAX_PTS)
	_build_dust()
	# o mar de nuvens fica por cima do resto do mapa e só aparece onde plant.png é transparente
	_sky = _layer("Sky", func() -> void: _sky.draw_rect(Rect2(-2800, -2800, 5600, 5600), Color.WHITE))
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_mat.set_shader_parameter("mask", _art("plant"))
	_sky_mat.set_shader_parameter("mask_half", PLANT_HALF)
	_sky.material = _sky_mat
	_abs_z(_sky, 1)
	_plant = _layer("Plant", func() -> void: _plant.draw_texture_rect(_art("plant"), Rect2(-PLANT_HALF, -PLANT_HALF, PLANT_HALF * 2.0, PLANT_HALF * 2.0), false))
	_plant.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_circuit = _layer("Circuit", func() -> void: _circuit.draw_texture_rect(_art("circuit"), Rect2(-PLAT_R, -PLAT_R, PLAT_R * 2.0, PLAT_R * 2.0), false))
	_circuit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_circuit_mat = ShaderMaterial.new()
	_circuit_mat.shader = CIRCUIT_SHADER
	_circuit_mat.set_shader_parameter("code_t", Cue.CODE_T)
	_circuit_mat.set_shader_parameter("emblem_t", Cue.EMBLEM_T)
	_circuit.material = _circuit_mat
	_rods_back = _layer("RodsBack", _draw_rods_back)
	_rods_back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_orb = _layer("Orb", _draw_orb)
	_orb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground = _layer("GroundFx", _draw_ground)
	_rod_south = _layer("RodSouth", _draw_rod_south)
	_rod_south.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_abs_z(_rod_south, 1)
	_actor = Node2D.new()
	_actor.name = "ZapdosActor"
	_actor.set_script(ActorScript)
	add_child(_actor)
	_actor.process_mode = Node.PROCESS_MODE_ALWAYS
	_abs_z(_actor, 2)
	_bolts = _layer("Bolts", _draw_bolts)
	_abs_z(_bolts, 4)
	_storm = _layer("Storm", func() -> void: _storm.draw_rect(Rect2(-1400, -1200, 2800, 2400), Color.WHITE))
	_storm_mat = ShaderMaterial.new()
	_storm_mat.shader = STORM_SHADER
	_storm.material = _storm_mat
	_abs_z(_storm, 5)
	set_time(0.0, 0.0)


## Peças que dependem do mundo (música, chuva). Chamar depois de o nó estar no mundo.
func mount() -> void:
	if _music != null:
		return
	_music = AudioStreamPlayer.new()
	_music.name = "ZapdosMusic"
	_music.bus = &"Music"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	_rain = AudioStreamPlayer.new()
	_rain.name = "ZapdosRain"
	_rain.bus = &"Sfx"
	_rain.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_rain)
	# a usina fica numa ilha no meio da tempestade: o pólen e os fachos de sol da clareira não pertencem a ela
	var world := get_parent()
	_atmosphere = world.get_node_or_null("Atmosphere") as CanvasItem if world else null
	if _atmosphere:
		_atmosphere.visible = false


func _exit_tree() -> void:
	if _atmosphere and is_instance_valid(_atmosphere):
		_atmosphere.visible = true
	for p in [_music, _rain]:
		if p:
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).stream = null


func actor() -> Node2D:
	return _actor


func begin_cine() -> void:
	_cine = true
	t = 0.0


func end_cine() -> void:
	_cine = false
	# a luta: fiação fosca, lâmpadas acesas, esfera carregada, chuva mais fina
	set_time(maxf(t, Cue.END), Cue.END)
	start_rain()


# ---------------------------------------------------------------- consultas (diretor, checks, captura)

func light() -> float:
	return _light


func orb_level() -> int:
	return _orb_level


func circuit_power() -> float:
	return _power


func circuit_settled() -> bool:
	return _settle >= 0.45


## Quantos anéis de fiação a carga já acendeu em `now` (0 … 5, o do altar é o quinto).
func rings_lit(now: float) -> int:
	if now >= Cue.SUCK and now < Cue.SETTLE:
		return 0
	var k := 0
	for r in Cue.RING_T:
		if now >= r + 0.3:
			k += 1
	return k


func lamp_on(i: int) -> bool:
	return _lamp(i, t)


## Ataques do Zapdos (plano ataques-dos-lendarios): as 4 hastes, em mundo, como bloqueadores e como pontos do Para-raios.
func hazard_blockers() -> PackedVector3Array:
	var out := PackedVector3Array()
	for r in RODS:
		out.append(Vector3(global_position.x + r.x, global_position.y + r.y, 14.0))
	return out


func hazard_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	for r in RODS:
		out.append(global_position + r)
	return out


func rod_tip(i: int) -> Vector2:
	return RODS[i] + ROD_TIP


func shock_radius() -> float:
	return _shock


# ---------------------------------------------------------------- tempo

func _process(delta: float) -> void:
	Kit.tick_music(_music, get_tree(), delta)
	var cam := get_viewport().get_camera_2d()
	if cam:
		_sky_mat.set_shader_parameter("cam", cam.get_screen_center_position() - global_position)
	if _cine or get_tree().paused:
		return
	# na luta: o relógio dos cabos que faíscam, do pulso da fiação e dos relâmpagos lá embaixo
	_fight_t += delta
	var prev := t
	t += delta
	_settle = t - Cue.SETTLE
	_circuit_mat.set_shader_parameter("settle", _settle)
	_circuit_mat.set_shader_parameter("pulse_t", _fight_t)
	_storm_mat.set_shader_parameter("now", t)
	_update_sky_flash(t)
	if int(prev * 20.0) != int(t * 20.0):
		_bolts.queue_redraw()
	if _rain and _rain.playing:
		var run := get_tree().get_first_node_in_group("rift")
		var phase := str(run.call("phase")) if run and run.has_method("phase") else ""
		if phase == "won" or phase == "lost":
			_rain.volume_db = move_toward(_rain.volume_db, -60.0, 50.0 * delta)


## Põe tudo no instante `now` do roteiro.
func set_time(now: float, prev: float) -> void:
	t = now
	_light = light_at(now)
	# fiação: apagada no blackout; da última acesa em diante, assentada (fosca na luta)
	_power = 0.0 if now >= Cue.SUCK and now < Cue.SETTLE else 1.0
	_settle = now - Cue.SETTLE if now >= Cue.SETTLE else -1.0
	var flick := 0.0
	if now >= Cue.CHARGE1 and now < Cue.SUCK:
		flick = 1.0
	elif now >= Cue.RING_T[0] and now < Cue.CHARGE1:
		flick = 0.4
	_circuit_mat.set_shader_parameter("now", now)
	_circuit_mat.set_shader_parameter("power", _power)
	_circuit_mat.set_shader_parameter("settle", _settle)
	_circuit_mat.set_shader_parameter("flicker", flick)
	_circuit_mat.set_shader_parameter("pulse_t", _fight_t)
	# onda de choque: um anel na grade de arte, do altar até a borda da laje
	_shock = -1.0
	if now >= Cue.BOLT and now < Cue.SHOCK1:
		var u := (now - Cue.BOLT) / (Cue.SHOCK1 - Cue.BOLT)
		_shock = floorf(lerpf(30.0, PLAT_R + 4.0, 1.0 - pow(1.0 - u, 1.6)) / ART) * ART
	_circuit_mat.set_shader_parameter("shock_r", _shock)
	# a esfera: apagada → acendendo → acesa (tremendo) → pequena no blackout → acesa no raio → carregada
	_orb_level = 0
	if now >= Cue.MATTE:
		_orb_level = 1
	elif now >= Cue.BOLT:
		_orb_level = 2
	elif now >= Cue.SUCK:
		_orb_level = 1
	elif now >= Cue.ORB2:
		_orb_level = 2
	elif now >= Cue.ORB1:
		_orb_level = 1
	_orb_jit = Vector2.ZERO
	if now >= Cue.ORB1 and now < Cue.SUCK:
		var step := int(now * 30.0)
		var amp := 1.0 if now < Cue.ORB2 else 2.0
		_orb_jit = Vector2(floorf(_h(step, 1) * (amp * 2.0 + 1.0)) - amp, floorf(_h(step, 2) * 3.0) - 1.0) * ART
	# tempo e luz do céu e da chuva
	var rain := 1.0
	var rise := 0.0
	if now >= Cue.BLACK and now < Cue.BOLT:
		rain = 0.0
	elif now >= Cue.RAIN_UP and now < Cue.SUCK:
		rise = 1.0
	elif now >= Cue.END:
		rain = 0.6
	var swirl := 0.0
	if now >= Cue.SWIRL0 and now < Cue.BLACK:
		swirl = minf(floorf((now - Cue.SWIRL0) / 0.5) + 1.0, 3.0) / 3.0
	_storm_mat.set_shader_parameter("now", now)
	_storm_mat.set_shader_parameter("rain", rain)
	_storm_mat.set_shader_parameter("rise", rise)
	_storm_mat.set_shader_parameter("swirl", swirl)
	_storm_mat.set_shader_parameter("light", maxf(_light, 0.5))
	_sky_mat.set_shader_parameter("light", maxf(_light, 0.25) if now < Cue.END else 1.0)
	_update_sky_flash(now)
	var tint := tint_for(_light)
	for n in [_plant, _rods_back, _rod_south, _sky]:
		(n as CanvasItem).modulate = tint if n != _sky else Color.WHITE
	_circuit.modulate = Color.WHITE
	_orb.modulate = tint if _orb_level == 0 else Color.WHITE
	_rods_back.queue_redraw()
	_rod_south.queue_redraw()
	_orb.queue_redraw()
	_ground.queue_redraw()
	_bolts.queue_redraw()


## Nível de luz da cena em `now` (em degraus; 1 = luz da luta). O diretor usa no parceiro.
func light_at(now: float) -> float:
	var f := Cue.FRAME
	if now >= Cue.END:
		return 1.0
	if now >= Cue.SETTLE:
		return 1.0 if now < Cue.SETTLE + 0.2 else (0.92 if now < Cue.MATTE else 1.0)
	if now >= Cue.LEAP:
		return 0.85
	if now >= Cue.WINGS and now < Cue.WINGS + 2.0 * f:
		return 1.0
	if now >= Cue.BOLT:
		# depois do clarão, a luz desce em degraus
		var k := now - Cue.BOLT
		if k < 0.3:
			return 1.0
		if k < 0.45:
			return 0.95
		if k < 0.6:
			return 0.9
		return 0.85
	if now >= Cue.SUCK:
		if now < Cue.SUCK + 4.0 * f:
			return 0.6
		if now < Cue.BLACK:
			return 0.35
		return 0.14
	var base := 0.55
	if now >= Cue.RING_T[0]:
		base = 0.55 + 0.06 * float(rings_lit(now))
	if now >= Cue.CHARGE1:
		base = 0.85
		if _arc_live(now) >= 0:
			base = 0.95
	# o primeiro raio: a luz decai em 3 degraus depois do clarão
	var s := now - Cue.STRIKE1
	if s >= 0.0 and s < 8.0 * f:
		if s < 2.0 * f:
			return 1.0
		if s < 4.0 * f:
			return 0.85
		if s < 6.0 * f:
			return 0.7
		return 0.56
	return base


## Cor de modulação para o nível de luz: azulada no escuro.
func tint_for(level: float) -> Color:
	if level >= 0.999:
		return Color.WHITE
	return Color(level * 0.86, level * 0.92, minf(level * 1.08 + 0.04, 1.0))


## Relâmpagos dentro das nuvens lá embaixo: um no trovão distante, um no primeiro raio; na luta, de tempos
## em tempos (seed). Força em degraus: 2 quadros cheios e 2 pela metade.
func _update_sky_flash(now: float) -> void:
	var at := Vector2.ZERO
	var k := -1.0
	for pair in [[Cue.THUNDER_FAR - 0.25, Vector2(-520, 360)], [Cue.STRIKE1, Vector2(460, -260)]]:
		var s := now - float(pair[0])
		if s >= 0.0 and s < 4.0 * Cue.FRAME:
			k = s
			at = pair[1]
	if now >= Cue.END:
		var slot := int(floorf(now / 3.4))
		var s2 := now - float(slot) * 3.4 - _h(slot, 5) * 2.0
		if s2 >= 0.0 and s2 < 4.0 * Cue.FRAME:
			k = s2
			at = Vector2(_h(slot, 6) * 1400.0 - 700.0, _h(slot, 7) * 1000.0 - 500.0)
	var force := 0.0
	if k >= 0.0:
		force = 2.0 if k < 2.0 * Cue.FRAME else 1.0
	_sky_mat.set_shader_parameter("flash", force)
	_sky_mat.set_shader_parameter("flash_at", at)


# ---------------------------------------------------------------- o mergulho (o diretor move o Zapdos por aqui)

## Pés no chão (x, y) e altura (z) do Zapdos no mergulho em `now` (de LEAP até END).
func dive_at(now: float) -> Vector3:
	if now < Cue.LEGS[0]:
		# agacha no altar
		return Vector3(DIVE[0].x, DIVE[0].y, 0.0)
	for i in 3:
		var t0 := Cue.LEGS[i]
		var t1 := t0 + LEG_FOR if i < 2 else Cue.PASS_END
		if now < t1:
			var u := clampf((now - t0) / (t1 - t0), 0.0, 1.0)
			# troco reto, velocidade quase constante (arranca rápido, freia seco no canto)
			var e := u if i == 2 else 1.0 - pow(1.0 - u, 1.4)
			var g := DIVE[i].lerp(DIVE[i + 1], e)
			return Vector3(g.x, g.y, lerpf(DIVE_LIFT[i], DIVE_LIFT[i + 1], e))
		if i < 2 and now < Cue.LEGS[i + 1]:
			return Vector3(DIVE[i + 1].x, DIVE[i + 1].y, DIVE_LIFT[i + 1])
	if now < Cue.RICOCHET:
		var u := (now - Cue.PASS_END) / (Cue.RICOCHET - Cue.PASS_END)
		var g := DIVE[3].lerp(DIVE[4], u)
		return Vector3(g.x, g.y, lerpf(DIVE_LIFT[3], DIVE_LIFT[4], u))
	if now < Cue.HOVER:
		# o rebote: sobe alto e volta por cima até a frente do altar
		var u := Kit.smooth((now - Cue.RICOCHET) / (Cue.HOVER - Cue.RICOCHET))
		var g := _bez(DIVE[4], Vector2(300, -170), Vector2(90, -200), ZAPDOS_END, u)
		var h := lerpf(DIVE_LIFT[4], 24.0, u) + 80.0 * sin(PI * u)
		return Vector3(g.x, g.y, h)
	var k := Kit.smooth((now - Cue.HOVER) / (Cue.END - Cue.HOVER))
	return Vector3(ZAPDOS_END.x, ZAPDOS_END.y, 24.0 * (1.0 - k) + 2.0 * sin(now * 6.0) * (1.0 - k))


## Direção do voo em `now` (para a linha do sprite).
func dive_dir(now: float) -> Vector2:
	var a := dive_at(now)
	var b := dive_at(now + 0.03)
	var d := Vector2(b.x - a.x, (b.y - b.z) - (a.y - a.z))
	if d.length_squared() < 0.5:
		return Vector2(0, 1)
	return d


## Os cantos do mergulho: quando o Zapdos chega a cada um (o estalo de arco e o rastro).
func corner_time(i: int) -> float:
	if i < 2:
		return Cue.LEGS[i] + LEG_FOR
	if i == 2:
		return Cue.PASS_END
	return Cue.RICOCHET


func corner_screen(i: int) -> Vector2:
	return DIVE[i + 1] - Vector2(0, DIVE_LIFT[i + 1])


func _bez(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, u: float) -> Vector2:
	var k := 1.0 - u
	return p0 * k * k * k + p1 * 3.0 * k * k * u + p2 * 3.0 * k * u * u + p3 * u * u * u


# ---------------------------------------------------------------- música e chuva

func start_music() -> void:
	if _music == null or _music.playing:
		return
	var stream := Kit.load_theme(THEME_PATH, THEME_META)
	if stream == null:
		return
	_music.stream = stream
	_music.volume_db = -3.0
	_music.play()


func music_playing() -> bool:
	return _music != null and _music.playing


## A chuva da luta (a da cena é do diretor, que a corta no blackout).
func start_rain() -> void:
	if _rain == null or _rain.playing:
		return
	var s := load(RAIN_PATH) as AudioStreamWAV
	if s == null:
		return
	var copy := s.duplicate() as AudioStreamWAV
	copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
	copy.loop_begin = 0
	copy.loop_end = int(copy.get_length() * float(copy.mix_rate))
	_rain.stream = copy
	_rain.volume_db = -16.0
	_rain.play()


func rain_playing() -> bool:
	return _rain != null and _rain.playing


# ---------------------------------------------------------------- desenho

func _layer(layer_name: String, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = layer_name
	node.draw.connect(painter)
	add_child(node)
	return node


func _abs_z(node: CanvasItem, z: int) -> void:
	node.z_as_relative = false
	node.z_index = z


func _art(art_name: String) -> Texture2D:
	if not _tex.has(art_name):
		_tex[art_name] = load(ART_DIR % art_name) as Texture2D
	return _tex[art_name]


## Hash determinístico 0..1 (sem RNG de estado: a cena é função do tempo).
func _h(a: int, b: int) -> float:
	var x := sin(float(a) * 127.1 + float(b) * 311.7) * 43758.5453
	return x - floorf(x)


## Um bloco de `w` × `h` px de arte com o canto em `at` (px de mundo), na grade de arte.
func _px(on: CanvasItem, at: Vector2, w: float, h: float, c: Color) -> void:
	on.draw_rect(Rect2(floorf(at.x / ART) * ART, floorf(at.y / ART) * ART, w * ART, h * ART), c)


## Brilho de pixel art: um anel de texels em xadrez entre `r0` e `r1` px de arte em volta de `c`.
func _halo(on: CanvasItem, c: Vector2, r0: float, r1: float, col: Color) -> void:
	var cx := floorf(c.x / ART)
	var cy := floorf(c.y / ART)
	var n := int(r1)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			if (x + y) & 1:
				continue
			var d2 := float(x * x + y * y)
			if d2 >= r0 * r0 and d2 <= r1 * r1:
				on.draw_rect(Rect2((cx + float(x)) * ART, (cy + float(y)) * ART, ART, ART), col)


func _rod(on: CanvasItem, i: int) -> void:
	var tex := _art("rod")
	var base := RODS[i]
	on.draw_texture_rect(tex, Rect2(base - ROD_ANCHOR * ART, Vector2(tex.get_width(), tex.get_height()) * ART), false)


func _draw_rods_back() -> void:
	for i in [0, 1, 3]:
		_rod(_rods_back, i)


func _draw_rod_south() -> void:
	_rod(_rod_south, 2)


func _draw_orb() -> void:
	var tex := _art("orb")
	var at := ALTAR_AT + ORB_FRAME_AT + _orb_jit
	_orb.draw_texture_rect_region(tex, Rect2(at, Vector2(28, 28)), Rect2(14.0 * float(_orb_level), 0, 14, 14))


func _draw_ground() -> void:
	# sombra do Zapdos voando: elipse em xadrez, encolhe com a altura
	if actor_shadow_on:
		var w := floorf(clampf(17.0 - actor_shadow.z / 16.0, 8.0, 17.0))
		var h := floorf(w * 0.4)
		var cx := floorf(actor_shadow.x / ART)
		var cy := floorf(actor_shadow.y / ART)
		for y in range(-int(h), int(h) + 1):
			for x in range(-int(w), int(w) + 1):
				if (x + y) & 1:
					continue
				var e := (float(x) / w) * (float(x) / w) + (float(y) / maxf(h, 1.0)) * (float(y) / maxf(h, 1.0))
				if e <= 1.0:
					_ground.draw_rect(Rect2((cx + float(x)) * ART, (cy + float(y)) * ART, ART, ART), C_VOID)
	# poeira de concreto assentando em volta do altar depois da descarga
	if t >= Cue.BOLT and t < Cue.BOLT + 1.6:
		if t - Cue.BOLT >= 0.55:
			for i in N_DUST:
				var p := ALTAR_AT + _dust_dir[i] * (30.0 + 150.0 * _dust_v[i])
				_px(_ground, p, float(_dust_s[i]), float(_dust_s[i]), C_CONC0)


func _lamp(i: int, now: float) -> bool:
	if now >= Cue.SETTLE:
		return true
	return now >= Cue.ROD_HIT[i] and now < Cue.SUCK


func _alarm_on(now: float) -> bool:
	for v in Cue.ALARM:
		if now >= v.x and now < v.y:
			return true
	return false


## Índice do arco vivo da carga (6,55–9 s) ou −1. Cada janela de 0,12 s tem um arco por 0,08 s:
## 0–3 = pára-raios i → esfera; 4–7 = pára-raios i → vizinho.
func _arc_live(now: float) -> int:
	if now < Cue.ARCS0 or now >= Cue.SUCK:
		return -1
	var w := int(floorf((now - Cue.ARCS0) / 0.12))
	if now - Cue.ARCS0 - float(w) * 0.12 > 0.08:
		return -1
	return int(_h(w, 11) * 8.0) % 8


func _draw_bolts() -> void:
	var now := t
	var f := Cue.FRAME
	var step := int(now * 30.0) # os raios trocam de forma a cada 2 quadros
	# luzes de aviso dos pára-raios e a de emergência da sala de turbinas
	for i in 4:
		var lamp := Rect2(RODS[i] + ROD_LAMP.position, ROD_LAMP.size)
		if _lamp(i, now):
			var flash_e := i == 1 and now >= Cue.RICOCHET and now < Cue.RICOCHET + 0.2
			_bolts.draw_rect(lamp, C_YELLOW if flash_e else C_RED)
			_px(_bolts, lamp.position + Vector2(2, 2), 1, 1, C_YELLOW)
			_halo(_bolts, lamp.get_center(), 4.0, 6.5 if now < Cue.END else 5.5, C_RED)
	if now < Cue.STRIKE1 and _alarm_on(now):
		_bolts.draw_rect(Rect2(EMERGENCY_AT - Vector2(4, 2), Vector2(8, 4)), C_RED)
		_halo(_bolts, EMERGENCY_AT, 3.5, 8.0, C_RED)
		_halo(_bolts, EMERGENCY_AT + Vector2(0, 40), 10.0, 12.0, C_RED_DIM)
	# 2. o primeiro raio no pára-raios norte (some e volta nos quadros 3–4)
	var s1 := now - Cue.STRIKE1
	if s1 >= 0.0 and s1 < 0.14 and not (s1 >= 3.0 * f and s1 < 5.0 * f):
		var tip := rod_tip(0)
		_bolt(tip + Vector2(-60, -560), tip, 301, 7.0, 1, true)
	# a carga chega a cada pára-raios: estala em arco para o vizinho (sentido horário)
	for i in 4:
		var s := now - (Cue.ROD_HIT[i] + 0.03)
		if s >= 0.0 and s < 0.16 and int(s * 60.0) % 3 != 2:
			_bolt(rod_tip(i), rod_tip((i + 1) % 4), 400 + i * 13 + step, 9.0, 1, false)
	# 3. arcos entre os pára-raios e o altar
	var arc := _arc_live(now)
	if arc >= 0:
		if arc < 4:
			_bolt(rod_tip(arc), ORB_AT + _orb_jit, 500 + arc + step * 7, 8.0, 1, false)
		else:
			_bolt(rod_tip(arc - 4), rod_tip((arc - 3) % 4), 520 + arc + step * 7, 10.0, 1, false)
	if now >= Cue.ORB2 and now < Cue.SUCK:
		# a esfera acesa: anel de brilho em xadrez
		_halo(_bolts, ORB_AT + _orb_jit, 9.0, 11.0 + float(step % 2), C_YELLOW)
	# estática: faíscas subindo do corpo do parceiro
	if now >= Cue.STATIC0 and now < Cue.SUCK:
		for k in 10:
			var ph := _h(k, 21)
			var life := fmod((now - Cue.STATIC0) * 1.6 + ph, 1.0)
			if int(now * 60.0 + float(k)) % 4 == 0:
				continue
			var x := floorf((_h(k, 22) - 0.5) * 18.0) * ART
			var p := partner_at + Vector2(x, -12.0 - floorf(life * 26.0) * ART)
			_px(_bolts, p, 1, 1, C_WHITE if life < 0.3 else C_YELLOW)
			if k % 3 == 0:
				_px(_bolts, p + Vector2(ART if (step + k) % 2 == 0 else -ART, ART), 1, 1, C_YELLOW)
	# 4. o fio de luz que desce do céu até a esfera, em degraus
	if now >= Cue.THREAD0 and now < Cue.BOLT:
		var u := floorf((now - Cue.THREAD0) / (Cue.THREAD1 - Cue.THREAD0) * 8.0) / 8.0
		var top := ORB_AT.y - 640.0
		var bot := lerpf(top, ORB_AT.y - 8.0, minf(u + 0.125, 1.0))
		var jx := floorf(_h(step / 2, 31) * 3.0 - 1.0) * ART
		_px(_bolts, Vector2(ORB_AT.x + jx, top), 1, (bot - top) / ART, C_WHITE)
	# 5. a descarga colossal no altar: núcleo largo e galhos; some no 4º quadro e volta duas vezes
	var sb := now - Cue.BOLT
	if sb >= 0.0 and sb < 0.34:
		var fr := int(sb * 60.0)
		if fr != 4 and fr != 5 and fr != 9 and fr != 13 and fr != 14 and fr < 18:
			var top := ORB_AT + Vector2(14, -700)
			var shape := 700 + fr / 3
			_bolt(top, ORB_AT, shape, 8.0, 3, true)
			_branches(top, ORB_AT, shape)
	# poeira de concreto voando (antes de assentar)
	if sb >= 0.0 and sb < 0.55:
		for i in N_DUST:
			var u := minf(sb * _dust_v[i] / 0.55, 1.0)
			var p := ALTAR_AT + _dust_dir[i] * (30.0 + u * 150.0 * _dust_v[i]) - Vector2(0, 40.0 * sin(PI * u))
			_px(_bolts, p, float(_dust_s[i]), float(_dust_s[i]), C_CONC if _dust_c[i] == 0 else C_CONC0)
	# as asas abrem com um estalo: faíscas rasgando para os lados
	var sw := now - Cue.WINGS
	if sw >= 0.0 and sw < 0.3 and _actor:
		var c: Vector2 = _actor.call("body_center")
		for k in 12:
			var side := -1.0 if k % 2 == 0 else 1.0
			var reach := floorf((20.0 + sw * 600.0 * (0.6 + _h(k, 41))) / ART) * ART
			var y := floorf((_h(k, 42) - 0.6) * 40.0 / ART) * ART
			var p := c + Vector2(side * reach, y + floorf(sw * 20.0 * _h(k, 43)) * ART)
			if int(sw * 60.0 + float(k)) % 3 != 0:
				_px(_bolts, p, 3, 1, C_YELLOW)
				_px(_bolts, p + Vector2(side * ART, 0), 1, 1, C_WHITE)
	# 6. o mergulho: estalo de arco a cada canto e o rebote no pára-raios leste
	for i in 4:
		var sc := now - corner_time(i)
		if sc >= 0.0 and sc < 0.1 and int(sc * 60.0) % 3 != 2:
			var from := Vector2(0, -6) if i == 0 else corner_screen(i - 1)
			_bolt(from - Vector2(0, 30), corner_screen(i) - Vector2(0, 30), 800 + i * 17 + step, 6.0, 1, false)
	var sr := now - Cue.RICOCHET
	if sr >= 0.0 and sr < 0.18 and int(sr * 60.0) % 3 != 2:
		_bolt(RODS[1] + ROD_COIL, RODS[1] + Vector2(-60, 30), 900 + step, 6.0, 1, false)
		_bolt(RODS[1] + ROD_COIL, RODS[1] + Vector2(30, 46), 910 + step, 6.0, 1, false)
	# na luta: cabos soltos faíscam de vez em quando (e um no fim da cena)
	if now >= Cue.SETTLE:
		var slot := int(floorf(now / 2.7))
		var s := now - float(slot) * 2.7 - _h(slot, 51) * 1.2
		if s >= 0.0 and s < 4.0 * f:
			var at := SPARK_AT[slot % 2]
			var dir := Vector2(1, -1) if slot % 2 == 1 else Vector2(-1, -1)
			_bolt(at, at + dir * Vector2(10.0 + _h(slot, 52) * 10.0, 14.0), 950 + slot, 3.0, 1, false)


## Galhos curtos da descarga colossal.
func _branches(top: Vector2, bottom: Vector2, shape: int) -> void:
	for k in 4:
		var u := 0.25 + 0.17 * float(k)
		var from := top.lerp(bottom, u) + Vector2(floorf((_h(shape, 60 + k) - 0.5) * 10.0) * ART, 0)
		var side := -1.0 if k % 2 == 0 else 1.0
		var to := from + Vector2(side * (50.0 + 60.0 * _h(shape, 70 + k)), 60.0 + 50.0 * _h(shape, 80 + k))
		_bolt(from, to, shape * 3 + k, 5.0, 1, false)


## Um relâmpago de pixel art de `a` até `b` (px de mundo): polilinha com vértices inteiros na grade de
## arte (zigue-zague de até `jag` px de arte), núcleo branco de `core` px e borda amarela de 1 px de
## cada lado. `forked` acrescenta dentes de 2–4 px nos vértices.
func _bolt(a: Vector2, b: Vector2, shape: int, jag: float, core: int, forked: bool) -> void:
	var a0 := (a / ART).floor()
	var b0 := (b / ART).floor()
	var dist := a0.distance_to(b0)
	if dist < 1.0:
		return
	var n := clampi(int(dist / 9.0), 2, MAX_VERTS - 1)
	var dir := (b0 - a0) / dist
	var nrm := Vector2(-dir.y, dir.x)
	_verts[0] = a0
	for i in range(1, n):
		var u := float(i) / float(n)
		var off := (_h(shape, i) * 2.0 - 1.0) * jag
		_verts[i] = (a0.lerp(b0, u) + nrm * off).round()
	_verts[n] = b0
	_np = 0
	for i in n:
		_line(_verts[i], _verts[i + 1])
	if forked:
		for i in range(2, n - 1, 3):
			var side := 1.0 if _h(shape, i + 40) > 0.5 else -1.0
			var tip := (_verts[i] + nrm * side * (2.0 + floorf(_h(shape, i + 50) * 3.0)) + dir * 2.0).round()
			_line(_verts[i], tip)
	var bw := float(core + 2)
	var half_b := floorf(bw * 0.5)
	var half_c := floorf(float(core) * 0.5)
	for k in _np:
		var p := _pts[k]
		_bolts.draw_rect(Rect2((p.x - half_b) * ART, (p.y - half_b) * ART, bw * ART, bw * ART), C_YELLOW)
	for k in _np:
		var p := _pts[k]
		_bolts.draw_rect(Rect2((p.x - half_c) * ART, (p.y - half_c) * ART, float(core) * ART, float(core) * ART), C_WHITE)


## Bresenham na grade de arte, acrescentando em _pts (até MAX_PTS).
func _line(p0: Vector2, p1: Vector2) -> void:
	var x0 := int(p0.x)
	var y0 := int(p0.y)
	var x1 := int(p1.x)
	var y1 := int(p1.y)
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	while _np < MAX_PTS:
		_pts[_np] = Vector2(x0, y0)
		_np += 1
		if x0 == x1 and y0 == y1:
			return
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


func _build_dust() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_dust_dir.resize(N_DUST)
	_dust_v.resize(N_DUST)
	_dust_s.resize(N_DUST)
	_dust_c.resize(N_DUST)
	for i in N_DUST:
		var a := rng.randf() * TAU
		_dust_dir[i] = Vector2(cos(a), sin(a) * 0.6)
		_dust_v[i] = rng.randf_range(0.4, 1.0)
		_dust_s[i] = 1 if rng.randf() < 0.7 else 2
		_dust_c[i] = rng.randi() % 2
