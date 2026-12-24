extends GymIntro

## A entrada do Lugia, "O canto antes das asas" (roteiro em docs/plans/2026-12-24-johto.md, "J14 (entrada e arena)"). Entra no lugar do
## cartão dos líderes (GymBattle._start_intro carrega scripts/intro_<mecânica>.gd); mesma API: `play`, `skip`, `playing` e o sinal
## `finished`. O palco é o Leito do Guardião (WhirlArenaArt.stage). Escala e silêncio antes da força:
## - as bolhas param no ar e o canto chega antes dele: três ondas finas correm pelo chão, vindas do norte;
## - as medusas apagam uma a uma e o fundo do mar fecha; as bolhas passam a descer (a pressão);
## - os quatro redemoinhos perdem força, param e voltam girando ao contrário: são a única luz;
## - as três penas gravadas no leito respondem, uma de cada vez; só acende a que o jogador apanhou no mapa;
## - uma sombra maior que a tela atravessa o poço de sul a norte e apaga, ao passar, cada luz que restava; a câmera vai atrás;
## - ele desce onde a sombra saiu de vista, pousa, e um único bater de asas devolve a luz, empurra a parede de água e põe os redemoinhos no
##   sentido certo; a placa do nome traz as penas.
## A árvore está parada (GymBattle): nada fere. A cena é função de `_t` (o giro dos redemoinhos soma quadro a quadro); pular cai no
## fim. Pixel art: câmera no zoom da partida, em px inteiros; nenhum sprite muda de tamanho; nada clareia a tela (as poças de luz só
## devolvem o que já estava lá). No fim devolve câmera, painel e tiros, tira o escuro e os atores e assenta o piso e o ar no estado
## da luta (`WhirlArenaArt.settle`). O ator fica no lugar até o Lugia de verdade nascer (member_spawned).

const DARK := preload("res://shaders/whirl_dark.gdshader")
const WINGS := preload("res://assets/arena/whirl/wings.png")
const JELLY := preload("res://assets/maps/whirl_jelly.png")
const AUDIO := "res://assets/audio/%s.wav"
const LUGIA := 249
const END := 12.1
const BAR := 20.0
const HUSH := 0.3 ## as bolhas param
const SONG := 1.2 ## o canto
const TRAVEL := 1.4 ## a câmera sobe ao meio
const DIM := 2.6 ## a primeira medusa apaga
const DIM_GAP := 0.24
const TURN := 4.2 ## os redemoinhos perdem força
const REVERSE := 5.0 ## e voltam ao contrário
const PLUME := 5.6 ## as penas respondem
const PLUME_GAP := 0.36
const SHADOW := 6.8 ## a sombra entra
const SHADOW_S := 1.7
const DROP := 8.6 ## ele desce
const LAND := 9.2
const BEAT := 9.6 ## o bater de asas
const PLATE_AT := 9.85
const PLATE_S := 1.6
const BACK := 10.9
const NIGHT := 0.86
const SHOT := Vector2(0, -80) ## enquadramento, a partir do centro: os quatro redemoinhos cabem
const SHOT_HIM := Vector2(0, -90) ## e o dele, a partir do poleiro: inteiro, entre os dois redemoinhos do norte
const FOLLOW := 7.4 ## a câmera vai atrás da sombra
const SPIN := 1.9 ## rad/s dos redemoinhos da luta (legend_finales.json `whirl.spin`; só desenho)
const INK := Color("070a16")
const PAPER := Color("eef3f6")
const SILVER := Color("b9c8de")
const NAVY := Color("3a509c")
const SEA := Color("5fc4d8")
## Medusas da cena, a partir do centro; a ordem é a em que apagam (de fora para dentro).
const JELLIES: Array[Vector2] = [Vector2(-520, -330), Vector2(500, -260), Vector2(-430, 60), Vector2(410, 110), Vector2(-140, -300), Vector2(150, 30)]

var beats := PackedStringArray() ## o que já aconteceu (checks)

var _battle: GymBattle
var _arena: GymArena
var _mech: Node
var _art: WhirlArenaArt
var _player: Node2D
var _camera: Camera2D
var _cam_mode := Node.PROCESS_MODE_INHERIT
var _perch := Vector2.ZERO
var _actor: Node2D
var _sprite: PmdSprite
var _lift := 0.0
var _fx: Node2D ## no chão
var _glow: Node2D ## por cima do escuro
var _night: Polygon2D
var _night_mat: ShaderMaterial
var _wings: Sprite2D
var _pools := PackedVector4Array()
var _spots := PackedVector4Array()
var _turn := 0.0
var _shots: CanvasItem
var _shots_seen := true
var _hud: CanvasLayer
var _streams := {}
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _hum: AudioStreamPlayer
var _got: Array[bool] = [false, false, false]


func play(g: Gyms.Gym) -> void:
	gym = g
	_battle = get_tree().get_first_node_in_group("gym_fight") as GymBattle
	_arena = _battle.arena
	_mech = _arena.mechanic
	_art = _mech.get("art") as WhirlArenaArt
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_perch = _arena.center + Vector2(gym.enter * GymBattle.TILE)
	for k in 3:
		_got[k] = WhirlTide.feathers.has(k)
	_art.stage()
	var run := get_tree().get_first_node_in_group("run")
	_shots = run.get_parent().get_node_or_null("ShotSystem") as CanvasItem if run != null and run.get_parent() != null else null
	if _shots != null:
		_shots_seen = _shots.visible
		_shots.visible = false
	_hud = _mech.get_node_or_null("WhirlHud") as CanvasLayer
	if _hud != null:
		_hud.visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = true
	_mech.call("warm_on", self) # o painel sumiu: os sombreadores de perigo aquecem aqui
	_camera = _player.get_node_or_null("Camera") as Camera2D
	if _camera != null:
		_cam_mode = _camera.process_mode
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_camera.top_level = true
	for i in 8:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_hum = Kit.sfx_player(self, "Hum")
	var hum := (_stream("articuno/under_current") as AudioStreamWAV).duplicate() as AudioStreamWAV
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = int(hum.get_length() * float(hum.mix_rate))
	_hum.stream = hum
	_hum.volume_db = -14.0
	_hum.pitch_scale = 0.7
	_make_stage()
	_battle.member_spawned.connect(_on_boss_in)
	_turn = float(_mech.get("angle"))
	_t = 0.0
	_len = END
	_on = true
	_fit()
	_hum.play()
	_apply(-1.0, 0.0)
	queue_redraw()


func skip() -> void:
	if _on:
		_t = maxf(_t, _len)


func _process(delta: float) -> void:
	if _actor != null and is_instance_valid(_actor):
		_sprite.advance(delta)
	if not _on:
		return
	_fit()
	var prev := _t
	_t += delta
	if _t >= _len:
		_finish()
		return
	_apply(prev, _t)
	queue_redraw()


# ---------------------------------------------------------------- relógio

func _cue(prev: float, now: float, at: float, beat := "") -> bool:
	if prev < at and now >= at:
		if beat != "":
			beats.append(beat)
		return true
	return false


func _steps(u: float, n: float) -> float:
	return floorf(clampf(u, 0.0, 1.0) * n) / n


## A sombra: onde está o meio dela (y a partir do centro) e se já entrou.
func _shadow_y(now: float) -> float:
	return lerpf(900.0, -1150.0, (now - SHADOW) / SHADOW_S)


## A sombra apaga a luz por onde passa: 0 se o ponto está debaixo dela.
func _shaded(now: float, at: Vector2) -> float:
	if now < SHADOW or now > SHADOW + SHADOW_S:
		return 1.0
	return 0.0 if absf(at.y - _arena.center.y - _shadow_y(now)) < 250.0 else 1.0


func _apply(prev: float, now: float) -> void:
	var c := _arena.center
	_pools.fill(Vector4.ZERO)
	# As bolhas param no ar; com o escuro passam a descer; o bater de asas as sopra para cima.
	_art.lift = 1.0 - _steps((now - HUSH) / 0.6, 4.0)
	if now >= DIM:
		_art.lift = -0.5 * _steps((now - DIM) / 1.0, 4.0)
	if now >= BEAT:
		_art.lift = 4.0 - 3.0 * _steps((now - BEAT) / 0.9, 5.0)
	if _cue(prev, now, HUSH, "hush"):
		_play("articuno/exhale", -8.0, 0.6)
	# O canto chega antes dele: três ondas finas correm pelo chão, do norte para o sul.
	if _cue(prev, now, SONG, "song"):
		_play("whirl/song", -3.0, 1.0)
	var sung := now - SONG
	_art.param("song", Vector4(_perch.x, _perch.y, sung * 620.0, 1.0 - _steps((sung - 1.4) / 1.0, 4.0)) if sung >= 0.0 and sung < 2.4 else Vector4.ZERO)
	# As medusas apagam uma a uma e o fundo fecha.
	var out := 0
	for i in JELLIES.size():
		var at := DIM + DIM_GAP * float(i)
		if _cue(prev, now, at, "dark" if i == JELLIES.size() - 1 else ""):
			_play("articuno/drip_freeze", -12.0, 1.5 - 0.1 * float(i))
		if now >= at:
			out += 1
		elif now < BEAT:
			_pools[i] = Vector4(c.x + JELLIES[i].x, c.y + JELLIES[i].y + 20.0, 230.0, 1.0)
	var gone := float(out) / float(JELLIES.size())
	_art.jellies = 1.0 - gone
	_art.param("lamps", 1.0 - gone)
	_art.param("light", 1.0 if now < DIM else 0.0)
	var dark := NIGHT * gone
	# Os redemoinhos: perdem força, param e voltam ao contrário. O bater de asas os devolve.
	var speed := SPIN
	var live := 1.0
	if now >= TURN:
		speed = SPIN * (1.0 - _steps((now - TURN) / 0.5, 5.0))
	if now >= TURN + 0.5:
		live = 0.0
	if now >= REVERSE:
		speed = -SPIN * 1.9
		live = 1.0
	if now >= BEAT:
		speed = 0.0
		live = 0.0
	if now >= BEAT + 0.35:
		speed = SPIN
		live = 1.0
	_turn += speed * maxf(0.0, now - maxf(prev, 0.0))
	if _cue(prev, now, TURN, "turn"):
		_play("articuno/settle", -8.0, 0.6)
	if _cue(prev, now, REVERSE, "reverse"):
		_play("moltres/suck", -6.0, 0.55)
		_play("articuno/heartbeat", -3.0, 0.7)
	for k in 4:
		var at: Vector2 = _mech.call("at", k)
		_spots[k] = Vector4((at.x - c.x) * 0.5, (at.y - c.y) * 0.5, float(_mech.call("symbol", k)), live)
		if now >= REVERSE and now < BEAT: # a única luz
			_pools[6 + k] = Vector4(at.x, at.y, 210.0, (0.34 + 0.33 * _steps((now - REVERSE) / 0.3, 2.0)) * _shaded(now, at))
	var mat := _arena.floor_material()
	mat.set_shader_parameter(&"wl_spot", _spots)
	mat.set_shader_parameter(&"wl_turn", _turn)
	# As penas gravadas respondem: a apanhada acende; a outra tenta e não pega.
	var plume := Vector3.ZERO
	var lit := 0.0
	for k in 3:
		var at := PLUME + PLUME_GAP * float(k)
		var since := now - at
		if _cue(prev, now, at, "plume" if k == 2 else ""):
			if _got[k]:
				_play(["zapdos/arc_snap", "articuno/ice_sing", "moltres/flame_catch"][k], -7.0, 1.0)
			else:
				_play("articuno/drip", -14.0, 0.6)
		if since >= 0.0:
			plume[k] = (0.34 + 0.33 * _steps(since / 0.3, 2.0)) if _got[k] else (0.3 if since < 0.24 and int(since * 24.0) % 2 == 0 else 0.0)
			lit += 0.3 if _got[k] else 0.0
	if now >= BEAT: # assentam no brilho da luta
		for k in 3:
			plume[k] = 0.38 if _got[k] else 0.0
	_art.param("plume", plume)
	if lit > 0.0 and now < BEAT:
		_pools[10] = Vector4(c.x, c.y, 230.0, minf(1.0, 0.3 + lit) * _shaded(now, c))
	# A sombra: maior que a tela, de sul a norte, por cima de quem olha.
	if _cue(prev, now, SHADOW, "shadow"):
		_play("whirl/song", -6.0, 0.75)
		_play("articuno/flyover", -6.0, 0.6)
	_wings.visible = now >= SHADOW and now < SHADOW + SHADOW_S
	_wings.position = Vector2(c.x, c.y + roundf(_shadow_y(now) * 0.5) * 2.0)
	# Ele desce onde a sombra saiu de vista, pousa e bate as asas uma vez.
	if _cue(prev, now, DROP, "drop"):
		_play("articuno/wing_burst", -8.0, 0.6)
	var fall := Kit.ease_out((now - DROP) / (LAND - DROP))
	_lift = roundf(460.0 * (1.0 - _steps(fall, 14.0)) * 0.5) * 2.0
	_actor.visible = now >= DROP
	_actor.global_position = _perch.round() - Vector2(0, _lift)
	if now >= DROP and now < BEAT:
		_pools[11] = Vector4(_perch.x, _perch.y - 70.0 - _lift, 250.0, 0.34 + 0.33 * _steps((now - LAND) / 0.2, 1.0))
	if _cue(prev, now, LAND, "land"):
		_play("moltres/bomb_land", -6.0, 0.7)
	if _cue(prev, now, BEAT, "wingbeat"):
		_sprite.play("Shoot", 0.6)
		_play("whirl/cry", -2.0, 1.0)
		_play("moltres/gust", -4.0, 0.8)
	if now >= BEAT: # a luz volta em degraus, nunca acima do que a arena é
		dark = NIGHT * (1.0 - _steps((now - BEAT) / 0.5, 4.0))
		_art.param("light", 1.0 if now >= BEAT + 0.5 else 0.0)
		var back := _steps((now - BEAT - 0.3) / 1.2, 6.0)
		_art.jellies = back
		_art.param("lamps", back)
	_art.param("bulge", 1.0 - _steps((now - BEAT) / 0.7, 5.0) if now >= BEAT else 0.0)
	if _cue(prev, now, PLATE_AT, "name"):
		_play("zapdos/emblem", -9.0, 0.7)
	if _cue(prev, now, BACK, "back"):
		_play("articuno/under_current", -10.0, 1.0)
	_night_mat.set_shader_parameter("dark", dark)
	_night_mat.set_shader_parameter("pool", _pools)
	_hum.volume_db = -14.0 - 30.0 * _steps((now - BACK) / 1.0, 6.0)
	# Câmera: sobe do jogador ao meio do poço, vai atrás da sombra até o poleiro, e volta. Em px inteiros; dois trancos (pouso e asas).
	if _camera != null:
		var home := _player.global_position
		var him := _perch + SHOT_HIM
		var at := home.lerp(c + SHOT, Kit.smooth((now - TRAVEL) / 1.6)).lerp(him, Kit.smooth((now - FOLLOW) / 1.1)) if now < BACK else him.lerp(home, Kit.smooth((now - BACK) / (_len - BACK - 0.15)))
		_camera.global_position = at.round()
		var hit := BEAT if now >= BEAT else (LAND if now >= LAND else -9.0)
		var k := _steps(1.0 - (now - hit) / (0.5 if now >= BEAT else 0.25), 4.0)
		_camera.offset = Vector2(6.0 if int(now * 30.0) % 2 == 0 else -6.0, 2.0) * k
	_fx.queue_redraw()
	_glow.queue_redraw()


# ---------------------------------------------------------------- palco e ator

func _make_stage() -> void:
	_pools.resize(12)
	_spots.resize(4)
	_fx = _layer("IntroFx", -1, _draw_fx)
	_night = Polygon2D.new()
	_night.name = "IntroNight"
	var h := GymArena.FLOOR_HALF
	_night.polygon = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	_night.position = _arena.center
	_night.z_as_relative = false
	_night.z_index = 4 # por cima de quem anda; as bolhas (5), a sombra e o que brilha (6) ficam por cima
	_night_mat = ShaderMaterial.new()
	_night_mat.shader = DARK
	_night_mat.set_shader_parameter("center", _arena.center)
	_night_mat.set_shader_parameter("dark", 0.0)
	_night.material = _night_mat
	_night.process_mode = Node.PROCESS_MODE_ALWAYS
	_arena.add_child(_night)
	# A sombra passa por cima do escuro com a cor dele: só se vê contra as luzes que ela apaga.
	_wings = Sprite2D.new()
	_wings.name = "IntroWings"
	_wings.texture = WINGS
	_wings.scale = Vector2(2, 2)
	_wings.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_wings.flip_v = true # a arte olha para o sul; ele vai para o norte
	_wings.modulate = Color(0.012, 0.022, 0.055, 0.94)
	_wings.z_as_relative = false
	_wings.z_index = 4
	_wings.visible = false
	_wings.process_mode = Node.PROCESS_MODE_ALWAYS
	_arena.add_child(_wings)
	_glow = _layer("IntroGlow", 6, _draw_glow)
	_actor = Node2D.new()
	_actor.name = "IntroLugia"
	_actor.z_as_relative = false
	_actor.z_index = 3
	_actor.process_mode = Node.PROCESS_MODE_ALWAYS
	_actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite = PmdSprite.new()
	_sprite.name = "Sprite"
	_actor.add_child(_sprite)
	_sprite.use_line(LUGIA, SiteEvent.book(LUGIA))
	_sprite.art_mul = gym.team[0].scale
	_sprite.facing = 0
	_sprite.loop("Idle", 1.0)
	_actor.visible = false
	_arena.add_child(_actor)


func _layer(node_name: String, z: int, draw_fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.z_as_relative = false
	n.z_index = z
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.draw.connect(draw_fn)
	_arena.add_child(n)
	return n


func _on_boss_in(_index: int, _body: Node2D) -> void:
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null


static func _snap(p: Vector2) -> Vector2:
	return (p * 0.5).round() * 2.0


# ---------------------------------------------------------------- no chão do mundo

## A sombra de contato dele (cresce enquanto desce) e a areia que o pouso levanta.
func _draw_fx() -> void:
	if not _on or _t < DROP:
		return
	var o := _fx.global_position
	var at := _snap(_perch) - o
	var w := 26.0 + 30.0 * (1.0 - _lift / 460.0)
	for k in 3:
		var half := roundf(w * (1.0 - 0.3 * float(k)) * 0.5) * 2.0
		_fx.draw_rect(Rect2(at.x - half, at.y - 6.0 + float(k) * 4.0, half * 2.0, 4.0), Color(INK, 0.42))
		_fx.draw_rect(Rect2(at.x - half, at.y - 6.0 - float(k + 1) * 2.0, half * 2.0, 2.0), Color(INK, 0.42))
	var since := _t - LAND
	if since >= 0.0 and since < 0.7:
		var r := 50.0 + floorf(since * 12.0) * 16.0
		for k in 30:
			if (k + int(since * 12.0)) % 4 == 0:
				continue
			var p := _snap(_perch + Vector2.from_angle(TAU * float(k) / 30.0) * Vector2(r, r * 0.62)) - o
			var s := 6.0 if k % 3 == 0 else 4.0
			_fx.draw_rect(Rect2(p - Vector2(s, s) * 0.5 - Vector2(0, floorf(since * 8.0) * 2.0), Vector2(s, s)), Color(SILVER, 1.0 - since) if k % 2 == 0 else Color("6f7c9d"))


## O que brilha por cima do escuro: as medusas da cena, o sinal de cada pena e o ar do bater de asas.
func _draw_glow() -> void:
	if not _on:
		return
	var o := _glow.global_position
	var c := _arena.center
	var step := int(_t * 12.0)
	for i in JELLIES.size():
		var at := DIM + DIM_GAP * float(i)
		var back := BEAT + 0.3 + 0.2 * float(i)
		var p := c + JELLIES[i] + Vector2(roundf(sin(_t * 0.5 + float(i) * 1.9) * 9.0), roundf(cos(_t * 0.4 + float(i)) * 7.0))
		var f := (step / 4 + i) % 4
		var src := Rect2((f if f < 3 else 1) * 20, 0, 20, 28)
		if _t < at or _t >= back:
			_glow.draw_texture_rect_region(JELLY, Rect2(_snap(p) - Vector2(20, 28) - o, Vector2(40, 56)), src)
		elif _t < at + 0.5: # apagada, afunda
			_glow.draw_texture_rect_region(JELLY, Rect2(_snap(p + Vector2(0, floorf((_t - at) * 12.0) * 6.0)) - Vector2(20, 28) - o, Vector2(40, 56)), src, Color(0.14, 0.2, 0.36, 0.9))
	for k in 3: # o sinal da ave sobe da pena que respondeu
		var since := _t - (PLUME + PLUME_GAP * float(k))
		if _got[k] and since >= 0.0 and _t < SHADOW + 0.45:
			var d := Vector2.from_angle([-PI * 0.5, PI * 5.0 / 6.0, PI / 6.0][k])
			var up := minf(4.0, floorf(since * 14.0)) * 6.0
			WhirlMarks.sign_of(_glow, k, _snap(c + d * 92.0 - Vector2(0, 20.0 + up)) - o, 4.0, WhirlTide.FEATHER_HUES[k])
	var beat := _t - BEAT
	if beat >= 0.0 and beat < 0.8: # o ar do bater de asas: traços em degraus que abrem em roda
		var mid := _perch + Vector2(0, -50)
		for ring in 3:
			var r := 110.0 + floorf(beat * 12.0) * 44.0 + 70.0 * float(ring)
			for q in 14:
				if (q + ring + step) % 5 == 0 and beat > 0.3:
					continue
				var a := TAU * float(q) / 14.0 + 0.22 * float(ring)
				for seg in 4:
					var p := _snap(mid + Vector2.from_angle(a + float(seg) * 8.0 / r) * Vector2(r, r * 0.86)) - o
					_glow.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(INK, 0.85 * (1.0 - beat)))
				for seg in 4:
					var p := _snap(mid + Vector2.from_angle(a + float(seg) * 8.0 / r) * Vector2(r, r * 0.86)) - o
					_glow.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(SILVER if ring != 1 else SEA, 1.0 if beat < 0.5 else 0.6))


# ---------------------------------------------------------------- sons

func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		_streams[sound] = load(AUDIO % sound)
	return _streams[sound]


func _play(sound: String, db: float, pitch: float) -> void:
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = _stream(sound)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# ---------------------------------------------------------------- fim

func _finish() -> void:
	_on = false
	visible = false
	_t = _len
	beats.append("end")
	_mech.set("angle", fposmod(_turn, TAU * 100.0))
	_art.settle()
	if _camera != null:
		_camera.offset = Vector2.ZERO
		_camera.top_level = false
		_camera.position = Vector2.ZERO
		_camera.process_mode = _cam_mode
	if _shots != null and is_instance_valid(_shots):
		_shots.visible = _shots_seen
	if _hud != null and is_instance_valid(_hud):
		_hud.visible = true
	_hum.stop()
	for n: Node in [_fx, _glow, _night, _wings]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_fx = null
	_glow = null
	_night = null
	_wings = null
	# O ator espera no lugar dele até o Lugia de verdade nascer.
	if _actor != null and is_instance_valid(_actor):
		_sprite.facing = 0
		_sprite.loop("Idle", 1.0)
		_actor.visible = true
		_actor.global_position = _perch.round()
		_actor.z_index = 1
	finished.emit()


# ---------------------------------------------------------------- por cima da tela

func _draw() -> void:
	if gym == null or not _on:
		return
	var view := size
	var k := maxf(1.0, floorf(minf(view.x / STAGE.x, view.y / STAGE.y)))
	var open := 1.0 - _steps(Kit.ease_out(_t / 0.5), 6.0) if _t < BACK + 0.4 else _steps((_t - BACK - 0.4) / 0.6, 6.0)
	var bar := BAR * k * (1.0 - open)
	draw_rect(Rect2(0, 0, view.x, bar), INK)
	draw_rect(Rect2(0, view.y - bar, view.x, bar), INK)
	draw_rect(Rect2(0, bar, view.x, 2.0 * k), NAVY)
	draw_rect(Rect2(0, view.y - bar - 2.0 * k, view.x, 2.0 * k), NAVY)
	if _t >= PLATE_AT and _t < PLATE_AT + PLATE_S + 0.2:
		_draw_plate(view, bar, k)
	if _t > Kit.SKIP_AFTER and _t < BACK:
		Kit.text(self, Kit.SKIP_HINT, Vector2(view.x - 110.0 * k, bar * 0.5 + 5.0 * k), int(13 * k), Color(UiStyle.TEXT, 0.6))


## Placa do nome: laje do templo com a crista de espuma em cima, o selo em espiral e as três penas (acesas as apanhadas no mapa, com
## a vida que cada uma já lhe tirou). Sobe em três degraus e sai do mesmo jeito.
func _draw_plate(view: Vector2, bar: float, k: float) -> void:
	var since := _t - PLATE_AT
	var w := 560.0 * k
	var h := 116.0 * k
	var shift := (3.0 - minf(3.0, floorf(since * 30.0))) * 10.0 * k + maxf(0.0, floorf((since - PLATE_S) * 30.0)) * 14.0 * k
	var at := Vector2(roundf((view.x - w) * 0.5), roundf(view.y - bar - h - 24.0 * k + shift))
	draw_rect(Rect2(at + Vector2(6, 6) * k, Vector2(w, h)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at, Vector2(w, h)), Color("191a34"))
	for i in 4: # juntas da laje
		draw_rect(Rect2(at + Vector2(0, 28 + i * 24) * k, Vector2(w, 2.0 * k)), Color("10112a"))
	draw_rect(Rect2(at, Vector2(w, 8.0 * k)), NAVY)
	for i in 28: # a espuma: uma fileira de cristas
		draw_rect(Rect2(at + Vector2(i * 20 + 2, 8) * k, Vector2(12, 2) * k), PAPER)
		draw_rect(Rect2(at + Vector2(i * 20 + 6, 10) * k, Vector2(8, 2) * k), SILVER)
	draw_rect(Rect2(at, Vector2(w, h)), INK, false, 4.0 * k)
	WhirlArt.emblem(self, 6, at + Vector2(50, 64) * k, 5.0 * k, SILVER)
	var font: Font = UiStyle.bold
	var mid := at.x + w * 0.5 - 6.0 * k
	_center(font, Vector2(mid + 4.0 * k, at.y + 68.0 * k), gym.leader.to_upper(), int(54 * k), INK)
	_center(font, Vector2(mid, at.y + 64.0 * k), gym.leader.to_upper(), int(54 * k), PAPER)
	_center(font, Vector2(mid, at.y + 86.0 * k), gym.title.to_upper(), int(14 * k), SILVER)
	var n := WhirlTide.feathers.size()
	_center(font, Vector2(mid, at.y + 105.0 * k), "Penas apanhadas: %d de 3%s" % [n, "  (vida dele -%d%%)" % roundi(100.0 * (1.0 - float(_mech.call("hp_factor")))) if n > 0 else ""], int(12 * k), Color("dcb765"))
	for i in 3:
		var c := at + Vector2(w / k - 36.0, 36.0 + 24.0 * float(i)) * k
		draw_rect(Rect2(c - Vector2(11, 11) * k, Vector2(22, 22) * k), INK)
		WhirlMarks.sign_of(self, i, c, 2.0 * k, WhirlTide.FEATHER_HUES[i] if _got[i] else Color("3a4268"))


func _center(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(roundf(at.x - w * 0.5), roundf(at.y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
