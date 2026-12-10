extends SceneTree

## Som (plano 2026-12-08-som).
## Uso: godot --headless --path . --script res://tools/check_audio_t1.gd
## Confere: em headless o AudioDirector fica mudo (sem tocador, sem _process); buses Music, Sfx e Ambience (→ Sfx) e o
## limitador no Master; cada som carrega como AudioStreamWAV com a duração esperada; loops têm loop do quadro 0 ao último
## (bloco smpl no WAV e make_loop), one-shots não; volumes: padrão, gravam e voltam do arquivo, curva no bus, mudo em 0,
## passo e volta; o diretor (forçado com allow_headless) põe as camadas certas no acampamento, na run, em cada clima, a
## camada de chefe e o grito; as linhas de volume existem e cabem em 1280 × 720 no acampamento e na pausa.

const TEST_FILE := "user://check_audio_t1.cfg"
const DIR := "res://assets/audio/"
## nome → [pasta, loop?, duração mínima s, duração máxima s]
const SOUNDS := {
	"camp_music": ["music", true, 60.0, 120.0], "run_music": ["music", true, 40.0, 90.0], "run_boss": ["music", true, 40.0, 90.0],
	"camp_crickets": ["ambient", true, 15.0, 60.0], "camp_leaves": ["ambient", true, 15.0, 60.0],
	"camp_fire": ["ambient", true, 15.0, 60.0], "camp_water": ["ambient", true, 15.0, 60.0],
	"owl_0": ["ambient", false, 1.0, 6.0], "owl_1": ["ambient", false, 1.0, 6.0],
	"rain_light": ["weather", true, 15.0, 60.0], "rain_heavy": ["weather", true, 15.0, 60.0], "wind": ["weather", true, 15.0, 60.0],
	"snow": ["weather", true, 15.0, 60.0], "heat": ["weather", true, 15.0, 60.0], "sand": ["weather", true, 15.0, 60.0],
	"fog": ["weather", true, 15.0, 60.0], "thunder_0": ["weather", false, 3.0, 10.0], "thunder_1": ["weather", false, 3.0, 10.0],
	"thunder_2": ["weather", false, 3.0, 10.0], "bell_far": ["weather", false, 3.0, 10.0],
	"scream_waves_0": ["elite", false, 2.0, 3.5], "scream_waves_1": ["elite", false, 2.0, 3.5], "scream_waves_2": ["elite", false, 2.0, 3.5],
}
## Cries dos elites: cry_<tipo>_<0|1>, voz ≤ 1 s + cauda do tratamento elite (≤ 1,0 + 0,8 s).
const CRY_SECS := Vector2(1.2, 1.9)

var _fail := ""
var _frame := 0
var _scene: Node
var _dir: Node
var _real_path := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var store: Node = root.get_node("GameSettings")
	_real_path = str(store.get("path"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	store.set("path", TEST_FILE)
	store.call("load_file")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_headless_checks()
		_bus_checks()
		_file_checks()
		_volume_checks()
		_director_start()
		return false
	if _frame < 200 and not _dir_loaded():
		return false
	if _dir != null:
		_director_checks()
		_dir.free()
		_dir = null
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		_frame = 1000
		return false
	if _frame == 1003:
		_camp_menu_checks()
		_scene.free()
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame == 1006:
		_pause_open()
		return false
	if _frame == 1009:
		_pause_checks()
		return _finish()
	return false


func _headless_checks() -> void:
	var d: Node = root.get_node("AudioDirector")
	_check(not bool(d.get("enabled")), "AudioDirector ligado em headless")
	_check(d.get_child_count() == 0, "AudioDirector criou %d tocadores em headless" % d.get_child_count())
	_check(not d.is_processing(), "AudioDirector processa em headless")


func _bus_checks() -> void:
	for bus: StringName in [&"Music", &"Sfx", &"Ambience"]:
		_check(AudioServer.get_bus_index(bus) > 0, "sem bus %s" % bus)
	var amb := AudioServer.get_bus_index(&"Ambience")
	_check(amb > AudioServer.get_bus_index(&"Sfx") and AudioServer.get_bus_send(amb) == &"Sfx", "Ambience não manda para Sfx")
	_check(AudioServer.get_bus_effect_count(0) >= 1 and AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "Master sem limitador")


func _file_checks() -> void:
	var script := load("res://scripts/audio_director.gd") as GDScript
	for kind: String in script.get("CRY_TYPES"):
		for v in 2:
			var path := DIR + "elite/cry_%s_%d.wav" % [kind, v]
			var c := load(path) as AudioStreamWAV
			_check(c != null and c.get_length() >= CRY_SECS.x and c.get_length() <= CRY_SECS.y and c.loop_mode != AudioStreamWAV.LOOP_FORWARD, "cry %s: %s" % [path, str(c.get_length()) if c else "não carregou"])
	for sound: String in SOUNDS:
		var def: Array = SOUNDS[sound]
		var path := DIR + str(def[0]) + "/" + sound + ".wav"
		var s := load(path) as AudioStreamWAV
		if s == null:
			_check(false, "não carregou %s" % path)
			continue
		var head := _wav_info(path)
		var secs := s.get_length()
		_check(secs >= float(def[2]) and secs <= float(def[3]), "%s: %.2f s" % [sound, secs])
		_check(int(head["frames"]) > 0 and absi(int(round(secs * s.mix_rate)) - int(head["frames"])) <= 1, "%s: %d quadros no Godot, %d no WAV" % [sound, int(round(secs * s.mix_rate)), int(head["frames"])])
		if bool(def[1]):
			_check(bool(head["smpl"]), "%s: loop sem bloco smpl" % sound)
			script.call("make_loop", s)
			_check(s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.loop_begin == 0 and s.loop_end == int(head["frames"]), "%s: loop %d..%d de %d" % [sound, s.loop_begin, s.loop_end, int(head["frames"])])
		else:
			_check(not bool(head["smpl"]) and s.loop_mode != AudioStreamWAV.LOOP_FORWARD, "%s: one-shot com loop" % sound)


## Quadros e bloco smpl lidos do próprio WAV (RIFF).
func _wav_info(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var out := {"frames": 0, "smpl": false}
	if f == null:
		return out
	f.seek(12)
	var align := 4
	while f.get_position() + 8 <= f.get_length():
		var id := f.get_buffer(4).get_string_from_ascii()
		var size := f.get_32()
		var at := f.get_position()
		if id == "fmt ":
			f.get_16()
			var ch := f.get_16()
			align = ch * 2
		elif id == "data":
			out["frames"] = size / align
		elif id == "smpl":
			out["smpl"] = true
		f.seek(at + size + (size & 1))
	return out


func _volume_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	_check(int(store.call("get_volume", "music_volume")) == 70 and int(store.call("get_volume", "sfx_volume")) == 80, "padrões %d/%d" % [int(store.call("get_volume", "music_volume")), int(store.call("get_volume", "sfx_volume"))])
	store.call("set_volume", "music_volume", 50)
	var music := AudioServer.get_bus_index(&"Music")
	_check(absf(AudioServer.get_bus_volume_db(music) - linear_to_db(0.25)) < 0.05, "50%% deveria ser %.1f dB, está %.1f" % [linear_to_db(0.25), AudioServer.get_bus_volume_db(music)])
	store.call("set_volume", "sfx_volume", 0)
	var sfx := AudioServer.get_bus_index(&"Sfx")
	_check(AudioServer.is_bus_mute(sfx) and str(store.call("volume_text", "sfx_volume")) == "< MUDO >", "0% não emudeceu")
	var fresh: Node = (load("res://scripts/game_settings.gd") as Script).new()
	fresh.set("path", TEST_FILE)
	root.add_child(fresh)
	_check(int(fresh.call("get_volume", "music_volume")) == 50 and int(fresh.call("get_volume", "sfx_volume")) == 0, "arquivo não guardou os volumes")
	_check(str(fresh.call("get_hud_size")) == "large" and bool(fresh.call("get_value", "damage_numbers")), "volume estragou outro ajuste")
	fresh.free()
	store.call("set_volume", "music_volume", 100)
	store.call("next_volume", "music_volume")
	_check(int(store.call("get_volume", "music_volume")) == 0, "100% não voltou ao mudo")
	store.call("step_volume", "music_volume", -1)
	_check(int(store.call("get_volume", "music_volume")) == 0, "passo abaixo de 0")
	store.call("step_volume", "music_volume", 1)
	_check(int(store.call("get_volume", "music_volume")) == 10 and str(store.call("volume_text", "music_volume")) == "< 10% >", "passo para cima")
	store.call("set_volume", "sfx_volume", 100)
	_check(not AudioServer.is_bus_mute(sfx) and absf(AudioServer.get_bus_volume_db(sfx)) < 0.01, "100% não voltou a 0 dB")
	store.call("set_volume", "music_volume", 70)
	store.call("set_volume", "sfx_volume", 80)


## Um diretor de teste, liberado em headless (driver de áudio mudo), para conferir a lógica das camadas.
func _director_start() -> void:
	_dir = (load("res://scripts/audio_director.gd") as GDScript).new()
	_dir.set("allow_headless", true)
	root.add_child(_dir)


func _dir_loaded() -> bool:
	if _dir == null:
		return true
	_dir.call("_collect_loaded")
	return (_dir.get("_pending") as Dictionary).is_empty()


func _director_checks() -> void:
	var d := _dir
	_check(bool(d.get("enabled")), "diretor de teste desligado")
	for sound: String in SOUNDS:
		_check(bool(d.call("is_loaded", sound)), "diretor não carregou %s" % sound)
	_check(d.get("_run_sync") is AudioStreamSynchronized, "música da run sem a camada de chefe sincronizada")
	d.set("force_mode", "camp")
	d.call("_read_context")
	_check(float(d.call("goal_of", "camp_music")) == 1.0 and float(d.call("goal_of", "camp_fire")) == 1.0 and float(d.call("run_goal")) == 0.0, "acampamento: camadas erradas")
	d.set("force_mode", "run")
	Weather.ensure()
	Weather.reset()
	d.call("_read_context")
	_check(float(d.call("goal_of", "camp_music")) == 0.0 and float(d.call("goal_of", "camp_crickets")) == 0.0 and float(d.call("run_goal")) == 1.0, "run: camadas erradas")
	_check(float(d.call("goal_of", "rain_light")) == 0.0 and float(d.call("boss_goal")) == 0.0, "run sem clima nem chefe tocando clima/chefe")
	var expect := {"rain": ["rain_light"], "snow": ["wind", "snow"], "sand": ["wind", "sand"], "sun": ["heat"], "fog": ["fog"]}
	for kind: String in expect:
		Weather.start(kind, 60.0, true)
		Weather.t = 25.0 # meio do ciclo da chuva: a forte também soa
		d.call("_read_context")
		for layer: String in expect[kind]:
			_check(float(d.call("goal_of", layer)) > 0.4, "%s: %s em %.2f" % [kind, layer, float(d.call("goal_of", layer))])
		var others := 0.0
		for layer: String in ["rain_light", "wind", "snow", "heat", "sand", "fog"]:
			if not (expect[kind] as Array).has(layer):
				others += float(d.call("goal_of", layer))
		_check(others == 0.0, "%s: outras camadas de clima tocando (%.2f)" % [kind, others])
	_check(float(d.call("goal_of", "rain_heavy")) == 0.0, "chuva forte fora da chuva")
	Weather.start("rain", 60.0, true)
	Weather.t = 25.0
	d.call("_read_context")
	_check(float(d.call("goal_of", "rain_heavy")) > 0.9, "chuva forte no pico do ciclo: %.2f" % float(d.call("goal_of", "rain_heavy")))
	Weather.reset()
	var boss := Node.new()
	boss.add_to_group("elite")
	root.add_child(boss)
	d.call("_read_context")
	_check(float(d.call("boss_goal")) == 1.0, "elite vivo sem camada de chefe")
	boss.free()
	# Grito = cry da espécie (tipo → arquétipo, nº da Pokédex → variação e tom fixos) + onda de energia que não repete.
	var expect_kind := {6: "fire", 16: "flying", 95: "rock", 94: "ghost", 149: "dragon"}
	for dex: int in expect_kind:
		_check(str(d.call("cry_kind", dex)) == expect_kind[dex], "cry do nº %d: %s" % [dex, str(d.call("cry_kind", dex))])
	var src := GDScript.new()
	src.source_code = "extends Node2D\nvar dex := 0\n"
	src.reload()
	var foe := Node2D.new()
	foe.set_script(src)
	foe.set("dex", 95)
	var pitches: Array[float] = []
	var waves: Array[int] = []
	var files: Array[String] = []
	for i in 3:
		d.call("scream", foe)
		pitches.append(float(d.get("last_cry_pitch")))
		waves.append(int(d.get("_last_scream")))
		files.append(str(d.get("last_cry")))
	_check(int(d.get("screams")) == 3, "grito não contou")
	_check(files[0] == "cry_rock_1" and files[1] == "cry_rock_0" and files[2] == "cry_rock_1", "Onix: cries %s (variação fixa por espécie, sem repetir o arquivo)" % str(files))
	_check(pitches[0] == pitches[1] and pitches[0] == pitches[2] and pitches[0] >= 0.9 and pitches[0] <= 1.12, "tom da espécie não é fixo: %s" % str(pitches))
	_check(waves[0] != waves[1] and waves[1] != waves[2], "onda de energia repetiu: %s" % str(waves))
	_check(not is_equal_approx(float(d.call("cry_pitch", 94)), float(d.call("cry_pitch", 95))), "espécies vizinhas com o mesmo tom")
	foe.free()
	var playing := 0
	for p in d.get_children():
		if p is AudioStreamPlayer and (str(p.name).begins_with("cry") or str(p.name).begins_with("waves")) and (p as AudioStreamPlayer).playing:
			playing += 1
	_check(playing == 4, "três gritos seguidos deveriam tocar nos 2 tocadores de cry e nos 2 de onda (%d)" % playing)
	d.call("_process", 0.5)
	_check(float((d.get("_level") as PackedFloat32Array)[0]) == 0.0, "música do acampamento subiu na run")


func _camp_menu_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	var menu: Node = _scene.get_node("UI/Menu")
	_scene.call("select_tab", "settings")
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for row: Array in store.get("VOLUME_ROWS"):
		var key := str(row[0])
		var b := menu.find_child("Ajuste_" + key, true, false) as Button
		if b == null:
			_check(false, "acampamento sem linha %s" % key)
			continue
		var before := int(store.call("get_volume", key))
		b.pressed.emit()
		_check(int(store.call("get_volume", key)) == (0 if before >= 100 else before + 10), "%s: clique não subiu" % key)
		_check((b.get_node("Valor") as Label).text == str(store.call("volume_text", key)), "%s: linha não repintou" % key)
		store.call("set_volume", key, before)
		_check(view.encloses(b.get_global_rect()), "%s fora da tela %s" % [key, b.get_global_rect()])
	var leave := menu.find_child("Sair", true, false) as Control
	_check(leave != null and leave.get_global_rect().end.y <= 684.0, "Sair embaixo do rodapé: %s" % (leave.get_global_rect() if leave else Rect2()))


func _pause_open() -> void:
	var run := _scene.get_node("RunDirector")
	var menu: Node = run.get_node_or_null("PauseMenu")
	if menu == null:
		_check(false, "sem PauseMenu")
		return
	run.call("set_paused", true)
	menu.call("select_tab", "settings")


func _pause_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	var run := _scene.get_node("RunDirector")
	var menu: Node = run.get_node_or_null("PauseMenu")
	if menu == null:
		return
	var page := menu.get("_page") as Control
	var names: Array = (page.call("items") as Array).map(func(c: Node) -> String: return str(c.name))
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for row: Array in store.get("VOLUME_ROWS"):
		var key := str(row[0])
		_check(names.has("Ajuste_" + key), "pausa sem %s: %s" % [key, str(names)])
		var b := page.find_child("Ajuste_" + key, true, false) as Button
		if b == null:
			continue
		var before := int(store.call("get_volume", key))
		b.pressed.emit()
		_check(int(store.call("get_volume", key)) != before, "pausa: clique não mudou %s" % key)
		var value := b.find_child("Valor", true, false) as Label
		_check(value != null and value.text == str(store.call("volume_text", key)), "pausa: linha não repintou")
		store.call("set_volume", key, before)
		_check(view.encloses(b.get_global_rect()), "pausa: %s fora da tela %s" % [key, b.get_global_rect()])
	# a última linha de controles (coluna da direita) continua na tela
	var lines := page.find_children("*", "Label", true, false)
	var lowest := 0.0
	for l in lines:
		# Dentro da rolagem (coluna direita das configurações) o texto pode ficar além da borda: quem manda é a janela dela.
		var sc := l.get_parent()
		while sc != null and sc != page and not sc is ScrollContainer:
			sc = sc.get_parent()
		if sc is ScrollContainer:
			continue
		if (l as Control).is_visible_in_tree():
			lowest = maxf(lowest, (l as Control).get_global_rect().end.y)
	var frame := menu.find_child("Quadro", true, false) as Control
	_check(frame != null and view.encloses(frame.get_global_rect()), "pausa: quadro fora da tela %s" % (frame.get_global_rect() if frame else Rect2()))
	# a página não pode crescer além do papel (senão o rodapé do menu desce sobre a moldura)
	var paper := menu.find_child("Papel", true, false) as Control
	var col := paper.get_parent() as Control if paper else null
	var foot := col.get_child(col.get_child_count() - 1) as Control if col else null
	_check(foot != null and foot.get_global_rect().end.y <= frame.get_global_rect().end.y - 16.0 + 0.5, "pausa: rodapé do menu desceu sobre a moldura %s (quadro %s)" % [foot.get_global_rect() if foot else Rect2(), frame.get_global_rect()])
	_check(lowest > 0.0 and lowest <= (page.get_global_rect().end.y + 1.0) and lowest <= 720.0, "pausa: texto fora da página (%.0f; página %s)" % [lowest, page.get_global_rect()])
	run.call("set_paused", false)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	var store: Node = root.get_node("GameSettings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	store.set("path", _real_path)
	store.call("load_file")
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("AUDIO_T1_OK")
		quit()
	return true
