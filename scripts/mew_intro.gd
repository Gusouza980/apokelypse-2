extends CanvasLayer

## Diretor da entrada do Mew, "O Jogo da Imitação" (docs/plans/2026-12-04-mew-jogo-da-imitacao.md).
## Roda com a árvore pausada (como a do Mewtwo): move o parceiro, a cópia/Mew (mew_actor.gd), a
## câmera fixa, toca os sons no roteiro (mew_cue.gd) e desenha por cima véu, faixas de cinema e o
## nome MEW. A arena (mew_garden.gd) cuida de blocos, folhas, seixos e partículas pelo mesmo
## relógio. No fim devolve câmera, HUD e controle e emite `finished` com o ponto onde o Mew flutua
## (o rift_system cria ali o chefe de verdade). Tudo é função de `t`: pular a cena (Espaço/Esc/Enter
## só no debug, como no Mewtwo) cai no estado final.

signal finished(at: Vector2)

const Cue := preload("res://scripts/mew_cue.gd")
const Actor := preload("res://scripts/mew_actor.gd")
const Garden := preload("res://scripts/mew_garden.gd")
const CameraFollow := preload("res://scripts/camera_follow.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const AUDIO := "res://assets/audio/mew/%s.wav"
const VIGNETTE := preload("res://shaders/mew_vignette.gdshader")

## Lugares do roteiro, locais ao jardim (centro da arena).
const PARTNER_FROM := Vector2(0, 330) ## entra pelo sul
const PARTNER_AT := Vector2(0, 100)
const COPY_AT := Vector2(0, 24) ## "cerca de dois corpos" à frente do parceiro
const HIDE_AT := Vector2(6, -203) ## atrás do cristal do norte (y menor que a base: fica atrás)
const MEW_END := Vector2(84, -150) ## onde o Mew flutua quando a luta começa
## Câmera fixa: um pouco ao norte do centro, um pouco mais aberta que a da partida.
const CAM_AT := Vector2(0, -80)
const CAM_ZOOM := 0.82
const HOVER := 46.0 ## altura da cópia suspensa no salto do templo
const TIP_LIFT := 112.0 ## a folha do Mew flutua ~11 px de arte acima da âncora; assim ele toca a ponta ## altura da ponta polida do cristal acima da base
const BUBBLE_DROP := 18.0
const TITLE_FOR := 1.7 ## some logo depois de a luta começar, para não cobrir a barra de chefe

const SHADE := Color(0.05, 0.0, 0.12)
const TITLE_INK := Color("#ffe6f6")
const TITLE_PINK := Color("#ff8fd0")
const TITLE_DEEP := Color("#5a1a5c")
const LETTERS: Array[String] = ["M", "E", "W"]

## (instante, som, dB, tom, canal) — canal 1 é ambiente (some quando o vento cessa).
const SOUNDS: Array[Array] = [
	[0.12, "step_1", -9.0, 1.0, 0], [0.42, "step_2", -9.0, 1.0, 0], [0.72, "step_3", -9.0, 1.0, 0],
	[1.0, "step_1", -10.0, 0.95, 0], [1.28, "step_2", -11.0, 1.0, 0],
	[Cue.PEEK0 + 0.02, "peek", -8.0, 1.1, 0], [Cue.PEEK_BACK, "peek", -7.0, 0.8, 0],
	[Cue.SCOOT0, "scoot", -6.0, 1.0, 0], [Cue.TAIL0, "tail", -5.0, 1.0, 0],
	[Cue.COME0 + 0.12, "step_3", -12.0, 1.2, 0], [Cue.COME0 + 0.32, "step_1", -12.0, 1.2, 0],
	[Cue.COME0 + 0.52, "step_2", -12.0, 1.2, 0],
	[Cue.TURN_L_P, "turn", -8.0, 1.0, 0], [Cue.TURN_L_C, "turn", -8.0, 1.12, 0],
	[Cue.TURN_R_P, "turn", -8.0, 0.95, 0], [Cue.TURN_R_C, "turn", -8.0, 1.08, 0],
	[Cue.HOP_P, "hop", -7.0, 1.0, 0], [Cue.HOP_C, "hop", -7.0, 1.18, 0], [Cue.HOP_LAND, "land", -3.0, 1.0, 0],
	[Cue.JUMP, "hop", -6.0, 0.9, 0],
	[Cue.LEAVES0, "rise_leaves", -4.0, 1.0, 1], [Cue.PEBBLES0, "rise_pebbles", -5.0, 1.0, 1],
	[Cue.BLOCKS0, "rise_blocks", 0.0, 1.0, 1],
	[Cue.MEW_CALL, "mew_call", -1.0, 1.0, 0],
	[Cue.FLIP0, "somersault", -5.0, 1.0, 0], [Cue.SWAP, "reveal", -3.0, 1.0, 0],
	[Cue.BUBBLE0, "bubble", -5.0, 1.0, 0], [Cue.SINK, "bounce", -4.0, 1.0, 0],
	[Cue.PERCH, "crystal_land", -3.0, 1.0, 0], [Cue.BLOCKS_LAND, "blocks_land", 0.0, 1.0, 0],
	[Cue.TRILL, "trill", -2.0, 1.0, 0], [Cue.THROW, "fall", -5.0, 1.0, 0],
]

var t := 0.0
var _on := false
var _done := false
var _skip_to := -1.0
var _garden: Node2D
var _actor: Node2D
var _player: Node2D
var _sprite: PmdSprite
var _camera: Camera2D
var _atmosphere: Node
var _atmo_mode := Node.PROCESS_MODE_INHERIT
var _base_zoom := Vector2.ONE
var _origin := Vector2.ZERO
var _view: Control
var _title: Control
var _title_group: CanvasGroup
var _vignette: ColorRect
var _vignette_mat: ShaderMaterial
var _flash := 0.0
var _shake := 0.0
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _amb: Array[AudioStreamPlayer] = []
var _amb_next := 0
var _wind: AudioStreamPlayer
var _bank := Kit.Bank.new(AUDIO)
var _partner_anim := ""


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vignette = ColorRect.new()
	_vignette.name = "Vignette"
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = VIGNETTE
	_vignette.material = _vignette_mat
	add_child(_vignette)
	_view = Control.new()
	_view.name = "View"
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.draw.connect(_draw_view)
	add_child(_view)
	# o nome tem camada própria num CanvasGroup: desenhado opaco e esmaecido de uma vez só (sem o
	# alfa dobrar onde os traços se cruzam)
	_title_group = CanvasGroup.new()
	_title_group.name = "TitleGroup"
	add_child(_title_group)
	_title = Control.new()
	_title.name = "Title"
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.draw.connect(_draw_title_layer)
	_title_group.add_child(_title)
	for i in 6:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	for i in 3:
		_amb.append(Kit.sfx_player(self, "Amb%d" % i))
	_wind = Kit.sfx_player(self, "Wind")


## Começa a cena. A árvore já está pausada pelo rift_system.
func play(garden: Node2D, mew_book: Dictionary) -> void:
	_garden = garden
	_origin = garden.global_position
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_sprite = _player.get_node_or_null("Sprite") as PmdSprite if _player else null
	_actor = garden.call("actor")
	if _actor and _sprite:
		_actor.call("setup", _sprite, _sprite.dex, _sprite.sheet_book(), mew_book)
	_camera = _player.get_node_or_null("Camera") as Camera2D if _player else null
	if _camera:
		_base_zoom = CameraFollow.zoom_for(get_viewport().get_visible_rect().size)
		_camera.top_level = true
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
	_atmosphere = get_tree().get_first_node_in_group("world").get_node_or_null("Atmosphere") if get_tree().get_first_node_in_group("world") else null
	if _atmosphere:
		_atmo_mode = _atmosphere.process_mode
		_atmosphere.process_mode = Node.PROCESS_MODE_ALWAYS
	garden.call("begin_cine")
	Kit.hide_hud(get_tree(), true)
	t = 0.0
	_on = true
	_wind.stream = _bank.looped("wind_leaves")
	_wind.volume_db = -40.0
	_wind.play()
	_apply(0.0, 0.0, 0.0)


func clock() -> float:
	return t


func running() -> bool:
	return _on


func skip() -> void:
	if _on:
		_skip_to = Cue.END - 0.05


func seek(to: float) -> void:
	if _on:
		_skip_to = to


func _unhandled_input(event: InputEvent) -> void:
	if not _on or not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_SPACE or key.keycode == KEY_ESCAPE or key.keycode == KEY_ENTER:
		skip()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 1.6)
	_shake = maxf(0.0, _shake - delta * 2.5)
	if not _on:
		# depois do controle devolvido, só o nome MEW termina de sumir
		t += delta
		_view.queue_redraw()
		if t > Cue.TITLE + TITLE_FOR:
			queue_free()
		return
	var prev := t
	if _skip_to >= 0.0:
		t = _skip_to
		_skip_to = -1.0
	else:
		t += delta
	_apply(prev, t, delta)
	if t >= Cue.END:
		_finish()


func _apply(prev: float, now: float, delta: float) -> void:
	var stepped := now - prev < 0.25 and now > prev
	if stepped:
		_cross(prev, now)
	_ambience(now)
	_garden.call("set_time", now, prev)
	_drive_partner(now, delta)
	_drive_actor(now, prev, stepped)
	_drive_camera(now)
	# o jardim suspenso: bordas escurecem em rosa-violeta até os blocos voltarem ao chão
	var hold := Kit.smooth((now - Cue.JUMP) / (Cue.BLOCKS_UP - Cue.JUMP)) * (1.0 - Kit.smooth((now - Cue.BLOCKS_LAND) / 0.8))
	_vignette_mat.set_shader_parameter("power", hold * 0.6)
	_vignette_mat.set_shader_parameter("pulse", 0.5 + 0.5 * sin(now * 2.4) if now < Cue.SWAP else 1.0)
	_vignette.visible = hold > 0.001
	_view.queue_redraw()


# ---------------------------------------------------------------- sons

func _cross(prev: float, now: float) -> void:
	for cue in SOUNDS:
		var at := float(cue[0])
		if prev < at and now >= at:
			var amb := int(cue[4]) == 1
			var p: AudioStreamPlayer
			if amb:
				p = _amb[_amb_next]
				_amb_next = (_amb_next + 1) % _amb.size()
			else:
				p = _sfx[_sfx_next]
				_sfx_next = (_sfx_next + 1) % _sfx.size()
			p.stream = _bank.get_stream(str(cue[1]))
			p.volume_db = float(cue[2])
			p.pitch_scale = float(cue[3])
			p.play()
	if prev < Cue.HOP_LAND and now >= Cue.HOP_LAND:
		_garden.call("puff", _origin + PARTNER_AT, 22.0)
		_garden.call("puff", _origin + COPY_AT, 22.0)
	if prev < Cue.SWAP and now >= Cue.SWAP:
		_flash = 0.2
	if prev < Cue.POP and now >= Cue.POP:
		_garden.call("pop", _origin + COPY_AT - Vector2(0, HOVER - BUBBLE_DROP))
	if prev < Cue.BLOCKS_LAND and now >= Cue.BLOCKS_LAND:
		_shake = 0.5
	if prev < Cue.MUSIC and now >= Cue.MUSIC:
		_garden.call("start_music")


## Vento nas folhas do começo até o roteiro mandar parar; o ronco do salto do templo some junto,
## para o primeiro "Mew" cair no silêncio.
func _ambience(now: float) -> void:
	var wind := clampf(now / 0.6, 0.0, 1.0) * (1.0 - clampf((now - Cue.WIND_OFF0) / (Cue.WIND_OFF1 - Cue.WIND_OFF0), 0.0, 1.0))
	_wind.volume_db = linear_to_db(maxf(wind, 0.0001)) - 7.0
	if wind <= 0.0 and _wind.playing:
		_wind.stop()
	var cut := 1.0 - clampf((now - Cue.WIND_OFF0) / (Cue.WIND_OFF1 - Cue.WIND_OFF0), 0.0, 1.0)
	if now > Cue.WIND_OFF0:
		for p in _amb:
			if p.playing:
				p.volume_db = minf(p.volume_db, linear_to_db(maxf(cut, 0.0001)))
				if cut <= 0.0:
					p.stop()


# ---------------------------------------------------------------- parceiro

func _drive_partner(now: float, delta: float) -> void:
	if _player == null or _sprite == null:
		return
	var at := PARTNER_AT
	var walking := now < Cue.ENTER1
	if walking:
		var u := clampf(now / Cue.ENTER1, 0.0, 1.0)
		at = PARTNER_FROM.lerp(PARTNER_AT, 1.0 - pow(1.0 - u, 1.6))
	_player.global_position = _origin + at
	_player.set("velocity", Vector2.ZERO)
	var face := 4
	if now >= Cue.TURN_L_P and now < Cue.TURN_R_P:
		face = 6
	elif now >= Cue.TURN_R_P and now < Cue.HOP_LAND + 0.2:
		face = 2
	_sprite.facing = face
	var want := "Walk" if walking else "Idle"
	if want != _partner_anim:
		_partner_anim = want
		_sprite.loop(want, 1.0)
	_sprite.advance(delta)
	_sprite._apply_frame()
	# saltinho do terceiro movimento: antecipação, esticada no ar, achatada no pouso
	var lift := 0.0
	var squash := Vector2.ONE
	if now >= Cue.HOP_P - 0.1 and now < Cue.HOP_P:
		squash = Vector2(1.12, 0.88)
	elif now >= Cue.HOP_P and now < Cue.HOP_LAND:
		var u := (now - Cue.HOP_P) / (Cue.HOP_LAND - Cue.HOP_P)
		lift = 22.0 * sin(PI * u)
		squash = Vector2(0.93, 1.08)
	elif now >= Cue.HOP_LAND and now < Cue.HOP_LAND + 0.14:
		var k := 1.0 - (now - Cue.HOP_LAND) / 0.14
		squash = Vector2(1.0 + 0.16 * k, 1.0 - 0.16 * k)
	_sprite.set_pose(Vector2(0, -lift), squash)
	# "desta vez é o parceiro que imita Mew": a cabeça tomba para a esquerda
	var tilt := 0.0
	if now >= Cue.TILT_P:
		tilt = -0.3 * Kit.ease_out((now - Cue.TILT_P) / 0.16) * (1.0 - Kit.smooth((now - (Cue.END - 0.25)) / 0.25))
	_sprite.set_tilt(tilt, Vector2(0, -float(_sprite.sheet_book().get("Idle", {}).get("ay", 24.0)) * PmdSprite.ART * 0.35))


# ---------------------------------------------------------------- cópia e Mew

func _drive_actor(now: float, prev: float, stepped: bool) -> void:
	if _actor == null:
		return
	var a := _actor
	a.set("clock", now)
	var mode := Actor.NONE
	var feet := HIDE_AT
	var lift := 0.0
	var spin := 0.0
	var lean := 0.0
	var squash := Vector2.ONE
	var shrink := 1.0
	var facing := 0
	var anim := "Idle"
	var lock := -1
	var flash := 0.0
	var glow := 0.0
	var bubble := 0.0
	var bubble_at := Vector2.ZERO
	var bubble_squash := Vector2.ONE
	var shadow := 0.0
	var trail := false
	var crystal_base := Garden.CRYSTAL_BASE

	if now >= Cue.PEEK0 and now < Cue.COME0:
		# 1. escondida atrás do cristal estreito demais
		mode = Actor.COPY
		shadow = 0.5
		var x := 0.0
		if now < Cue.PEEK_BACK:
			var u := Kit.ease_out((now - Cue.PEEK0) / (Cue.PEEK_OUT - Cue.PEEK0))
			x = -16.0 * u
			lean = -0.7 * u
		elif now < Cue.OVERSHOOT:
			var u := (now - Cue.PEEK_BACK) / (Cue.OVERSHOOT - Cue.PEEK_BACK)
			x = lerpf(-16.0, 17.0, Kit.back_out(u))
			lean = -0.7 * (1.0 - Kit.ease_out(u * 2.0))
		elif now < Cue.SCOOT0:
			x = 17.0
			# percebe o erro: um sobressalto
			var k := clampf((now - (Cue.SCOOT0 - 0.14)) / 0.14, 0.0, 1.0)
			squash = Vector2(1.0 - 0.08 * sin(PI * k), 1.0 + 0.1 * sin(PI * k))
		elif now < Cue.SCOOT1:
			var u := (now - Cue.SCOOT0) / (Cue.SCOOT1 - Cue.SCOOT0)
			var steps := floorf(u * 2.0)
			var part := u * 2.0 - steps
			x = 17.0 - 6.0 * (steps + Kit.smooth(part))
			lift = 2.5 * sin(PI * part)
		else:
			x = 5.0
			lean = 0.5 * Kit.ease_out((now - Cue.SCOOT1) / 0.14)
		feet = HIDE_AT + Vector2(x, 0)
	elif now >= Cue.COME0 and now < Cue.SWAP:
		mode = Actor.COPY
		shadow = 1.0
		feet = COPY_AT
		if now < Cue.COME1:
			# 2. desiste de se esconder: sai pela esquerda e vem ao centro
			var u := (now - Cue.COME0) / (Cue.COME1 - Cue.COME0)
			var side := HIDE_AT + Vector2(-40, 14)
			if u < 0.3:
				feet = (HIDE_AT + Vector2(6, 0)).lerp(side, Kit.smooth(u / 0.3))
				facing = 6
			else:
				feet = side.lerp(COPY_AT, Kit.smooth((u - 0.3) / 0.7))
				facing = 0
			anim = "Walk"
		else:
			# a brincadeira: vira meio segundo depois do parceiro
			if now >= Cue.TURN_L_C and now < Cue.TURN_R_C:
				facing = 6
			elif now >= Cue.TURN_R_C and now < Cue.HOP_LAND + 0.2:
				facing = 2
			if now >= Cue.HOP_C - 0.08 and now < Cue.HOP_C:
				squash = Vector2(1.12, 0.88)
			elif now >= Cue.HOP_C and now < Cue.HOP_LAND:
				var u := (now - Cue.HOP_C) / (Cue.HOP_LAND - Cue.HOP_C)
				lift = 18.0 * sin(PI * u)
				squash = Vector2(0.93, 1.08)
			elif now >= Cue.HOP_LAND and now < Cue.HOP_LAND + 0.14:
				var k := 1.0 - (now - Cue.HOP_LAND) / 0.14
				squash = Vector2(1.0 + 0.16 * k, 1.0 - 0.16 * k)
			# espera, inclina a cabeça, espera mais um instante
			if now >= Cue.TILT0 and now < Cue.TILT1 + 0.12:
				lean = -0.32 * Kit.ease_out((now - Cue.TILT0) / 0.14) * (1.0 - Kit.smooth((now - Cue.TILT1) / 0.12))
			# 3. a vez dela: o mesmo saltinho, e tudo sobe junto
			if now >= Cue.SQUAT and now < Cue.JUMP:
				var k := (now - Cue.SQUAT) / (Cue.JUMP - Cue.SQUAT)
				squash = Vector2(1.0 + 0.16 * k, 1.0 - 0.18 * k)
			elif now >= Cue.JUMP:
				var u := (now - Cue.JUMP) / (Cue.APEX - Cue.JUMP)
				lift = HOVER * Kit.ease_out(u) + (4.0 * sin((now - Cue.APEX) * 2.2) if now > Cue.APEX else 0.0)
				var st := 1.0 - clampf(u, 0.0, 1.0)
				squash = Vector2(1.0 - 0.1 * st, 1.0 + 0.14 * st)
				if now >= Cue.LOOK_L and now < Cue.LOOK_R:
					facing = 6
				elif now >= Cue.LOOK_R and now < Cue.LOOK_F:
					facing = 2
				if now >= Cue.FLIP0:
					# 4. cambalhota: no meio da volta, de cabeça para baixo, a silhueta encolhe
					var f := (now - Cue.FLIP0) / (Cue.SWAP - Cue.FLIP0)
					spin = PI * f * f
					shrink = 1.0 - 0.3 * Kit.smooth((f - 0.6) / 0.4)
					flash = Kit.smooth((f - 0.55) / 0.45)
					lift = HOVER + 4.0 * sin((now - Cue.APEX) * 2.2) + 10.0 * sin(PI * f)
	elif now >= Cue.SWAP:
		mode = Actor.MEW
		var b0 := HOVER + 4.0 * sin((Cue.SWAP - Cue.APEX) * 2.2)
		feet = COPY_AT
		lift = b0
		shadow = 1.0
		glow = 1.0
		if now < Cue.SIT:
			# Mew termina a volta de rosto invertido, patas junto ao peito
			var f := clampf((now - Cue.SWAP) / (Cue.FLIP1 - Cue.SWAP), 0.0, 1.0)
			spin = PI + TAU * Kit.ease_out(f)
			shrink = 0.7 + 0.3 * Kit.back_out(clampf((now - Cue.SWAP) / 0.3, 0.0, 1.0))
			flash = 1.0 - Kit.smooth((now - Cue.SWAP) / 0.3)
			anim = "Charge"
			lock = 2
			lift = b0 + 3.0 * sin((now - Cue.SWAP) * 3.0)
			if now >= Cue.BUBBLE0:
				bubble = Kit.back_out(clampf((now - Cue.BUBBLE0) / 0.25, 0.0, 1.0))
		elif now < Cue.LAUNCH:
			# senta na bolha, que afunda com o peso
			var f := clampf((now - Cue.SIT) / (Cue.SINK - Cue.SIT), 0.0, 1.0)
			spin = PI * 3.0 + PI * Kit.smooth(f)
			anim = "Charge"
			lock = 2
			bubble = 1.0
			var sink := clampf((now - Cue.SINK) / (Cue.LAUNCH - Cue.SINK), 0.0, 1.0)
			bubble_squash = Vector2(1.0 + 0.26 * Kit.smooth(sink), 1.0 - 0.26 * Kit.smooth(sink))
			lift = b0 - 4.0 * f - 10.0 * Kit.smooth(sink)
		elif now < Cue.PERCH:
			# a bolha devolve e lança o Mew até a ponta do cristal
			var f := clampf((now - Cue.LAUNCH) / (Cue.PERCH - Cue.LAUNCH), 0.0, 1.0)
			var e := Kit.smooth(f)
			var top := crystal_base + Vector2(0, 2)
			feet = COPY_AT.lerp(top, e)
			lift = lerpf(b0 - 14.0, TIP_LIFT, e) + 70.0 * sin(PI * f)
			spin = TAU * Kit.ease_out(f)
			trail = true
			if now < Cue.POP:
				bubble = 1.0
				var r := clampf((now - Cue.LAUNCH) / (Cue.POP - Cue.LAUNCH), 0.0, 1.0)
				bubble_squash = Vector2(1.26 - 0.4 * sin(PI * r), 0.74 + 0.5 * sin(PI * r))
			squash = Vector2(0.92, 1.1)
		else:
			# 5. no alto do cristal; quem imita quem?
			feet = crystal_base + Vector2(0, 2)
			lift = TIP_LIFT
			glow = 0.55
			shadow = 0.0
			var land := clampf((now - Cue.PERCH) / 0.14, 0.0, 1.0)
			if land < 1.0:
				squash = Vector2(1.0 + 0.14 * sin(PI * land), 1.0 - 0.14 * sin(PI * land))
			if now >= Cue.TILT_M and now < Cue.THROW:
				lean = -0.3 * Kit.ease_out((now - Cue.TILT_M) / 0.14)
			if now >= Cue.THROW and now < Cue.GLIDE:
				# joga-se de costas e dá uma volta inteira no ar
				var u := (now - Cue.THROW) / (Cue.GLIDE - Cue.THROW)
				feet = (crystal_base + Vector2(0, 2)).lerp(crystal_base + Vector2(-6, -40), Kit.smooth(u))
				lift = TIP_LIFT + 40.0 * sin(PI * u) - 66.0 * u * u
				spin = -TAU * Kit.smooth(u)
				trail = true
				shadow = 0.6
			elif now >= Cue.GLIDE:
				var u := clampf((now - Cue.GLIDE) / (Cue.END - Cue.GLIDE), 0.0, 1.0)
				var from := crystal_base + Vector2(-6, -40)
				feet = from.lerp(MEW_END, Kit.ease_out(u))
				lift = lerpf(TIP_LIFT - 26.0, 0.0, Kit.ease_out(u)) + 3.0 * sin(now * 3.0)
				trail = u < 0.8
				shadow = 1.0
				glow = 0.55 * (1.0 - u)
		if now >= Cue.BUBBLE0 and now < Cue.LAUNCH:
			bubble_at = COPY_AT - Vector2(0, b0 - BUBBLE_DROP + (6.0 if now > Cue.SINK else 0.0))
		elif now >= Cue.LAUNCH:
			bubble_at = COPY_AT - Vector2(0, b0 - BUBBLE_DROP)
	a.set("mode", mode)
	a.set("feet", feet)
	a.set("lift", lift)
	a.set("spin", spin)
	a.set("lean", lean)
	a.set("squash", squash)
	a.set("shrink", shrink)
	a.set("facing", facing)
	a.set("anim", anim)
	a.set("anim_t", now)
	a.set("frame_lock", lock)
	a.set("flash", flash)
	a.set("glow", glow)
	a.set("bubble", bubble)
	a.set("bubble_at", bubble_at)
	a.set("bubble_squash", bubble_squash)
	# ponto de ordenação do y-sort: o chão sob o ator (no cristal, logo à frente da base)
	a.position = Vector2(feet.x, feet.y)
	a.call("refresh")
	_garden.set("actor_shadow", Vector3(feet.x, feet.y, lift))
	_garden.set("actor_shadow_a", shadow if mode != Actor.NONE else 0.0)
	_garden.call("trail", _origin + feet - Vector2(0, lift + 24.0), trail)


# ---------------------------------------------------------------- câmera e fim

func _drive_camera(now: float) -> void:
	if _camera == null:
		return
	var view := get_viewport().get_visible_rect().size
	_base_zoom = CameraFollow.zoom_for(view)
	var at := _origin + CAM_AT
	var zoom := CAM_ZOOM
	# no fim a câmera volta, suave, para o parceiro e o zoom da partida
	var back := Kit.smooth((now - (Cue.END - 0.5)) / 0.5)
	if back > 0.0 and _player:
		at = at.lerp(_player.global_position, back)
		zoom = lerpf(CAM_ZOOM, 1.0, back)
	var kick := Vector2(sin(now * 47.0), sin(now * 41.0 + 1.3)) * 6.0 * _shake
	_camera.global_position = at + kick
	_camera.zoom = _base_zoom * zoom


func _finish() -> void:
	_on = false
	_vignette.visible = false
	_wind.stop()
	for p in _amb:
		p.stop()
	if _sprite:
		_sprite.set_tilt(0.0, Vector2.ZERO)
		_sprite.set_pose(Vector2.ZERO, Vector2.ONE)
		_sprite.facing = 4
		_sprite.loop("Idle", 1.0)
	if _camera:
		_camera.top_level = false
		_camera.position = Vector2.ZERO
		_camera.zoom = _base_zoom
		_camera.process_mode = Node.PROCESS_MODE_INHERIT
	if _atmosphere and is_instance_valid(_atmosphere):
		_atmosphere.process_mode = _atmo_mode
	if _actor:
		_actor.set("mode", Actor.NONE)
		_actor.set("bubble", 0.0)
		_actor.call("refresh")
	_garden.set("actor_shadow_a", 0.0)
	_garden.call("trail", Vector2.ZERO, false)
	_garden.call("end_cine")
	# pular a cena também pula o gatilho da música: ela entra aqui se ainda não entrou
	_garden.call("start_music")
	Kit.hide_hud(get_tree(), false)
	finished.emit(_origin + MEW_END)


# ---------------------------------------------------------------- tela

func _draw_view() -> void:
	var box := _view.size
	if _on:
		# véu da viagem que se abre e faixas de cinema
		var veil := 1.0 - Kit.smooth(t / 0.7)
		if veil > 0.0:
			_view.draw_rect(Rect2(Vector2.ZERO, box), Color(SHADE.r, SHADE.g, SHADE.b, veil * 0.92))
	var bars := Kit.smooth(t / 0.5) * (1.0 - Kit.smooth((t - (Cue.END - 0.4)) / 0.4))
	if bars > 0.01:
		var bh := box.y * 0.085 * bars
		_view.draw_rect(Rect2(0, 0, box.x, bh), Color(0, 0, 0, 0.92))
		_view.draw_rect(Rect2(0, box.y - bh, box.x, bh), Color(0, 0, 0, 0.92))
	if _flash > 0.0:
		_view.draw_rect(Rect2(Vector2.ZERO, box), Color(1.0, 0.85, 0.95, _flash))
	var title := clampf((t - Cue.TITLE) / 0.35, 0.0, 1.0) * clampf((Cue.TITLE + TITLE_FOR - t) / 0.7, 0.0, 1.0)
	_title_group.self_modulate.a = title
	_title.position = Vector2.ZERO
	_title.size = box
	_title_group.visible = title > 0.0
	if title > 0.0:
		_title.queue_redraw()
	if _on and OS.is_debug_build() and t > 1.0 and t < Cue.END - 0.6:
		Kit.text(_view, "Espaço pula a entrada", Vector2(box.x - 150.0, box.y - 22.0), 14, Color(1, 0.88, 0.95, 0.6))


## Nome MEW em letras vetoriais (a Silkscreen desenha o M parecido com H): traços grossos com
## brilho rosa, sombra funda e um reflexo; cada letra cai no lugar com um quique, um brilho corre
## pelas letras e estrelinhas piscam em volta. O subtítulo usa a fonte padrão (M legível).
func _draw_title_layer() -> void:
	_draw_title(_title.size, 1.0)


func _draw_title(box: Vector2, a: float) -> void:
	var ui := clampf(minf(box.x / 1280.0, box.y / 720.0), 0.75, 1.4)
	var center := Vector2(box.x * 0.5, box.y * 0.72)
	var h := 58.0 * ui
	var stroke := 10.0 * ui
	var widths: Array[float] = [0.82, 0.58, 0.9]
	var gap := 0.26 * h
	var total := widths[0] * h + widths[1] * h + widths[2] * h + gap * 2.0
	var x := center.x - total * 0.5
	var top := center.y - h
	for i in 3:
		var w := widths[i] * h
		var k := clampf((t - Cue.TITLE - 0.09 * float(i)) / 0.4, 0.0, 1.0)
		var drop := (1.0 - Kit.back_out(k)) * -26.0 * ui
		if k <= 0.0:
			x += w + gap
			continue
		# a letra entra só pelo quique (opaca): alfa parcial dobraria nas juntas dos traços
		var la := a
		var shine := clampf(1.0 - absf((t - Cue.TITLE - 0.45) * 3.0 - float(i)), 0.0, 1.0)
		var strokes := Kit.glyph(LETTERS[i], Vector2(x, top + drop), w, h)
		Kit.glyph_pass(_title, strokes, stroke * 3.2, Color(TITLE_PINK.r, TITLE_PINK.g, TITLE_PINK.b, 0.1 * la))
		Kit.glyph_pass(_title, strokes, stroke * 2.0, Color(TITLE_PINK.r, TITLE_PINK.g, TITLE_PINK.b, 0.22 * la))
		Kit.glyph_pass(_title, Kit.moved(strokes, Vector2(0, 5.0 * ui)), stroke * 1.25, Color(TITLE_DEEP.r, TITLE_DEEP.g, TITLE_DEEP.b, la))
		Kit.glyph_pass(_title, strokes, stroke * 1.25, Color(TITLE_DEEP.r, TITLE_DEEP.g, TITLE_DEEP.b, la))
		Kit.glyph_pass(_title, strokes, stroke, TITLE_INK.lerp(Color(1, 1, 1), shine * 0.6) * Color(1, 1, 1, la))
		Kit.glyph_pass(_title, Kit.moved(strokes, Vector2(-stroke * 0.18, -stroke * 0.2)), stroke * 0.3, Color(1, 1, 1, (0.45 + 0.5 * shine) * la))
		x += w + gap
	# estrelinhas piscando em volta do nome
	for s in 7:
		var phase := float(s) * 1.7
		var tw := maxf(0.0, sin((t - Cue.TITLE) * 4.0 + phase))
		if tw <= 0.05:
			continue
		var at := center + Vector2((float(s) / 6.0 - 0.5) * total * 1.25, -h * (0.5 + 0.55 * sin(phase * 2.3)))
		var r := (3.0 + 4.0 * tw) * ui
		var c := Color(1, 0.9, 0.98, a * tw)
		_title.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), c, 1.5 * ui)
		_title.draw_line(at - Vector2(0, r), at + Vector2(0, r), c, 1.5 * ui)
	var line := 190.0 * ui * Kit.ease_out((t - Cue.TITLE - 0.2) / 0.6)
	var ly := center.y + 16.0 * ui
	_title.draw_rect(Rect2(center.x - line, ly, line * 2.0, 2.0), Color(TITLE_PINK.r, TITLE_PINK.g, TITLE_PINK.b, a * 0.8))
	var sub := "Templo Mental · Jardim das Pegadas"
	var size := int(18.0 * ui)
	Kit.text(_title, sub, center + Vector2(0, 44.0 * ui), size, TITLE_DEEP, a * 0.9)
	Kit.text(_title, sub, center + Vector2(0, 42.0 * ui), size, Color(1, 0.88, 0.96), a)
