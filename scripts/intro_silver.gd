extends GymIntro

## A entrada do Red (J15). Entra no lugar do cartão dos líderes (GymBattle._start_intro carrega scripts/intro_<mecânica>.gd); mesma
## API: `play`, `skip`, `playing` e o sinal `finished`. Um plano só, em silêncio: a câmera segue uma linha de pegadas na neve até o fim
## dela, onde ele está de costas, olhando o sol nascer, com o Pikachu ao pé. Os flocos param no ar. O Pikachu ouve primeiro; ele se
## vira, e diz seis pontos. O nome aparece sem frase nenhuma, e a câmera volta ao jogador. Pular cai no fim. A árvore está parada:
## nada fere. A cena é função de `_t`; nada pisca a tela.

const AUDIO := "res://assets/audio/%s.wav"
const END := 7.4
const BAR := 22.0
const WALK := 0.3 ## a câmera sai atrás das pegadas
const ARRIVE := 2.3
const EAR := 2.7 ## o Pikachu olha para trás
const TURN := 3.5 ## ele se vira
const DOTS := 3.9
const PLATE_AT := 4.8
const BACK := 6.2
const INK := Color("1a1428")
const PAPER := Color("fff1cc")
const REDS := Color("cc3038")

var beats := PackedStringArray() ## o que já aconteceu (checks)

var _arena: GymArena
var _watch: SilverWatch
var _wind: SilverWind
var _player: Node2D
var _camera: Camera2D
var _cam_mode := Node.PROCESS_MODE_INHERIT
var _steps_node: Node2D
var _shots: CanvasItem
var _shots_seen := true
var _hud: CanvasLayer
var _sfx: AudioStreamPlayer


func play(g: Gyms.Gym) -> void:
	gym = g
	var battle := get_tree().get_first_node_in_group("gym_fight") as GymBattle
	_arena = battle.arena
	_watch = _arena.get_node("SilverWatch") as SilverWatch
	_wind = _arena.get_node("SilverWind") as SilverWind
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_watch.process_mode = Node.PROCESS_MODE_ALWAYS
	_wind.process_mode = Node.PROCESS_MODE_ALWAYS
	_watch.look = 0
	_watch._mate.facing = 4
	var run := get_tree().get_first_node_in_group("run")
	_shots = run.get_parent().get_node_or_null("ShotSystem") as CanvasItem if run != null and run.get_parent() != null else null
	if _shots != null:
		_shots_seen = _shots.visible
		_shots.visible = false
	_hud = _arena.mechanic.get_node_or_null("SilverHud") as CanvasLayer
	if _hud != null:
		_hud.visible = false
	_camera = _player.get_node_or_null("Camera") as Camera2D
	if _camera != null:
		_cam_mode = _camera.process_mode
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_camera.top_level = true
	_sfx = Kit.sfx_player(self, "Sfx")
	_steps_node = Node2D.new()
	_steps_node.name = "RedSteps"
	_steps_node.z_as_relative = false
	_steps_node.z_index = -2
	_steps_node.position = _arena.center
	_steps_node.draw.connect(_draw_steps)
	_arena.add_child(_steps_node)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t = 0.0
	_len = END
	_on = true
	visible = true
	_fit()
	_apply(-1.0, 0.0)
	queue_redraw()


func skip() -> void:
	if _on:
		_t = maxf(_t, _len)


func _process(delta: float) -> void:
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


## A linha de pegadas dele: do meio do disco até a ponta. Fica no chão durante a luta.
func _draw_steps() -> void:
	for k in 30:
		var p := Vector2(8.0 if k % 2 == 0 else -8.0, 150.0 - 27.0 * float(k)).round()
		if p.y < SilverWatch.SPOT.y + 40.0:
			break
		for part: Rect2 in [Rect2(-4, -10, 8, 10), Rect2(-4, 2, 8, 6)]: # sola e salto da bota
			_steps_node.draw_rect(Rect2(p + part.position, part.size), Color("6c5088"))
			_steps_node.draw_rect(Rect2(p + part.position + Vector2(-2, 2), Vector2(2, part.size.y - 4)), Color("6c5088"))
			_steps_node.draw_rect(Rect2(p + part.position + Vector2(0, part.size.y), Vector2(8, 2)), Color("fff1cc"))


func _cue(prev: float, now: float, at: float, beat: String) -> bool:
	if prev < at and now >= at:
		beats.append(beat)
		return true
	return false


func _apply(prev: float, now: float) -> void:
	_wind.still = clampf((now - ARRIVE) / 0.5, 0.0, 1.0) if now < BACK else 1.0 - clampf((now - BACK) / 0.6, 0.0, 1.0)
	if _cue(prev, now, WALK, "tracks"):
		_play("sfx/temple_creak_0", -14.0, 0.7)
	if _cue(prev, now, ARRIVE, "hush"):
		_watch._mate.facing = 4
	if _cue(prev, now, EAR, "ear"):
		_watch._mate.facing = 0
	if _cue(prev, now, TURN, "turn"):
		_watch.look = 1
		_play("sfx/land_0", -12.0, 1.4)
	if _cue(prev, now, DOTS, "dots"):
		_watch.bubble = BACK - DOTS
	if _cue(prev, now, PLATE_AT, "name"):
		_play("sfx/temple_bell_0", -8.0, 0.6)
	if _cue(prev, now, BACK, "back"):
		_play("sfx/surge_0", -12.0, 0.8)
	if _camera == null:
		return
	var home := _player.global_position
	var shot := _arena.center + SilverWatch.SPOT + Vector2(0, 10)
	var u := Kit.smooth((now - WALK) / (ARRIVE - WALK)) if now < BACK else 1.0 - Kit.smooth((now - BACK) / (END - BACK - 0.1))
	_camera.global_position = home.lerp(shot, u).round()


func _play(sound: String, db: float, pitch: float) -> void:
	var path := AUDIO % sound
	if not ResourceLoader.exists(path):
		return
	_sfx.stream = load(path)
	_sfx.volume_db = db
	_sfx.pitch_scale = pitch
	_sfx.play()


func _finish() -> void:
	_on = false
	visible = false
	_t = _len
	beats.append("end")
	_watch.look = 1
	_watch.bubble = 0.0
	_watch._mate.facing = 0
	_watch.process_mode = Node.PROCESS_MODE_INHERIT
	_wind.process_mode = Node.PROCESS_MODE_INHERIT
	_wind.still = 0.0
	if _camera != null:
		_camera.top_level = false
		_camera.position = Vector2.ZERO
		_camera.process_mode = _cam_mode
	if _shots != null and is_instance_valid(_shots):
		_shots.visible = _shots_seen
	if _hud != null and is_instance_valid(_hud):
		_hud.visible = true
	finished.emit()


func _draw() -> void:
	if gym == null or not _on:
		return
	var view := size
	var k := maxf(1.0, floorf(minf(view.x / STAGE.x, view.y / STAGE.y)))
	var open := clampf(_t / 0.6, 0.0, 1.0) if _t < BACK + 0.3 else 1.0 - clampf((_t - BACK - 0.3) / 0.6, 0.0, 1.0)
	var bar := roundf(BAR * k * Kit.ease_out(open))
	draw_rect(Rect2(0, 0, view.x, bar), INK)
	draw_rect(Rect2(0, view.y - bar, view.x, bar), INK)
	if _t >= PLATE_AT and _t < BACK + 0.2:
		_draw_plate(view, bar, k)
	if _t > Kit.SKIP_AFTER and _t < BACK:
		Kit.text(self, Kit.SKIP_HINT, Vector2(view.x - 110.0 * k, bar * 0.5 + 5.0 * k), int(13 * k), Color(PAPER, 0.6))


## Placa: o nome e as seis bolas da equipe, uma faixa vermelha e outra branca como o boné. Nenhuma frase.
func _draw_plate(view: Vector2, bar: float, k: float) -> void:
	var since := _t - PLATE_AT
	var w := 520.0 * k
	var h := 104.0 * k
	var at := Vector2(roundf((view.x - w) * 0.5), roundf(view.y - bar - h - 26.0 * k + (3.0 - minf(3.0, floorf(since * 26.0))) * 12.0 * k))
	draw_rect(Rect2(at + Vector2(6, 6) * k, Vector2(w, h)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(at, Vector2(w, h)), INK)
	draw_rect(Rect2(at + Vector2(4, 4) * k, Vector2(w - 8 * k, 12 * k)), REDS)
	draw_rect(Rect2(at + Vector2(4, 16) * k, Vector2(w - 8 * k, 4 * k)), Color("fffaf0"))
	var font: Font = UiStyle.bold
	var mid := at.x + w * 0.5
	_center(font, Vector2(mid + 3 * k, at.y + 65 * k), "RED", int(40 * k), Color("4c1020"))
	_center(font, Vector2(mid, at.y + 62 * k), "RED", int(40 * k), PAPER)
	for i in 6:
		if since < 0.25 + 0.1 * float(i):
			break
		var c := Vector2(mid + (float(i) - 2.5) * 30.0 * k, at.y + 84.0 * k).round()
		draw_rect(Rect2(c - Vector2(9, 7) * k, Vector2(18, 14) * k), Color("6c6a90"))
		draw_rect(Rect2(c - Vector2(7, 9) * k, Vector2(14, 18) * k), Color("6c6a90"))
		draw_rect(Rect2(c - Vector2(7, 7) * k, Vector2(14, 6) * k), Color("ffd040") if i == 5 else REDS)
		draw_rect(Rect2(c + Vector2(-7, 1) * k, Vector2(14, 6) * k), Color("fffaf0"))
		draw_rect(Rect2(c - Vector2(2, 2) * k, Vector2(4, 4) * k), INK)


func _center(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(roundf(at.x - w * 0.5), roundf(at.y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
