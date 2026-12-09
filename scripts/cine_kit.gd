extends RefCounted

## Peças comuns das entradas de lendário na fenda: Mew (mew_intro.gd, mew_garden.gd), Moltres
## (moltres_intro.gd, moltres_stadium.gd) e Articuno (articuno_intro.gd, articuno_pass.gd). Saiu do Mew sem mudar o que ele faz
## (docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md, CLAUDE.md 3):
## - curvas de easing;
## - esconder/mostrar a HUD da partida;
## - música do chefe: carregar o tema com o loop do .json e ajustar o volume (pausa, fim de luta);
## - banco de sons da cena (cache, cópia em loop, tocadores no bus Sfx);
## - letras vetoriais do nome do chefe (a Silkscreen desenha o M parecido com H).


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


# ---------------------------------------------------------------- nome do chefe em letras vetoriais

## Largura de cada letra (fração da altura).
const GLYPH_W := {"M": 0.82, "E": 0.58, "W": 0.9, "O": 0.84, "L": 0.56, "T": 0.72, "R": 0.7, "S": 0.66, "A": 0.8, "I": 0.24, "C": 0.72, "U": 0.74, "N": 0.74}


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
		"O":
			out.append(_arc(o, w, h, Vector2(0.5, 0.5), Vector2(0.5, 0.5), 0.0, TAU, 28))
		"L":
			out.append(_pts(o, w, h, [0.0, 0.0, 0.0, 1.0, 1.0, 1.0]))
		"T":
			out.append(_pts(o, w, h, [0.0, 0.0, 1.0, 0.0]))
			out.append(_pts(o, w, h, [0.5, 0.0, 0.5, 1.0]))
		"R":
			var bowl := _arc(o, w, h, Vector2(0.6, 0.26), Vector2(0.38, 0.26), -PI * 0.5, PI * 0.5, 12)
			var r := PackedVector2Array([o + Vector2(0.0, h), o])
			r.append_array(bowl)
			r.append(o + Vector2(0.0, 0.52 * h))
			out.append(r)
			out.append(_pts(o, w, h, [0.44, 0.52, 1.0, 1.0]))
		"S":
			var s := _arc(o, w, h, Vector2(0.5, 0.26), Vector2(0.46, 0.26), -PI / 6.0, -PI * 1.5, 14)
			s.append_array(_arc(o, w, h, Vector2(0.5, 0.76), Vector2(0.48, 0.24), -PI * 0.5 + 0.12, PI * 0.85, 14))
			out.append(s)
		# letras do Articuno (docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md)
		"A":
			out.append(_pts(o, w, h, [0.0, 1.0, 0.5, 0.0, 1.0, 1.0]))
			out.append(_pts(o, w, h, [0.22, 0.62, 0.78, 0.62]))
		"I":
			out.append(_pts(o, w, h, [0.5, 0.0, 0.5, 1.0]))
		"C":
			out.append(_arc(o, w, h, Vector2(0.56, 0.5), Vector2(0.5, 0.5), -PI * 0.24, -PI * 1.76, 24))
		"U":
			var u := _pts(o, w, h, [0.0, 0.0, 0.0, 0.6])
			u.append_array(_arc(o, w, h, Vector2(0.5, 0.6), Vector2(0.5, 0.4), PI, 0.0, 14))
			u.append(o + Vector2(w, 0.0))
			out.append(u)
		"N":
			out.append(_pts(o, w, h, [0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 1.0, 0.0]))
	return out


static func _pts(o: Vector2, w: float, h: float, uv: Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in range(0, uv.size(), 2):
		line.append(o + Vector2(float(uv[i]) * w, float(uv[i + 1]) * h))
	return line


static func _arc(o: Vector2, w: float, h: float, c: Vector2, r: Vector2, a0: float, a1: float, n: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		line.append(o + Vector2((c.x + cos(a) * r.x) * w, (c.y + sin(a) * r.y) * h))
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
