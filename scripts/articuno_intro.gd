extends CanvasLayer

## Diretor da entrada do Articuno, "O Gelo que Respira" (roteiro no plano
## docs/plans/2026-12-11-articuno-pixel-art.md). Roda com a árvore pausada (como as do Mew, do Moltres e
## do Zapdos): move o parceiro, o Articuno (articuno_actor.gd), a câmera (sempre no zoom da partida, só
## panorâmicas, posição e tremor em px inteiros), toca os sons no roteiro (articuno_cue.gd) e desenha por
## cima véu, faixas de cinema, clarões e o nome ARTICUNO. A arena (articuno_grotto.gd) cuida da geada, da
## corrente sob o gelo, da cachoeira, das lascas, das gotas e da neve pelo mesmo relógio.
## Pixel art: clarões em quadros discretos (2 quadros cheios e depois 4 degraus), luz da cena em degraus,
## o nome em letras de pixel (bitmap 5 × 7) e nada de brilho suave. No fim devolve câmera, HUD e controle
## e emite `finished` com o ponto onde o Articuno paira (o rift_system cria ali o chefe de verdade).
## Tudo é função de `t`: pular a cena (Espaço/Esc/Enter só no debug) cai no estado final.

signal finished(at: Vector2)

const Cue := preload("res://scripts/articuno_cue.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const Grotto := preload("res://scripts/articuno_grotto.gd")
const Actor := preload("res://scripts/articuno_actor.gd")
const CameraFollow := preload("res://scripts/camera_follow.gd")
const AUDIO := "res://assets/audio/articuno/%s.wav"
const TITLE_FONT := preload("res://assets/fonts/Silkscreen-Bold.ttf")
const ART := PmdSprite.ART
const TITLE_FOR := 1.8
const NAME := "ARTICUNO"
const SUBTITLE := "Ilhas Espuma · O Gelo que Respira"

const SHADE := Color("#070b16")
const C_WHITE := Color("#f2fbff")
const C_FROST := Color("#a8d2e8")
const C_ICE := Color("#6fa9cc")
const C_CYAN := Color("#9ff3ff")
const C_INK := Color("#121a2e")

## (instante, som, dB, tom). O silêncio do HUSH não tem nada entre Cue.HUSH e Cue.CRACK[0].
const SOUNDS: Array[Array] = [
	[Cue.SING, "ice_sing", -1.0, 1.0],
	[Cue.DRIP_FREEZE, "drip_freeze", -4.0, 1.0],
	[Cue.EXHALE[0], "exhale", -3.0, 1.0], [Cue.EXHALE[1], "exhale", -2.0, 0.92],
	[Cue.HEART[0], "heartbeat", -1.0, 1.0], [Cue.HEART[1], "heartbeat", 1.0, 1.0],
	[Cue.EYE, "eye_glint", -5.0, 1.0],
	[Cue.CRACK[0], "wall_crack", -2.0, 1.1], [Cue.CRACK[1], "wall_crack", -1.0, 0.95], [Cue.CRACK[2], "wall_crack", 0.0, 0.8],
	[Cue.BURST, "shatter", 2.0, 1.0],
	[Cue.THAW.x, "freeze", -10.0, 1.3],
	[Cue.WINGS, "wing_burst", 0.0, 1.0], [Cue.CRY, "articuno_cry", 0.0, 1.0],
	[Cue.PASS - 0.15, "flyover", -1.0, 1.0], [Cue.SETTLE, "settle", -3.0, 1.0],
]
const STICK_N := 6 ## no máximo 6 sons de lasca tocando o gelo

var t := 0.0
var _on := false
var _skip_to := -1.0
var _grotto: Node2D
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
var _room: AudioStreamPlayer
var _current: AudioStreamPlayer
var _frost: AudioStreamPlayer
var _snow: AudioStreamPlayer
var _partner_anim := ""
var _limits := Rect2i() ## limites da câmera da partida (a cena enquadra além deles)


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
	_room = Kit.sfx_player(self, "Room")
	_current = Kit.sfx_player(self, "Current")
	_frost = Kit.sfx_player(self, "Frost")
	_snow = Kit.sfx_player(self, "Snow")


## Começa a cena. A árvore já está pausada pelo rift_system.
func play(grotto: Node2D) -> void:
	_grotto = grotto
	_origin = grotto.global_position
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_sprite = _player.get_node_or_null("Sprite") as PmdSprite if _player else null
	_actor = grotto.call("actor")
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
	grotto.call("begin_cine")
	Kit.hide_hud(get_tree(), true)
	t = 0.0
	_on = true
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


## Algum som da cena tocando agora (os checks conferem o silêncio do HUSH)?
func sounding() -> bool:
	for p in _sfx:
		if p.playing:
			return true
	for p in [_room, _current, _frost, _snow]:
		if (p as AudioStreamPlayer).playing:
			return true
	return false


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
	_grotto.call("set_time", now, prev)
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
	# passos: pedra molhada na rampa, gelo a partir de ICE_ON
	if now <= Cue.WALK1:
		var k0 := floori((prev - Cue.WALK0) / Cue.STEP)
		var k1 := floori((now - Cue.WALK0) / Cue.STEP)
		if k1 > k0 and k1 >= 0:
			if now < Cue.ICE_ON:
				_play("gravel_step", -9.0, 0.85)
			else:
				_play("ice_step", -8.0, 0.96 + 0.05 * float(k1 % 3))
	# gotas dos pingentes (o som é do respingo), tom variando; nenhuma depois que a gota congela
	for i in Cue.DRIPS.size():
		var at := Cue.DRIPS[i] + Cue.DRIP_FALL
		if at <= Cue.DRIP_FREEZE and prev < at and now >= at:
			_play("drip", -7.0, 0.86 + 0.07 * float((i * 3) % 5))
	# as lascas do estouro tocando o gelo (no máximo STICK_N sons)
	for k in STICK_N:
		var at := Cue.SHARD_LAND.x + (Cue.SHARD_LAND.y - Cue.SHARD_LAND.x) * float(k) / float(STICK_N - 1)
		if prev < at and now >= at:
			_play("shard_stick", -9.0, 1.0 + 0.08 * float(k % 3))
	# o ar para: corta também o que ainda soava (a cauda da batida, o sino do olho)
	if prev < Cue.HUSH and now >= Cue.HUSH:
		for p in _sfx:
			p.stop()
	if prev < Cue.MUSIC and now >= Cue.MUSIC:
		_grotto.call("start_music")


## Os loops da cena: o ar da gruta e a corrente sob o gelo desde o começo; os estalos da geada enquanto
## ela cresce; a neve caindo depois do despertar. No HUSH corta tudo de uma vez: silêncio total até o
## primeiro estalo da cachoeira (e os loops de antes não voltam).
func _ambience(now: float, stepped: bool) -> void:
	var hush := now >= Cue.HUSH
	_loop(_room, "cave_room", not hush and now < Cue.END, -12.0, stepped)
	# a corrente cala junto com o desenho dela (CURRENT_STOP)
	var flow := float(_grotto.call("current_speed", now)) / Grotto.CURRENT_SPEED
	_loop(_current, "under_current", not hush and flow > 0.02, -10.0 - 26.0 * (1.0 - flow), stepped)
	_loop(_frost, "frost_grow", not hush and now >= Cue.ANSWER and now < Cue.FROST_T.y, -11.0, stepped)
	_loop(_snow, "snow_fall", now >= Cue.SNOW.x and now < Cue.END, -14.0, stepped)


func _loop(p: AudioStreamPlayer, sound: String, on: bool, db: float, stepped: bool) -> void:
	if on:
		p.volume_db = db
		if not p.playing and stepped:
			p.stream = _bank.looped(sound)
			p.play()
	elif p.playing:
		p.stop()


# ---------------------------------------------------------------- parceiro

func _drive_partner(now: float, delta: float) -> void:
	if _player == null or _sprite == null:
		return
	var walking := now >= Cue.WALK0 and now < Cue.WALK1
	var u := clampf((now - Cue.WALK0) / (Cue.WALK1 - Cue.WALK0), 0.0, 1.0)
	var at: Vector2 = Grotto.PARTNER_FROM.lerp(Grotto.PARTNER_AT, u)
	# as batidas dentro do gelo: estremece 1 px de arte para o lado, ida e volta
	for h in Cue.HEART:
		var k := now - h
		if k >= 0.0 and k < 0.2:
			at.x += ART if k < 0.1 else -ART if k < 0.15 else 0.0
	_player.global_position = _origin + at
	_player.set("velocity", Vector2.ZERO)
	var look := Vector2(0, -1)
	if not walking and now >= Cue.WALK1:
		# olha em volta enquanto a geada chega; para o norte na segunda batida; segue o Articuno na volta
		if now >= Cue.TAKEOFF and now < Cue.END - 0.1 and _actor:
			var d := (_actor.get("feet") as Vector2) - Vector2(0, float(_actor.get("lift"))) - at
			if d.length() > 30.0:
				look = d
		elif now >= Cue.FROST_T.x + 0.9 and now < Cue.HEART[1]:
			look = Vector2(-1, -1) if int((now - Cue.FROST_T.x) / 1.1) % 2 == 0 else Vector2(1, -1)
	var face := PmdSprite.dir_from_angle(atan2(-look.y, look.x))
	_sprite.facing = face
	_grotto.set("partner_at", at)
	_grotto.set("partner_face", Vector2(signf(look.x) if absf(look.x) > 0.3 else 0.0, -1.0 if look.y < -0.3 else (1.0 if look.y > 0.3 else 0.0)))
	var want := "Walk" if walking else "Idle"
	if want != _partner_anim:
		_partner_anim = want
		_sprite.loop(want, 1.0)
	_sprite.advance(delta)
	_sprite._apply_frame()
	# sobressalto quando o Articuno passa por cima (em px de arte inteiros)
	var lift := 0.0
	if now >= Cue.PASS - 0.05 and now < Cue.PASS + 0.2:
		lift = 4.0 if now < Cue.PASS + 0.1 else 2.0
	_sprite.set_pose(Vector2(0, -lift), Vector2.ONE)
	# a luz da cena (azulada no escuro, em degraus)
	_sprite.self_modulate = _grotto.call("tint_for", float(_grotto.call("light")))


# ---------------------------------------------------------------- Articuno

func _drive_actor(now: float) -> void:
	if _actor == null:
		return
	var a := _actor
	var feet: Vector2 = Grotto.SLEEP_FEET
	var lift: float = Grotto.SLEEP_LIFT
	var anim := Actor.SLEEP_ANIM
	var lock := Actor.SLEEP_FRAME
	var row := 0
	var mode := Actor.MODE_SHADOW
	var thaw := 0.0
	var white := false
	var shadow := false
	if now >= Cue.TAKEOFF:
		var p: Vector3 = _grotto.call("lap_at", now)
		feet = Vector2(p.x, p.y)
		lift = p.z
		mode = Actor.MODE_COLOR
		lock = -1
		shadow = now >= Cue.TAKEOFF + 0.15
		if now >= Cue.HOVER:
			anim = "Idle"
		else:
			anim = "Walk"
			var v: Vector2 = _grotto.call("lap_dir", now)
			row = PmdSprite.dir_from_angle(atan2(-v.y, v.x))
	elif now >= Cue.WINGS:
		# abre as asas de uma vez (o quadro branco esconde a troca de pose)
		mode = Actor.MODE_COLOR
		anim = "Charge"
		lock = -1
		white = now - Cue.WINGS < Cue.FRAME
	elif now >= Cue.THAW.y:
		mode = Actor.MODE_COLOR
	elif now >= Cue.THAW.x:
		# a cor volta do peito para fora, em 6 degraus
		mode = Actor.MODE_THAW
		thaw = (floorf((now - Cue.THAW.x) / (Cue.THAW.y - Cue.THAW.x) * 6.0) + 1.0) / 6.0
	elif now >= Cue.BURST:
		mode = Actor.MODE_FROZEN
	a.set("visible_body", true)
	a.set("feet", feet)
	a.set("lift", lift)
	a.set("anim", anim)
	a.set("anim_t", now)
	a.set("frame_lock", lock)
	a.set("row", row)
	a.set("mode", mode)
	a.set("thaw", thaw)
	a.set("white", white)
	a.call("refresh")
	_grotto.set("actor_shadow", Vector3(feet.x, feet.y, lift))
	_grotto.set("actor_shadow_on", shadow)


# ---------------------------------------------------------------- câmera e fim

## Centro da câmera (local à arena) em `now`: panorâmicas entre pontos fixos, sem zoom.
func _cam_center(now: float) -> Vector2:
	var keys: Array = [
		[0.0, Grotto.CAM_FALLS], [Cue.PAN_DOWN.x, Grotto.CAM_FALLS], [Cue.PAN_DOWN.y, Grotto.CAM_PARTNER],
		[Cue.CAM_LAKE_T.x, Grotto.CAM_PARTNER], [Cue.CAM_LAKE_T.y, Grotto.CAM_LAKE],
		[Cue.PAN_FALLS.x, Grotto.CAM_LAKE], [Cue.PAN_FALLS.y, Grotto.CAM_FALLS2],
		[Cue.CAM_WIDE_T.x, Grotto.CAM_FALLS2], [Cue.CAM_WIDE_T.y, Grotto.CAM_WIDE],
	]
	var at: Vector2 = keys[0][1]
	for i in keys.size() - 1:
		var t0 := float(keys[i][0])
		var t1 := float(keys[i + 1][0])
		if now >= t0:
			at = (keys[i][1] as Vector2).lerp(keys[i + 1][1], Kit.smooth((now - t0) / maxf(t1 - t0, 0.001)))
	return at


## Tremor em px de arte inteiros (`passos`), trocando a cada 2 quadros.
func _shake(now: float) -> Vector2:
	var amp := 0.0
	if now >= Cue.CRACK[2] and now < Cue.CRACK[2] + 0.12:
		amp = 1.0
	var b := now - Cue.BURST
	if b >= 0.0 and b < 0.5:
		amp = 3.0 if b < 0.15 else (2.0 if b < 0.32 else 1.0)
	if now >= Cue.WINGS and now < Cue.WINGS + 0.1:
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
	var back := Kit.smooth((now - Cue.HOVER) / (Cue.END - 0.05 - Cue.HOVER))
	if back > 0.0 and _player:
		at = at.lerp(_player.global_position, back)
	_camera.global_position = (at + _shake(now)).round()
	_camera.zoom = _base_zoom


func _finish() -> void:
	_on = false
	for p in [_room, _current, _frost, _snow]:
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
		_actor.call("refresh")
	_grotto.set("actor_shadow_on", false)
	_grotto.call("end_cine")
	# pular a cena também pula o gatilho da música: ela entra aqui se ainda não entrou
	_grotto.call("start_music")
	Kit.hide_hud(get_tree(), false)
	finished.emit(_origin + Grotto.ARTICUNO_END)


# ---------------------------------------------------------------- tela

## Clarão de tela cheia em `now`: quadros cheios e depois degraus (sem fade linear).
static func flash_at(now: float) -> float:
	var steps: Array = [
		[Cue.BURST, [1.0, 1.0, 0.7, 0.5, 0.3, 0.15]],
		[Cue.WINGS, [0.5, 0.25]],
		[Cue.SETTLE, [0.2, 0.1]],
	]
	for s in steps:
		var k := int(floorf((now - float(s[0])) / Cue.FRAME + 0.001))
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
		var fl := flash_at(t)
		if fl > 0.0:
			_view.draw_rect(Rect2(Vector2.ZERO, box), Color(C_WHITE.r, C_WHITE.g, C_WHITE.b, fl))
	_draw_title(box)
	if _on and OS.is_debug_build() and t > 1.0 and t < Cue.END - 0.6:
		Kit.text(_view, "Espaço pula a entrada", Vector2(box.x - 150.0, box.y - 22.0), 14, Color(0.91, 0.96, 1.0, 0.6))


## Nome ARTICUNO em letras de pixel (bitmap 5 × 7 de cine_kit.gd, blocos inteiros): cada letra cai do alto
## num quadro branco e assenta em tons de gelo com contorno escuro; uma régua de cristais de geada cresce
## por baixo. Some em 3 degraus. O subtítulo usa a Silkscreen (a fonte pixel do jogo).
func _draw_title(box: Vector2) -> void:
	var k := t - Cue.TITLE
	if k < 0.0 or k > TITLE_FOR:
		return
	var fade := 1.0
	if k > TITLE_FOR - 0.3:
		fade = 0.33 if k > TITLE_FOR - 0.1 else 0.66
	var ui := clampf(minf(box.x / 1280.0, box.y / 720.0), 0.62, 1.6)
	var ps := maxf(4.0, roundf(8.0 * ui)) ## lado do bloco
	var gap := ps
	var total := float(NAME.length()) * 5.0 * ps + float(NAME.length() - 1) * gap
	var x0 := roundf(box.x * 0.5 - total * 0.5)
	var y0 := roundf(box.y * 0.8 - 7.0 * ps)
	var ink := Color(C_INK.r, C_INK.g, C_INK.b, fade)
	for i in NAME.length():
		var appear := k - 0.04 * float(i)
		if appear < 0.0:
			continue
		var drop := 0.0 if appear >= 0.1 else ps * 2.0 * (1.0 if appear < 0.05 else 0.5)
		var fresh := appear < 2.0 * Cue.FRAME
		var rows: Array = Kit.BITMAP_GLYPHS[NAME[i]]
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
						_view.draw_rect(Rect2(at - Vector2(ps * 0.5, ps * 0.5), Vector2(ps * 2.0, ps * 2.0)), ink)
					else:
						var col := C_WHITE if fresh or r < 2 else (C_FROST if r < 5 else C_ICE)
						_view.draw_rect(Rect2(at, Vector2(ps, ps)), Color(col.r, col.g, col.b, fade))
	# régua de geada sob o nome: um eixo e farpas alternadas, crescendo do meio para as pontas
	if k > 0.35:
		var by := y0 + 9.0 * ps
		var n := int(total / ps)
		var shown := mini(n / 2 + 1, int((k - 0.35) / Cue.FRAME) * 2)
		for pass_ in 2:
			for j in range(-shown, shown + 1):
				var at := Vector2(roundf(x0 + total * 0.5) + float(j) * ps, by)
				var barb := absi(j) % 3 == 1
				if pass_ == 0:
					_view.draw_rect(Rect2(at - Vector2(ps * 0.5, ps * 0.5), Vector2(ps * 1.5, ps * 1.5)), ink)
					if barb:
						_view.draw_rect(Rect2(at + Vector2(-ps * 0.25, -ps), Vector2(ps, ps * 2.5)), ink)
				else:
					_view.draw_rect(Rect2(at, Vector2(ps, roundf(ps * 0.5))), Color(C_CYAN.r, C_CYAN.g, C_CYAN.b, fade))
					if barb:
						var up := (absi(j) / 3) % 2 == 0
						_view.draw_rect(Rect2(at + Vector2(0, -ps * 0.5 if up else ps * 0.5), Vector2(roundf(ps * 0.5), roundf(ps * 0.5))), Color(C_WHITE.r, C_WHITE.g, C_WHITE.b, fade))
	if k > 0.3:
		var size := int(roundf(14.0 * ui))
		var width := TITLE_FONT.get_string_size(SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2(roundf(box.x * 0.5 - width * 0.5), roundf(y0 + 12.5 * ps))
		TITLE_FONT.draw_string(_view.get_canvas_item(), at + Vector2(0, 2), SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
		TITLE_FONT.draw_string(_view.get_canvas_item(), at, SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(C_WHITE.r, C_WHITE.g, C_WHITE.b, fade))
