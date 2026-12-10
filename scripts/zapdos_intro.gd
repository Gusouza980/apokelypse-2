extends CanvasLayer

## Diretor da entrada do Zapdos, "A Carga do Raio" (roteiro do dono no plano
## docs/plans/2026-12-11-correcoes-2.md, item 4). Roda com a árvore pausada (como as do Mew, do Moltres e
## do Articuno): move o parceiro, o Zapdos (zapdos_actor.gd), a câmera (sempre no zoom da partida, só
## panorâmicas, posição e tremor em px inteiros), toca os sons no roteiro (zapdos_cue.gd) e desenha por
## cima véu, faixas de cinema, clarões e o nome ZAPDOS. A arena (zapdos_stadium.gd) cuida da carga no
## piso, das luzes, dos raios, da chuva e do mar de nuvens pelo mesmo relógio.
## Pixel art: clarões em quadros discretos (2–3 quadros cheios e depois 3–4 degraus), luz da cena em
## degraus, o nome em letras de pixel (bitmap 5 × 7) e nada de brilho suave. No fim devolve câmera, HUD
## e controle e emite `finished` com o ponto onde o Zapdos paira (o rift_system cria ali o chefe de
## verdade). Tudo é função de `t`: pular a cena (Espaço/Esc/Enter só no debug) cai no estado final.

signal finished(at: Vector2)

const Cue := preload("res://scripts/zapdos_cue.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const Stadium := preload("res://scripts/zapdos_stadium.gd")
const CameraFollow := preload("res://scripts/camera_follow.gd")
const AUDIO := "res://assets/audio/zapdos/%s.wav"
const TITLE_FONT := preload("res://assets/fonts/Silkscreen-Bold.ttf")
const ART := PmdSprite.ART
const TITLE_FOR := 1.8

const SHADE := Color("#0e1220")
const C_WHITE := Color("#e8f4ff")
const C_YELLOW := Color("#ffe14d")
const C_COPPER := Color("#c07a3e")
const C_INK := Color("#1b2334")

## Letras do nome em bitmap 5 × 7 (a Silkscreen desenha o Z e o D bem, mas a cena quer blocos grandes).
const GLYPHS := {
	"Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
}
const NAME := "ZAPDOS"

## (instante, som, dB, tom)
const SOUNDS: Array[Array] = [
	[Cue.THUNDER_FAR, "thunder_far", -5.0, 1.0],
	[Cue.STRIKE1, "strike", -2.0, 1.15], [Cue.THUNDER1, "thunder", -1.0, 1.0],
	[3.35, "charge_run", -7.0, 1.0], [4.45, "charge_run", -7.0, 1.12], [4.95, "charge_run", -7.0, 1.26],
	[5.45, "charge_run", -6.0, 1.41], [5.85, "charge_run", -6.0, 1.59],
	[Cue.EMBLEM0, "emblem", -3.0, 1.0], [Cue.ORB1, "orb_charge", -4.0, 1.0],
	[Cue.SUCK, "power_down", 0.0, 1.0], [Cue.THREAD0, "thread", -8.0, 1.0],
	[Cue.BOLT, "mega_strike", 2.0, 1.0], [Cue.BOLT + 0.02, "shock_debris", -3.0, 1.0],
	[Cue.WINGS, "wing_snap", 0.0, 1.0], [Cue.CRY, "zapdos_cry", 0.0, 1.0], [Cue.THUNDER2, "thunder_roll", -1.0, 1.0],
	[Cue.LEGS[0], "zip", -3.0, 1.0], [Cue.LEGS[1], "zip", -3.0, 1.1], [Cue.LEGS[2], "zip", -3.0, 1.2],
	[Cue.PASS - 0.15, "flyby", 0.0, 1.0], [Cue.RICOCHET, "ricochet", -1.0, 1.0], [Cue.SETTLE, "settle", -3.0, 1.0],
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
var _bank := Kit.Bank.new(AUDIO)
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _rain: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _static: AudioStreamPlayer
var _partner_anim := ""
var _limits := Rect2i() ## limites da câmera da partida (a cena enquadra além deles)
var _arc_seen := -1


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = Control.new()
	_view.name = "View"
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.draw.connect(_draw_view)
	add_child(_view)
	for i in 10:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_rain = Kit.sfx_player(self, "Rain")
	_hum = Kit.sfx_player(self, "Hum")
	_static = Kit.sfx_player(self, "Static")


## Começa a cena. A árvore já está pausada pelo rift_system.
func play(stadium: Node2D) -> void:
	_stadium = stadium
	_origin = stadium.global_position
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_sprite = _player.get_node_or_null("Sprite") as PmdSprite if _player else null
	_actor = stadium.call("actor")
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
	stadium.call("begin_cine")
	Kit.hide_hud(get_tree(), true)
	t = 0.0
	_on = true
	_rain.stream = _bank.looped("rain")
	_rain.volume_db = -9.0
	_rain.play()
	_hum.stream = _bank.looped("hum")
	_hum.volume_db = -60.0
	_hum.play()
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
	if not _on:
		# depois do controle devolvido, só o nome ZAPDOS termina de sumir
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
	# passos metálicos na passarela e na laje
	if now < Cue.WALK1 + 0.05:
		var k0 := floori((prev - Cue.WALK0) / Cue.STEP)
		var k1 := floori((now - Cue.WALK0) / Cue.STEP)
		if k1 > k0 and k1 >= 0 and now <= Cue.WALK1:
			_play("step_metal", -10.0 if now < 1.4 else -13.0, 0.94 + 0.06 * float(k1 % 3))
	# a luz de emergência: um zumbido de relé a cada vez que acende
	for v in Cue.ALARM:
		if prev < v.x and now >= v.x:
			_play("alarm_buzz", -12.0, 1.0 - 0.05 * float(Cue.ALARM.find(v)))
	# cada pára-raios alcançado: a lâmpada liga e o arco estala para o vizinho
	for i in 4:
		var at := float(Cue.ROD_HIT[i])
		if prev < at + 0.03 and now >= at + 0.03:
			_play("arc_snap", -4.0, 0.9 + 0.08 * float(i))
			if i > 0:
				_play("lamp_on", -9.0, 1.0)
	# arcos da carga (um estalo por arco novo, no máximo um a cada 0,12 s)
	if now >= Cue.ARCS0 and now < Cue.SUCK:
		var w := int(floorf((now - Cue.ARCS0) / 0.12))
		if w != _arc_seen:
			_arc_seen = w
			if w % 2 == 0:
				_play("arc_snap", -11.0, 0.85 + 0.3 * fmod(float(w) * 0.37, 1.0))
	# estalo de arco em cada canto do mergulho
	for i in 3:
		var at := float(_stadium.call("corner_time", i))
		if prev < at and now >= at:
			_play("arc_snap", -6.0, 1.15 + 0.1 * float(i))
	if prev < Cue.MUSIC and now >= Cue.MUSIC:
		_stadium.call("start_music")


## Chuva e zumbido: a chuva o tempo todo, menos no blackout; o zumbido nasce quase inaudível e sobe de tom a
## cada anel aceso; a estática do parceiro na carga. No blackout, silêncio total.
func _ambience(now: float, stepped: bool) -> void:
	var dark := now >= Cue.BLACK and now < Cue.BOLT
	if dark and _rain.playing:
		_rain.stop()
	elif not dark and not _rain.playing and stepped and now < Cue.END:
		_rain.play()
	var rings := int(_stadium.call("rings_lit", now))
	if now < Cue.SUCK:
		_hum.pitch_scale = pow(1.12, float(rings))
		var hum_db := -34.0 if now < Cue.STRIKE1 else -24.0 + 2.5 * float(rings)
		if now >= Cue.CHARGE1:
			hum_db = -12.0
		_hum.volume_db = hum_db if now >= 0.4 else -60.0
		if not _hum.playing and stepped:
			_hum.play()
	elif _hum.playing:
		_hum.stop()
	var crackle := now >= Cue.STATIC0 and now < Cue.SUCK
	if crackle and stepped and not _static.playing:
		_static.stream = _bank.looped("static")
		_static.volume_db = -12.0
		_static.play()
	elif not crackle and _static.playing:
		_static.stop()


# ---------------------------------------------------------------- parceiro

func _drive_partner(now: float, delta: float) -> void:
	if _player == null or _sprite == null:
		return
	var at: Vector2 = Stadium.PARTNER_AT
	var walking := now >= Cue.WALK0 and now < Cue.WALK1
	var heading := Vector2(0, -1)
	if now < Cue.WALK1:
		var mid := Cue.WALK0 + (Cue.WALK1 - Cue.WALK0) * 0.5
		if now < mid:
			var u := clampf((now - Cue.WALK0) / (mid - Cue.WALK0), 0.0, 1.0)
			at = Stadium.PARTNER_FROM.lerp(Stadium.PARTNER_GATE, u)
		else:
			var u := clampf((now - mid) / (Cue.WALK1 - mid), 0.0, 1.0)
			at = Stadium.PARTNER_GATE.lerp(Stadium.PARTNER_AT, 1.0 - pow(1.0 - u, 1.6))
			heading = Stadium.PARTNER_AT - Stadium.PARTNER_GATE
	_player.global_position = _origin + at
	_player.set("velocity", Vector2.ZERO)
	_stadium.set("partner_at", at)
	var face := PmdSprite.dir_from_angle(atan2(-heading.y, heading.x))
	if not walking and now >= Cue.WALK1:
		# olha o pára-raios norte no primeiro raio, o Zapdos no mergulho; o altar no resto
		var look: Vector2 = Stadium.ALTAR_AT
		if now >= Cue.STRIKE1 and now < 3.9:
			look = Stadium.RODS[0]
		elif now >= Cue.LEAP and now < Cue.END - 0.1 and _actor:
			look = _actor.get("feet")
		var d := look - at
		if d.length() > 30.0:
			face = PmdSprite.dir_from_angle(atan2(-d.y, d.x))
	_sprite.facing = face
	var want := "Walk" if walking else "Idle"
	if want != _partner_anim:
		_partner_anim = want
		_sprite.loop(want, 1.0)
	_sprite.advance(delta)
	_sprite._apply_frame()
	# sobressalto quando o Zapdos passa rente (em px de arte inteiros)
	var lift := 0.0
	if now >= Cue.PASS - 0.05 and now < Cue.PASS + 0.2:
		lift = 6.0 if now < Cue.PASS + 0.1 else 2.0
	_sprite.set_pose(Vector2(0, -lift), Vector2.ONE)
	# a luz da cena (azulada no escuro, em degraus)
	_sprite.self_modulate = _stadium.call("tint_for", float(_stadium.call("light")))


# ---------------------------------------------------------------- Zapdos

func _drive_actor(now: float) -> void:
	if _actor == null:
		return
	var a := _actor
	var body_on := false
	var feet: Vector2 = Stadium.PERCH
	var lift := 0.0
	var anim := "Idle"
	var lock := 3
	var row := 0
	var mode := 0
	var fill := 0.0
	var holes := 0.0
	var white := false
	var shadow := false
	var ground := Vector2.ZERO
	var step := floorf(now * 30.0)
	a.set("ghost_n", 0)
	if now >= Cue.SIL0 and now < Cue.LEAP:
		body_on = true
		if now < Cue.SOLID:
			# a silhueta feita da própria descarga: só o contorno, com falhas que fecham em 4 degraus
			mode = 1
			var u := (now - Cue.SIL0) / (Cue.SOLID - Cue.SIL0)
			holes = 0.6 - 0.2 * floorf(u * 4.0)
		elif now < Cue.COLOR1:
			# o contorno se solidifica em penas amarelas, em 4 degraus
			mode = 2
			fill = 0.25 * (floorf((now - Cue.SOLID) / (Cue.COLOR1 - Cue.SOLID) * 4.0) + 1.0)
		elif now >= Cue.WINGS:
			# abre as asas de uma vez (o quadro branco esconde a troca de pose)
			anim = "Shoot"
			var k := now - Cue.WINGS
			lock = 1 if k < 2.0 * Cue.FRAME else (2 if int(k * 6.0) % 2 == 0 else 3)
			white = k < Cue.FRAME
			if now >= Cue.LEAP - 0.12:
				# agacha para saltar
				anim = "Idle"
				lock = 3
	elif now >= Cue.LEAP:
		body_on = true
		var p: Vector3 = _stadium.call("dive_at", now)
		ground = Vector2(p.x, p.y)
		feet = ground
		lift = p.z
		shadow = now >= Cue.LEGS[0]
		if now >= Cue.HOVER:
			anim = "Idle"
			lock = -1
			row = 0
		elif now >= Cue.LEGS[0]:
			anim = "Walk"
			lock = -1
			var v: Vector2 = _stadium.call("dive_dir", now)
			row = PmdSprite.dir_from_angle(atan2(-v.y, v.x))
		# rastros: o quadro do sprite chapado em amarelo em cada canto, por 0,2 s
		var g := 0
		for i in 4:
			var ct := float(_stadium.call("corner_time", i))
			if now >= ct and now < ct + 0.2:
				var v2: Vector2 = _stadium.call("dive_dir", ct - 0.04)
				var c: Vector2 = _stadium.call("corner_screen", i)
				a.call("set_ghost", g, c, "Walk", 0, PmdSprite.dir_from_angle(atan2(-v2.y, v2.x)))
				g += 1
		a.set("ghost_n", g)
	a.set("visible_body", body_on)
	a.set("feet", feet)
	a.set("lift", lift)
	a.set("anim", anim)
	a.set("anim_t", now)
	a.set("frame_lock", lock)
	a.set("row", row)
	a.set("mode", mode)
	a.set("fill", fill)
	a.set("holes", holes)
	a.set("seed_step", step)
	a.set("white", white)
	a.call("refresh")
	_stadium.set("actor_shadow", Vector3(ground.x, ground.y, lift))
	_stadium.set("actor_shadow_on", shadow and body_on)


# ---------------------------------------------------------------- câmera e fim

## Centro da câmera (local à arena) em `now`: panorâmicas entre pontos fixos, sem zoom.
func _cam_center(now: float) -> Vector2:
	var keys: Array = [
		[0.0, Vector2(0, -250)], [Cue.PAN_DOWN, Vector2(0, -250)], [Cue.PAN_DOWN + 0.8, Vector2(-10, 130)],
		[Cue.PAN_N, Vector2(-10, 130)], [Cue.PAN_N + 0.4, Vector2(0, -230)], [Cue.PAN_C, Vector2(0, -230)], [Cue.PAN_C + 0.95, Vector2(0, -30)],
		[Cue.LEAP, Vector2(0, -30)], [Cue.LEAP + 0.6, Vector2(40, 40)], [Cue.RICOCHET, Vector2(40, 40)],
		[Cue.RICOCHET + 0.5, Vector2(30, -50)], [Cue.HOVER, Vector2(10, -30)],
	]
	var at: Vector2 = keys[0][1]
	for i in keys.size() - 1:
		var t0 := float(keys[i][0])
		var t1 := float(keys[i + 1][0])
		if now >= t0:
			at = (keys[i][1] as Vector2).lerp(keys[i + 1][1], Kit.smooth((now - t0) / maxf(t1 - t0, 0.001)))
	if now >= Cue.HOVER:
		at = keys[keys.size() - 1][1]
	return at


## Tremor em px de arte inteiros, trocando a cada 2 quadros.
func _shake(now: float) -> Vector2:
	var amp := 0.0
	var s := now - Cue.STRIKE1
	if s >= 0.0 and s < 0.2:
		amp = 1.0
	var b := now - Cue.BOLT
	if b >= 0.0 and b < 0.55:
		amp = 3.0 if b < 0.15 else (2.0 if b < 0.35 else 1.0)
	for at in [Cue.WINGS, Cue.RICOCHET, Cue.PASS]:
		if now >= at and now < at + 0.1:
			amp = maxf(amp, 1.0)
	if amp <= 0.0:
		return Vector2.ZERO
	var k := int(now * 30.0)
	var x := float((k * 7 + 3) % 3 - 1)
	var y := float((k * 5 + 1) % 3 - 1)
	return Vector2(x, y) * amp * ART


func _drive_camera(now: float) -> void:
	if _camera == null:
		return
	_base_zoom = CameraFollow.zoom_for(get_viewport().get_visible_rect().size)
	var at := _origin + _cam_center(now)
	# no fim, exatamente no parceiro (a câmera da partida assume sem pulo)
	var back := Kit.smooth((now - (Cue.END - 0.6)) / 0.55)
	if back > 0.0 and _player:
		at = at.lerp(_player.global_position, back)
	_camera.global_position = (at + _shake(now)).round()
	_camera.zoom = _base_zoom


func _finish() -> void:
	_on = false
	for p in [_rain, _hum, _static]:
		(p as AudioStreamPlayer).stop()
	if _sprite:
		_sprite.set_tilt(0.0, Vector2.ZERO)
		_sprite.set_pose(Vector2.ZERO, Vector2.ONE)
		_sprite.self_modulate = Color.WHITE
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
		_actor.set("ghost_n", 0)
		_actor.call("refresh")
	_stadium.set("actor_shadow_on", false)
	_stadium.call("end_cine")
	# pular a cena também pula o gatilho da música: ela entra aqui se ainda não entrou
	_stadium.call("start_music")
	Kit.hide_hud(get_tree(), false)
	finished.emit(_origin + Stadium.ZAPDOS_END)


# ---------------------------------------------------------------- tela

## Clarão de tela cheia em `now`: quadros cheios e depois degraus (sem fade linear).
func _flash(now: float) -> float:
	var f := Cue.FRAME
	var steps: Array = [
		[Cue.STRIKE1, [0.85, 0.85, 0.5, 0.5, 0.25, 0.25]],
		[Cue.BOLT, [1.0, 1.0, 1.0, 0.7, 0.7, 0.45, 0.45, 0.25, 0.25, 0.1, 0.1]],
		[Cue.WINGS, [0.5, 0.25]],
		[Cue.RICOCHET, [0.3]],
		[Cue.SETTLE, [0.2, 0.1]],
	]
	for s in steps:
		var k := int(floorf((now - float(s[0])) / f))
		var seq: Array = s[1]
		if k >= 0 and k < seq.size():
			return float(seq[k])
	return 0.0


func _draw_view() -> void:
	var box := _view.size
	if _on:
		# véu da viagem que se abre em 4 degraus
		var veil := t / 0.6
		if veil < 1.0:
			var a := 0.9 - 0.3 * floorf(veil * 4.0)
			if a > 0.0:
				_view.draw_rect(Rect2(Vector2.ZERO, box), Color(SHADE.r, SHADE.g, SHADE.b, a))
	var bars := Kit.smooth(t / 0.5) * (1.0 - Kit.smooth((t - (Cue.END - 0.4)) / 0.4))
	if bars > 0.01:
		var bh := roundf(box.y * 0.085 * bars)
		_view.draw_rect(Rect2(0, 0, box.x, bh), Color(0, 0, 0, 0.92))
		_view.draw_rect(Rect2(0, box.y - bh, box.x, bh), Color(0, 0, 0, 0.92))
	if _on:
		var fl := _flash(t)
		if fl > 0.0:
			_view.draw_rect(Rect2(Vector2.ZERO, box), Color(C_WHITE.r, C_WHITE.g, C_WHITE.b, fl))
	_draw_title(box)
	if _on and OS.is_debug_build() and t > 1.0 and t < Cue.END - 0.6:
		Kit.text(_view, "Espaço pula a entrada", Vector2(box.x - 150.0, box.y - 22.0), 14, Color(0.91, 0.96, 1.0, 0.6))


## Nome ZAPDOS em letras de pixel (bitmap 5 × 7, blocos inteiros): cada letra cai do alto num quadro
## branco e assenta amarela com contorno escuro; um raio em zigue-zague de blocos corre por baixo. Some em
## 3 degraus. O subtítulo usa a Silkscreen (a fonte pixel do jogo).
func _draw_title(box: Vector2) -> void:
	var k := t - Cue.TITLE
	if k < 0.0 or k > TITLE_FOR:
		return
	var fade := 1.0
	if k > TITLE_FOR - 0.3:
		fade = 0.33 if k > TITLE_FOR - 0.1 else 0.66
	var ui := clampf(minf(box.x / 1280.0, box.y / 720.0), 0.62, 1.6)
	var ps := maxf(4.0, roundf(9.0 * ui)) ## lado do bloco
	var gap := ps
	var total := float(NAME.length()) * 5.0 * ps + float(NAME.length() - 1) * gap
	var x0 := roundf(box.x * 0.5 - total * 0.5)
	var y0 := roundf(box.y * 0.8 - 7.0 * ps)
	for i in NAME.length():
		var appear := k - 0.05 * float(i)
		if appear < 0.0:
			continue
		var drop := 0.0 if appear >= 0.1 else ps * 2.0 * (1.0 if appear < 0.05 else 0.5)
		var fresh := appear < 2.0 * Cue.FRAME
		var rows: Array = GLYPHS[NAME[i]]
		var lx := x0 + float(i) * (5.0 * ps + gap)
		for pass_ in 2:
			for r in 7:
				var line: String = rows[r]
				for c in 5:
					if line[c] != "1":
						continue
					var at := Vector2(lx + float(c) * ps, y0 + float(r) * ps - drop)
					if pass_ == 0:
						# contorno escuro: o bloco aumentado e a sombra embaixo
						_view.draw_rect(Rect2(at - Vector2(ps * 0.5, ps * 0.5), Vector2(ps * 2.0, ps * 2.0)), Color(C_INK.r, C_INK.g, C_INK.b, fade))
					else:
						var col := C_WHITE if fresh or r == 0 else (C_YELLOW if r < 5 else C_COPPER)
						_view.draw_rect(Rect2(at, Vector2(ps, ps)), Color(col.r, col.g, col.b, fade))
	# raio de blocos sob o nome (aparece depois da última letra)
	if k > 0.35:
		var by := y0 + 9.0 * ps
		var n := int(total / ps)
		var shown := mini(n, int((k - 0.35) / Cue.FRAME) * 4)
		for j in shown:
			var up := (j / 3) % 2 == 0
			var at := Vector2(x0 + float(j) * ps, by + (0.0 if up else ps))
			_view.draw_rect(Rect2(at - Vector2(0, ps * 0.5), Vector2(ps, ps * 2.0)), Color(C_INK.r, C_INK.g, C_INK.b, fade))
		for j in shown:
			var up := (j / 3) % 2 == 0
			var at := Vector2(x0 + float(j) * ps, by + (0.0 if up else ps))
			_view.draw_rect(Rect2(at, Vector2(ps, roundf(ps * 0.5))), Color(C_YELLOW.r, C_YELLOW.g, C_YELLOW.b, fade))
	if k > 0.45:
		var sub := "Usina da Ilha do Trovão · A Carga do Raio"
		var size := int(roundf(14.0 * ui))
		var width := TITLE_FONT.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2(roundf(box.x * 0.5 - width * 0.5), roundf(y0 + 12.5 * ps))
		TITLE_FONT.draw_string(_view.get_canvas_item(), at + Vector2(0, 2), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(C_INK.r, C_INK.g, C_INK.b, fade))
		TITLE_FONT.draw_string(_view.get_canvas_item(), at, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(C_WHITE.r, C_WHITE.g, C_WHITE.b, fade))
