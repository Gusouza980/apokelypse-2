extends GymIntro

## As três entradas do final da Torre Queimada, uma por besta (roteiros em docs/plans/2026-12-24-johto.md, "J6 (entrada e
## arena)"). Entra no lugar do cartão dos líderes (GymBattle._start_intro carrega scripts/intro_<mecânica>.gd); mesma API:
## `play`, `skip`, `playing` e o sinal `finished`. O palco é o Topo sem Teto na chuva (BurnedArenaArt.stage) e cada entrada
## termina deixando no chão a marca da besta, que é o piso da luta:
## - Raikou, "O trovão chega depois": a noite fecha e três relâmpagos mudos o mostram parado em três lugares, cada um numa
##   poça de luz que só devolve um pedaço da arena; só então o som chega, e com ele as cicatrizes do caminho acendem e o fogo
##   de santelmo pega no alto das vigas, uma a uma. Cortes secos, escuro, silêncio e depois o estrondo.
## - Entei, "A brasa que nunca se apagou": um plano só, parado e largo. Um ponto de brasa no monte de carvão bate três vezes
##   na chuva; a brasa corre pelas juntas e as vigas reacendem uma a uma, cada uma abrindo o seu círculo de luz, e a chuva
##   vira vapor; do monte aberto ele se levanta, preto, em brasa, inteiro. Um crescendo lento e quente.
## - Suicune, "A chuva para no ar": a chuva desacelera e para; no silêncio as poças viram espelho, e é no espelho que ela
##   chega: só o reflexo atravessa as poças, sem ninguém em cima; no fim da caminhada ela está lá, e o vento norte passa.
##   Um travelling devagar, luz fria e limpa, nada de escuro.
## As marcas ganhas na caçada (BurnedHunt.marks_won) aparecem na placa do nome e num plano breve: as outras bestas na beira,
## vistas num relâmpago (Raikou), à luz das vigas (Entei) ou só no reflexo das poças (Suicune).
## A árvore está parada (GymBattle): nada fere. A cena é função de `_t`; pular cai no fim. Pixel art: câmera no zoom da
## partida, em px inteiros; nenhum sprite muda de tamanho; nada pisca a tela (o relâmpago é uma poça de luz parcial sobre o
## escuro, três em cinco segundos). No fim devolve câmera e tiros, tira o escuro e os atores e assenta o ar e o piso no
## estado da luta (`BurnedArenaArt.settle`). O ator fica no lugar até a besta de verdade nascer (member_spawned).

const DARK := preload("res://shaders/burned_dark.gdshader")
const MOVES := preload("res://assets/arena/burned/moves.png")
const BITS := preload("res://assets/arena/burned/intro.png")
const RIM := preload("res://assets/arena/burned/rim.png")
const PUDDLES := preload("res://assets/arena/burned/puddles.png")
const AUDIO := "res://assets/audio/%s.wav"
const ENDS: Array[float] = [9.6, 11.0, 10.2]
const BAR := 20.0
const INK := Color("0a0b10")
const PAPER := Color("f2efe6")
const MOTIF := Vector2(64, 128)
const MOTIF_FOOT := Vector2(32, 118)
const ROW_FLAME := 6
const ROW_SPARK := 7
const BEAM_TOP := 184.0
const SHOT := Vector2(0, -80) ## enquadramento da besta, a partir do centro
# Raikou
const R_NIGHT := 0.35
const R_FLASH: Array[float] = [1.6, 2.6, 3.4]
const R_AT: Array[Vector2] = [Vector2(330, -150), Vector2(-320, -100), Vector2(0, -192)]
const R_SOUND := 4.4
const R_CAPS := 4.65
const R_CAP_GAP := 0.13
const R_ROAR := 5.6
const R_GUEST := 6.7
const R_COOL := 7.7
const R_BACK := 7.9
# Entei
const E_PULSE: Array[float] = [1.3, 2.1, 2.8]
const E_RUN := 3.2
const E_GAPS: Array[float] = [0.35, 0.8, 1.2, 1.75, 2.05, 2.35, 2.6, 3.0]
const E_RISE := 6.7
const E_ROAR := 7.7
const E_GUEST := 8.3
const E_COOL := 9.3
const E_BACK := 9.5
# Suicune
const S_SLOW: Array[float] = [1.0, 1.35, 1.7, 2.0]
const S_FALL: Array[float] = [0.5, 0.25, 0.1, 0.0]
const S_STOP := 2.0
const S_MIRROR := 2.3
const S_TRAVEL := 2.6
const S_WALK := 3.2
const S_HERE := 5.3
const S_WIND := 6.4
const S_GUEST := 7.2
const S_BACK := 8.6
const S_FROM := -600.0 ## x de onde o reflexo vem, a partir do poleiro
const PLATE_AT: Array[float] = [5.8, 7.9, 6.6]
const PLATE_S := 1.9
const GUEST_AT: Array[Vector2] = [Vector2(-400, -176), Vector2(400, -176)]

var kind := 0
var beats := PackedStringArray() ## o que já aconteceu (checks)

var _battle: GymBattle
var _arena: GymArena
var _mech: Node
var _art: BurnedArenaArt
var _beams: BurnedBeams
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
var _pools := PackedVector4Array()
var _guests: Array[Node2D] = []
var _guest_kind: Array[int] = []
var _mirror: Sprite2D
var _refl: Node2D
var _refl_sprite: PmdSprite
var _refl_guests: Array[Node2D] = []
var _streams := {}
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _rain: AudioStreamPlayer
var _shots: CanvasItem
var _hud: CanvasLayer ## o painel das marcas da arena: escondido durante a cena
var _shots_seen := true
var _order := PackedInt32Array() ## Entei: as vigas, da mais perto do poleiro à mais longe
var _lit_at := PackedFloat32Array() ## e o instante em que cada uma acende
var _reach := PackedFloat32Array()


func play(g: Gyms.Gym) -> void:
	gym = g
	_battle = get_tree().get_first_node_in_group("gym_fight") as GymBattle
	_arena = _battle.arena
	_mech = _arena.mechanic
	_art = _mech.get("art") as BurnedArenaArt
	_beams = _mech.get("beams") as BurnedBeams
	kind = int(_mech.get("kind"))
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_perch = _arena.center + Vector2(gym.enter * GymBattle.TILE)
	_art.stage()
	_art.param("fx_at", _perch)
	var run := get_tree().get_first_node_in_group("run")
	_shots = run.get_parent().get_node_or_null("ShotSystem") as CanvasItem if run != null and run.get_parent() != null else null
	if _shots != null:
		_shots_seen = _shots.visible
		_shots.visible = false
	_hud = _mech.get_node_or_null("BurnedHud") as CanvasLayer
	if _hud != null:
		_hud.visible = false
	_camera = _player.get_node_or_null("Camera") as Camera2D
	if _camera != null:
		_cam_mode = _camera.process_mode
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_camera.top_level = true
	for i in 8:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_rain = Kit.sfx_player(self, "Rain")
	var rain := (_stream("zapdos/rain") as AudioStreamWAV).duplicate() as AudioStreamWAV
	rain.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rain.loop_end = int(rain.get_length() * float(rain.mix_rate))
	_rain.stream = rain
	_rain.volume_db = -9.0
	_make_stage()
	_battle.member_spawned.connect(_on_boss_in)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t = 0.0
	_len = ENDS[kind]
	_on = true
	visible = true
	_fit()
	_rain.play()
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
	for n in _guests:
		(n.get_child(0) as PmdSprite).advance(delta)
	for n in _refl_guests:
		(n.get_child(0) as PmdSprite).advance(delta)
	if _refl_sprite != null:
		_refl_sprite.advance(delta)
	_fit()
	var prev := _t
	_t += delta
	if _t >= _len:
		_finish()
		return
	_apply(prev, _t)
	queue_redraw()


# ---------------------------------------------------------------- relógio

func _apply(prev: float, now: float) -> void:
	_pools.fill(Vector4.ZERO)
	_lift = 0.0
	match kind:
		0: _raikou(prev, now)
		1: _entei(prev, now)
		2: _suicune(prev, now)
	_night_mat.set_shader_parameter("pool", _pools)
	_actor.global_position = (_perch if kind != 0 or now >= R_FLASH[2] else _arena.center + R_AT[_flash_i(now)]).round() - Vector2(0, _lift)
	if now >= _len - 0.9: # as faixas abrem e a chuva da cena cala
		_rain.volume_db = move_toward(_rain.volume_db, -50.0, 1.2)
	_fx.queue_redraw()
	_glow.queue_redraw()


func _cue(prev: float, now: float, at: float, beat := "") -> bool:
	if prev < at and now >= at:
		if beat != "":
			beats.append(beat)
		return true
	return false


func _steps(u: float, n: float) -> float:
	return floorf(clampf(u, 0.0, 1.0) * n) / n


## Câmera: vai do jogador ao plano, e volta. Em px inteiros; `kicks` são os trancos (4 px em três degraus).
func _frame(now: float, shot: Vector2, go: float, back: float, kicks: Array[float]) -> void:
	if _camera == null:
		return
	var home := _player.global_position
	var at := home.lerp(shot, Kit.smooth((now - go) / 1.3)) if now < back else shot.lerp(home, Kit.smooth((now - back) / (_len - back - 0.15)))
	_camera.global_position = at.round()
	var hit := -1.0
	for cue in kicks:
		if now >= cue:
			hit = cue
	var k := floorf(clampf(1.0 - (now - hit) / 0.3, 0.0, 1.0) * 3.0) / 3.0 if hit >= 0.0 else 0.0
	_camera.offset = Vector2(4.0 if int(now * 30.0) % 2 == 0 else -4.0, 2.0) * k


# ---------------------------------------------------------------- Raikou

func _flash_i(now: float) -> int:
	return 2 if now >= R_FLASH[2] else (1 if now >= R_FLASH[1] else 0)


func _raikou(prev: float, now: float) -> void:
	# A noite fecha em degraus; o som a devolve.
	var dark := 0.9 * _steps((now - R_NIGHT) / 0.8, 5.0)
	if now >= R_SOUND:
		dark = 0.9 - 0.36 * _steps((now - R_SOUND) / 0.2, 2.0) - 0.54 * _steps((now - R_CAPS) / 1.5, 6.0)
	_night_mat.set_shader_parameter("dark", dark)
	var seen := now >= R_SOUND
	for i in 3:
		var since := now - R_FLASH[i]
		if _cue(prev, now, R_FLASH[i], "flash%d" % i):
			_sprite.facing = PmdSprite.dir_from_angle([PI, 0.0, PI * 0.5][i])
			if i < 2:
				_sprite.hold_frame("Walk", 1 + i * 2)
			else:
				_sprite.release_frame()
				_sprite.loop("Idle", 1.0)
		if since >= 0.0 and since < 0.3: # a poça de luz: cheia, dois terços, um terço
			_pools[0] = Vector4(_arena.center.x + R_AT[i].x, _arena.center.y + R_AT[i].y - 30.0, 250.0, 1.0 - floorf(since / 0.1) / 3.0)
			seen = true
			_lift = 26.0 if i == 1 else 0.0
	_actor.visible = seen
	if _cue(prev, now, R_SOUND, "sound"):
		_play("zapdos/thunder", -2.0, 0.9)
		_play("zapdos/thunder_roll", -5.0, 1.0)
	_art.param("glow", 1.0 if now >= R_SOUND and now < R_COOL else 0.0)
	_art.param("fx", _steps((now - R_SOUND) / 0.9, 8.0))
	for k in 8: # o fogo de santelmo pega nas vigas, e cada uma devolve um pedaço da arena
		var at := R_CAPS + R_CAP_GAP * float(k)
		if _cue(prev, now, at, "caps" if k == 7 else ""):
			_play("zapdos/arc_snap", -9.0, 0.8 + 0.07 * float(k))
		if now >= at:
			_pools[k] = Vector4(_beams.foot[k].x, _beams.foot[k].y - 70.0, 200.0, 0.34 + 0.33 * _steps((now - at) / 0.3, 2.0))
	if _cue(prev, now, R_ROAR, "roar"):
		_sprite.play("Shoot", 1.0)
		_play("zapdos/strike", -4.0, 0.8)
	if _cue(prev, now, R_GUEST, "guests") and not _guests.is_empty():
		_art.strike(-PI * 0.5 + (0.5 if _guests.size() == 1 else 0.0), false)
		_play("zapdos/thunder_far", -6.0, 1.1)
	for i in _guests.size(): # as outras, na beira, no instante do relâmpago
		var since := now - R_GUEST
		_guests[i].visible = since >= 0.0 and since < 0.9 and (since < 0.66 or int(since * 20.0) % 2 == 0)
	_frame(now, _arena.center + SHOT, 0.3, R_BACK, [R_SOUND, R_ROAR])


# ---------------------------------------------------------------- Entei

func _entei(prev: float, now: float) -> void:
	var dark := 0.8 * _steps((now - 0.3) / 0.9, 4.0)
	if now >= E_RISE:
		dark = 0.8 - 0.4 * _steps((now - E_RISE) / 0.6, 2.0) - 0.4 * _steps((now - E_COOL) / 0.8, 3.0)
	_night_mat.set_shader_parameter("dark", dark)
	for i in 3:
		if _cue(prev, now, E_PULSE[i], "pulse%d" % i):
			_play("articuno/heartbeat", -4.0 + 2.0 * float(i), 0.8)
			_play("articuno/drip_freeze", -14.0, 1.4)
	if _cue(prev, now, E_RUN, "run"):
		_play("moltres/ember_run", -6.0, 1.0)
	# A brasa corre pelas juntas, do monte para fora, e a chuva vira vapor.
	var reach := 0.0
	var lit := 0
	if now >= E_RUN:
		var t0 := E_RUN
		var r0 := 0.0
		reach = 1700.0
		for k in 8:
			if now < _lit_at[k]:
				reach = lerpf(r0, _reach[k], (now - t0) / (_lit_at[k] - t0))
				break
			lit += 1
			t0 = _lit_at[k]
			r0 = _reach[k]
		if lit == 8:
			reach = lerpf(r0, 1700.0, clampf((now - t0) / 1.2, 0.0, 1.0))
	_art.param("fx", 1.0)
	_art.param("fx_r", floorf(reach / 16.0) * 16.0)
	_art.drops = 1.0 - float(lit) / 8.0
	_art.ash = float(lit) / 8.0
	_rain.volume_db = -9.0 - 3.5 * float(lit)
	for k in 8:
		var i := _order[k]
		if _cue(prev, now, _lit_at[k], "lit" if k == 7 else ""):
			_play("moltres/flame_catch", -7.0, 0.8 + 0.06 * float(k))
		var since := now - _lit_at[k]
		var out := now - (E_COOL + 0.07 * float(k))
		if since >= 0.0: # a luz de cada viga acesa
			var power := (0.34 + 0.33 * _steps(since / 0.3, 2.0)) * (1.0 - _steps(out / 0.45, 3.0))
			_pools[k] = Vector4(_beams.foot[i].x, _beams.foot[i].y - 70.0, 230.0, power)
		if _cue(prev, now, E_COOL + 0.07 * float(k)):
			_play("moltres/ash_sweep", -16.0, 1.2)
	# Ele se levanta do monte: preto, em brasa, inteiro.
	if _cue(prev, now, E_RISE, "rise"):
		_play("moltres/erupt_pulse", -6.0, 0.8)
		_play("moltres/relight", -6.0, 0.8)
	_actor.visible = now >= E_RISE + 0.15
	_actor.modulate = Color(0.07, 0.05, 0.05) if now < E_RISE + 0.4 else (Color(0.62, 0.26, 0.16) if now < E_RISE + 0.65 else Color.WHITE)
	if _cue(prev, now, E_ROAR, "roar"):
		_sprite.play("Shoot", 1.0)
		_play("moltres/eruption", -5.0, 0.9)
		_play("moltres/tail_fire", -6.0, 0.8)
	for i in _guests.size():
		var since := now - E_GUEST
		_guests[i].visible = since >= 0.0 and since < 1.0 and (since < 0.76 or int(since * 20.0) % 2 == 0)
	if _cue(prev, now, E_GUEST, "guests") and not _guests.is_empty():
		_play("moltres/ember_drop", -8.0, 0.7)
	# Um plano só: desce devagar com o fogo e volta para ele.
	var drift := Vector2(0, 110.0 * (Kit.smooth((now - E_RUN) / 2.4) - Kit.smooth((now - 5.6) / 1.2)))
	_frame(now, _arena.center + SHOT + drift.round(), 0.3, E_BACK, [E_ROAR])


# ---------------------------------------------------------------- Suicune

func _suicune(prev: float, now: float) -> void:
	_night_mat.set_shader_parameter("dark", 0.0)
	var fall := 1.0
	for i in 4:
		if now >= S_SLOW[i]:
			fall = S_FALL[i]
		if _cue(prev, now, S_SLOW[i], "stop" if i == 3 else ""):
			_rain.volume_db = [-13.0, -19.0, -27.0, -60.0][i]
			if i == 3:
				_rain.stop()
				_play("articuno/ice_sing", -6.0, 1.2)
				_play("articuno/drip", -6.0, 0.8)
	_art.fall = fall
	_art.param("still", 1.0 if now >= S_STOP else 0.0)
	_art.param("fx", _steps((now - S_MIRROR) / 0.6, 3.0))
	if _cue(prev, now, S_MIRROR + 0.6, "mirror"):
		_play("articuno/eye_glint", -8.0, 1.0)
	# O reflexo anda pelas poças, sem ninguém em cima.
	var walking := now >= S_WALK and now < S_HERE
	if _cue(prev, now, S_WALK, "reflection"):
		_refl_sprite.facing = PmdSprite.dir_from_angle(0.0)
		_refl_sprite.loop("Walk", 1.0)
	if walking and int(prev / 0.42) != int(now / 0.42):
		_play("articuno/drip", -11.0, 0.9 + 0.1 * float(int(now / 0.42) % 3))
	var u := clampf((now - S_WALK) / (S_HERE - S_WALK), 0.0, 1.0)
	_refl.visible = now >= S_WALK and now < S_BACK + 0.5
	_refl.position = (Vector2((_perch.x - _arena.center.x + S_FROM * (1.0 - u)), _perch.y - _arena.center.y) * 0.5).round()
	if _cue(prev, now, S_HERE, "here"):
		_refl_sprite.facing = 0
		_refl_sprite.loop("Idle", 1.0)
		_play("articuno/crystal_rise", -5.0, 1.0)
	_actor.visible = now >= S_HERE
	_actor.modulate = Color(1, 1, 1, 0.34 + 0.33 * _steps((now - S_HERE) / 0.3, 2.0))
	if _cue(prev, now, S_WIND, "wind"):
		_sprite.play("Shoot", 1.0)
		_play("moltres/gust", -5.0, 1.2)
		_play("articuno/exhale", -4.0, 1.0)
	for k in 3: # o vento norte empurra a chuva parada, em três trancos
		if _cue(prev, now, S_WIND + 0.1 * float(k)):
			_art.nudge(Vector2(6, 12))
	for i in _refl_guests.size(): # as outras só existem no espelho
		var since := now - S_GUEST
		_refl_guests[i].visible = since >= 0.0 and since < 1.2 and (since < 0.96 or int(since * 20.0) % 2 == 0)
	if _cue(prev, now, S_GUEST, "guests") and not _refl_guests.is_empty():
		_play("articuno/under_current", -8.0, 1.2)
	# Um travelling só, devagar, do jogador até ela.
	if _camera != null:
		var home := _player.global_position
		var shot := _arena.center + SHOT
		var at := home.lerp(shot, Kit.smooth((now - S_TRAVEL) / 2.4)) if now < S_BACK else shot.lerp(home, Kit.smooth((now - S_BACK) / (_len - S_BACK - 0.15)))
		_camera.global_position = at.round()
		_camera.offset = Vector2.ZERO


# ---------------------------------------------------------------- palco e atores

func _make_stage() -> void:
	_pools.resize(8)
	_fx = _layer("IntroFx", -1, _draw_fx)
	_glow = _layer("IntroGlow", 6, _draw_glow)
	_night = Polygon2D.new()
	_night.name = "IntroNight"
	var h := GymArena.FLOOR_HALF
	_night.polygon = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	_night.position = _arena.center
	_night.z_as_relative = false
	_night.z_index = 4 # por cima de quem anda e dos golpes; a chuva (5) e o que brilha (6) ficam por cima
	_night_mat = ShaderMaterial.new()
	_night_mat.shader = DARK
	_night_mat.set_shader_parameter("center", _arena.center)
	_night_mat.set_shader_parameter("dark", 0.0)
	_night_mat.set_shader_parameter("tint", [Vector3(0.02, 0.024, 0.045), Vector3(0.04, 0.022, 0.02), Vector3(0.02, 0.03, 0.045)][kind])
	_night.material = _night_mat
	_night.process_mode = Node.PROCESS_MODE_ALWAYS
	_arena.add_child(_night)
	_actor = _beast("IntroBeast", kind)
	_actor.z_index = 3
	_sprite = _actor.get_child(0) as PmdSprite
	_sprite.facing = 0
	_actor.visible = false
	_arena.add_child(_actor)
	var others: Array[int] = []
	for k in BurnedHunt.marks_won:
		if k != kind and others.size() < 2:
			others.append(k)
	if kind == 2:
		# O espelho: as poças em alfa recortam o que está dentro (reflexos de cabeça para baixo). Meia escala nos filhos,
		# porque o recorte está em px de arte.
		_mirror = Sprite2D.new()
		_mirror.name = "IntroMirror"
		_mirror.texture = PUDDLES
		_mirror.scale = Vector2(2, 2)
		_mirror.position = _arena.center
		_mirror.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		_mirror.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_mirror.z_as_relative = false
		_mirror.z_index = -3
		_mirror.process_mode = Node.PROCESS_MODE_ALWAYS
		_arena.add_child(_mirror)
		_refl = _reflection(kind)
		_refl_sprite = _refl.get_child(0) as PmdSprite
		for i in others.size():
			var n := _reflection(others[i])
			n.position = ((GUEST_AT[i] if others.size() > 1 else GUEST_AT[0]) * 0.5).round()
			(n.get_child(0) as PmdSprite).facing = PmdSprite.dir_from_angle(0.6 if i == 0 else PI - 0.6)
			_refl_guests.append(n)
	else:
		for i in others.size():
			var n := _beast("IntroGuest%d" % i, others[i])
			n.z_index = 3
			n.modulate = BurnedBeast.DARK[others[i]].darkened(0.55) if kind == 0 else BurnedBeast.DARK[others[i]].lerp(Color("ff7a34"), 0.25)
			n.global_position = _arena.center + Vector2(-430.0 if i == 0 else 430.0, -200.0)
			(n.get_child(0) as PmdSprite).facing = PmdSprite.dir_from_angle(0.9 if i == 0 else PI - 0.9)
			n.visible = false
			_arena.add_child(n)
			_guests.append(n)
			_guest_kind.append(others[i])
	if kind == 1: # a ordem em que as vigas reacendem: da mais perto do monte à mais longe
		var left: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7]
		left.sort_custom(func(a: int, b: int) -> bool: return _beams.foot[a].distance_squared_to(_perch) < _beams.foot[b].distance_squared_to(_perch))
		for k in 8:
			_order.append(left[k])
			_lit_at.append(E_RUN + E_GAPS[k])
			_reach.append(_beams.foot[left[k]].distance_to(_perch))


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


func _beast(node_name: String, k: int) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.z_as_relative = false
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var s := PmdSprite.new()
	s.name = "Sprite"
	n.add_child(s)
	s.use_line(BurnedBeast.DEX[k], SiteEvent.book(BurnedBeast.DEX[k]))
	s.art_mul = gym.team[0].scale
	s.loop("Idle", 1.0)
	return n


func _reflection(k: int) -> Node2D:
	var n := _beast("IntroReflection%d" % k, k)
	n.scale = Vector2(0.5, -0.5)
	n.z_as_relative = true # dentro do recorte do espelho
	n.modulate = Color(0.62, 0.86, 1.0, 0.8)
	n.visible = false
	_mirror.add_child(n)
	return n


func _on_boss_in(_index: int, _body: Node2D) -> void:
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null


# ---------------------------------------------------------------- no chão do mundo

func _motif(on: CanvasItem, row: int, f: int, at: Vector2) -> void:
	on.draw_texture_rect_region(MOVES, Rect2((at * 0.5).round() * 2.0 - MOTIF_FOOT * 2.0, MOTIF * 2.0), Rect2(Vector2(f, row) * MOTIF, MOTIF))


func _shadow(at: Vector2, w: float) -> void:
	for k in 3:
		var half := w * (1.0 - 0.3 * float(k))
		_fx.draw_rect(Rect2(at.x - half, at.y - 6.0 + float(k) * 4.0, half * 2.0, 4.0), Color(INK, 0.42))
		_fx.draw_rect(Rect2(at.x - half, at.y - 6.0 - float(k + 1) * 2.0, half * 2.0, 2.0), Color(INK, 0.42))


func _draw_fx() -> void:
	if not _on:
		return
	var o := _fx.global_position
	var step := int(_t * 12.0)
	if _actor != null and _actor.visible:
		_shadow(Vector2(_actor.global_position.x, _actor.global_position.y + _lift) - o, 44.0)
	for g in _guests:
		if g.visible:
			_shadow(g.global_position - o, 44.0)
	if kind == 1: # o monte de carvão no poleiro
		if _t < E_COOL:
			var f := 0 if _t < E_RUN - 0.1 else (1 if _t < E_RISE else (2 if _t < E_RISE + 0.4 else 3))
			_fx.draw_texture_rect_region(BITS, Rect2(_perch - o - Vector2(64, 80), Vector2(128, 96)), Rect2(f * 64, 0, 64, 48))
		# A roda de brasas do rugido: corre pelo chão e some.
		var since := _t - E_ROAR
		if since >= 0.0 and since < 1.0:
			var r := floorf(since * 560.0 / 16.0) * 16.0 + 40.0
			for k in 40:
				if (k + step) % 4 < 1 + int(since * 3.0):
					continue
				var p := _perch + Vector2.from_angle(TAU * float(k) / 40.0) * Vector2(r, r * 0.8) - o
				_fx.draw_rect(Rect2((p * 0.5).round() * 2.0 - Vector2(2, 2), Vector2(4, 4)), BurnedArenaArt.EMBER[(k + step) % 3])
	elif kind == 2:
		# As gotas que sobem do espelho quando ela chega.
		var since := _t - S_HERE
		if since >= 0.0 and since < 0.7:
			for k in 12:
				var p := _perch + Vector2.from_angle(TAU * float(k) / 12.0) * Vector2(58, 26) - Vector2(0, floorf(since * 10.0) * (8.0 + float(k % 3) * 4.0)) - o
				_fx.draw_rect(Rect2((p * 0.5).round() * 2.0, Vector2(2, 4)), BurnedArenaArt.DROP)


## O que brilha por cima do escuro.
func _draw_glow() -> void:
	if not _on:
		return
	var o := _glow.global_position
	var step := int(_t * 12.0)
	match kind:
		0:
			# Depois de cada relâmpago, as faíscas ficam onde ele estava; no escuro, é o que diz onde ele está.
			for i in 3:
				var since := _t - R_FLASH[i] - 0.3
				if since >= 0.0 and _t < R_SOUND and (i == 2 or since < 0.5) and (step + i) % 3 != 0:
					_motif(_glow, ROW_SPARK, (step + i) % 3, _arena.center + R_AT[i] + Vector2(0, 8) - o)
			# O som chega: faíscas em roda no rugido.
			var roar := _t - R_ROAR
			if roar >= 0.0 and roar < 0.5:
				for k in 8:
					_motif(_glow, ROW_SPARK, (step + k) % 3, _perch + Vector2.from_angle(TAU * float(k) / 8.0) * Vector2(90, 54) * (1.0 + floorf(roar * 6.0) * 0.35) - o)
			for k in 8: # fogo de santelmo no alto das vigas
				if _t >= R_CAPS + R_CAP_GAP * float(k) and (_t < R_BACK + 0.6 or step % 2 == 0) and _t < R_BACK + 1.0:
					_cap(0, (step / 2 + k) % 3, _beams.foot[k] - o)
		1:
			# O ponto de brasa bate; a chuva chia nele.
			for i in 3:
				var since := _t - E_PULSE[i]
				if since >= 0.0 and since < 0.34:
					var half := 2.0 + 2.0 * float(i) - floorf(since / 0.12) * 2.0
					if half > 0.0:
						_glow.draw_rect(Rect2(_perch - o + Vector2(-2 - half, -16 - half), Vector2(half * 2.0, half * 2.0)), BurnedArenaArt.EMBER[mini(2, i)])
				if since >= 0.1 and since < 0.6:
					_bit(mini(3, int((since - 0.1) / 0.125)), _perch - o + Vector2(-16 + 14.0 * float(i), -44.0 - floorf(since * 10.0) * 6.0))
			if _t >= E_PULSE[0] and _t < E_RISE:
				_glow.draw_rect(Rect2(_perch - o + Vector2(-2, -16), Vector2(2, 2)), BurnedArenaArt.EMBER[step / 4 % 2])
			for k in 8: # as vigas acesas: labareda no pé e coroa no alto; apagam com um sopro de vapor
				var foot := _beams.foot[_order[k]] - o
				var since := _t - _lit_at[k]
				var out := _t - (E_COOL + 0.07 * float(k))
				if since >= 0.0 and out < 0.0:
					var flare := _t >= E_ROAR and _t < E_ROAR + 0.5
					_motif(_glow, ROW_FLAME, 1 if flare else (step / 2 + k) % 3, foot + Vector2(0, 20))
					_cap(1, 1 if flare else (step / 2 + k) % 3, foot)
				elif out >= 0.0 and out < 0.5:
					_bit(mini(3, int(out / 0.125)), foot + Vector2(-16, -BEAM_TOP - 30.0 - floorf(out * 10.0) * 6.0))
					_bit(mini(3, int(out / 0.125)), foot + Vector2(-16, -20.0 - floorf(out * 10.0) * 4.0))
		2:
			# O vento norte: riscos claros que cruzam o quadro.
			var since := _t - S_WIND
			if since >= 0.0 and since < 0.7:
				var eye := _camera.global_position if _camera != null else _arena.center
				for k in 14:
					var h := hash(k * 31 + 7)
					var p := eye + Vector2(float(h % 1280) - 640.0, float((h >> 12) % 620) - 310.0) + Vector2(260, 520) * (since - 0.35) - o
					if (k + step) % 3 != 0:
						_glow.draw_rect(Rect2((p * 0.5).round() * 2.0, Vector2(42, 2)), Color(BurnedArenaArt.GLINT, 0.8))
						_glow.draw_rect(Rect2((p * 0.5).round() * 2.0 + Vector2(42, 2), Vector2(20, 2)), Color(BurnedArenaArt.DROP, 0.7))


func _cap(row: int, f: int, foot: Vector2) -> void:
	_glow.draw_texture_rect_region(RIM, Rect2(foot + Vector2(-16, -BEAM_TOP - 44.0), BurnedArenaArt.CAP_CELL * 2.0),
		Rect2(Vector2(float(f) * BurnedArenaArt.CAP_CELL.x, BurnedArenaArt.POST_CELL.y + float(row) * BurnedArenaArt.CAP_CELL.y), BurnedArenaArt.CAP_CELL))


## Um sopro de vapor (4 quadros de 16 × 16 em intro.png).
func _bit(f: int, at: Vector2) -> void:
	_glow.draw_texture_rect_region(BITS, Rect2((at * 0.5).round() * 2.0, Vector2(32, 32)), Rect2(f * 16, 48, 16, 16))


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
	_rain.stop()
	var gone: Array[Node] = [_fx, _glow, _night, _mirror]
	for g in _guests:
		gone.append(g)
	for n in gone:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_fx = null
	_glow = null
	_night = null
	_mirror = null
	_refl = null
	_refl_sprite = null
	_guests.clear()
	_refl_guests.clear()
	# O ator espera no lugar dele até a besta de verdade nascer.
	if _actor != null and is_instance_valid(_actor):
		_sprite.release_frame()
		_sprite.facing = 0
		_sprite.loop("Idle", 1.0)
		_actor.visible = true
		_actor.modulate = Color.WHITE
		_actor.global_position = _perch
		_actor.z_index = 1
	finished.emit()


# ---------------------------------------------------------------- por cima da tela

func _draw() -> void:
	if gym == null or not _on:
		return
	var view := size
	var k := maxf(1.0, floorf(minf(view.x / STAGE.x, view.y / STAGE.y)))
	var back := _len - 1.7
	var open := 1.0 - floorf(Kit.ease_out(_t / 0.5) * 6.0) / 6.0 if _t < back + 0.6 else floorf(clampf((_t - back - 0.6) / 0.6, 0.0, 1.0) * 6.0) / 6.0
	var bar := BAR * k * (1.0 - open)
	var line := BurnedBeast.DARK[kind]
	draw_rect(Rect2(0, 0, view.x, bar), INK)
	draw_rect(Rect2(0, view.y - bar, view.x, bar), INK)
	draw_rect(Rect2(0, bar, view.x, 2.0 * k), line)
	draw_rect(Rect2(0, view.y - bar - 2.0 * k, view.x, 2.0 * k), line)
	if _t >= PLATE_AT[kind] and _t < PLATE_AT[kind] + PLATE_S + 0.2:
		_draw_plate(view, bar, k)
	if _t > Kit.SKIP_AFTER and _t < back:
		Kit.text(self, Kit.SKIP_HINT, Vector2(view.x - 110.0 * k, bar * 0.5 + 5.0 * k), int(13 * k), Color(UiStyle.TEXT, 0.6))


## Placa do nome: tábua queimada com a corda de papéis da torre, o símbolo da besta e as três marcas da caçada (acesas as
## que o jogador ganhou). Sobe em três degraus e sai do mesmo jeito.
func _draw_plate(view: Vector2, bar: float, k: float) -> void:
	var since := _t - PLATE_AT[kind]
	var rise := (3.0 - minf(3.0, floorf(since * 30.0))) * 10.0 * k
	var out := maxf(0.0, floorf((since - PLATE_S) * 30.0)) * 14.0 * k
	var w := 500.0 * k
	var h := 112.0 * k
	var at := Vector2(roundf((view.x - w) * 0.5), roundf(view.y - bar - h - 26.0 * k + rise + out))
	var tint := BurnedBeast.TINT[kind]
	draw_rect(Rect2(at + Vector2(6, 6) * k, Vector2(w, h)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at, Vector2(w, h)), Color("1b1f27"))
	for i in 5: # veios da tábua
		draw_rect(Rect2(at + Vector2(4, 18 + i * 19) * k, Vector2(w - 8.0 * k, 2.0 * k)), Color("12151c"))
	draw_rect(Rect2(at, Vector2(w, h)), INK, false, 4.0 * k)
	draw_rect(Rect2(at + Vector2(4, 4) * k, Vector2(w - 8.0 * k, 2.0 * k)), BurnedBeast.DARK[kind])
	draw_rect(Rect2(at + Vector2(4, h / k - 6.0) * k, Vector2(w - 8.0 * k, 2.0 * k)), BurnedBeast.DARK[kind])
	# A corda com os papéis, na beira de cima.
	draw_rect(Rect2(at + Vector2(-8, -4) * k, Vector2(w + 16.0 * k, 4.0 * k)), Color("acafaf"))
	for i in 9:
		var x := at.x + w * (float(i) + 0.5) / 9.0
		draw_rect(Rect2(Vector2(roundf(x) - 4.0 * k, at.y), Vector2(8, 10 + (i % 2) * 4) * k), PAPER)
		draw_rect(Rect2(Vector2(roundf(x) - 4.0 * k, at.y + (8 + (i % 2) * 4) * k), Vector2(4, 2) * k), Color("acafaf"))
	BurnedMarks.icon(self, kind, at + Vector2(52, 62) * k, 6.0 * k, tint)
	var font: Font = UiStyle.bold
	var name := gym.leader.to_upper()
	var mid := at.x + w * 0.5 + 22.0 * k
	_center(font, Vector2(mid + 4.0 * k, at.y + 70.0 * k), name, int(56 * k), INK)
	_center(font, Vector2(mid, at.y + 66.0 * k), name, int(56 * k), tint)
	_center(font, Vector2(mid, at.y + 92.0 * k), gym.title.to_upper(), int(15 * k), PAPER)
	# As marcas da caçada.
	for i in 3:
		var c := at + Vector2(w / k - 34.0, 34.0 + 22.0 * float(i)) * k
		var won := BurnedHunt.marks_won.has(i)
		draw_rect(Rect2(c - Vector2(10, 10) * k, Vector2(20, 20) * k), INK)
		BurnedMarks.icon(self, i, c, 2.0 * k, BurnedBeast.TINT[i] if won else Color("3a434e"))


func _center(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(roundf(at.x - w * 0.5), roundf(at.y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
