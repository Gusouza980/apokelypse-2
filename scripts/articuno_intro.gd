extends CanvasLayer

## Diretor da entrada do Articuno, "A Fita Azul da Nevasca" (docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md).
## Roda com a árvore pausada (como a do Mew e a do Moltres): move o parceiro, o Articuno
## (articuno_actor.gd), a câmera por planos (a trilha com os picos, parada enquanto a nevasca apaga as
## referências → a curva azul subindo → a silhueta entre as cortinas → o mirante inteiro → o parceiro),
## toca os sons no roteiro (articuno_cue.gd; o tac… tac… e o estalo da fita são posicionais) e desenha
## por cima véu, faixas de cinema e o nome ARTICUNO em letras vetoriais. A arena (articuno_pass.gd)
## cuida de neve, gelo, fitas vermelhas, cristais, lascas e partículas pelo mesmo relógio. No fim devolve câmera, HUD e
## controle e emite `finished` com o ponto onde o Articuno pousou (o rift_system cria ali o chefe de
## verdade). Tudo é função de `t`: pular a cena (Espaço/Esc/Enter só no debug, como nas outras) cai no
## estado final.

signal finished(at: Vector2)

const Cue := preload("res://scripts/articuno_cue.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const Pass := preload("res://scripts/articuno_pass.gd")
const CameraFollow := preload("res://scripts/camera_follow.gd")
const AUDIO := "res://assets/audio/articuno/%s.wav"
const TITLE_FOR := 2.2
const STEP_EVERY := 0.36 ## passada do parceiro na trilha (s)

## Planos de câmera: retângulos de mundo (locais à arena) que precisam caber na tela.
const SH_STAKE := Rect2(-150, 196, 400, 230) ## a fita da entrada, frouxa, batendo na estaca (o nó em primeiro plano)
const SH_OPEN := Rect2(-440, -240, 1190, 680) ## a trilha, o parceiro, as estacas e os dois picos (fixo)
const SH_SHELTER := Rect2(-560, -250, 1150, 660) ## a câmera acompanha o parceiro até o abrigo do paredão
const SH_RISE := Rect2(-340, -620, 700, 640) ## a curva azul subindo para a metade norte
const SH_SIL := Rect2(-30, -590, 470, 350) ## a silhueta entre as cortinas, de perto
const SH_WIDE := Rect2(-420, -700, 1200, 820) ## o mirante inteiro, o Articuno diante dos picos

const SHADE := Color(0.04, 0.06, 0.12)
const TITLE_INK := Color("#f4faff")
const TITLE_ICE := Color("#7cc8ff")
const TITLE_DEEP := Color("#0c2450")
const LETTERS: Array[String] = ["A", "R", "T", "I", "C", "U", "N", "O"]

## (instante, som, dB, tom)
const SOUNDS: Array[Array] = [
	[Cue.GUST_FAR, "gust_far", -6.0, 1.0], [Cue.STORM0, "gust", -2.0, 1.0], [Cue.WAKE, "gust", -5.0, 0.9],
	[Cue.WAKE_FILL, "gust", -6.0, 1.05], [Cue.BLUE0 - 0.3, "crystal_lure", -4.0, 1.0], [Cue.RISE0, "crystal_rise", -3.0, 1.0],
	[Cue.WINGS, "wing_burst", 1.0, 1.0], [Cue.CRY, "articuno_cry", -1.0, 1.0], [Cue.ICE0, "freeze", -4.0, 1.0],
	[Cue.LAND, "land", -4.0, 1.0], [Cue.STEP_ICE, "ice_step", -2.0, 1.0],
	[Cue.LOOK, "ice_creak", -12.0, 1.1],
]

var t := 0.0
var _on := false
var _skip_to := -1.0
var _pass: Node2D
var _actor: Node2D
var _player: Node2D
var _sprite: PmdSprite
var _camera: Camera2D
var _base_zoom := Vector2.ONE
var _origin := Vector2.ZERO
var _view: Control
var _title: Control
var _title_group: CanvasGroup
var _flash := 0.0
var _shake := 0.0
var _bank := Kit.Bank.new(AUDIO)
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _breeze: AudioStreamPlayer
var _storm: AudioStreamPlayer
var _whistle: AudioStreamPlayer
var _hiss: AudioStreamPlayer
var _tac: AudioStreamPlayer2D
var _partner_anim := ""
var _limits := Rect2i()
var _step_ph := 0.0


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = Control.new()
	_view.name = "View"
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.draw.connect(_draw_view)
	add_child(_view)
	_title_group = CanvasGroup.new()
	_title_group.name = "TitleGroup"
	add_child(_title_group)
	_title = Control.new()
	_title.name = "Title"
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.draw.connect(func() -> void: _draw_title(_title.size))
	_title_group.add_child(_title)
	for i in 10:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_breeze = Kit.sfx_player(self, "Breeze")
	_storm = Kit.sfx_player(self, "Storm")
	_whistle = Kit.sfx_player(self, "Whistle")
	_hiss = Kit.sfx_player(self, "Hiss")


## Começa a cena. A árvore já está pausada pelo rift_system.
func play(pass_: Node2D) -> void:
	_pass = pass_
	_origin = pass_.global_position
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_sprite = _player.get_node_or_null("Sprite") as PmdSprite if _player else null
	_actor = pass_.call("actor")
	_camera = _player.get_node_or_null("Camera") as Camera2D if _player else null
	if _camera:
		_base_zoom = CameraFollow.zoom_for(get_viewport().get_visible_rect().size)
		_camera.top_level = true
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_limits = Rect2i(_camera.limit_left, _camera.limit_top, _camera.limit_right - _camera.limit_left, _camera.limit_bottom - _camera.limit_top)
		_camera.limit_left = -10000000
		_camera.limit_top = -10000000
		_camera.limit_right = 10000000
		_camera.limit_bottom = 10000000
	# o tac… tac… e o estalo saem da fita da entrada (o ouvinte é a câmera)
	_tac = AudioStreamPlayer2D.new()
	_tac.name = "EntryRibbon"
	_tac.bus = &"Sfx"
	_tac.process_mode = Node.PROCESS_MODE_ALWAYS
	_tac.max_distance = 2600.0
	_tac.attenuation = 0.8
	_tac.panning_strength = 1.4
	_tac.position = pass_.call("stake_knot", Pass.ENTRY_STAKE)
	pass_.add_child(_tac)
	pass_.call("begin_cine")
	Kit.hide_hud(get_tree(), true)
	t = 0.0
	_on = true
	for p in [[_breeze, "wind_breeze"], [_storm, "wind_storm"], [_whistle, "wind_whistle"], [_hiss, "snow_hiss"]]:
		var player := p[0] as AudioStreamPlayer
		player.stream = _bank.looped(str(p[1]))
		player.volume_db = -60.0
		player.play()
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
	_flash = maxf(0.0, _flash - delta * 2.4)
	_shake = maxf(0.0, _shake - delta * 2.8)
	if not _on:
		# depois do controle devolvido, só o nome ARTICUNO termina de sumir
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
	_drive_partner(now, delta)
	_drive_actor(now)
	_pass.set("partner_at", _player.global_position - _origin if _player else Vector2.ZERO)
	_pass.call("set_time", now, prev)
	if stepped:
		_cross(prev, now)
	_ambience(now)
	_drive_camera(now)
	_view.queue_redraw()


# ---------------------------------------------------------------- sons

func _play(sound: String, db: float, pitch: float) -> void:
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = _bank.get_stream(sound)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func _cross(prev: float, now: float) -> void:
	for cue in SOUNDS:
		var at := float(cue[0])
		if prev < at and now >= at:
			_play(str(cue[1]), float(cue[2]), float(cue[3]))
	for k in Cue.TAC.size():
		if prev < Cue.TAC[k] and now >= Cue.TAC[k]:
			_tac.stream = _bank.get_stream("ribbon_tac")
			_tac.volume_db = -1.0
			_tac.pitch_scale = 1.0 - 0.06 * float(k)
			_tac.play()
	if prev < Cue.SNAP and now >= Cue.SNAP:
		_tac.stream = _bank.get_stream("ribbon_snap")
		_tac.volume_db = 0.0
		_tac.pitch_scale = 1.0
		_tac.play()
	# as outras fitas esticam em onda (estalos mais fracos, cada vez mais longe)
	for k in 3:
		var at := Cue.SNAP + 0.2 + Cue.SNAP_WAVE * (0.25 + 0.35 * float(k))
		if prev < at and now >= at:
			_play("ribbon_snap", -10.0 - 2.0 * float(k), 1.08 + 0.05 * float(k))
	# passos no cascalho enquanto anda; os três passos atrás da fita
	if now < Cue.WALK1:
		var n0 := int(floor(prev / STEP_EVERY))
		var n1 := int(floor(now / STEP_EVERY))
		if n1 > n0 and now > 0.2:
			_play("gravel_step", -7.0 + 2.0 * Kit.smooth((now - Cue.STORM0) / 2.0) * -1.0, 0.92 + 0.08 * float(n1 % 3))
	for k in Cue.STEPS.size():
		if prev < Cue.STEPS[k] and now >= Cue.STEPS[k]:
			_play("gravel_step", -9.0, 0.95 + 0.05 * float(k))
	# lascas: ricochete na laje ou fincada na neve
	var hits: Array = _pass.call("shard_hits")
	for h in hits:
		var hv := h as Vector2
		if prev < hv.x and now >= hv.x:
			_play("shard_stick" if hv.y > 0.5 else "shard_ricochet", -12.0, 0.9 + 0.2 * fmod(hv.x * 37.0, 1.0))
	if prev < Cue.WINGS and now >= Cue.WINGS:
		_shake = 1.0
		_flash = 0.3
	if prev < Cue.LAND and now >= Cue.LAND:
		_shake = 0.25
	if prev < Cue.MUSIC and now >= Cue.MUSIC:
		_pass.call("start_music")


## O vento muda de caráter: brisa → rajada ao longe → nevasca com assobio → no abrigo o assobio
## diminui (a neve continua) → as asas limpam o ar → a música.
func _ambience(now: float) -> void:
	var breeze := clampf(now / 0.6, 0.0, 1.0) * (1.0 - 0.8 * Kit.smooth((now - Cue.STORM0) / 1.5))
	var storm := 0.25 * Kit.smooth((now - Cue.GUST_FAR) / 1.0)
	storm = lerpf(storm, 1.0, Kit.smooth((now - Cue.STORM0) / (Cue.STORM1 - Cue.STORM0)))
	storm *= 1.0 - 0.45 * Kit.smooth((now - Cue.SHELTER + 0.3) / 0.6)
	storm = lerpf(storm, 0.25, Kit.smooth((now - Cue.WINGS) / 0.4))
	storm *= 1.0 - Kit.smooth((now - Cue.END + 0.6) / 0.6)
	var whistle := Kit.smooth((now - Cue.STORM0 - 0.5) / 1.5) * (1.0 - 0.95 * Kit.smooth((now - Cue.SHELTER + 0.3) / 0.7))
	whistle *= 1.0 - Kit.smooth((now - Cue.WINGS) / 0.3)
	var hiss := Kit.smooth((now - Cue.GRAINS) / 0.5) * 0.5 + 0.5 * Kit.smooth((now - Cue.STORM0) / 1.5)
	hiss *= 1.0 - 0.85 * Kit.smooth((now - Cue.WINGS) / 0.5)
	hiss *= 1.0 - Kit.smooth((now - Cue.END + 0.6) / 0.6)
	_breeze.volume_db = linear_to_db(maxf(breeze, 0.0001)) - 10.0
	_storm.volume_db = linear_to_db(maxf(storm, 0.0001)) - 3.0
	_whistle.volume_db = linear_to_db(maxf(whistle, 0.0001)) - 9.0
	_hiss.volume_db = linear_to_db(maxf(hiss, 0.0001)) - 11.0
	if now >= Cue.STORM0 and now < Cue.WINGS:
		_shake = maxf(_shake, 0.06 * float(_pass.call("storm_density")))


# ---------------------------------------------------------------- parceiro

func _partner_path(u: float) -> Vector2:
	# sobe a trilha ao lado das estacas, puxando para oeste quando a trilha some
	var p0 := Pass.PARTNER_FROM
	var p1 := Vector2(14, 320)
	var p2 := Vector2(-40, 170)
	var p3 := Pass.PARTNER_STOP
	var k := 1.0 - u
	return p0 * k * k * k + p1 * 3.0 * k * k * u + p2 * 3.0 * k * u * u + p3 * u * u * u


func _drive_partner(now: float, delta: float) -> void:
	if _player == null or _sprite == null:
		return
	var at := Pass.PARTNER_STOP
	var walking := false
	var face := 4
	if now < Cue.WALK1:
		walking = true
		# anda cada vez mais devagar quando a nevasca chega
		var u := clampf(now / Cue.WALK1, 0.0, 1.0)
		at = _partner_path(1.0 - pow(1.0 - u, 1.55))
		var ahead := _partner_path(minf(1.0 - pow(1.0 - minf(u + 0.02, 1.0), 1.55), 1.0)) - at
		if ahead.length() > 0.01:
			face = PmdSprite.dir_from_angle(ahead.angle())
		walking = u < 0.985
	elif now < Cue.STEPS[0] - 0.05:
		# parado: procura a próxima fita (noroeste) e, quando a ponta azul passa, olha para ela
		face = 5
		if now >= Cue.BLUE0 + 0.2:
			var tip: Vector2 = (_pass.call("crystals") as Node2D).call("centroid")
			if tip != Vector2.INF:
				face = PmdSprite.dir_from_angle((tip - Pass.PARTNER_STOP).angle())
	elif now < Cue.SHELTER:
		# três passos automáticos atrás dela, até o abrigo do paredão
		var k := 0.0
		for i in Cue.STEPS.size():
			k += Kit.smooth((now - Cue.STEPS[i] + 0.05) / 0.26)
		at = Pass.PARTNER_STOP.lerp(Pass.SHELTER_AT, k / float(Cue.STEPS.size()))
		walking = true
		face = PmdSprite.dir_from_angle((Pass.SHELTER_AT - Pass.PARTNER_STOP).angle())
	else:
		at = Pass.SHELTER_AT
		face = PmdSprite.dir_from_angle((Pass.SHELTER_AT - Pass.PARTNER_STOP).angle())
		if now >= Cue.LOOK_UP:
			face = PmdSprite.dir_from_angle((Pass.HOVER_FEET - Vector2(0, 200) - Pass.SHELTER_AT).angle())
		if now >= Cue.STEP_ICE - 0.05:
			# sai do abrigo e dá um passo no gelo
			var k := Kit.smooth((now - Cue.STEP_ICE + 0.05) / 0.32)
			at = Pass.SHELTER_AT.lerp(Pass.PARTNER_END, k)
			walking = k < 1.0
			face = PmdSprite.dir_from_angle((Pass.LAND_FEET - Pass.PARTNER_END).angle())
	_player.global_position = _origin + at
	_player.set("velocity", Vector2.ZERO)
	_sprite.facing = face
	var want := "Walk" if walking else "Idle"
	if want != _partner_anim:
		_partner_anim = want
		_sprite.loop(want, 1.0)
	_sprite.advance(delta)
	_sprite._apply_frame()
	# levanta a cabeça quando a fita sobe; encolhe com o golpe das asas
	var lift := 0.0
	var squash := Vector2.ONE
	if now >= Cue.LOOK_UP and now < Cue.LOOK_UP + 0.5:
		var k := sin(PI * (now - Cue.LOOK_UP) / 0.5)
		lift = 4.0 * k
		squash = Vector2(1.0 - 0.04 * k, 1.0 + 0.06 * k)
	if now >= Cue.WINGS and now < Cue.WINGS + 0.35:
		var k := sin(PI * (now - Cue.WINGS) / 0.35)
		squash = Vector2(1.0 + 0.08 * k, 1.0 - 0.1 * k)
	_sprite.set_pose(Vector2(0, -lift), squash)


# ---------------------------------------------------------------- Articuno

func _drive_actor(now: float) -> void:
	if _actor == null:
		return
	var a := _actor
	var body_on := now >= Cue.RISE0 - 0.1
	var feet := Pass.DESCENT_FEET
	var lift := 300.0
	var size := 1.28
	var squash := Vector2.ONE
	var row := 3
	var anim := "Idle"
	var lock := 3
	var sil := 1.0
	var c_tail := 0.0
	var spread := 0.0
	var rim := 0.0
	var c_body := 0.0
	var c_crest := 0.0
	var veil := 0.0
	var reveal := 0.0
	var frost := 0.0
	var aura := 0.0
	var shadow := 0.0
	if body_on:
		# desce na metade norte com as asas meio recolhidas, a cauda pendendo para o parceiro
		var d := Kit.ease_out((now - Cue.RISE0) / (Cue.WINGS - Cue.RISE0))
		feet = Pass.DESCENT_FEET.lerp(Pass.HOVER_FEET, d)
		lift = lerpf(300.0, Pass.HOVER_LIFT + 10.0, d) + 5.0 * sin(now * 2.2)
		reveal = Kit.smooth((now - Cue.SIL0) / 0.8)
		veil = lerpf(0.5, 0.08, Kit.smooth((now - Cue.SIL0) / 1.2))
		c_tail = Kit.smooth((now - Cue.TAIL_C) / 0.5)
		c_body = Kit.smooth((now - Cue.BODY_C) / 0.55)
		c_crest = Kit.smooth((now - Cue.CREST_C) / 0.45)
		sil = 1.0 - Kit.smooth((now - Cue.CREST_C - 0.35) / 0.3)
		# a cor corre de forma contínua da ponta da cauda até a crista; a luz de contorno some com ela
		spread = Kit.smooth((now - Cue.TAIL_C) / (Cue.CREST_C + 0.45 - Cue.TAIL_C))
		rim = reveal * (1.0 - Kit.smooth((now - Cue.CREST_C) / 0.6))
		shadow = reveal * 0.6
		aura = 0.3 * reveal
		if now >= Cue.WINGS:
			# abre as duas asas de uma vez para frear: o quadro de asas abertas entra esticado
			anim = "Charge"
			lock = 0
			var b := clampf((now - Cue.WINGS) / 0.3, 0.0, 1.0)
			squash = Vector2(lerpf(1.22, 1.0, Kit.back_out(b)), lerpf(0.84, 1.0, Kit.ease_out(b)))
			feet = Pass.HOVER_FEET
			lift = Pass.HOVER_LIFT + 8.0 * sin((now - Cue.WINGS) * 3.0) - 10.0 * (1.0 - b)
			frost = 1.0 - Kit.smooth((now - Cue.WINGS) / 0.8)
			aura = 0.3 + 0.9 * (1.0 - b)
			veil = 0.0
		if now >= Cue.LAND0:
			# pousa na borda norte; vira de frente no caminho (linhas da folha, como nas andanças)
			var u := clampf((now - Cue.LAND0) / (Cue.LAND - Cue.LAND0), 0.0, 1.0)
			feet = Pass.HOVER_FEET.lerp(Pass.LAND_FEET, Kit.smooth(u))
			lift = Pass.HOVER_LIFT * (1.0 - Kit.smooth(u)) + 6.0 * sin(PI * u)
			size = lerpf(1.28, 1.0, Kit.smooth(u))
			anim = "Charge" if u < 0.25 else "Idle"
			lock = 0 if u < 0.25 else 3
			row = 3 if u < 0.4 else (2 if u < 0.55 else (1 if u < 0.7 else 0))
			squash = Vector2.ONE
			aura = 0.3 * (1.0 - u)
			if now >= Cue.LAND:
				var k := clampf((now - Cue.LAND) / 0.25, 0.0, 1.0)
				squash = Vector2(1.0 + 0.08 * sin(PI * k), 1.0 - 0.1 * sin(PI * k))
			if now >= Cue.LOOK:
				# ao ouvir o passo, volta a cabeça para o parceiro
				row = 7
			if now >= Cue.BATTLE:
				# assume posição de batalha (de frente, asas abertas)
				row = 0
				lock = -1
				var k := clampf((now - Cue.BATTLE) / 0.3, 0.0, 1.0)
				squash = Vector2(1.0 - 0.06 * sin(PI * k), 1.0 + 0.08 * sin(PI * k))
				# e avança em voo baixo até a posição de batalha (onde o chefe nasce)
				var v := clampf((now - Cue.BATTLE) / (Cue.END - Cue.BATTLE - 0.1), 0.0, 1.0)
				feet = Pass.LAND_FEET.lerp(Pass.BATTLE_FEET, Kit.smooth(v))
				lift = 22.0 * sin(PI * v)
		shadow = maxf(shadow, 1.0 if now >= Cue.WINGS else 0.0)
	a.set("visible_body", body_on and reveal > 0.0)
	a.set("feet", feet)
	a.set("lift", lift)
	a.set("size", size)
	a.set("squash", squash)
	a.set("row", row)
	a.set("anim", anim)
	a.set("anim_t", now)
	a.set("frame_lock", lock)
	a.set("sil", sil)
	a.set("spread", spread if now < Cue.CREST_C + 0.5 else 1.0)
	a.set("rim", rim)
	a.set("c_tail", c_tail)
	a.set("c_body", c_body)
	a.set("c_crest", c_crest)
	a.set("veil", veil)
	a.set("reveal", reveal)
	a.set("frost", frost)
	a.set("aura", aura)
	a.set("clock", now)
	a.call("refresh")
	# a fita termina na ponta da cauda do quadro (posada desde RISE0, mesmo invisível)
	# os cristais conduzem até o corpo (posado desde RISE0, mesmo invisível)
	_pass.set("bird_at", feet - Vector2(0, lift) if body_on else Vector2.INF)
	_pass.set("gap_at", feet - Vector2(0, lift + 60.0))
	_pass.set("actor_shadow", Vector3(feet.x, feet.y, lift))
	_pass.set("actor_shadow_a", shadow)


# ---------------------------------------------------------------- câmera e fim

func _shot(now: float, view: Vector2) -> Array:
	var keys: Array = [
		[0.0, SH_OPEN], [0.85, SH_OPEN], [1.4, SH_STAKE], [Cue.SNAP + 0.1, SH_STAKE], [Cue.SNAP + 0.65, SH_OPEN], [Cue.BLUE_STOP, SH_OPEN], [Cue.SHELTER, SH_SHELTER], [Cue.CAM_UP, SH_SHELTER], [Cue.RISE1, SH_RISE], [Cue.SIL0 + 0.5, SH_SIL],
		[Cue.WINGS, SH_SIL], [Cue.WINGS + 0.75, SH_WIDE], [Cue.LAND0, SH_WIDE],
	]
	var from: Rect2 = keys[0][1]
	var to: Rect2 = from
	var k := 0.0
	for i in keys.size() - 1:
		var t0 := float(keys[i][0])
		var t1 := float(keys[i + 1][0])
		if now >= t0:
			from = keys[i][1]
			to = keys[i + 1][1]
			k = Kit.smooth((now - t0) / maxf(t1 - t0, 0.001))
	var za := _fit(from, view)
	var zb := _fit(to, view)
	var zoom := exp(lerpf(log(za), log(zb), k))
	var center := from.get_center().lerp(to.get_center(), k)
	return [center, zoom]


func _fit(r: Rect2, view: Vector2) -> float:
	return minf(view.x / r.size.x, view.y / r.size.y)


func _drive_camera(now: float) -> void:
	if _camera == null:
		return
	var view := get_viewport().get_visible_rect().size
	_base_zoom = CameraFollow.zoom_for(view)
	var shot := _shot(now, view)
	var at: Vector2 = _origin + (shot[0] as Vector2)
	var zoom := float(shot[1])
	# o convite: a câmera desce até o parceiro (o zoom da partida), um pouco a nordeste enquanto o
	# Articuno pousa e se vira, e termina exatamente no parceiro (sem pulo ao devolver)
	var back := Kit.smooth((now - Cue.LAND0) / 1.4)
	if back > 0.0 and _player:
		var lean := Vector2(110, -120) * (1.0 - Kit.smooth((now - (Cue.END - 0.7)) / 0.7))
		at = at.lerp(_player.global_position + lean, back)
		zoom = exp(lerpf(log(zoom), log(_base_zoom.x), back))
	var kick := Vector2(sin(now * 47.0), sin(now * 41.0 + 1.3)) * 7.0 * _shake
	_camera.global_position = at + kick
	_camera.zoom = Vector2(zoom, zoom)
	_pass.call("sync_camera", at + kick - _origin, zoom)


func _finish() -> void:
	_on = false
	for p in [_breeze, _storm, _whistle, _hiss]:
		(p as AudioStreamPlayer).stop()
	if _tac and is_instance_valid(_tac):
		_tac.queue_free()
	if _sprite:
		_sprite.set_tilt(0.0, Vector2.ZERO)
		_sprite.set_pose(Vector2.ZERO, Vector2.ONE)
		_sprite.facing = PmdSprite.dir_from_angle((Pass.LAND_FEET - Pass.PARTNER_END).angle())
		_sprite.loop("Idle", 1.0)
	if _player:
		_player.global_position = _origin + Pass.PARTNER_END
	if _camera:
		_camera.top_level = false
		_camera.limit_left = _limits.position.x
		_camera.limit_top = _limits.position.y
		_camera.limit_right = _limits.end.x
		_camera.limit_bottom = _limits.end.y
		_camera.position = Vector2.ZERO
		_camera.zoom = _base_zoom
		_camera.process_mode = Node.PROCESS_MODE_INHERIT
	if _actor:
		_actor.set("visible_body", false)
		_actor.call("refresh")
	_pass.set("actor_shadow_a", 0.0)
	_pass.set("bird_at", Vector2.INF)
	_pass.call("end_cine")
	# pular a cena também pula o gatilho da música: ela entra aqui se ainda não entrou
	_pass.call("start_music")
	Kit.hide_hud(get_tree(), false)
	finished.emit(_origin + Pass.BATTLE_FEET)


# ---------------------------------------------------------------- tela

func _draw_view() -> void:
	var box := _view.size
	if _on:
		var veil := 1.0 - Kit.smooth(t / 0.7)
		if veil > 0.0:
			_view.draw_rect(Rect2(Vector2.ZERO, box), Color(SHADE.r, SHADE.g, SHADE.b, veil * 0.92))
		# o frio da nevasca: a imagem esfria e escurece um pouco nas bordas
		var cold := float(_pass.call("storm_density")) * (1.0 - float(_pass.call("east_only")))
		if cold > 0.01:
			_view.draw_rect(Rect2(Vector2.ZERO, box), Color(0.55, 0.68, 0.9, 0.08 * cold))
	var bars := Kit.smooth(t / 0.5) * (1.0 - Kit.smooth((t - (Cue.END - 0.4)) / 0.4))
	if bars > 0.01:
		var bh := box.y * 0.085 * bars
		_view.draw_rect(Rect2(0, 0, box.x, bh), Color(0, 0, 0, 0.92))
		_view.draw_rect(Rect2(0, box.y - bh, box.x, bh), Color(0, 0, 0, 0.92))
	if _flash > 0.0:
		_view.draw_rect(Rect2(Vector2.ZERO, box), Color(0.85, 0.94, 1.0, _flash))
	var title := clampf((t - Cue.TITLE) / 0.35, 0.0, 1.0) * clampf((Cue.TITLE + TITLE_FOR - t) / 0.7, 0.0, 1.0)
	_title_group.self_modulate.a = title
	_title.position = Vector2.ZERO
	_title.size = box
	_title_group.visible = title > 0.0
	if title > 0.0:
		_title.queue_redraw()
	if _on and OS.is_debug_build() and t > 1.0 and t < Cue.END - 0.6:
		Kit.text(_view, "Espaço pula a entrada", Vector2(box.x - 150.0, box.y - 22.0), 14, Color(0.92, 0.96, 1.0, 0.6))


## Nome ARTICUNO em letras vetoriais (a Silkscreen desenha o M parecido com H; aqui não há M, mas as
## entradas usam todas o mesmo desenho): traços grossos com halo gelado, sombra funda e um reflexo;
## cada letra desce com geada, um brilho frio corre pelas letras e cristais caem em volta.
func _draw_title(box: Vector2) -> void:
	var ui := clampf(minf(box.x / 1280.0, box.y / 720.0), 0.62, 1.4)
	var center := Vector2(box.x * 0.5, box.y * 0.77) # abaixo do parceiro e acima do dock da HUD
	var h := 52.0 * ui
	var stroke := 8.5 * ui
	var gap := 0.24 * h
	var total := -gap
	for l in LETTERS:
		total += float(Kit.GLYPH_W[l]) * h + gap
	var x := center.x - total * 0.5
	var top := center.y - h
	for i in LETTERS.size():
		var w := float(Kit.GLYPH_W[LETTERS[i]]) * h
		var k := clampf((t - Cue.TITLE - 0.05 * float(i)) / 0.4, 0.0, 1.0)
		if k <= 0.0:
			x += w + gap
			continue
		var drop := -(1.0 - Kit.back_out(k)) * 20.0 * ui
		var shine := clampf(1.0 - absf((t - Cue.TITLE - 0.45) * 4.0 - float(i) * 0.55), 0.0, 1.0)
		var strokes := Kit.glyph(LETTERS[i], Vector2(x, top + drop), w, h)
		Kit.glyph_pass(_title, strokes, stroke * 3.4, Color(TITLE_ICE.r, TITLE_ICE.g, TITLE_ICE.b, 0.1))
		Kit.glyph_pass(_title, strokes, stroke * 2.1, Color(TITLE_ICE.r, TITLE_ICE.g, TITLE_ICE.b, 0.24))
		Kit.glyph_pass(_title, Kit.moved(strokes, Vector2(0, 5.0 * ui)), stroke * 1.3, TITLE_DEEP)
		Kit.glyph_pass(_title, strokes, stroke * 1.3, TITLE_DEEP)
		Kit.glyph_pass(_title, strokes, stroke, TITLE_INK.lerp(Color(0.7, 0.9, 1.0), 0.25 + 0.5 * (1.0 - shine)))
		Kit.glyph_pass(_title, Kit.moved(strokes, Vector2(-stroke * 0.18, -stroke * 0.22)), stroke * 0.3, Color(1, 1, 1, 0.5 + 0.45 * shine))
		x += w + gap
	# cristais de neve caindo em volta do nome
	for s in 10:
		var ph := float(s) * 1.73
		var life := fmod((t - Cue.TITLE) * 0.7 + ph * 0.41, 1.0)
		var at := center + Vector2((float(s) / 9.0 - 0.5) * total * 1.15 + sin(ph * 3.0 + t * 1.6) * 8.0 * ui, -h * 1.5 + life * h * 1.9)
		var r := (2.0 + 1.4 * (1.0 - life)) * ui
		var c := Color(0.85, 0.95, 1.0, 0.9 * sin(PI * life))
		_title.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), c, 1.2 * ui, true)
		_title.draw_line(at - Vector2(0, r), at + Vector2(0, r), c, 1.2 * ui, true)
	var line := 210.0 * ui * Kit.ease_out((t - Cue.TITLE - 0.2) / 0.6)
	var ly := center.y + 16.0 * ui
	_title.draw_rect(Rect2(center.x - line, ly, line * 2.0, 2.0), Color(TITLE_ICE.r, TITLE_ICE.g, TITLE_ICE.b, 0.85))
	var sub := "O Passo das Fitas · A Fita Azul da Nevasca"
	var size := int(17.0 * ui)
	Kit.text(_title, sub, center + Vector2(0, 44.0 * ui), size, TITLE_DEEP, 0.9)
	Kit.text(_title, sub, center + Vector2(0, 42.0 * ui), size, Color(0.93, 0.97, 1.0))
