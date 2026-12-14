extends RefCounted

## Peças comuns das entradas de lendário na fenda: Mew (mew_intro.gd, mew_garden.gd), Moltres
## (moltres_intro.gd, moltres_stadium.gd) Articuno (articuno_intro.gd, articuno_grotto.gd) e Zapdos (zapdos_intro.gd). Saiu do Mew sem mudar o que ele faz
## (docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md, CLAUDE.md 3):
## - curvas de easing;
## - esconder/mostrar a HUD da partida;
## - música do chefe: carregar o tema com o loop do .json e ajustar o volume (pausa, fim de luta);
## - banco de sons da cena (cache, cópia em loop, tocadores no bus Sfx);
## - letras vetoriais do nome do chefe (a Silkscreen desenha o M parecido com H);
## - letras de pixel (bitmap 5 × 7) do nome do chefe nas entradas em pixel art (Zapdos, Articuno).


const SKIP_AFTER := 0.8 ## s de cena antes de aceitar o pulo (a tecla que já vinha sendo usada não pula sem querer)
const SKIP_HINT := "Espaço pula a entrada"


## O jogador pediu para pular a entrada (plano 2026-12-14-pular-entrada-dos-chefes)? Espaço/Enter/Esc ou A/B no controle,
## com a cena há pelo menos SKIP_AFTER s.
static func wants_skip(event: InputEvent, clock: float) -> bool:
	if clock < SKIP_AFTER:
		return false
	# Os botões do controle não estão em ui_accept/ui_cancel fora do acampamento (camp_menu os acrescenta).
	var pad := event as InputEventJoypadButton
	if pad != null:
		return pad.pressed and (pad.button_index == JOY_BUTTON_A or pad.button_index == JOY_BUTTON_B)
	return event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")


static func ease_out(u: float) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 3.0)


static func back_out(u: float) -> float:
	var k := clampf(u, 0.0, 1.0) - 1.0
	return 1.0 + k * k * (2.7 * k + 1.7)


static func smooth(u: float) -> float:
	var k := clampf(u, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## Esconde (ou mostra) a HUD da partida (o CanvasLayer "HUD" ao lado do RunDirector).
static func hide_hud(tree: SceneTree, hidden: bool) -> void:
	var run := tree.get_first_node_in_group("run")
	var root := run.get_parent() if run else null
	var hud := root.get_node_or_null("HUD") if root else null
	if hud is CanvasLayer:
		(hud as CanvasLayer).visible = not hidden


# ---------------------------------------------------------------- música

## Tema do chefe com o trecho de loop gravado no .json pelo gerador (loop_begin/loop_end em quadros).
static func load_theme(wav_path: String, meta_path: String) -> AudioStreamWAV:
	var stream := load(wav_path) as AudioStreamWAV
	if stream == null:
		return null
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if meta is Dictionary:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = int((meta as Dictionary).get("loop_begin", 0))
		stream.loop_end = int((meta as Dictionary).get("loop_end", 0))
	return stream


## Volume da música do chefe: abaixa com o menu de pausa e some no fim da luta ou da run.
static func tick_music(music: AudioStreamPlayer, tree: SceneTree, delta: float) -> void:
	if music == null or not music.playing:
		return
	var goal := 0.0
	var run := tree.get_first_node_in_group("run")
	var rift := tree.get_first_node_in_group("rift")
	var state := str(run.get("state")) if run else ""
	var phase := str(rift.call("phase")) if rift and rift.has_method("phase") else ""
	if state == "over" or phase == "won" or phase == "lost":
		goal = -60.0
	elif state == "paused":
		goal = -12.0
	# some em ~1 s: termina antes de a fenda devolver o jogador (1,2 s na derrota)
	var speed := 60.0 if goal < -30.0 else 18.0
	music.volume_db = move_toward(music.volume_db, goal, speed * delta)
	if music.volume_db <= -59.0:
		music.stop()


# ---------------------------------------------------------------- sons da cena

## Banco de sons de uma cena: carrega cada .wav uma vez e faz cópias em loop.
class Bank:
	var _dir := ""
	var _cache: Dictionary = {}

	func _init(path_pattern: String) -> void:
		_dir = path_pattern

	func get_stream(sound: String) -> AudioStream:
		if not _cache.has(sound):
			_cache[sound] = load(_dir % sound)
		return _cache[sound]

	## Cópia do som em loop do começo ao fim (vento, crepitar).
	func looped(sound: String) -> AudioStreamWAV:
		var s := get_stream(sound) as AudioStreamWAV
		if s == null:
			return null
		var copy := s.duplicate() as AudioStreamWAV
		copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
		copy.loop_begin = 0
		copy.loop_end = int(copy.get_length() * float(copy.mix_rate))
		return copy


## Tocador da cena: bus Sfx, roda com a árvore pausada.
static func sfx_player(parent: Node, node_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = &"Sfx"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(p)
	return p


# ---------------------------------------------------------------- nome do chefe em letras de pixel

## Letras em bitmap 5 × 7 (blocos inteiros) das entradas em pixel art: ZAPDOS e ARTICUNO.
const BITMAP_GLYPHS := {
	"Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
	"I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
	"C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
	"U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
	"N": ["10001", "11001", "10101", "10101", "10011", "10001", "10001"],
}


# ---------------------------------------------------------------- nome do chefe em letras vetoriais

## Traços de uma letra numa caixa w × h a partir do canto `o`.
static func glyph(letter: String, o: Vector2, w: float, h: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match letter:
		"M":
			out.append(_pts(o, w, h, [0.0, 1.0, 0.0, 0.0, 0.5, 0.64, 1.0, 0.0, 1.0, 1.0]))
		"E":
			out.append(_pts(o, w, h, [1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0]))
			out.append(_pts(o, w, h, [0.0, 0.5, 0.8, 0.5]))
		"W":
			out.append(_pts(o, w, h, [0.0, 0.0, 0.22, 1.0, 0.5, 0.36, 0.78, 1.0, 1.0, 0.0]))
	return out


static func _pts(o: Vector2, w: float, h: float, uv: Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in range(0, uv.size(), 2):
		line.append(o + Vector2(float(uv[i]) * w, float(uv[i + 1]) * h))
	return line


## Uma passada de traço com juntas redondas (círculo em cada vértice, só nos traços opacos: nos
## translúcidos o círculo dobraria o alfa).
static func glyph_pass(on: CanvasItem, strokes: Array[PackedVector2Array], width: float, color: Color) -> void:
	for line in strokes:
		on.draw_polyline(line, color, width, true)
		if color.a >= 0.99:
			for pt in line:
				on.draw_circle(pt, width * 0.5, color, true, -1.0, true)


## Desloca todos os traços (sombra e reflexo das letras).
static func moved(strokes: Array[PackedVector2Array], by: Vector2) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for line in strokes:
		var m := PackedVector2Array()
		for pt in line:
			m.append(pt + by)
		out.append(m)
	return out


## Texto centrado em `at` (fonte padrão: o M dela é legível).
static func text(on: CanvasItem, s: String, at: Vector2, font_size: int, color: Color, alpha := 1.0) -> void:
	var f := ThemeDB.fallback_font
	var width := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var ink := color
	ink.a *= alpha
	f.draw_string(on.get_canvas_item(), Vector2(at.x - width * 0.5, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
