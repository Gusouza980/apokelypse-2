extends GymIntro

## Entrada do Articuno como chefe final das Ilhas Espuma, "A maré parada" (roteiro em
## docs/plans/2026-12-22-kanto-mapas-secretos.md, "Arena e entrada (S3f)"). Entra no lugar do cartão dos líderes só nos
## finais `legend` cuja mecânica é `frost` (GymBattle._start_intro carrega scripts/intro_<mecânica>.gd); mesma API do
## cartão: `play`, `skip`, `playing` e o sinal `finished`. Nada da cena da fenda (articuno_intro.gd, articuno_grotto.gd) é
## usado: lá ele dorme dentro de uma cachoeira congelada; aqui ele chega de fora, e é a água do mapa que para.
## A árvore está parada (GymBattle), então nada fere: a mecânica não tica. A cena é função de `_t`; pular cai no fim.
## Batidas: a maré dos canais abertos corre pelo Sorvedouro e a câmera sobe contra ela; a água para no lugar; a sombra das
## asas entra pelo norte e o que ela cobre vira gelo (canal represado no mapa = leito seco, sem gelo), com a conta no
## rodapé; ele pousa e abre as asas, com a placa do nome; a regra uma vez: a muralha sobe, a rajada para nela e a quebra;
## a câmera volta ao jogador com o abrigo de cada poça aberta marcado.
## Pixel art: câmera no zoom da partida, em px inteiros; nenhum clarão; o sprite dele nunca muda de tamanho.
## Os tiros do jogador que já estavam no ar ficam escondidos durante a cena (parados, eles sujavam o quadro).
## No fim devolve câmera, gelo, canais, muralhas e tiros como estavam. O Articuno da cena fica no lugar até o de verdade nascer
## (GymBattle.member_spawned, 0,6 s depois) e então sai.

const AUDIO := "res://assets/audio/articuno/%s.wav"
const END := 10.4
const T_UP := 0.4 ## a câmera sobe contra a corrente
const T_STILL := 2.1 ## a água para
const T_SHADOW := 2.7 ## a sombra entra pelo norte
const SHADOW_S := 1.6 ## s da sombra, do alto ao pouso
const FREEZE_S := 0.5 ## s de cada zona virando gelo
const T_TALLY := 3.8
const T_LAND := 4.3 ## ele desce do alto
const T_WINGS := 5.3
const T_WALL := 6.9 ## a junta avisa
const T_RISE := 7.4
const T_GALE := 7.75
const T_BLAST := 8.5
const T_BREAK := 8.75
const T_BACK := 8.9
const BAR := 48.0
const NORTH_SHOT := Vector2(0, -590) ## enquadramento do canal do norte, a partir do centro
const MID_SHOT := Vector2(0, 76)
const SHADOW_FROM := -720.0
const DROP := 430.0 ## px de onde ele desce
const HOVER := 22.0
const WALL := 1 ## a muralha B, à direita dele e do jogador
const GALE_W := 120.0
const DEX := 144
const INK := Color("0e0d14")
const C_ICE := Color("a7d0d9")
const C_RIME := Color("e8f9fa")
const C_SEA := Color("1f515d")
const C_DEEP := Color("0a2230")
const C_STONE := Color("968c88")
const C_ROCK := Color("494450")
const C_SHADE := Color(0.03, 0.05, 0.10, 0.55)
const ZONE_NAMES: Array[String] = ["NORTE", "LESTE", "OESTE"]
## Meia asa da sombra, da raiz à ponta: (alto, baixo) em px de arte a cada 4 px, voando para o sul.
const WING: Array[Vector2i] = [Vector2i(-9, 8), Vector2i(-11, 9), Vector2i(-13, 9), Vector2i(-15, 8), Vector2i(-17, 6), Vector2i(-18, 4),
	Vector2i(-19, 1), Vector2i(-19, -3), Vector2i(-18, -6), Vector2i(-16, -9), Vector2i(-13, -11)]
## (instante, som, dB, tom)
const SOUNDS: Array[Array] = [
	[0.05, "drip", -8.0, 1.0], [1.1, "drip", -10.0, 1.2], [T_STILL, "ice_sing", -6.0, 1.0], [T_SHADOW, "flyover", -5.0, 0.9],
	[T_LAND + 0.5, "snow_fall", -8.0, 1.0], [T_WINGS, "wing_burst", -3.0, 1.0], [T_WINGS + 0.1, "articuno_cry", 0.0, 1.0],
	[T_WALL, "ice_creak", -6.0, 1.0], [T_RISE, "crystal_rise", -4.0, 1.0], [T_GALE, "exhale", -5.0, 1.0],
	[T_BLAST, "freeze", -4.0, 1.0], [T_BLAST + 0.05, "pillar_crack", -4.0, 1.0], [T_BREAK, "pillar_break", -3.0, 1.0],
	[T_BACK + 0.2, "eye_glint", -8.0, 0.8],
]

var _battle: GymBattle
var _arena: GymArena
var _mech: Node
var _art: FrostArenaArt
var _player: Node2D
var _camera: Camera2D
var _cam_mode := Node.PROCESS_MODE_INHERIT
var _actor: Node2D
var _sprite: PmdSprite
var _fx: Node2D
var _bank := Kit.Bank.new(AUDIO)
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _water: AudioStreamPlayer
var _ice: PackedFloat32Array
var _open := PackedByteArray([0, 0, 0])
var _zone_at := PackedVector2Array()
var _feet := Vector2.ZERO
var _lift := 0.0
var _shadow := Vector2.ZERO
var _wall_letter := ""
var _gale_from := Vector2.ZERO
var _gale_dir := Vector2.RIGHT
var _gale_len := 0.0
var _reach := 80.0
var _shots: CanvasItem ## os tiros do jogador que já estavam no ar: escondidos durante a cena
var _shots_seen := true


func play(g: Gyms.Gym) -> void:
	gym = g
	_battle = get_tree().get_first_node_in_group("gym_fight") as GymBattle
	_arena = _battle.arena
	_mech = _arena.mechanic
	_art = _mech.get("art") as FrostArenaArt
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_open = (_mech.get("zone_on") as PackedByteArray).duplicate()
	for z: Array in g.arena_cfg["ice_zones"]:
		_zone_at.append(_arena.center + Vector2(float(z[0]), float(z[1])) * 32.0)
	for m in g.team[0].kit:
		if m.id == "absolute-zero":
			_reach = m.width
	_ice = _mech.call("ice_copy")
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
	# A regra: a rajada sai dele e para na muralha B, ao lado do jogador.
	_wall_letter = (_mech.get("walls") as Array)[WALL]
	var box: Rect2 = (_mech.get("wall_box") as Array)[WALL]
	_gale_from = _arena.center + Vector2(g.enter * GymBattle.TILE)
	_gale_dir = (box.get_center() - Vector2(0, 40) - _gale_from).normalized()
	_gale_len = (box.position.x - _gale_from.x) / _gale_dir.x
	for i in 8:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_water = Kit.sfx_player(self, "Water")
	_water.stream = _bank.looped("under_current")
	_water.volume_db = -9.0
	_make_actor()
	_battle.member_spawned.connect(_on_boss_in)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t = 0.0
	_len = END
	_on = true
	visible = true
	_fit()
	if _open.count(1) > 0:
		_water.play()
	_apply(-1.0, 0.0)
	queue_redraw()


func skip() -> void:
	if _on:
		_t = maxf(_t, END)


func _process(delta: float) -> void:
	if _actor != null and is_instance_valid(_actor):
		_sprite.advance(delta)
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

## Instante em que a sombra passa pela zona do canal `k` e a água dela vira gelo.
func _freeze_t(k: int) -> float:
	return T_SHADOW + (0.4 if k == 0 else 0.75)


func _apply(prev: float, now: float) -> void:
	for cue in SOUNDS:
		if prev < float(cue[0]) and now >= float(cue[0]):
			_play(str(cue[1]), float(cue[2]), float(cue[3]))
	if prev < T_STILL and now >= T_STILL:
		_water.stop()
	# Os canais: água rasa correndo, parada, e gelo em quatro degraus quando a sombra passa.
	var tide := Vector3.ZERO
	for k in 3:
		if _open[k] == 0:
			continue
		var at := _freeze_t(k)
		tide[k] = 1.0 if now < at else 1.0 - minf(1.0, ceilf((now - at) / FREEZE_S * 4.0) / 4.0)
		if prev < at and now >= at:
			_play("frost_grow", -6.0, 1.0 + 0.12 * float(k))
	_art.show_tide(tide, 1.0 if now < T_STILL else 0.0)
	# A regra, com o desenho de golpes da própria mecânica.
	_arena.warn_group(_wall_letter, clampf((now - T_WALL) / (T_RISE - T_WALL), 0.0, 1.0) if now >= T_WALL and now < T_RISE else 0.0)
	var rise := floorf(clampf((now - T_RISE) / 0.25, 0.0, 1.0) * 4.0) / 4.0 if now < T_BREAK else 0.0
	_arena.rise_group(_wall_letter, rise)
	_art.wall_show[WALL] = FrostArenaArt.NONE if now < T_RISE else (FrostArenaArt.WHOLE if now < T_BLAST else (FrostArenaArt.CRACKED if now < T_BREAK else FrostArenaArt.BROKEN))
	_mech.call("show_gale", _gale_from, _gale_dir, _gale_len, GALE_W, T_BLAST - now if now >= T_GALE and now < T_BLAST else 0.0)
	if prev < T_BLAST and now >= T_BLAST:
		_mech.call("show_gale", _gale_from, _gale_dir, _gale_len, GALE_W, 0.01)
		_mech.call("show_freeze", 60.0)
		_mech.call("show_gale", _gale_from, _gale_dir, _gale_len, GALE_W, 0.0)
	_mech.call("show_zero", END - now if now >= T_BACK + 0.2 else 0.0, _reach)
	if prev < T_LAND and now >= T_LAND:
		_sprite.loop("Walk", 1.4)
	if prev < T_WINGS and now >= T_WINGS:
		_sprite.loop("Idle", 1.0)
	_drive_actor(now)
	_drive_camera(now)
	_fx.queue_redraw()


func _drive_camera(now: float) -> void:
	if _camera == null:
		return
	var home := _player.global_position
	var north := _arena.center + NORTH_SHOT
	var mid := _arena.center + MID_SHOT
	var at := home
	if now < T_SHADOW + 0.25:
		at = home.lerp(north, Kit.smooth((now - T_UP) / 1.5))
	elif now < T_BACK:
		at = north.lerp(mid, Kit.smooth((now - T_SHADOW - 0.25) / 1.35))
	else:
		at = mid.lerp(home, Kit.smooth((now - T_BACK) / (END - T_BACK - 0.1)))
	_camera.global_position = at.round()
	# Tranco das asas e da rajada na muralha: 4 px que somem em três degraus.
	var hit := T_BLAST if now >= T_BLAST else T_WINGS
	var k := floorf(clampf(1.0 - (now - hit) / 0.3, 0.0, 1.0) * 3.0) / 3.0 if now >= T_WINGS else 0.0
	_camera.offset = Vector2(4.0 if int(now * 30.0) % 2 == 0 else -4.0, 2.0) * k


# ---------------------------------------------------------------- o Articuno da cena

func _make_actor() -> void:
	_fx = Node2D.new()
	_fx.name = "IntroFx"
	_fx.z_as_relative = false
	_fx.z_index = -1 # por cima do piso, embaixo de quem anda
	_fx.process_mode = Node.PROCESS_MODE_ALWAYS
	_fx.draw.connect(_draw_fx)
	_arena.add_child(_fx)
	_actor = Node2D.new()
	_actor.name = "IntroArticuno"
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


func _drive_actor(now: float) -> void:
	var perch := _arena.center + Vector2(gym.enter * GymBattle.TILE)
	_feet = perch
	# A sombra: do alto da arena até o pouso, em passos de 2 px.
	var su := clampf((now - T_SHADOW) / SHADOW_S, 0.0, 1.0)
	_shadow = Vector2(perch.x + roundf(sin(su * PI) * 18.0) * 2.0, roundf(lerpf(_arena.center.y + SHADOW_FROM, perch.y, su) / 2.0) * 2.0)
	_lift = DROP
	if now >= T_LAND:
		_lift = HOVER + floorf((DROP - HOVER) * (1.0 - Kit.ease_out((now - T_LAND) / (T_WINGS - T_LAND))) / 2.0) * 2.0
	if now >= T_WINGS:
		_lift = HOVER + (2.0 if int(now * 3.0) % 2 == 0 else 0.0)
	_actor.visible = now >= T_LAND
	_actor.global_position = (_feet - Vector2(0, _lift)).round()


func _on_boss_in(_index: int, _body: Node2D) -> void:
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null


# ---------------------------------------------------------------- no chão do mundo

## A sombra das asas (silhueta em colunas de 2 px de arte), a geada que ela deixa e o anel de geada do pouso.
func _draw_fx() -> void:
	if not _on:
		return
	var o := _fx.global_position
	if _t >= T_SHADOW and _t < T_WINGS + 0.2:
		# Quanto mais alto ele está, mais larga e rala a sombra: três tamanhos, sem escalar nada.
		var high := clampf((_lift - HOVER) / (DROP - HOVER), 0.0, 1.0)
		var grow := 2 if high > 0.66 else (1 if high > 0.2 else 0)
		_wings(_shadow - o, grow, int(_t * 6.0) % 2 == 0)
	if _t >= T_WINGS and _t < T_WINGS + 0.7:
		# Anel de geada do pouso: lascas de 4 px numa roda que abre em seis passos e rareia.
		var step := int((_t - T_WINGS) / 0.7 * 6.0)
		var r := 36.0 + 26.0 * float(step)
		var n := 28
		for k in n:
			if step >= 3 and (k + step) % (step - 1) != 0:
				continue
			var q := (Vector2.from_angle(TAU * (float(k) + 0.5 * float(step % 2)) / float(n)) * Vector2(r, r * 0.62) / 2.0).round() * 2.0
			_fx.draw_rect(Rect2(_feet - o + q - Vector2(2, 2), Vector2(6, 4) if k % 3 == 0 else Vector2(4, 4)), C_RIME if k % 2 == 0 else C_ICE)


## Silhueta da ave vista de baixo, voando para o sul: corpo, duas asas em colunas e a cauda em fitas.
func _wings(c: Vector2, grow: int, flap: bool) -> void:
	var px := 2.0
	var span := 4.0 + float(grow)
	for side: float in [-1.0, 1.0]:
		for i in WING.size():
			var top := float(WING[i].x) + (2.0 if flap and i > 5 else 0.0)
			var bottom := float(WING[i].y) + (2.0 if flap and i > 5 else 0.0)
			var x := (3.0 + float(i) * span) * side
			var w := span * side
			_fx.draw_rect(Rect2(c + Vector2(minf(x, x + w), top) * px, Vector2(span, bottom - top) * px), C_SHADE)
	_fx.draw_rect(Rect2(c + Vector2(-3, -12) * px, Vector2(6, 26) * px), C_SHADE)
	_fx.draw_rect(Rect2(c + Vector2(-2, 14) * px, Vector2(4, 5) * px), C_SHADE) # cabeça e bico, à frente
	for k in 3: # cauda em fitas, para trás
		var x := float(k - 1) * 3.0
		_fx.draw_rect(Rect2(c + Vector2(x - 1.0, -12.0 - 14.0 - float(k % 2) * 6.0 - (2.0 if flap else 0.0)) * px, Vector2(2, 14.0 + float(k % 2) * 6.0 + (2.0 if flap else 0.0)) * px), C_SHADE)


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
	_mech.call("show_gale", _gale_from, _gale_dir, _gale_len, GALE_W, 0.0)
	_mech.call("show_zero", 0.0, _reach)
	_mech.call("ice_paste", _ice)
	_arena.warn_group(_wall_letter, 0.0)
	_arena.rise_group(_wall_letter, 0.0)
	_art.reset_walls()
	_art.show_tide(Vector3.ZERO, 1.0)
	if _camera != null:
		_camera.offset = Vector2.ZERO
		_camera.top_level = false
		_camera.position = Vector2.ZERO
		_camera.process_mode = _cam_mode
	if _shots != null and is_instance_valid(_shots):
		_shots.visible = _shots_seen
	_water.stop()
	for p in _sfx:
		if p.playing and p.stream != _bank.get_stream("articuno_cry"):
			p.stop()
	if _fx != null:
		_fx.queue_free()
		_fx = null
	# O Articuno da cena espera no lugar dele até o de verdade nascer.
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
	# Faixas de cinema, em degraus, com um fio de gelo.
	var open := 1.0 - floorf(Kit.ease_out(_t / 0.5) * 6.0) / 6.0 if _t < T_BACK + 0.6 else floorf(clampf((_t - T_BACK - 0.6) / 0.6, 0.0, 1.0) * 6.0) / 6.0
	var bar := BAR * k * (1.0 - open)
	draw_rect(Rect2(0, 0, view.x, bar), INK)
	draw_rect(Rect2(0, view.y - bar, view.x, bar), INK)
	draw_rect(Rect2(0, bar, view.x, 2.0 * k), C_SEA)
	draw_rect(Rect2(0, view.y - bar - 2.0 * k, view.x, 2.0 * k), C_SEA)
	_draw_flakes(view, bar, k)
	var font: Font = UiStyle.bold
	var mid := Vector2(view.x * 0.5, view.y - bar * 0.5)
	if _t >= T_STILL and _t < T_WINGS:
		_draw_tally(font, mid, k)
	elif _t >= T_WALL and _t < T_BACK:
		_center(font, mid + Vector2(0, 6.0 * k), "A MURALHA SEGURA A RAJADA" if _t < T_BLAST else "A MURALHA SEGURA A RAJADA · E QUEBRA", int(16 * k), C_RIME if _t >= T_BLAST and _t < T_BLAST + 0.15 else C_ICE)
	elif _t >= T_BACK and _t < END - 0.3:
		_center(font, mid + Vector2(0, 6.0 * k), "ZERO ABSOLUTO · SÓ A ÁGUA ABERTA ABRIGA", int(16 * k), C_ICE)
	if _t >= T_WINGS + 0.1 and _t < T_WALL + 0.15:
		_draw_plate(font, view, bar, k)
	if _t > Kit.SKIP_AFTER and _t < T_BACK:
		Kit.text(self, Kit.SKIP_HINT, Vector2(view.x - 110.0 * k, bar * 0.5 + 5.0 * k), int(13 * k), Color(UiStyle.TEXT, 0.6))


## Neve que começa quando a água para: flocos de 2 e 4 px que descem em passos.
func _draw_flakes(view: Vector2, bar: float, k: float) -> void:
	if _t < T_STILL:
		return
	var n := mini(70, int((_t - T_STILL) * 22.0))
	var beat := floorf(_t * 12.0)
	for i in n:
		var x := fposmod(PmdHash.unit(i, 5, 921) * view.x - beat * (2.0 + float(i % 3)) * k, view.x)
		var y := fposmod(PmdHash.unit(i, 9, 922) * view.y + beat * (3.0 + float(i % 4)) * k, view.y)
		if y < bar or y > view.y - bar:
			continue
		var s := (2.0 if i % 3 != 0 else 4.0) * k
		draw_rect(Rect2(roundf(x / (2.0 * k)) * 2.0 * k, roundf(y / (2.0 * k)) * 2.0 * k, s, s), C_RIME if i % 4 != 0 else C_ICE)


## Rodapé: os três canais do mapa, na ordem em que a sombra passa. Aberto vira floco (gelo); represado fica pedra.
func _draw_tally(font: Font, mid: Vector2, k: float) -> void:
	var dams := 3 - _open.count(1)
	var done := _t >= T_TALLY
	var text := "CANAIS"
	var tail := ""
	if done:
		if dams == 3:
			tail = "3 REPRESADOS · SEM GELO NO CHÃO"
		elif dams == 0:
			tail = "NENHUM REPRESADO · 3 ZONAS DE GELO QUE ESCORREGA"
		else:
			tail = "%d REPRESADO%s · %d ZONA%s DE GELO QUE ESCORREGA" % [dams, "S" if dams > 1 else "", 3 - dams, "S" if dams < 2 else ""]
	var fs := int(16 * k)
	var w0 := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w1 := font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cell := 26.0 * k
	var x := roundf(mid.x - (w0 + cell * 3.0 + w1 + 28.0 * k) * 0.5)
	var y := roundf(mid.y + 6.0 * k)
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.MUTED)
	x += w0 + 14.0 * k
	for i in 3:
		var box := Rect2(x + float(i) * cell, y - 14.0 * k, 16.0 * k, 16.0 * k)
		draw_rect(box.grow(2.0 * k), INK)
		draw_rect(box.grow(2.0 * k), UiStyle.MUTED.darkened(0.5), false, 2.0 * k)
		var u := 2.0 * k
		if _open[i] == 0:
			# Pedra no canal: bloco claro com sombra.
			draw_rect(box, C_ROCK)
			draw_rect(Rect2(box.position + Vector2(2, 3) * u, Vector2(4, 4) * u), C_STONE)
			draw_rect(Rect2(box.position + Vector2(2, 6) * u, Vector2(4, 1) * u), INK)
		elif _t < _freeze_t(i):
			# Água: fundo escuro com duas cristas, paradas depois de T_STILL.
			draw_rect(box, C_DEEP)
			var shift := float(int(_t * 8.0) % 2) if _t < T_STILL else 0.0
			draw_rect(Rect2(box.position + Vector2(1.0 + shift, 2) * u, Vector2(3, 1) * u), C_SEA.lightened(0.4))
			draw_rect(Rect2(box.position + Vector2(4.0 - shift, 5) * u, Vector2(3, 1) * u), C_SEA.lightened(0.4))
		else:
			# Gelo: floco de seis pontas em blocos.
			draw_rect(box, C_SEA)
			draw_rect(Rect2(box.position + Vector2(3.5, 1) * u, Vector2(1, 6) * u), C_RIME)
			draw_rect(Rect2(box.position + Vector2(1, 3.5) * u, Vector2(6, 1) * u), C_RIME)
			for d: Vector2 in [Vector2(2, 2), Vector2(5, 2), Vector2(2, 5), Vector2(5, 5)]:
				draw_rect(Rect2(box.position + d * u, Vector2(1, 1) * u), C_ICE)
	x += cell * 3.0 + 10.0 * k
	if done:
		draw_string(font, Vector2(x, y), tail, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_RIME if _t < T_TALLY + 0.12 else C_ICE)


## Placa do nome: laje de basalto que sobe em três degraus, com a beira de cima tomada de gelo e pingentes que crescem.
func _draw_plate(font: Font, view: Vector2, bar: float, k: float) -> void:
	var since := _t - (T_WINGS + 0.1)
	var rise := (3.0 - minf(3.0, floorf(since * 30.0))) * 10.0 * k
	var out := maxf(0.0, floorf((_t - (T_WALL - 0.15)) * 30.0)) * 14.0 * k
	var w := 480.0 * k
	var h := 112.0 * k
	var at := Vector2(roundf((view.x - w) * 0.5), roundf(view.y - bar - h - 26.0 * k + rise + out))
	draw_rect(Rect2(at + Vector2(6, 6) * k, Vector2(w, h)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at, Vector2(w, h)), Color("17151e"))
	draw_rect(Rect2(at, Vector2(w, h)), INK, false, 4.0 * k)
	draw_rect(Rect2(at + Vector2(4, 4) * k, Vector2(w - 8.0 * k, 8.0 * k)), C_ICE)
	draw_rect(Rect2(at + Vector2(4, 4) * k, Vector2(w - 8.0 * k, 2.0 * k)), C_RIME)
	# Pingentes sob a beira: crescem em quatro passos.
	var grown := minf(4.0, floorf(since * 10.0)) / 4.0
	var n := int((w - 16.0 * k) / (8.0 * k))
	for i in n:
		var len := floorf(PmdHash.unit(i, 3, 931) * 5.0) * 2.0 * grown
		if PmdHash.unit(i, 4, 932) < 0.45 or len <= 0.0:
			continue
		draw_rect(Rect2(at.x + 8.0 * k + float(i) * 8.0 * k, at.y + 12.0 * k, 4.0 * k, len * 2.0 * k), C_ICE)
		draw_rect(Rect2(at.x + 8.0 * k + float(i) * 8.0 * k, at.y + 12.0 * k, 2.0 * k, len * 2.0 * k - 2.0 * k), C_RIME)
	var name := gym.leader.to_upper()
	var fs := int(60 * k)
	_center(font, Vector2(view.x * 0.5 + 4.0 * k, at.y + 76.0 * k), name, fs, C_DEEP)
	_center(font, Vector2(view.x * 0.5, at.y + 72.0 * k), name, fs, C_RIME)
	_center(font, Vector2(view.x * 0.5, at.y + 96.0 * k), gym.title.to_upper(), int(16 * k), C_ICE)


func _center(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(roundf(at.x - w * 0.5), roundf(at.y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
