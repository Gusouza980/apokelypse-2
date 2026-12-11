extends CanvasLayer

## Diretor da entrada do Moltres, "A Última Volta da Chama" (docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md).
## Roda com a árvore pausada (como a do Mew): move o parceiro, o Moltres (moltres_actor.gd), a câmera
## por planos (entrada → estádio inteiro → pira → quadro principal → jogador), toca os sons no roteiro
## (moltres_cue.gd; os de lugar certo — brasa, bandeirolas, argola — são posicionais e dão a volta
## na arena) e desenha por cima véu, faixas de cinema, clarão e o nome MOLTRES. A arena
## (moltres_stadium.gd) cuida de brasa, bandeirolas, folhas, cinza, chamas e partículas pelo mesmo
## relógio. Pixel art (revisão de 2026-12-11): o Moltres fica sempre em escala 1 na grade de arte, o
## tremor anda em px de arte inteiros, véu, clarão e luz da erupção mudam em degraus e o nome é de
## blocos (bitmap 5 × 7). No fim devolve câmera, HUD e controle e emite `finished` com o ponto onde o Moltres paira
## (o rift_system cria ali o chefe de verdade). Tudo é função de `t`: pular a cena (Espaço/Esc/Enter
## só no debug, como no Mew) cai no estado final.

signal finished(at: Vector2)

const Cue := preload("res://scripts/moltres_cue.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const Stadium := preload("res://scripts/moltres_stadium.gd")
const CameraFollow := preload("res://scripts/camera_follow.gd")
const AUDIO := "res://assets/audio/moltres/%s.wav"

## Lugares do roteiro, locais à arena (coordenadas de tela: y − altura).
const PARTNER_FROM := Vector2(0, 560) ## entra pelo túnel do sul
const PARTNER_AT := Stadium.PARTNER_AT
const MOLTRES_END := Vector2(0, -128) ## onde o Moltres paira quando a luta começa
const RIM_FEET := Vector2(0, -641) ## pés na borda da frente da taça
const DIVE_FROM := Vector2(0, -470) ## chão sob o Moltres quando salta da pira
const PASS_AT := Vector2(88, 66) ## passa de lado, junto ao parceiro
const TORCH_PASS := Stadium.TORCH_AT + Vector2(-14, 10) ## a ponta da asa cruza a tocha
const FLY_R := 322.0 ## raio da meia volta pela pista
const TITLE_FOR := 1.7

## Planos de câmera: centro e tamanho do retângulo de mundo que precisa caber na tela.
const SH_ENTER := Rect2(-360, 80, 760, 440)
const SH_WIDE := Rect2(-570, -640, 1140, 1180)
const SH_STAIRS := Rect2(-360, -760, 720, 560)
const SH_PIRA := Rect2(-300, -870, 600, 390)
const SH_ERUPT := Rect2(-560, -1290, 1120, 830) ## a erupção inteira, com o topo do jorro e a fumaça
const SH_SIL := Rect2(-370, -1150, 740, 570) ## perto da silhueta, até a sucção
const SH_TABLEAU := Rect2(-560, -860, 1120, 1190)

const ART := PmdSprite.ART
const FRAME := 1.0 / 30.0 ## um "quadro" de pixel art dos degraus (clarões, letras)
const SHADE := Color(0.08, 0.03, 0.02)
const TITLE_FONT := preload("res://assets/fonts/Silkscreen-Bold.ttf")
const TITLE_PALE := Color("#fff5bd")
const TITLE_YEL := Color("#ffcc3d")
const TITLE_FIRE := Color("#ff7814")
const TITLE_RED := Color("#d62b0a")
const TITLE_INK := Color("#2f0f0a")
const NAME := "MOLTRES"
## Letras de pixel (5 × 7).
const GLYPHS := {
	"M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
	"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
}

## (instante, som, dB, tom)
const SOUNDS: Array[Array] = [
	[Cue.GUST, "gust", -1.0, 1.0], [Cue.GUST + 0.03, "flag_snap", -3.0, 1.0],
	[Cue.PLUCK, "ember_pluck", -6.0, 1.0], [Cue.DROP, "ember_bounce", -5.0, 1.0],
	[Cue.BOUNCE, "ember_bounce", -9.0, 1.2], [Cue.LEAVES, "leaves", -7.0, 1.0],
	[Cue.CLAPS0, "applause", -4.0, 1.0],
	[Cue.INTO, "ember_drop", -4.0, 1.0], [Cue.CATCH, "flame_catch", -3.0, 1.0],
	[Cue.SUCK, "suck", -1.0, 1.0], [Cue.BEAT, "wing_burst", 1.0, 1.0],
	[Cue.TAIL0, "tail_fire", -6.0, 1.0], [Cue.SONG, "moltres_song", 0.0, 1.0],
	[Cue.BEAT + 0.1, "ash_sweep", -3.0, 1.0], [Cue.LEAP, "dive", -2.0, 1.0],
	[Cue.PASS - 0.2, "flyby", 0.0, 1.0], [Cue.TORCH, "relight", -3.0, 1.0],
]

var t := 0.0
var _on := false
var _skip_to := -1.0
var _stadium: Node2D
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
var _flash := 0.0
var _shake := 0.0
var _bank := Kit.Bank.new(AUDIO)
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _wind: AudioStreamPlayer
var _applause: AudioStreamPlayer
var _roar: AudioStreamPlayer ## o rugido da erupção, que cresce e é cortado na antecipação
var _run: AudioStreamPlayer2D
var _pira_fire: AudioStreamPlayer2D
var _ring: AudioStreamPlayer2D
var _flags: Array[AudioStreamPlayer2D] = []
var _partner_anim := ""
var _pass_at := PASS_AT ## passa de lado sem cobrir o parceiro (mais longe dos grandes)
var _limits := Rect2i() ## limites da câmera da partida (a cena enquadra além deles)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = Control.new()
	_view.name = "View"
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.draw.connect(_draw_view)
	add_child(_view)
	# o nome num CanvasGroup: desenhado opaco e esmaecido de uma vez (sem o alfa dobrar nas juntas)
	_title_group = CanvasGroup.new()
	_title_group.name = "TitleGroup"
	add_child(_title_group)
	_title = Control.new()
	_title.name = "Title"
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.draw.connect(_draw_title)
	_title_group.add_child(_title)
	for i in 10:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_wind = Kit.sfx_player(self, "Wind")
	_applause = Kit.sfx_player(self, "Applause")
	_roar = Kit.sfx_player(self, "Roar")


## Começa a cena. A árvore já está pausada pelo rift_system.
func play(stadium: Node2D) -> void:
	_stadium = stadium
	_origin = stadium.global_position
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_sprite = _player.get_node_or_null("Sprite") as PmdSprite if _player else null
	_actor = stadium.call("actor")
	if _sprite:
		var idle: Dictionary = _sprite.sheet_book().get("Idle", {})
		var half := float(idle.get("w", 32)) * PmdSprite.ART * 0.5 * 0.6
		_pass_at = Vector2(maxf(PASS_AT.x, half + 66.0), PASS_AT.y)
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
	var world := get_tree().get_first_node_in_group("world")
	_atmosphere = world.get_node_or_null("Atmosphere") if world else null
	if _atmosphere:
		_atmo_mode = _atmosphere.process_mode
		_atmosphere.process_mode = Node.PROCESS_MODE_ALWAYS
	# sons de lugar certo: ficam no mundo (o ouvinte é a câmera, então o pan dá a volta na arena)
	_run = _spot("EmberRun", Vector2.ZERO, 1.0)
	_pira_fire = _spot("PiraFire", Stadium.PIRA_RIM, 1.2)
	_ring = _spot("Ring", Stadium.PIRA_RIM, 0.6)
	_ring.position = stadium.call("pole_base", 7)
	for i in Stadium.POLE_ANGLES.size():
		var p := _spot("Flag%d" % i, stadium.call("pole_base", i), 0.7)
		_flags.append(p)
	stadium.call("begin_cine")
	Kit.hide_hud(get_tree(), true)
	t = 0.0
	_on = true
	_wind.stream = _bank.looped("wind")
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
	_flash = maxf(0.0, _flash - delta * 2.2)
	_shake = maxf(0.0, _shake - delta * 2.5)
	if not _on:
		# depois do controle devolvido, só o nome MOLTRES termina de sumir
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
	_stadium.call("set_time", now, prev)
	if stepped:
		_cross(prev, now)
	_ambience(now, stepped)
	_drive_partner(now, delta)
	_drive_actor(now)
	_drive_camera(now)
	_view.queue_redraw()


# ---------------------------------------------------------------- sons

func _spot(node_name: String, at: Vector2, falloff: float) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.name = node_name
	p.bus = &"Sfx"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.max_distance = 2600.0
	p.attenuation = falloff
	p.panning_strength = 1.6
	p.position = at
	_stadium.add_child(p)
	return p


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
			if str(cue[1]) == "applause":
				_applause.stream = _bank.get_stream("applause")
				_applause.volume_db = float(cue[2])
				_applause.play()
			else:
				_play(str(cue[1]), float(cue[2]), float(cue[3]))
	# a argola: no começo, e de novo quando as palmas cessam
	for at in [0.25, Cue.RING]:
		if prev < at and now >= at:
			_ring.stream = _bank.get_stream("ring_clink")
			_ring.volume_db = -5.0
			_ring.play()
	# cada bandeirola estala quando a brasa passa (o som dá a volta na arena)
	for i in _flags.size():
		var pass_t := float(_stadium.call("flag_pass", i))
		if prev < pass_t and now >= pass_t and pass_t > Cue.RUN0 + 0.05:
			_flags[i].stream = _bank.get_stream("flag_flap")
			_flags[i].volume_db = -2.0
			_flags[i].pitch_scale = 0.92 + 0.04 * float(i % 4)
			_flags[i].play()
	# saltos de degrau em degrau
	for k in Cue.HOPS:
		var hop := Cue.CROSS1 + (Cue.STAIRS1 - Cue.CROSS1) * (float(k) + 1.0) / float(Cue.HOPS)
		if prev < hop and now >= hop:
			_play("ember_bounce", -9.0 + float(k) * 0.4, 1.1 + 0.06 * float(k))
	if prev < Cue.ERUPT0 and now >= Cue.ERUPT0:
		_roar.stream = _bank.get_stream("eruption")
		_roar.volume_db = 0.0
		_roar.play()
	for p in Cue.PULSES:
		if prev < p and now >= p:
			_play("erupt_pulse", -3.0, 0.92 + 0.04 * float(Cue.PULSES.find(p)))
			_flash = maxf(_flash, 0.06)
	var bombs: int = Stadium.N_BOMBS
	for i in bombs:
		var land := float((_stadium.get("_bomb_t0") as PackedFloat32Array)[i]) + float((_stadium.get("_bomb_dur") as PackedFloat32Array)[i])
		if prev < land and now >= land:
			_play("bomb_land", -9.0, 0.85 + 0.05 * float(i % 5))
	if prev < Cue.BEAT and now >= Cue.BEAT:
		_shake = 1.0
		_flash = 0.45
	if prev < Cue.PASS and now >= Cue.PASS:
		_shake = 0.35
	if prev < Cue.MUSIC and now >= Cue.MUSIC:
		_stadium.call("start_music")


## Vento de montanha o tempo todo; a brasa crepita enquanto corre; a pira crepita acesa; as palmas
## cessam de uma vez quando a brasa cai na pira.
func _ambience(now: float, stepped: bool) -> void:
	var hush := Kit.smooth((now - Cue.SUCK) / 0.3) * (1.0 - Kit.smooth((now - Cue.BEAT) / 0.4))
	var wind := clampf(now / 0.5, 0.0, 1.0) * (1.0 - 0.35 * Kit.smooth((now - Cue.MUSIC) / 0.6)) * (1.0 - 0.9 * hush)
	if now >= Cue.SUCK and _roar.playing:
		_roar.volume_db -= 90.0 * get_process_delta_time()
		if _roar.volume_db < -50.0:
			_roar.stop()
	# o tremor cresce com a erupção e para de uma vez na antecipação
	if now >= Cue.ERUPT0 and now < Cue.SUCK:
		_shake = maxf(_shake, 0.6 * float(_stadium.call("erupt")))
	_wind.volume_db = linear_to_db(maxf(wind, 0.0001)) - 6.0
	var running := now >= Cue.RUN0 and now < Cue.INTO and bool(_stadium.call("ember_on"))
	_run.position = _stadium.call("ember_at")
	if running and stepped and not _run.playing:
		_run.stream = _bank.looped("ember_run")
		_run.volume_db = -6.0
		_run.play()
	elif not running and _run.playing:
		_run.stop()
	if now >= Cue.INTO and _applause.playing:
		_applause.volume_db -= 160.0 * get_process_delta_time()
		if _applause.volume_db < -50.0:
			_applause.stop()
	var fire := now >= Cue.CATCH and now < Cue.LEAP + 0.3 and (now < Cue.SUCK or now >= Cue.BEAT)
	if fire and stepped and not _pira_fire.playing:
		_pira_fire.stream = _bank.looped("torch_crackle")
		_pira_fire.pitch_scale = 0.8
		_pira_fire.volume_db = -8.0
		_pira_fire.play()
	elif not fire and _pira_fire.playing:
		_pira_fire.stop()


# ---------------------------------------------------------------- parceiro

func _drive_partner(now: float, delta: float) -> void:
	if _player == null or _sprite == null:
		return
	var at := PARTNER_AT
	var walking := now < Cue.WALK1
	if walking:
		var u := clampf(now / Cue.WALK1, 0.0, 1.0)
		at = PARTNER_FROM.lerp(PARTNER_AT, 1.0 - pow(1.0 - u, 1.6))
	_player.global_position = _origin + at
	_player.set("velocity", Vector2.ZERO)
	var face := 4
	if not walking:
		# acompanha a brasa na volta e o Moltres no rasante; olha a pira no meio
		var look := Vector2.INF
		if now >= Cue.RUN0 and now < Cue.INTO and bool(_stadium.call("ember_on")):
			look = _stadium.call("ember_at")
		elif now >= Cue.LEAP + 0.25 and now < Cue.END - 0.15 and _actor:
			look = _actor.get("feet")
		if look != Vector2.INF and look.distance_to(at) > 40.0:
			var d := look - at
			face = PmdSprite.dir_from_angle(atan2(-d.y, d.x))
	_sprite.facing = face
	var want := "Walk" if walking else "Idle"
	if want != _partner_anim:
		_partner_anim = want
		_sprite.loop(want, 1.0)
	_sprite.advance(delta)
	_sprite._apply_frame()
	# sobressalto quando o Moltres passa rente
	var lift := 0.0
	if now >= Cue.PASS - 0.08 and now < Cue.PASS + 0.22:
		# um pulinho em px de arte inteiros (o sprite não estica)
		var k := (now - Cue.PASS + 0.08) / 0.3
		lift = roundf(9.0 * sin(PI * k) / ART) * ART
	_sprite.set_pose(Vector2(0, -lift), Vector2.ONE)


# ---------------------------------------------------------------- Moltres

func _drive_actor(now: float) -> void:
	if _actor == null:
		return
	var a := _actor
	var body_on := false
	var feet := RIM_FEET
	var lift := 0.0
	var white := false
	var row := 0
	var anim := "Idle"
	var lock := 3
	var anim_t := now
	var burn := 0.0
	var heat := 0.0
	var aura := 0.0
	var z := 2
	var shadow := 0.0
	var ground := Vector2.ZERO
	var trail := false
	var reveal := 1.0
	var sil := 0.0
	var crest := 0.0
	var cracks := 0.0
	if now >= Cue.SIL0 and now < Cue.LEAP:
		body_on = true
		# a silhueta evolui o tempo todo dentro do jorro: surge fragmentada; os pulsos a engolem e a
		# devolvem mais nítida; sobe; mexe as asas num pulso; penacho e olhos acendem; rachaduras de
		# brasa se espalham. Na batida já está no lugar e no quadro em que ganha as cores. (Pixel art:
		# o sprite fica em escala 1 o tempo todo; quem cresce é o quanto dele aparece.)
		var grow := Kit.smooth((now - Cue.SIL0) / (Cue.SUCK - Cue.SIL0))
		var hover := lerpf(64.0, 120.0, grow) + 6.0 * sin(now * 2.3)
		lift = hover
		if now < Cue.BEAT:
			z = 3
			var base := Kit.smooth((now - Cue.SIL0) / (Cue.SIL1 - Cue.SIL0))
			var engulf := 0.0
			for p in Cue.PULSES:
				if p > Cue.SIL0 + 0.3 and now >= p and now < p + 0.55:
					engulf = maxf(engulf, sin(PI * (now - p) / 0.55) * (0.75 - 0.4 * base))
			reveal = clampf(base * (1.0 - engulf) + 0.05, 0.0, 1.0) if now < Cue.SUCK else 1.0
			sil = 1.0
			crest = Kit.smooth((now - Cue.CREST) / 0.6)
			cracks = Kit.smooth((now - Cue.CREST - 0.2) / 1.4)
			aura = 0.4 + 0.6 * reveal
			# as asas se agitam com os pulsos (outro quadro da folha, por um instante)
			# (só no pulso de 9,0 s; o quadro das asas estendidas fica guardado para a batida)
			if now >= Cue.PULSES[3] + 0.05 and now < Cue.PULSES[3] + 0.32:
				lock = 1
			if now >= Cue.SUCK:
				# antecipação: baixa um pouco e puxa o fogo para dentro
				var k := Kit.ease_out((now - Cue.SUCK) / (Cue.HUSH - Cue.SUCK))
				heat = 0.9 * k
				lift = hover - 8.0 * k
				crest = 1.0
				cracks = 1.0
		else:
			# abre as asas com força: o quadro de asas estendidas entra num quadro branco, escondido
			# pelo clarão e pelo fogo rasgado; a cor chega texel a texel
			anim = "Charge"
			lock = 0
			white = now < Cue.BEAT + 2.0 * FRAME
			cracks = 1.0 - Kit.smooth((now - Cue.BEAT) / 0.6)
			var b := clampf((now - Cue.BEAT) / 0.32, 0.0, 1.0)
			sil = 1.0 - Kit.smooth((now - Cue.BEAT - 0.05) / (Cue.COLOR1 - Cue.BEAT - 0.05))
			crest = 1.0
			burn = 0.55 * (1.0 - Kit.smooth((now - Cue.BEAT) / 0.45))
			heat = 1.0 - 0.85 * Kit.smooth((now - Cue.BEAT) / 0.9)
			aura = 1.0 + 0.8 * (1.0 - b)
			lift = hover * (1.0 - Kit.smooth((now - Cue.SETTLE0) / (Cue.SETTLE1 - Cue.SETTLE0)))
			z = 4
			if now >= Cue.LEAP - 0.15:
				# agacha para saltar: desce 1 e depois 2 px de arte
				lift -= ART * ceilf((now - Cue.LEAP + 0.15) / 0.15 * 2.0)
	elif now >= Cue.LEAP:
		body_on = true
		aura = 0.8
		shadow = 1.0
		trail = now < Cue.HALF1 + 0.1
		var g := MOLTRES_END
		var h := 0.0
		var vel := Vector2(0, 1)
		if now < Cue.PASS:
			# salta e mergulha rente ao mosaico: a sombra corre pelo pescoço e pelo peito
			var u := (now - Cue.LEAP) / (Cue.PASS - Cue.LEAP)
			var e := u * u * (3.0 - 2.0 * u)
			g = _bez(DIVE_FROM, Vector2(-14, -230), Vector2(-14, -10), _pass_at, e)
			h = lerpf(176.0, 28.0, pow(e, 0.8)) + 34.0 * sin(PI * minf(u * 2.2, 1.0)) * (1.0 - u)
			vel = _bez(DIVE_FROM, Vector2(-14, -230), Vector2(-14, -10), _pass_at, minf(e + 0.03, 1.0)) - g
			anim = "Charge"
			lock = 0
			if u > 0.78:
				# vira o corpo de lado para passar pelo parceiro
				anim = "Walk"
				lock = -1
				row = 1
		elif now < Cue.TORCH:
			var u := (now - Cue.PASS) / (Cue.TORCH - Cue.PASS)
			g = _pass_at.lerp(TORCH_PASS, u)
			h = 28.0 - 4.0 * u
			vel = TORCH_PASS - _pass_at
			anim = "Walk"
			lock = -1
		elif now < Cue.HALF1:
			# meia volta pela pista (leste), até a frente da pira
			var u := (now - Cue.TORCH) / (Cue.HALF1 - Cue.TORCH)
			var turn := 0.78
			if u < turn:
				var v := u / turn
				var ang := lerpf(deg_to_rad(76.0), deg_to_rad(-90.0), v)
				var lane := Vector2(cos(ang), sin(ang)) * FLY_R
				g = TORCH_PASS.lerp(lane, Kit.smooth(v * 4.0)) if v < 0.25 else lane
				vel = Vector2(sin(ang), -cos(ang))
				h = 30.0
			else:
				var v := (u - turn) / (1.0 - turn)
				var e := Kit.ease_out(v)
				g = Vector2(0, -FLY_R).lerp(MOLTRES_END, e)
				vel = Vector2(0, 1) if v > 0.5 else Vector2(-1, 0.3)
				h = lerpf(30.0, 42.0, e)
			anim = "Walk"
			lock = -1
		else:
			# paira diante da pira, de frente para a arena, e baixa até o ponto do chefe
			var u := clampf((now - Cue.HALF1) / (Cue.END - Cue.HALF1), 0.0, 1.0)
			g = MOLTRES_END
			h = 42.0 * (1.0 - Kit.smooth(u))
			vel = Vector2(0, 1)
			anim = "Idle"
			lock = -1
			aura = 0.8 * (1.0 - u)
		if lock < 0:
			row = PmdSprite.dir_from_angle(atan2(-vel.y, vel.x))
		elif anim == "Charge":
			row = 0
		feet = g
		lift = h
		ground = g
		z = 4
		anim_t = now * 1.4
	a.set("visible_body", body_on)
	a.set("feet", feet)
	a.set("lift", lift)
	a.set("white", white)
	a.set("row", row)
	a.set("anim", anim)
	a.set("anim_t", anim_t)
	a.set("frame_lock", lock)
	a.set("reveal", reveal)
	a.set("sil", sil)
	a.set("crest", crest)
	a.set("cracks", cracks)
	a.set("burn", burn)
	a.set("heat", heat)
	a.set("aura", aura)
	a.set("clock", now)
	(a as CanvasItem).z_index = z
	a.call("refresh")
	_stadium.set("actor_shadow", Vector3(ground.x, ground.y, lift))
	_stadium.set("actor_shadow_a", shadow)
	_stadium.call("trail", _origin + feet - Vector2(0, lift + 40.0), trail and body_on)


func _bez(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, u: float) -> Vector2:
	var k := 1.0 - u
	return p0 * k * k * k + p1 * 3.0 * k * k * u + p2 * 3.0 * k * u * u + p3 * u * u * u


# ---------------------------------------------------------------- câmera e fim

## Plano da câmera em `now`: (centro, zoom). Os planos são retângulos de mundo que precisam caber
## na tela; assim o enquadramento é o mesmo no celular e no monitor largo.
func _shot(now: float, view: Vector2) -> Array:
	var keys: Array = [
		[0.0, SH_ENTER], [0.95, SH_ENTER], [2.1, SH_WIDE], [5.35, SH_WIDE], [5.95, SH_STAIRS],
		[6.75, SH_PIRA], [7.0, SH_PIRA], [8.0, SH_ERUPT], [8.55, SH_ERUPT], [9.7, SH_SIL],
		[Cue.BEAT + 0.05, SH_SIL], [Cue.BEAT + 1.0, SH_TABLEAU],
		[Cue.TABLEAU1, SH_TABLEAU],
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
	var center := (from.get_center()).lerp(to.get_center(), k)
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
	# o rasante: a câmera fica com o jogador (o zoom da partida) até o fim
	var back := Kit.smooth((now - Cue.TABLEAU1) / 0.5)
	if back > 0.0 and _player:
		# um pouco ao norte do parceiro enquanto o Moltres faz a volta e para diante da pira; no fim,
		# exatamente no parceiro (a câmera da partida assume sem pulo)
		var north := Vector2(0, -56) * Kit.smooth((now - Cue.TORCH - 0.15) / 0.5) * (1.0 - Kit.smooth((now - (Cue.END - 0.45)) / 0.45))
		# enquanto a asa cruza a tocha, a câmera desce um pouco para ela entrar no quadro
		north += Vector2(0, 48) * Kit.smooth((now - Cue.PASS + 0.3) / 0.35) * (1.0 - Kit.smooth((now - Cue.TORCH - 0.25) / 0.5))
		at = at.lerp(_player.global_position + north, back)
		zoom = exp(lerpf(log(zoom), log(_base_zoom.x), back))
	# tremor em px de arte inteiros (até 3), trocando a cada 2 quadros
	var beat := int(now * 30.0)
	var kick := Vector2(float((beat * 7 + 3) % 3 - 1), float((beat * 5 + 1) % 3 - 1)) * ceilf(3.0 * minf(_shake, 1.0)) * ART
	_camera.global_position = (at + kick).round()
	_camera.zoom = Vector2(zoom, zoom)


func _finish() -> void:
	_on = false
	_wind.stop()
	_applause.stop()
	for p in [_run, _pira_fire, _ring]:
		if p and is_instance_valid(p):
			(p as AudioStreamPlayer2D).queue_free()
	for p in _flags:
		if is_instance_valid(p):
			p.queue_free()
	_flags.clear()
	if _sprite:
		_sprite.set_tilt(0.0, Vector2.ZERO)
		_sprite.set_pose(Vector2.ZERO, Vector2.ONE)
		_sprite.facing = 4
		_sprite.loop("Idle", 1.0)
	if _camera:
		_camera.top_level = false
		_camera.limit_left = _limits.position.x
		_camera.limit_top = _limits.position.y
		_camera.limit_right = _limits.end.x
		_camera.limit_bottom = _limits.end.y
		_camera.position = Vector2.ZERO
		_camera.zoom = _base_zoom
		_camera.process_mode = Node.PROCESS_MODE_INHERIT
	if _atmosphere and is_instance_valid(_atmosphere):
		_atmosphere.process_mode = _atmo_mode
	if _actor:
		_actor.set("visible_body", false)
		_actor.call("refresh")
	_stadium.set("actor_shadow_a", 0.0)
	_stadium.call("trail", Vector2.ZERO, false)
	_stadium.call("end_cine")
	# pular a cena também pula o gatilho da música: ela entra aqui se ainda não entrou
	_stadium.call("start_music")
	Kit.hide_hud(get_tree(), false)
	finished.emit(_origin + MOLTRES_END)


# ---------------------------------------------------------------- tela

func _draw_view() -> void:
	var box := _view.size
	if _on:
		# véu da viagem que se abre em 4 degraus
		var veil := t / 0.7
		if veil < 1.0:
			var va := 0.92 - 0.23 * floorf(veil * 4.0)
			_view.draw_rect(Rect2(Vector2.ZERO, box), Color(SHADE.r, SHADE.g, SHADE.b, va))
	var bars := Kit.smooth(t / 0.5) * (1.0 - Kit.smooth((t - (Cue.END - 0.4)) / 0.4))
	if bars > 0.01:
		var bh := roundf(box.y * 0.085 * bars)
		_view.draw_rect(Rect2(0, 0, box.x, bh), Color(0, 0, 0, 0.92))
		_view.draw_rect(Rect2(0, box.y - bh, box.x, bh), Color(0, 0, 0, 0.92))
	if _on and _stadium:
		# a luz laranja da erupção toma tudo, em 4 degraus (e some de uma vez na antecipação)
		var glow := float(_stadium.call("erupt")) if t < Cue.BEAT else 0.0
		var level := minf(floorf(glow * 4.0 + 0.5), 4.0)
		if level > 0.0:
			_view.draw_rect(Rect2(Vector2.ZERO, box), Color(1.0, 0.42, 0.08, 0.045 * level))
	if _flash > 0.0:
		# clarão em degraus de 1/8
		_view.draw_rect(Rect2(Vector2.ZERO, box), Color(1.0, 0.9, 0.7, ceilf(_flash * 8.0) / 8.0))
	var k := t - Cue.TITLE
	var shown := k >= 0.0 and k <= TITLE_FOR
	_title_group.visible = shown
	if shown:
		# o nome some em 3 degraus
		_title_group.self_modulate.a = 1.0 if k < TITLE_FOR - 0.3 else (0.66 if k < TITLE_FOR - 0.15 else 0.33)
		_title.position = Vector2.ZERO
		_title.size = box
		_title.queue_redraw()
	if _on and OS.is_debug_build() and t > 1.0 and t < Cue.END - 0.6:
		Kit.text(_view, "Espaço pula a entrada", Vector2(box.x - 150.0, box.y - 22.0), 14, Color(1, 0.92, 0.8, 0.6))


## Nome MOLTRES em letras de pixel (bitmap 5 × 7, blocos inteiros, como o do Zapdos): cada letra sobe da
## brasa num quadro claro, quica um bloco e assenta em degradê de blocos (claro em cima, amarelo,
## laranja, vermelho embaixo) com contorno escuro; um brilho corre letra a letra, fagulhas quadradas
## sobem em degraus e uma linha de brasas se abre por baixo. O subtítulo usa a Silkscreen (a fonte pixel
## do jogo). O grupo (CanvasGroup) some em degraus.
func _draw_title() -> void:
	var box := _title.size
	var k := t - Cue.TITLE
	var ui := clampf(minf(box.x / 1280.0, box.y / 720.0), 0.62, 1.6)
	var ps := maxf(4.0, roundf(9.0 * ui)) ## lado do bloco
	var gap := ps
	var total := float(NAME.length()) * 5.0 * ps + float(NAME.length() - 1) * gap
	var x0 := roundf(box.x * 0.5 - total * 0.5)
	var y0 := roundf(box.y * 0.8 - 7.0 * ps)
	# fagulhas quadradas subindo em volta do nome (atrás das letras)
	for s in 9:
		var ph := float(s) * 1.91
		var life := floorf(fmod(k * 0.9 + ph * 0.37, 1.0) * 8.0) / 8.0
		var sx := x0 + roundf((float(s) / 8.0 * 1.1 - 0.05) * total / ps) * ps
		var sy := y0 + 6.0 * ps - roundf(life * 9.0) * ps
		var half := roundf(ps * 0.5)
		_title.draw_rect(Rect2(sx, sy, half, half), TITLE_PALE if life < 0.25 else (TITLE_YEL if life < 0.6 else TITLE_FIRE))
	for i in NAME.length():
		var appear := k - 0.06 * float(i)
		if appear < 0.0:
			continue
		# sobe da brasa em degraus e quica um bloco
		var rise := 2.0 if appear < 0.05 else (1.0 if appear < 0.1 else (-1.0 if appear < 0.16 else 0.0))
		var fresh := appear < 2.0 * FRAME
		var shine := absf((k - 0.6) * 5.0 - float(i)) < 0.5
		var rows: Array = GLYPHS[NAME[i]]
		var lx := x0 + float(i) * (5.0 * ps + gap)
		for pass_ in 2:
			for r in 7:
				var line: String = rows[r]
				for c in 5:
					if line[c] != "1":
						continue
					var at := Vector2(lx + float(c) * ps, y0 + (float(r) + rise) * ps)
					if pass_ == 0:
						# contorno escuro: o bloco aumentado e a sombra embaixo
						_title.draw_rect(Rect2(at - Vector2(ps * 0.5, ps * 0.5), Vector2(ps * 2.0, ps * 2.5)), TITLE_INK)
					else:
						var col := TITLE_PALE
						if not fresh and not shine and r > 0:
							col = TITLE_YEL if r < 3 else (TITLE_FIRE if r < 5 else TITLE_RED)
						_title.draw_rect(Rect2(at, Vector2(ps, ps)), col)
	# linha de brasas sob o nome: abre do meio para os lados, 2 blocos por quadro
	if k > 0.3:
		var by := y0 + 9.0 * ps
		var n := int(total / ps)
		var open := mini(n / 2 + 1, int((k - 0.3) / FRAME) * 2)
		var mid := n / 2
		var thick := roundf(ps * 0.5)
		for j in range(mid - open, mid + open):
			if j < 0 or j >= n:
				continue
			var at := Vector2(x0 + float(j) * ps, by)
			_title.draw_rect(Rect2(at - Vector2(0, thick), Vector2(ps, thick * 3.0)), TITLE_INK)
		for j in range(mid - open, mid + open):
			if j < 0 or j >= n:
				continue
			_title.draw_rect(Rect2(x0 + float(j) * ps, by, ps, thick), TITLE_YEL if (j + int(k * 12.0)) % 4 == 0 else TITLE_FIRE)
	if k > 0.42:
		var sub := "Estádio das Cinzas · A Última Volta da Chama"
		var size := int(roundf(14.0 * ui))
		var width := TITLE_FONT.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2(roundf(box.x * 0.5 - width * 0.5), roundf(y0 + 12.5 * ps))
		TITLE_FONT.draw_string(_title.get_canvas_item(), at + Vector2(0, 2), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, size, TITLE_INK)
		TITLE_FONT.draw_string(_title.get_canvas_item(), at, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, size, TITLE_PALE)
