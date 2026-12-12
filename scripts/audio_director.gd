extends Node

## Som do jogo (plano 2026-12-08-som). Autoload "AudioDirector": música do acampamento e da run com crossfade, camadas
## da floresta do acampamento, climas da run, trovões em sincronia com o relâmpago e o grito dos elites.
##
## Sem nó por entidade: ~20 AudioStreamPlayer criados uma vez. O laço é só deste nó: um _process que aproxima o volume de
## cada camada do alvo (poucas multiplicações) e, 4 vezes por segundo, lê o contexto (cena, estado da run, clima, chefe).
## Os sons carregam em segundo plano (ResourceLoader com thread) desde o começo do jogo, então nada carrega no meio da run.
## Headless (checks, ferramentas): não cria tocador nem carrega som — silêncio garantido (`enabled` = false).
##
## Ligações sem mexer nos outros sistemas: lê `Weather.kind/lvl/t` (estático), o `pulse_log` do WeatherFx (relâmpago →
## trovão) e conecta no sinal `scream_started` do EliteRun (grupo "elite_run") quando ele aparece.
##
## Ajuste fácil: LAYER_DB (equilíbrio entre camadas), WEATHER_LAYERS (o que toca em cada clima), MUSIC_FADE, *_EVERY.
## Os arquivos vêm de tools/audio/gen_all.py (síntese própria, seeds fixas).

const DIR := "res://assets/audio/"
const CAMP_SCENE := "res://scenes/title.tscn"
const RUN_SCENE := "res://scenes/slice_clearing.tscn"
const POLL := 0.25 ## s entre leituras do contexto
const MUSIC_FADE := 2.5 ## s do crossfade acampamento ↔ run
const LAYER_FADE := 3.0 ## s das camadas de ambiente (o clima também entra e sai em 3 s)
const PAUSE_DUCK := 0.45 ## música e clima no menu de pausa (×, ≈ −7 dB)
const SCREAM_DUCK := 0.55 ## música durante o grito do elite
const BOSS_FADE := 1.5 ## s da camada de chefe
const RAIN_SWELL := 50.0 ## s de um ciclo chuva leve → forte → leve
const OWL_EVERY := Vector2(14.0, 34.0) ## s entre corujas no acampamento
const BELL_EVERY := Vector2(9.0, 20.0) ## s entre sinos na névoa
const THUNDER_DELAY := Vector2(0.25, 2.0) ## s entre o clarão e o trovão (a luz chega antes)

## Camadas em loop: nome do arquivo → (pasta, bus, ganho em dB no volume cheio).
const LAYERS := {
	"camp_music": ["music", &"Music", -3.0],
	"camp_crickets": ["ambient", &"Ambience", -1.0],
	"camp_leaves": ["ambient", &"Ambience", -2.0],
	"camp_fire": ["ambient", &"Ambience", 1.0], # o arquivo tem RMS −28,8 (picos dos estalos seguram o nível)
	"camp_water": ["ambient", &"Ambience", -2.0],
	"forest_insects": ["ambient", &"Ambience", -1.0], # Floresta de Viridian (plano kanto K2; SiteTheme.sound_layers)
	# Monte Lua, Esconderijo Rocket e Torre Pokémon (plano kanto K6; tools/audio/gen_site_ambience.py).
	"cave_drips": ["ambient", &"Ambience", -1.0],
	"hideout_hum": ["ambient", &"Ambience", -2.0],
	"tower_wind": ["ambient", &"Ambience", -1.0],
	# Caverna Cerúlea (plano kanto K7; o mesmo gerador): rio subterrâneo, zumbido psíquico e sinos de cristal.
	"cerulean_river": ["ambient", &"Ambience", -1.0],
	"rain_light": ["weather", &"Ambience", 0.0],
	"rain_heavy": ["weather", &"Ambience", -1.0],
	"wind": ["weather", &"Ambience", -2.0],
	"snow": ["weather", &"Ambience", 0.0],
	"heat": ["weather", &"Ambience", 0.0],
	"sand": ["weather", &"Ambience", -1.0],
	"fog": ["weather", &"Ambience", 0.0],
}
const CAMP_LAYERS: Array[String] = ["camp_crickets", "camp_leaves", "camp_fire", "camp_water"]
## Camadas de cada clima e o peso de cada uma com a intensidade cheia (a chuva forte ainda segue RAIN_SWELL).
const WEATHER_LAYERS := {
	"rain": {"rain_light": 1.0, "rain_heavy": 1.0},
	"snow": {"wind": 0.85, "snow": 1.0},
	"sand": {"wind": 0.9, "sand": 1.0},
	"sun": {"heat": 1.0},
	"fog": {"fog": 1.0},
}
const RUN_MUSIC_DB := -4.0
const BOSS_DB := -2.0 ## camada de chefe por cima da música da run, no volume cheio
const ONE_SHOTS := {
	"owl": ["ambient", ["owl_0", "owl_1"]],
	"thunder": ["weather", ["thunder_0", "thunder_1", "thunder_2"]],
	"bell": ["weather", ["bell_far"]],
	"waves": ["elite", ["scream_waves_0", "scream_waves_1", "scream_waves_2"]],
}
## Grito dos elites = cry no estilo dos jogos originais, um arquétipo por tipo (tools/audio/gen_scream.py, ARCH) com 2
## variações, mais a onda de energia ("waves"). Cada espécie tem cry fixo: tipo → arquivo, nº da Pokédex → variação e tom.
const CRY_TYPES: Array[String] = ["normal", "fire", "water", "grass", "electric", "ice", "fighting", "poison", "ground",
	"flying", "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy"]
const CRY_PITCH := Vector2(0.9, 1.12) ## faixa do tom por espécie (pitch_scale), fixo por nº da Pokédex
const CRY_DB := 0.0
const WAVES_DB := -2.0

## false em headless (e até alguém pedir com `allow_headless` antes de entrar na árvore): nada toca nem carrega.
var enabled := false
var allow_headless := false
## "camp", "run" ou "" (outras cenas: estresse, prévias). Os checks podem fixar com `force_mode`.
var mode := ""
var force_mode := ""
## Quantos gritos e trovões tocaram (checks e depuração).
var screams := 0
var thunders := 0

var _names: Array[String] = []
var _players: Array[AudioStreamPlayer] = []
var _gain_db := PackedFloat32Array()
var _level := PackedFloat32Array() ## volume linear atual de cada camada
var _goal := PackedFloat32Array() ## alvo linear (0..1)
var _run_player: AudioStreamPlayer
var _league_player: AudioStreamPlayer
var _league_level := 0.0
var _league_goal := 0.0
var _run_sync: AudioStreamSynchronized
var _run_level := 0.0
var _run_goal := 0.0
var _boss_level := 0.0
var _boss_goal := 0.0
var _duck := 1.0 ## multiplicador da música (pausa, grito)
var _duck_goal := 1.0
var _scream_left := 0.0
var _shots: Dictionary = {} ## grupo → [players: Array[AudioStreamPlayer], streams: Array[AudioStream]]
var _pending: Dictionary = {} ## caminho → nome (carregando em segundo plano)
var _streams: Dictionary = {} ## nome → AudioStream carregado
var _poll := 0.0
var _rng := RandomNumberGenerator.new() ## só som: não toca nos streams de jogo (Rng)
var _owl_in := 0.0
var _bell_in := 0.0
var _thunder_in := -1.0
var _thunder_k := 1.0
var _last_pulse := -1.0
var _last_strike := -99.0
var _fx: Node
var _elite_run: Node
var _last_scream := -1 ## onda de energia anterior (nunca repete)
var _last_cry := ""
var _cry_players: Array[AudioStreamPlayer] = []
## Último cry tocado (checks): arquivo e tom.
var last_cry := ""
var last_cry_pitch := 1.0
var _weather_k := 1.0 ## clima abaixado na pausa
var sfx_bank: SfxBank


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Som dos botões de qualquer menu (plano 2026-12-10-correcoes-pos-release, item 8): um gancho só, em vez de tela por tela.
	# Fica antes do corte do headless para os checks conseguirem contar os disparos (Sfx.record).
	get_tree().node_added.connect(_on_node_added)
	enabled = allow_headless or DisplayServer.get_name() != "headless"
	if not enabled:
		set_process(false)
		return
	_ensure_bus(&"Music", &"Master")
	_ensure_bus(&"Sfx", &"Master")
	_ensure_bus(&"Ambience", &"Sfx")
	_rng.randomize()
	for layer: String in LAYERS: # camp_music primeiro: o índice 0 é a música (crossfade de MUSIC_FADE)
		var def: Array = LAYERS[layer]
		var p := _player(layer, def[1] as StringName)
		_names.append(layer)
		_players.append(p)
		_gain_db.append(float(def[2]))
		_request(DIR + str(def[0]) + "/" + layer + ".wav", layer)
	_level.resize(_names.size())
	_goal.resize(_names.size())
	_level.fill(0.0)
	_goal.fill(0.0)
	_run_player = _player("run_music", &"Music")
	_league_player = _player("league", &"Music")
	_request(DIR + "music/league.wav", "league")
	_request(DIR + "music/run_music.wav", "run_music")
	_request(DIR + "music/run_boss.wav", "run_boss")
	for group: String in ONE_SHOTS:
		var def: Array = ONE_SHOTS[group]
		var players: Array[AudioStreamPlayer] = []
		for i in 2:
			players.append(_player("%s_%d" % [group, i], &"Sfx" if group == "waves" else &"Ambience"))
		var streams: Array[AudioStream] = []
		_shots[group] = [players, streams]
		for f: String in def[1]:
			_request(DIR + str(def[0]) + "/" + f + ".wav", f)
	for i in 2:
		_cry_players.append(_player("cry_%d" % i, &"Sfx"))
	for kind: String in CRY_TYPES:
		for v in 2:
			_request(DIR + "elite/cry_%s_%d.wav" % [kind, v], "cry_%s_%d" % [kind, v])
	# Efeitos de combate e de jogo (Sfx + SfxBank, seção "sons de combate" do plano).
	sfx_bank = SfxBank.new()
	sfx_bank.name = "Sfx"
	add_child(sfx_bank)
	Sfx.on = true
	_owl_in = _rng.randf_range(4.0, 10.0)
	_bell_in = _rng.randf_range(BELL_EVERY.x, BELL_EVERY.y)


## Todo botão novo ganha hover (mouse ou foco) e clique. Quem já toca o próprio som no clique (Sfx.ui no mesmo quadro) não
## recebe o genérico; `set_meta("no_auto_sfx", true)` desliga o automático de um botão.
func _on_node_added(n: Node) -> void:
	var b := n as BaseButton
	if b == null or b.has_meta(&"no_auto_sfx"):
		return
	b.mouse_entered.connect(_button_hover.bind(b))
	b.focus_entered.connect(_button_hover.bind(b))
	b.pressed.connect(_button_pressed.bind(b))


func _button_hover(b: BaseButton) -> void:
	if not b.disabled and b.is_visible_in_tree():
		Sfx.ui(Sfx.HOVER)


func _button_pressed(_b: BaseButton) -> void:
	_click_if_silent.call_deferred(Engine.get_process_frames())


func _click_if_silent(frame: int) -> void:
	if Sfx.ui_frame != frame:
		Sfx.ui(Sfx.CLICK)


## Saída do jogo: solta os sons (o AudioServer segurava os que tocavam e o Godot reclamava de recurso em uso).
func _exit_tree() -> void:
	Sfx.on = false
	for p in get_children():
		if p is AudioStreamPlayer:
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).stream = null
	_run_sync = null
	_streams.clear()


## Liga o loop do quadro 0 ao último (o arquivo inteiro é o loop; o bloco smpl do WAV diz o mesmo).
static func make_loop(s: AudioStream) -> void:
	var w := s as AudioStreamWAV
	if w == null:
		return
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = loop_frames(w)


static func loop_frames(w: AudioStreamWAV) -> int:
	return int(round(w.get_length() * float(w.mix_rate)))


## Volume alvo (0..1) de uma camada, para checks.
func goal_of(layer: String) -> float:
	var i := _names.find(layer)
	return _goal[i] if i >= 0 else 0.0


func run_goal() -> float:
	return _run_goal


func boss_goal() -> float:
	return _boss_goal


func is_loaded(sound: String) -> bool:
	return _streams.has(sound)


## Grito do elite (ligado ao EliteRun.scream_started): o cry da espécie + a onda de energia (variação diferente da
## anterior). Se o mesmo arquivo de cry tocaria duas vezes seguidas, usa a outra variação do tipo.
func scream(elite: Node2D = null) -> void:
	screams += 1
	_scream_left = 1.6
	var pick := _rng.randi_range(0, 2)
	if pick == _last_scream:
		pick = (pick + 1) % 3
	_last_scream = pick
	_shot("waves", pick, WAVES_DB, 1.0)
	var dex := int(elite.get("dex")) if elite != null and is_instance_valid(elite) and elite.get("dex") != null else 0
	var kind := cry_kind(dex)
	var v := absi(dex) % 2
	if "cry_%s_%d" % [kind, v] == _last_cry:
		v = 1 - v
	_last_cry = "cry_%s_%d" % [kind, v]
	last_cry = _last_cry
	last_cry_pitch = cry_pitch(dex)
	var stream: AudioStream = _streams.get(_last_cry)
	if stream == null:
		return
	var p := _cry_players[0] if not _cry_players[0].playing else _cry_players[1]
	p.stream = stream
	p.volume_db = CRY_DB
	p.pitch_scale = last_cry_pitch
	p.play()


## Arquétipo do cry: o 1º tipo da espécie; Normal com 2º tipo usa o 2º (Normal/Voador grita como voador).
func cry_kind(dex: int) -> String:
	var journal := get_node_or_null("/root/Journal")
	if journal == null:
		return "normal"
	var ids: Vector2i = journal.call("dex_types", dex)
	var names: Array = journal.get("types")
	var first := str(names[ids.x]) if ids.x >= 0 and ids.x < names.size() else "normal"
	var second := str(names[ids.y]) if ids.y >= 0 and ids.y < names.size() else ""
	var kind := second if first == "normal" and second != "" else first
	return kind if CRY_TYPES.has(kind) else "normal"


## Tom fixo da espécie (razão áurea sobre o nº da Pokédex: espécies vizinhas soam diferentes).
static func cry_pitch(dex: int) -> float:
	return lerpf(CRY_PITCH.x, CRY_PITCH.y, fposmod(float(dex) * 0.618034, 1.0))


func _process(delta: float) -> void:
	if sfx_bank != null:
		sfx_bank.flush()
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		_collect_loaded()
		_read_context()
	_timers(delta)
	var step := delta / LAYER_FADE
	for i in _names.size():
		var lv := move_toward(_level[i], _goal[i], step if i > 0 else delta / MUSIC_FADE)
		_level[i] = lv
		_set_player(_players[i], lv, _gain_db[i])
	_duck = move_toward(_duck, _duck_goal, delta * 1.5)
	_league_level = move_toward(_league_level, _league_goal * _duck, delta / 0.65)
	_set_player(_league_player, _league_level, RUN_MUSIC_DB - 4.0) # mix da Liga 5,6 dB acima da marcha
	var fade := 0.65 if _league_goal > 0.0 or _league_level > 0.0 else MUSIC_FADE
	_run_level = move_toward(_run_level, _run_goal * _duck, delta / fade)
	_boss_level = move_toward(_boss_level, _boss_goal, delta / BOSS_FADE)
	if _run_sync != null:
		_set_player(_run_player, _run_level, RUN_MUSIC_DB)
		_run_sync.set_sync_stream_volume(1, linear_to_db(maxf(_boss_level, 0.0001)) + BOSS_DB)


func _set_player(p: AudioStreamPlayer, lv: float, gain_db: float) -> void:
	if lv <= 0.001:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(lv) + gain_db
	if not p.playing and p.stream != null:
		var secs := p.stream.get_length()
		# loops de ambiente começam num ponto qualquer; a música começa do começo
		p.play(0.0 if p.bus == &"Music" else _rng.randf_range(0.0, maxf(secs - 0.1, 0.0)))


func _timers(delta: float) -> void:
	if _scream_left > 0.0:
		_scream_left -= delta
	if _thunder_in >= 0.0:
		_thunder_in -= delta
		if _thunder_in < 0.0:
			thunders += 1
			# perto (atraso curto) = estalo seco; longe = só ronco
			var v := 0 if _thunder_k > 0.85 else (1 if _thunder_k > 0.6 else 2)
			_shot("thunder", v, linear_to_db(clampf(_thunder_k, 0.2, 1.0)), _rng.randf_range(0.92, 1.06))
	if mode == "camp":
		_owl_in -= delta
		if _owl_in <= 0.0:
			_owl_in = _rng.randf_range(OWL_EVERY.x, OWL_EVERY.y)
			_shot("owl", _rng.randi_range(0, 1), _rng.randf_range(-7.0, -2.0), _rng.randf_range(0.95, 1.05))
	if mode == "run" and Weather.kind == "fog" and Weather.lvl > 0.5:
		_bell_in -= delta
		if _bell_in <= 0.0:
			_bell_in = _rng.randf_range(BELL_EVERY.x, BELL_EVERY.y)
			_shot("bell", 0, linear_to_db(Weather.lvl * _weather_k), _rng.randf_range(0.84, 1.12))


# ---------------------------------------------------------------- contexto


func _read_context() -> void:
	var tree := get_tree()
	var scene := tree.current_scene
	mode = force_mode
	if mode == "" and scene != null:
		if scene.scene_file_path == CAMP_SCENE:
			mode = "camp"
		elif scene.scene_file_path == RUN_SCENE:
			mode = "run"
	var camp := mode == "camp"
	_goal[0] = 1.0 if camp else 0.0
	for layer: String in CAMP_LAYERS:
		_goal[_names.find(layer)] = 1.0 if camp else 0.0
	_run_goal = 0.0
	_league_goal = 0.0
	_boss_goal = 0.0
	_duck_goal = 1.0
	_weather_k = 1.0
	if mode == "run":
		_run_context(tree)
		_site_goals()
	_weather_goals()


## Ambiente do local da run (data/site_themes.json `sound.layers`, plano kanto K2): camada -> ganho; o clima soma por cima.
func _site_goals() -> void:
	var layers := SiteTheme.current().sound_layers
	var k := _weather_k
	for layer: Variant in layers.keys():
		var i := _names.find(str(layer))
		if i >= 0:
			_goal[i] = float(layers[layer]) * k


func _run_context(tree: SceneTree) -> void:
	var run := tree.get_first_node_in_group("run")
	var state := str(run.get("state")) if run != null else "playing"
	_run_goal = 1.0
	# a fenda dos lendários (fase ≠ "") tem música própria; a cinemática da mega tem os seus sons
	var rift := tree.get_first_node_in_group("rift")
	if state == "over" or (rift != null and rift.has_method("phase") and str(rift.call("phase")) != ""):
		_run_goal = 0.0
	if state == "paused" or state == "mega":
		_duck_goal = PAUSE_DUCK
		_weather_k = PAUSE_DUCK
	elif _scream_left > 0.0:
		_duck_goal = SCREAM_DUCK
	if tree.get_first_node_in_group("boss") != null or tree.get_first_node_in_group("elite") != null:
		_boss_goal = 1.0
	if _run_goal > 0.0 and tree.has_group("gym_fight") and SiteTheme.current().site == "elite_four" and _league_player.stream != null:
		_league_goal = 1.0
		_run_goal = 0.0
		_boss_goal = 0.0
	if _elite_run == null or not is_instance_valid(_elite_run):
		_elite_run = tree.get_first_node_in_group("elite_run")
		if _elite_run != null and not _elite_run.is_connected("scream_started", scream):
			_elite_run.connect("scream_started", scream)
	_watch_lightning(tree)


func _weather_goals() -> void:
	for kind: String in WEATHER_LAYERS:
		for layer: String in WEATHER_LAYERS[kind]:
			_goal[_names.find(layer)] = 0.0
	if mode != "run" or Weather.kind == "" or not WEATHER_LAYERS.has(Weather.kind):
		return
	var lvl := Weather.lvl * _weather_k
	var layers: Dictionary = WEATHER_LAYERS[Weather.kind]
	for layer: String in layers:
		var k := float(layers[layer])
		if layer == "rain_heavy":
			k *= 0.5 - 0.5 * cos(TAU * Weather.t / RAIN_SWELL)
		elif layer == "rain_light":
			k *= 1.0 - 0.4 * (0.5 - 0.5 * cos(TAU * Weather.t / RAIN_SWELL))
		_goal[_names.find(layer)] = lvl * k


## Relâmpago → trovão: o WeatherFx guarda quando cada pulso começou; um pulso novo (não o eco de 0,22 s) agenda o trovão.
func _watch_lightning(tree: SceneTree) -> void:
	if Weather.kind != "rain":
		_fx = null
		return
	if _fx == null or not is_instance_valid(_fx):
		var scene := tree.current_scene
		_fx = scene.get_node_or_null("HUD/WeatherFx") if scene != null else null
		if _fx == null:
			return
		var log0: PackedFloat32Array = _fx.get("pulse_log")
		_last_pulse = log0[log0.size() - 1] if not log0.is_empty() else -1.0
	var pulses: PackedFloat32Array = _fx.get("pulse_log")
	if pulses.is_empty():
		return
	var last := pulses[pulses.size() - 1]
	if last == _last_pulse:
		return
	_last_pulse = last
	if last - _last_strike < 0.6 or _thunder_in >= 0.0:
		return
	_last_strike = last
	_thunder_in = _rng.randf_range(THUNDER_DELAY.x, THUNDER_DELAY.y)
	_thunder_k = 1.0 - (_thunder_in - THUNDER_DELAY.x) / (THUNDER_DELAY.y - THUNDER_DELAY.x) * 0.6


# ---------------------------------------------------------------- tocadores e carga


func _player(node_name: String, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p


func _shot(group: String, index: int, gain_db: float, pitch: float) -> void:
	if not _shots.has(group):
		return
	var pair: Array = _shots[group]
	var players: Array[AudioStreamPlayer] = pair[0]
	var names: Array = (ONE_SHOTS[group] as Array)[1]
	var stream: AudioStream = _streams.get(str(names[clampi(index, 0, names.size() - 1)]))
	if stream == null:
		return
	var p := players[0] if not players[0].playing else players[1]
	p.stream = stream
	p.volume_db = gain_db
	p.pitch_scale = pitch
	p.play()


func _request(path: String, sound: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("AudioDirector: falta %s" % path)
		return
	if ResourceLoader.load_threaded_request(path) == OK:
		_pending[path] = sound


func _collect_loaded() -> void:
	if _pending.is_empty():
		return
	for path: String in _pending.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var sound: String = _pending[path]
		_pending.erase(path)
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			push_warning("AudioDirector: não carregou %s" % path)
			continue
		var s := ResourceLoader.load_threaded_get(path) as AudioStream
		_streams[sound] = s
		var i := _names.find(sound)
		if i >= 0:
			make_loop(s)
			_players[i].stream = s
		elif sound == "league":
			make_loop(s)
			_league_player.stream = s
		elif sound == "run_music" or sound == "run_boss":
			make_loop(s)
			_build_run_stream()
	_build_run_stream()


## Música da run: base + camada de chefe tocando juntas e alinhadas (AudioStreamSynchronized).
func _build_run_stream() -> void:
	if _run_sync != null or not _streams.has("run_music") or not _streams.has("run_boss"):
		return
	_run_sync = AudioStreamSynchronized.new()
	_run_sync.stream_count = 2
	_run_sync.set_sync_stream(0, _streams["run_music"])
	_run_sync.set_sync_stream(1, _streams["run_boss"])
	_run_sync.set_sync_stream_volume(0, 0.0)
	_run_sync.set_sync_stream_volume(1, -80.0)
	_run_player.stream = _run_sync


func _ensure_bus(bus: StringName, send: StringName) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_send(i, send)
