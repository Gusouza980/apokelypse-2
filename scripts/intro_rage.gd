extends GymIntro

## A entrada do Gyarados vermelho (J10). Entra no lugar do cartão dos líderes (GymBattle._start_intro carrega
## scripts/intro_<mecânica>.gd); mesma API: `play`, `skip`, `playing` e o sinal `finished`. Um plano só, olhando a poça funda ao norte:
## a chuva para no ar e o lago recua; um Magikarp fica no seco, se debatendo; na poça atrás dele um vulto vermelho cresce, cresce
## demais; o Magikarp some num salto só e o Gyarados está de pé no lugar, a chuva volta de uma vez com o rugido, o nome sobe e a câmera
## volta ao jogador. Pular cai no fim. A árvore está parada: nada fere. A cena é função de `_t`; nada pisca a tela.

const MAGIKARP := 129
const GYARADOS := 130
const AUDIO := "res://assets/audio/%s.wav"
const END := 7.6
const BAR := 20.0
const HUSH := 0.9 ## a chuva para
const FLOP: Array[float] = [1.5, 2.15, 2.8] ## os pulos do Magikarp
const OMEN := 1.7 ## o vulto começa a crescer
const RISE := 3.7 ## ele sai
const ROAR := 4.5
const PLATE_AT := 4.7
const PLATE_S := 1.7
const BACK := 6.5
const INK := Color("0a0d12")
const PAPER := Color("f0ece0")
const RED := Color("cf3a35")
const PINK := Color("ffb49a")

var beats := PackedStringArray() ## o que já aconteceu (checks)

var _battle: GymBattle
var _arena: GymArena
var _art: RageArenaArt
var _player: Node2D
var _camera: Camera2D
var _cam_mode := Node.PROCESS_MODE_INHERIT
var _perch := Vector2.ZERO
var _fish_at := Vector2.ZERO
var _actor: Node2D
var _sprite: PmdSprite
var _fish: Node2D
var _fish_sprite: PmdSprite
var _fx: Node2D
var _shots: CanvasItem
var _shots_seen := true
var _hud: CanvasLayer
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _rain: AudioStreamPlayer


func play(g: Gyms.Gym) -> void:
	gym = g
	_battle = get_tree().get_first_node_in_group("gym_fight") as GymBattle
	_arena = _battle.arena
	_art = _arena.mechanic.get("art") as RageArenaArt
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_perch = _arena.center + Vector2(gym.enter * GymBattle.TILE)
	_fish_at = _perch + Vector2(-10, 150)
	_art.process_mode = Node.PROCESS_MODE_ALWAYS
	var run := get_tree().get_first_node_in_group("run")
	_shots = run.get_parent().get_node_or_null("ShotSystem") as CanvasItem if run != null and run.get_parent() != null else null
	if _shots != null:
		_shots_seen = _shots.visible
		_shots.visible = false
	_hud = _arena.mechanic.get_node_or_null("RageHud") as CanvasLayer
	if _hud != null:
		_hud.visible = false
	_camera = _player.get_node_or_null("Camera") as Camera2D
	if _camera != null:
		_cam_mode = _camera.process_mode
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_camera.top_level = true
	for i in 5:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_rain = Kit.sfx_player(self, "Rain")
	var rain := (load(AUDIO % "zapdos/rain") as AudioStreamWAV).duplicate() as AudioStreamWAV
	rain.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rain.loop_end = int(rain.get_length() * float(rain.mix_rate))
	_rain.stream = rain
	_rain.volume_db = -9.0
	_actor = _mon("IntroGyarados", GYARADOS, gym.team[0].scale, true)
	_sprite = _actor.get_child(0) as PmdSprite
	_actor.visible = false
	_actor.global_position = _perch
	_fish = _mon("IntroMagikarp", MAGIKARP, 1.5, false)
	_fish_sprite = _fish.get_child(0) as PmdSprite
	_fish.global_position = _fish_at
	_fx = Node2D.new()
	_fx.name = "IntroFx"
	_fx.z_as_relative = false
	_fx.z_index = 2
	_fx.process_mode = Node.PROCESS_MODE_ALWAYS
	_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx.draw.connect(_draw_fx)
	_arena.add_child(_fx)
	_art.param("omen_at", _perch + Vector2(0, -14))
	_battle.member_spawned.connect(_on_boss_in)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t = 0.0
	_len = END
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
	if _fish != null:
		_fish_sprite.advance(delta * 2.0)
	_fit()
	var prev := _t
	_t += delta
	if _t >= _len:
		_finish()
		return
	_apply(prev, _t)
	queue_redraw()


func _mon(node_name: String, dex: int, scale_: float, red: bool) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.z_as_relative = false
	n.z_index = 3
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var s := PmdSprite.new()
	s.name = "Sprite"
	n.add_child(s)
	s.shiny = red
	s.use_line(dex, SiteEvent.book(dex))
	s.art_mul = scale_
	s.facing = 0
	s.loop("Idle", 1.0)
	_arena.add_child(n)
	return n


func _cue(prev: float, now: float, at: float, beat := "") -> bool:
	if prev < at and now >= at:
		if beat != "":
			beats.append(beat)
		return true
	return false


func _steps(u: float, n: float) -> float:
	return floorf(clampf(u, 0.0, 1.0) * n) / n


func _apply(prev: float, now: float) -> void:
	# A chuva para no ar e volta com o rugido.
	var still := _steps((now - HUSH) / 0.5, 5.0) if now < ROAR else 0.0
	_art.rain.speed = 1.0 - still
	_rain.volume_db = -9.0 - 40.0 * still
	_art.param("calm", 1.0 if still > 0.9 else 0.0)
	if _cue(prev, now, HUSH, "hush"):
		_play("articuno/exhale", -6.0, 0.7)
	for i in 3:
		if _cue(prev, now, FLOP[i], "flop"):
			_play("articuno/drip", -4.0, 0.8 + 0.12 * float(i))
	# O peixe se debate, sozinho, de costas para o que vem.
	var hop := 0.0
	for at in FLOP:
		var u := (now - at) / 0.42
		if u > 0.0 and u < 1.0:
			hop = sin(u * PI) * 26.0
	if _fish != null:
		_fish.global_position = (_fish_at + Vector2(10.0 * floorf(now), -hop)).round()
		_fish_sprite.facing = [2, 6, 1, 7][int(now * 3.0) % 4]
		_fish.visible = now < RISE + 0.08
	# O vulto.
	if _cue(prev, now, OMEN, "shadow"):
		_play("articuno/heartbeat", -2.0, 0.7)
	if _cue(prev, now, OMEN + 1.0):
		_play("articuno/heartbeat", 0.0, 0.6)
	_art.param("omen", _steps((now - OMEN) / (RISE - OMEN - 0.15), 12.0) if now < RISE else 0.0)
	# Ele sai: sobe em degraus, com a água caindo em volta.
	if _cue(prev, now, RISE, "rise"):
		_actor.visible = true
		_sprite.loop("Idle", 1.0)
		_play("moltres/eruption", -2.0, 0.6)
	var up := _steps((now - RISE) / 0.45, 7.0)
	_actor.global_position = (_perch + Vector2(0, 90.0 * (1.0 - up) - 30.0 * sin(up * PI))).round()
	if _cue(prev, now, ROAR, "roar"):
		_play("elite/cry_dragon_1", 1.0, 0.55)
		_play("zapdos/thunder_far", -5.0, 0.8)
	if _cue(prev, now, PLATE_AT, "name"):
		_play("zapdos/strike", -9.0, 0.6)
	if _cue(prev, now, BACK, "back"):
		_play("articuno/under_current", -8.0, 0.8)
	# Câmera.
	if _camera != null:
		var home := _player.global_position
		var shot := _perch + Vector2(0, -20)
		var at := home.lerp(shot, Kit.smooth((now - 0.1) / 1.3)) if now < BACK else shot.lerp(home, Kit.smooth((now - BACK) / (_len - BACK - 0.15)))
		_camera.global_position = at.round()
		var hit := ROAR if now >= ROAR else (RISE if now >= RISE else -9.0)
		var k := _steps(1.0 - (now - hit) / (0.7 if now >= ROAR else 0.3), 4.0)
		_camera.offset = Vector2(6.0 if int(now * 30.0) % 2 == 0 else -6.0, 2.0) * k
	_fx.queue_redraw()


## Água da saída: gotas em arco e coroa de espuma; e as linhas do rugido, em arcos quebrados.
func _draw_fx() -> void:
	var o := _fx.global_position
	var u := (_t - RISE) / 1.0
	if u > 0.0 and u < 1.0:
		for i in 46:
			var a := TAU * float(i) / 46.0 + float((i * 7) % 5) * 0.09
			var v := 110.0 + float((i * 37) % 90)
			var p := _perch + Vector2(cos(a) * v * u * 1.7, sin(a) * v * u * 0.7 - (240.0 + float((i * 53) % 130)) * u * (1.0 - u) * 2.0 + 20.0)
			p = (p * 0.5).round() * 2.0 - o
			var s := 8.0 if i % 3 == 0 else 6.0
			_fx.draw_rect(Rect2(p - Vector2(s, s) * 0.5 - Vector2(2, 2), Vector2(s + 4.0, s + 4.0)), Color("1d4f63"))
			_fx.draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color("f1fbf6") if i % 2 else Color("a5d9d4"))
	var w := (_t - ROAR) / 1.1
	if w > 0.0 and w < 1.0:
		for ring in 3:
			var r := 90.0 + 260.0 * w + 46.0 * float(ring)
			for q in 14:
				var a := TAU * float(q) / 14.0 + 0.2 * float(ring)
				var mid := _perch + Vector2(0, -60) - o
				_fx.draw_arc(mid, r, a, a + 0.22, 4, Color(INK, 0.8 * (1.0 - w)), 8.0)
				_fx.draw_arc(mid, r, a, a + 0.22, 4, Color(PINK, 1.0 - w), 4.0)


func _on_boss_in(_index: int, body: Node2D) -> void:
	var s := body.get_node_or_null("Sprite") as PmdSprite
	if s != null:
		s.shiny = true
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null


func _play(sound: String, db: float, pitch: float) -> void:
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = load(AUDIO % sound)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func _finish() -> void:
	_on = false
	visible = false
	_t = _len
	beats.append("end")
	_art.process_mode = Node.PROCESS_MODE_INHERIT
	_art.rain.speed = 1.0
	_art.param("omen", 0.0)
	_art.param("calm", 0.0)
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
	_fx.queue_free()
	_fish.queue_free()
	_fish = null
	# O ator espera no lugar até o corpo de verdade nascer.
	if _actor != null and is_instance_valid(_actor):
		_actor.visible = true
		_actor.global_position = _perch
		_actor.z_index = 1
	finished.emit()


# ---------------------------------------------------------------- por cima da tela

func _draw() -> void:
	if gym == null or not _on:
		return
	var view := size
	var k := maxf(1.0, floorf(minf(view.x / STAGE.x, view.y / STAGE.y)))
	var open := 1.0 - _steps(Kit.ease_out(_t / 0.5), 6.0) if _t < BACK + 0.3 else _steps((_t - BACK - 0.3) / 0.6, 6.0)
	var bar := BAR * k * (1.0 - open)
	draw_rect(Rect2(0, 0, view.x, bar), INK)
	draw_rect(Rect2(0, view.y - bar, view.x, bar), INK)
	draw_rect(Rect2(0, bar, view.x, 2.0 * k), RED)
	draw_rect(Rect2(0, view.y - bar - 2.0 * k, view.x, 2.0 * k), RED)
	if _t >= PLATE_AT and _t < PLATE_AT + PLATE_S + 0.2:
		_draw_plate(view, bar, k)
	if _t > Kit.SKIP_AFTER and _t < BACK:
		Kit.text(self, Kit.SKIP_HINT, Vector2(view.x - 110.0 * k, bar * 0.5 + 5.0 * k), int(13 * k), Color(UiStyle.TEXT, 0.6))


## Placa do nome: casco de barco pintado, com a régua da maré de um lado e as escamas dele do outro; as três antenas embaixo dizem
## quantas foram desligadas (cada uma já lhe tirou vida).
func _draw_plate(view: Vector2, bar: float, k: float) -> void:
	var since := _t - PLATE_AT
	var w := 640.0 * k
	var h := 112.0 * k
	var shift := (3.0 - minf(3.0, floorf(since * 30.0))) * 10.0 * k + maxf(0.0, floorf((since - PLATE_S) * 30.0)) * 14.0 * k
	var at := Vector2(roundf((view.x - w) * 0.5), roundf(view.y - bar - h - 24.0 * k + shift))
	draw_rect(Rect2(at + Vector2(6, 6) * k, Vector2(w, h)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at, Vector2(w, h)), Color("332724"))
	for i in 5:
		draw_rect(Rect2(at + Vector2(0, 20 + i * 20) * k, Vector2(w, 2.0 * k)), Color("1a1415"))
	draw_rect(Rect2(at, Vector2(w, 10.0 * k)), Color("94222a"))
	draw_rect(Rect2(at + Vector2(0, 10) * k, Vector2(w, 2.0 * k)), PINK)
	draw_rect(Rect2(at, Vector2(w, h)), INK, false, 4.0 * k)
	for i in 8: # a régua
		draw_rect(Rect2(at + Vector2(14, 20 + i * 10) * k, Vector2((18 if i % 2 == 0 else 10), 4) * k), PAPER)
	for y in 4: # escamas
		for x in 3:
			var c := at + Vector2(w / k - 62.0 + float(x) * 18.0 + float(y % 2) * 9.0, 28.0 + float(y) * 18.0) * k
			draw_circle(c, 9.0 * k, Color("94222a") if (x + y) % 2 else RED)
			draw_rect(Rect2(c + Vector2(-6, -8) * k, Vector2(12, 2) * k), PINK)
	var font: Font = UiStyle.bold
	var mid := at.x + w * 0.5
	_center(font, Vector2(mid + 3.0 * k, at.y + 57.0 * k), gym.leader.to_upper(), int(33 * k), INK)
	_center(font, Vector2(mid, at.y + 54.0 * k), gym.leader.to_upper(), int(33 * k), PINK)
	_center(font, Vector2(mid, at.y + 78.0 * k), gym.title.to_upper(), int(14 * k), PAPER)
	var off := RageTide.antennas_off.size()
	_center(font, Vector2(mid, at.y + 99.0 * k), "Antenas desligadas: %d de 3%s" % [off, "  (vida dele -%d%%)" % roundi(100.0 * (1.0 - float(_arena.mechanic.call("hp_factor")))) if off > 0 else ""], int(13 * k), Color("dcb765"))


func _center(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(roundf(at.x - w * 0.5), roundf(at.y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
