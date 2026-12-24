extends GymIntro

## Entrada do Moltres como chefe final da Estrada Vitória, "A oitava insígnia" (roteiro em
## docs/plans/2026-12-22-kanto-mapas-secretos.md, "Arena e entrada (S4f)"). Entra no lugar do cartão dos líderes só nos
## finais `legend` cuja mecânica é `pyre` (GymBattle._start_intro carrega scripts/intro_<mecânica>.gd); mesma API do
## cartão: `play`, `skip`, `playing` e o sinal `finished`. Nada da cena da fenda (moltres_intro.gd, moltres_stadium.gd) é
## usado: lá ele nasce de uma pira num estádio ao pôr do sol; aqui o lugar é o marco das oito insígnias no alto da
## montanha, e é o marco que o chama.
## A árvore está parada (GymBattle), então nada fere: a mecânica não tica. A cena é função de `_t`; pular cai no fim.
## Batidas: a câmera sobe o último lance da via e os oito encaixes reconhecem as insígnias, um a um; no oitavo todos
## viram brasa e apagam; a sombra das asas atravessa o terraço e o que ela cobre pega fogo e vira cinza; ele desce, abre as
## asas e duas penas caem, uma na cinza e outra na pedra; a onda de fogo dele toma o chão em volta, menos a cinza: a pena
## da pedra queima e a da cinza fica; um encaixe racha e a coluna de lava sobe dele, em pedra limpa; a câmera volta ao jogador.
## A sombra é o sprite dele escurecido (asas e penas dele, batendo nos passos da folha), sem contorno.
## Pixel art: câmera no zoom da partida, em px inteiros; nenhum clarão; o sprite dele nunca muda de tamanho.
## Os tiros do jogador que já estavam no ar ficam escondidos durante a cena. No fim devolve câmera e tiros e apaga fogo,
## cinza, aviso e coluna (`floor_clear`, `reset_columns`). O Moltres da cena fica no lugar até o de verdade nascer
## (GymBattle.member_spawned, 0,6 s depois) e então sai.

const AUDIO := "res://assets/audio/moltres/%s.wav"
const SOCKET := preload("res://assets/arena/pyre/socket.png")
const BITS := preload("res://assets/arena/pyre/bits.png")
const END := 10.6
const T_UP := 0.3 ## a câmera sobe a via
const T_SEALS := 0.5 ## o primeiro encaixe acende
const SEAL_GAP := 0.16
const T_TURN := 1.9 ## os oito viram brasa
const T_DARK := 2.25 ## e apagam
const T_PASS := 2.35 ## a sombra entra pelo norte
const PASS_SPEED := 1150.0 ## px por segundo
const PASS_FROM := -760.0
const STRIP_WARN := 0.28
const STRIP_BURN := 1.25
const T_LAND := 3.75 ## ele desce do alto
const T_WINGS := 4.75
const T_WAVE := 6.2 ## aviso da onda de fogo
const T_FIRE := 6.95
const T_ASH := 8.55
const T_COL := 8.2 ## o encaixe racha
const T_RISE := 8.75
const T_BACK := 9.3
const T_SINK := 9.85
const T_GONE := 9.6 ## a cinza começa a sumir
const BAR := 20.0 ## faixas baixas: ele de asas abertas, o jogador e a coluna cabem no mesmo quadro
const SHOT := Vector2(24, -36) ## um enquadramento só: o sol, ele, a faixa de cinza, a coluna C e o jogador
const DROP := 430.0
const HOVER := 22.0
const STRIP_X := 96.0 ## meio da fileira de células por onde a sombra passa (a partir do centro)
const WAVE_R := 372.0 ## a onda de fogo: células com o meio a até isto dele...
const WAVE_SOUTH := 192.0 ## ...e ao norte desta linha (uma célula antes do jogador)
const WAVE_SPEED := 620.0 ## px por segundo com que o aviso e o fogo saem dele
const PLUME_SAFE := Vector2(96, 104)
const PLUME_LOST := Vector2(-168, 104)
const COLUMN := "C"
const COLUMN_CLEAR := 104.0 ## a onda não chega a esta distância do meio da coluna: ela sobe em pedra limpa
const DEX := 146
const INK := Color("0e0a0c")
const C_STONE := Color("8b7e6a")
const C_STONE_HI := Color("b3a588")
const C_STONE_LO := Color("463d36")
const C_GOLD := Color("dbb561")
const C_GOLD_LO := Color("8f6c33")
const C_HOT := Color("ed7324")
const SHADE_DOWN := 56.0 ## px do pé da sombra ao meio dela (o sprite é desenhado do pé para cima)
## Ordem das insígnias: horária a partir do sudoeste (a mesma dos entalhes das lajes).
const ORDER: Array[String] = ["E", "F", "A", "G", "B", "C", "D", "H"]
## (instante, som, dB, tom)
const SOUNDS: Array[Array] = [
	[T_TURN, "suck", -8.0, 0.8], [T_PASS - 0.15, "flyby", -4.0, 0.9], [T_PASS + 0.5, "flame_catch", -6.0, 1.0],
	[T_PASS + 1.9, "ash_sweep", -9.0, 1.0], [T_LAND, "dive", -8.0, 0.8], [T_WINGS, "wing_burst", -3.0, 1.0],
	[T_WINGS + 0.1, "moltres_song", -2.0, 1.0], [T_WINGS + 0.25, "ember_drop", -10.0, 1.0], [T_WAVE, "gust", -6.0, 1.0],
	[T_FIRE, "tail_fire", -4.0, 1.0], [T_FIRE + 0.4, "flame_catch", -7.0, 0.8], [T_ASH, "ash_sweep", -8.0, 0.9],
	[T_COL, "erupt_pulse", -7.0, 1.0], [T_RISE, "eruption", -8.0, 1.2], [T_SINK, "ember_bounce", -10.0, 0.7],
]

var _battle: GymBattle
var _arena: GymArena
var _mech: Node
var _art: PyreArenaArt
var _player: Node2D
var _camera: Camera2D
var _cam_mode := Node.PROCESS_MODE_INHERIT
var _actor: Node2D
var _sprite: PmdSprite
var _fx: Node2D
var _shade: PmdSprite ## a sombra dele: o próprio sprite, escuro, no chão
var _shade_at: Node2D
var _col_at := Vector2.ZERO
var _bank := Kit.Bank.new(AUDIO)
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _wind: AudioStreamPlayer
var _feet := Vector2.ZERO
var _lift := 0.0
var _shadow := Vector2.ZERO
var _seal_at := PackedVector2Array()
var _col := 0
var _side := 0
var _origin := Vector2.ZERO
var _shots: CanvasItem ## os tiros do jogador que já estavam no ar: escondidos durante a cena
var _shots_seen := true


func play(g: Gyms.Gym) -> void:
	gym = g
	_battle = get_tree().get_first_node_in_group("gym_fight") as GymBattle
	_arena = _battle.arena
	_mech = _arena.mechanic
	_art = _mech.get("art") as PyreArenaArt
	_art.hold = true
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_side = int(_mech.get("side"))
	_origin = _mech.get("origin")
	var letters: Array = _mech.get("columns")
	var boxes: Array = _mech.get("col_box")
	for letter in ORDER:
		_seal_at.append((boxes[letters.find(letter)] as Rect2).get_center())
	_col = letters.find(COLUMN)
	_col_at = (boxes[_col] as Rect2).get_center()
	var run := get_tree().get_first_node_in_group("run")
	_shots = run.get_parent().get_node_or_null("ShotSystem") as CanvasItem if run != null and run.get_parent() != null else null
	if _shots != null:
		_shots_seen = _shots.visible
		_shots.visible = false
	_camera = _player.get_node_or_null("Camera") as Camera2D
	if _camera != null:
		_cam_mode = _camera.process_mode
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_camera.top_level = true
	for i in 8:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_wind = Kit.sfx_player(self, "Wind")
	_wind.stream = _bank.looped("wind")
	_wind.volume_db = -12.0
	_make_actor()
	_battle.member_spawned.connect(_on_boss_in)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t = 0.0
	_len = END
	_on = true
	visible = true
	_fit()
	_wind.play()
	_apply(-1.0, 0.0)
	queue_redraw()


func skip() -> void:
	if _on:
		_t = maxf(_t, END)


func _process(delta: float) -> void:
	if _actor != null and is_instance_valid(_actor):
		_sprite.advance(delta)
	if _shade != null and is_instance_valid(_shade):
		_shade.advance(delta)
	if not _on:
		return
	_fit()
	var prev := _t
	_t += delta
	if _t >= END:
		_finish()
		return
	_apply(prev, _t)
	queue_redraw()


# ---------------------------------------------------------------- relógio

func _apply(prev: float, now: float) -> void:
	for cue in SOUNDS:
		if prev < float(cue[0]) and now >= float(cue[0]):
			_play(str(cue[1]), float(cue[2]), float(cue[3]))
	for k in 8:
		var at := T_SEALS + SEAL_GAP * float(k)
		if prev < at and now >= at:
			_play("ring_clink", -7.0, 0.8 + 0.07 * float(k))
	if prev < T_TURN and now >= T_TURN:
		_wind.stop()
	_cells(now)
	# O encaixe C: racha, a coluna sobe em degraus, fica e afunda.
	var show := PyreArenaArt.SHUT
	var rise := 0.0
	if now >= T_COL and now < T_RISE:
		show = PyreArenaArt.WARN_A + mini(2, int((now - T_COL) / (T_RISE - T_COL) * 3.0))
	elif now >= T_RISE and now < T_SINK:
		show = PyreArenaArt.UP
		rise = minf(1.0, ceilf((now - T_RISE) / 0.3 * 5.0) / 5.0)
	elif now >= T_SINK:
		rise = maxf(0.0, 1.0 - ceilf((now - T_SINK) / 0.3 * 5.0) / 5.0)
		show = PyreArenaArt.UP if rise > 0.0 else PyreArenaArt.PLUG
	_art.col_show.fill(PyreArenaArt.SHUT)
	_art.col_show[_col] = show
	_arena.rise_group(COLUMN, rise)
	if prev < T_LAND and now >= T_LAND:
		_sprite.loop("Walk", 1.4)
	if prev < T_WINGS and now >= T_WINGS:
		_sprite.loop("Idle", 1.0)
	_drive_actor(now)
	_drive_camera(now)
	_fx.queue_redraw()


## Fogo, cinza e aviso da cena, escritos direto no estado da mecânica (que está parada): o PyreArenaArt desenha.
func _cells(now: float) -> void:
	var warn: PackedFloat32Array = _mech.get("warn")
	var fire: PackedFloat32Array = _mech.get("fire")
	var ash: PackedFloat32Array = _mech.get("ash")
	warn.fill(0.0)
	fire.fill(0.0)
	ash.fill(0.0)
	var c := _arena.center
	var fade := PyreArenaArt.FADE_S
	var sx := floori((c.x + STRIP_X - _origin.x) / 64.0)
	# A faixa por onde a sombra passou: aviso curto, fogo e cinza. Duas células de largura, com a beira em dentes.
	for y in range(floori((c.y - 448.0 - _origin.y) / 64.0), floori((c.y + 448.0 - _origin.y) / 64.0)):
		var mid := _origin.y + (float(y) + 0.5) * 64.0 - c.y
		var t0 := T_PASS + (mid - PASS_FROM) / PASS_SPEED
		if now < t0:
			continue
		for x: int in [sx, sx + (1 if posmod(y, 3) != 1 else -1)]:
			var j := y * _side + x
			if now < t0 + STRIP_WARN:
				warn[j] = t0 + STRIP_WARN - now
			elif now < t0 + STRIP_WARN + STRIP_BURN:
				fire[j] = t0 + STRIP_WARN + STRIP_BURN - now
			else:
				ash[j] = fade * 2.0 if now < T_GONE else fade * (1.0 - (now - T_GONE) / 0.8) - 0.01
	# A onda dele: sai em roda e tudo em volta queima, menos a cinza.
	if now >= T_WAVE:
		var from := c + Vector2(gym.enter * GymBattle.TILE)
		for y in range(floori((from.y - WAVE_R - _origin.y) / 64.0), floori((c.y + WAVE_SOUTH - _origin.y) / 64.0)):
			for x in range(floori((from.x - WAVE_R - _origin.x) / 64.0), ceili((from.x + WAVE_R - _origin.x) / 64.0)):
				var j := y * _side + x
				var mid := _origin + Vector2(float(x) + 0.5, float(y) + 0.5) * 64.0
				var d := mid.distance_to(from)
				if d > WAVE_R or mid.distance_to(_col_at) < COLUMN_CLEAR or ash[j] > 0.0 or fire[j] > 0.0 or warn[j] > 0.0:
					continue
				var t0 := T_WAVE + d / WAVE_SPEED
				var lit := T_FIRE + d / WAVE_SPEED
				if now < t0:
					continue
				if now < lit:
					warn[j] = lit - now
				elif now < T_ASH:
					fire[j] = T_ASH - now
				else:
					ash[j] = fade * 2.0 if now < T_GONE - 0.5 else fade * (1.0 - (now - T_GONE + 0.5) / 0.8) - 0.01
	_mech.set("warn", warn)
	_mech.set("fire", fire)
	_mech.set("ash", ash)


func _drive_camera(now: float) -> void:
	if _camera == null:
		return
	var home := _player.global_position
	var shot := _arena.center + SHOT
	var at := home
	if now < T_BACK:
		at = home.lerp(shot, Kit.smooth((now - T_UP) / 1.5))
	else:
		at = shot.lerp(home, Kit.smooth((now - T_BACK) / (END - T_BACK - 0.1)))
	_camera.global_position = at.round()
	# Tranco das asas, do fogo e da coluna: 4 px que somem em três degraus.
	var hit := -1.0
	for cue: float in [T_WINGS, T_FIRE, T_RISE]:
		if now >= cue:
			hit = cue
	var k := floorf(clampf(1.0 - (now - hit) / 0.3, 0.0, 1.0) * 3.0) / 3.0 if hit >= 0.0 else 0.0
	_camera.offset = Vector2(4.0 if int(now * 30.0) % 2 == 0 else -4.0, 2.0) * k


# ---------------------------------------------------------------- o Moltres da cena

func _make_actor() -> void:
	_fx = Node2D.new()
	_fx.name = "IntroFx"
	_fx.z_as_relative = false
	_fx.z_index = -1 # por cima do piso, embaixo de quem anda
	_fx.process_mode = Node.PROCESS_MODE_ALWAYS
	_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx.draw.connect(_draw_fx)
	_arena.add_child(_fx)
	_actor = Node2D.new()
	_actor.name = "IntroMoltres"
	_actor.z_as_relative = false
	_actor.z_index = 3
	_actor.process_mode = Node.PROCESS_MODE_ALWAYS
	_arena.add_child(_actor)
	_sprite = PmdSprite.new()
	_sprite.name = "Sprite"
	_actor.add_child(_sprite)
	var book: Dictionary = (_battle.get("_books") as Dictionary).get(DEX, {})
	_sprite.use_line(DEX, book)
	_sprite.art_mul = gym.team[0].scale
	_sprite.loop("Walk", 1.0)
	_actor.visible = false
	# A sombra é o sprite dele, com as asas e as penas dele, escuro e chapado no chão; bate asas nos passos da folha.
	_shade_at = Node2D.new()
	_shade_at.name = "IntroShade"
	_shade_at.z_as_relative = false
	_shade_at.z_index = -1
	_shade_at.process_mode = Node.PROCESS_MODE_ALWAYS
	_arena.add_child(_shade_at)
	_shade = PmdSprite.new()
	_shade.name = "Sprite"
	_shade_at.add_child(_shade)
	_shade.use_line(DEX, book)
	_shade.art_mul = gym.team[0].scale
	_shade.loop("Walk", 1.6)
	_shade_at.visible = false


func _drive_actor(now: float) -> void:
	var perch := _arena.center + Vector2(gym.enter * GymBattle.TILE)
	_feet = perch
	_lift = DROP
	if now >= T_LAND:
		_lift = HOVER + floorf((DROP - HOVER) * (1.0 - Kit.ease_out((now - T_LAND) / (T_WINGS - T_LAND))) / 2.0) * 2.0
	if now >= T_WINGS:
		_lift = HOVER + (2.0 if int(now * 3.0) % 2 == 0 else 0.0)
	# A sombra: atravessa o terraço de norte a sul na passagem; na descida fica embaixo dele.
	if now < T_LAND:
		_shadow = Vector2(_arena.center.x + STRIP_X, roundf((_arena.center.y + PASS_FROM + (now - T_PASS) * PASS_SPEED) / 2.0) * 2.0)
	else:
		_shadow = perch
	_actor.visible = now >= T_LAND
	# Na passagem ela voa baixo: escura. Na descida fica embaixo dele e escurece em três degraus conforme ele chega.
	var seen := now >= T_PASS and now < T_WINGS + 0.25 and _shadow.y < _arena.center.y + 900.0
	_shade_at.visible = seen
	if seen:
		var high := clampf((_lift - HOVER) / (DROP - HOVER), 0.0, 1.0) if now >= T_LAND else 0.0
		_shade_at.modulate = Color(0.07, 0.035, 0.045, 0.36 if high > 0.66 else (0.56 if high > 0.2 else 0.8))
		_shade_at.global_position = (_shadow + Vector2(0, SHADE_DOWN)).round()
	_actor.global_position = (_feet - Vector2(0, _lift)).round()


func _on_boss_in(_index: int, _body: Node2D) -> void:
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null


# ---------------------------------------------------------------- no chão do mundo

## Os encaixes que acendem e as duas penas.
func _draw_fx() -> void:
	if not _on:
		return
	var o := _fx.global_position
	var cell := Vector2.ONE * PyreArenaArt.SOCK
	if _t < T_DARK:
		for k in 8:
			if _t < T_SEALS + SEAL_GAP * float(k):
				continue
			var red := _t >= T_TURN and int((_t - T_TURN) * 12.0) % 2 == 0
			if _t >= T_TURN and not red and _t > T_TURN + 0.2:
				continue
			_fx.draw_texture_rect_region(SOCKET, Rect2(_seal_at[k] - o - cell, cell * 2.0), Rect2((8.0 if _t >= T_TURN else 7.0) * cell.x, 0, cell.x, cell.y))
	_plume(PLUME_SAFE - o + _arena.center, 0, false)
	_plume(PLUME_LOST - o + _arena.center, 1, true)


## Pena que cai dele quando abre as asas. A da pedra queima com a onda; a da cinza fica.
func _plume(at: Vector2, k: int, burns: bool) -> void:
	var start := T_WINGS + 0.05 + 0.12 * float(k)
	var land := start + 0.75
	if _t < start or _t >= T_GONE + 0.55:
		return
	if _t >= T_GONE + 0.25 and int(_t * 14.0) % 2 == 0:
		return
	var frame := 4
	var p := at
	if _t < land:
		var u := (_t - start) / (land - start)
		frame = int(_t * 7.0 + float(k)) % 4
		p += Vector2(roundf(sin(u * 8.0 + float(k) * 2.0) * 9.0 * (1.0 - u)) * 2.0, -floorf((1.0 - u) * 70.0) * 2.0)
	elif burns and _t >= T_FIRE:
		if _t >= T_FIRE + 1.2:
			return
		frame = 5 + mini(2, int((_t - T_FIRE) / 0.4))
	_fx.draw_texture_rect_region(BITS, Rect2((p - Vector2.ONE * PyreArenaArt.BIT).round(), Vector2.ONE * PyreArenaArt.BIT * 2.0), Rect2(float(frame) * PyreArenaArt.BIT, 0, PyreArenaArt.BIT, PyreArenaArt.BIT))


# ---------------------------------------------------------------- sons

func _play(sound: String, db: float, pitch: float) -> void:
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = _bank.get_stream(sound)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# ---------------------------------------------------------------- fim

func _finish() -> void:
	_on = false
	visible = false
	_t = END
	_mech.call("floor_clear")
	_arena.rise_group(COLUMN, 0.0)
	_arena.warn_group(COLUMN, 0.0)
	_art.reset_columns()
	_art.hold = false
	if _camera != null:
		_camera.offset = Vector2.ZERO
		_camera.top_level = false
		_camera.position = Vector2.ZERO
		_camera.process_mode = _cam_mode
	if _shots != null and is_instance_valid(_shots):
		_shots.visible = _shots_seen
	_wind.stop()
	for p in _sfx:
		if p.playing and p.stream != _bank.get_stream("moltres_song"):
			p.stop()
	if _fx != null:
		_fx.queue_free()
		_fx = null
	if _shade_at != null and is_instance_valid(_shade_at):
		_shade_at.queue_free()
		_shade_at = null
		_shade = null
	# O Moltres da cena espera no lugar dele até o de verdade nascer.
	if _actor != null and is_instance_valid(_actor):
		_sprite.loop("Idle", 1.0)
		_actor.visible = true
		_actor.global_position = _arena.center + Vector2(gym.enter * GymBattle.TILE)
		_actor.z_index = 1
	finished.emit()


# ---------------------------------------------------------------- por cima da tela

func _draw() -> void:
	if gym == null or not _on:
		return
	var view := size
	var k := maxf(1.0, floorf(minf(view.x / STAGE.x, view.y / STAGE.y)))
	# Faixas de cinema, em degraus, com um filete de bronze.
	var open := 1.0 - floorf(Kit.ease_out(_t / 0.5) * 6.0) / 6.0 if _t < T_BACK + 0.6 else floorf(clampf((_t - T_BACK - 0.6) / 0.6, 0.0, 1.0) * 6.0) / 6.0
	var bar := BAR * k * (1.0 - open)
	draw_rect(Rect2(0, 0, view.x, bar), INK)
	draw_rect(Rect2(0, view.y - bar, view.x, bar), INK)
	draw_rect(Rect2(0, bar, view.x, 2.0 * k), C_GOLD_LO)
	draw_rect(Rect2(0, view.y - bar - 2.0 * k, view.x, 2.0 * k), C_GOLD_LO)
	var font: Font = UiStyle.bold
	if _t >= T_SEALS and _t < T_PASS:
		_draw_tally(Vector2(view.x * 0.5, view.y - bar * 0.5), k)
	if _t >= T_WINGS + 0.1 and _t < T_WAVE + 0.15:
		_draw_plate(font, view, bar, k)
	if _t > Kit.SKIP_AFTER and _t < T_BACK:
		Kit.text(self, Kit.SKIP_HINT, Vector2(view.x - 110.0 * k, bar * 0.5 + 5.0 * k), int(13 * k), Color(UiStyle.TEXT, 0.6))


## Rodapé: os oito encaixes em fila, acendendo com os do chão (a conta das insígnias, sem palavra).
func _draw_tally(mid: Vector2, k: float) -> void:
	var u := 2.0 * k
	var gap := 15.0 * u
	var x0 := roundf(mid.x - gap * 3.5)
	for i in 8:
		var c := Vector2(x0 + gap * float(i), roundf(mid.y))
		var lit := _t >= T_SEALS + SEAL_GAP * float(i)
		var col := C_STONE_LO
		if lit:
			col = C_GOLD if _t < T_TURN else (C_HOT if _t < T_DARK and int((_t - T_TURN) * 12.0) % 2 == 0 else C_STONE_LO)
		draw_rect(Rect2(c - Vector2(4, 4) * u, Vector2(8, 8) * u), INK)
		draw_rect(Rect2(c - Vector2(3, 3) * u, Vector2(6, 6) * u), C_STONE_LO if not lit else col.darkened(0.45))
		draw_rect(Rect2(c - Vector2(2, 2) * u, Vector2(4, 4) * u), col)
		if lit and _t < T_TURN:
			draw_rect(Rect2(c - Vector2(2, 2) * u, Vector2(2, 2) * u), Color("fff0b4"))


## Placa do nome: laje da pedra clara da via com filete de bronze e os oito encaixes na beira de cima; sobe em três degraus.
func _draw_plate(font: Font, view: Vector2, bar: float, k: float) -> void:
	var since := _t - (T_WINGS + 0.1)
	var rise := (3.0 - minf(3.0, floorf(since * 30.0))) * 10.0 * k
	var out := maxf(0.0, floorf((_t - (T_WAVE - 0.15)) * 30.0)) * 14.0 * k
	var w := 480.0 * k
	var h := 112.0 * k
	var at := Vector2(roundf((view.x - w) * 0.5), roundf(view.y - bar - h - 26.0 * k + rise + out))
	draw_rect(Rect2(at + Vector2(6, 6) * k, Vector2(w, h)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at, Vector2(w, h)), Color("241c1d"))
	draw_rect(Rect2(at, Vector2(w, h)), INK, false, 4.0 * k)
	draw_rect(Rect2(at + Vector2(4, 4) * k, Vector2(w - 8.0 * k, 10.0 * k)), C_STONE)
	draw_rect(Rect2(at + Vector2(4, 4) * k, Vector2(w - 8.0 * k, 2.0 * k)), C_STONE_HI)
	draw_rect(Rect2(at + Vector2(4, 14) * k, Vector2(w - 8.0 * k, 2.0 * k)), C_GOLD_LO)
	draw_rect(Rect2(at + Vector2(4, h / k - 8.0) * k, Vector2(w - 8.0 * k, 2.0 * k)), C_GOLD_LO)
	# Os oito encaixes na beira: acendem em brasa um a um.
	var lit := int(minf(8.0, floorf(since * 14.0)))
	for i in 8:
		var c := at + Vector2(w * 0.5 + (float(i) - 3.5) * 52.0 * k, 9.0 * k)
		draw_rect(Rect2(c - Vector2(4, 4) * k, Vector2(8, 8) * k), INK)
		draw_rect(Rect2(c - Vector2(2, 2) * k, Vector2(4, 4) * k), C_HOT if i < lit else C_STONE_LO)
	var name := gym.leader.to_upper()
	var fs := int(60 * k)
	_center(font, Vector2(view.x * 0.5 + 4.0 * k, at.y + 80.0 * k), name, fs, INK)
	_center(font, Vector2(view.x * 0.5, at.y + 76.0 * k), name, fs, C_STONE_HI)
	_center(font, Vector2(view.x * 0.5, at.y + 98.0 * k), gym.title.to_upper(), int(16 * k), C_GOLD)


func _center(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(roundf(at.x - w * 0.5), roundf(at.y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
