extends Node

## Ajustes deste dispositivo (plano acampamento-inicio, T6), como js/core/settings.js do web:
## ficam no computador (user://settings.cfg), não no progresso. Só entram chaves que o port já
## sabe honrar: tela cheia, contador de FPS (`fps` no web) e números de dano (`dmgNumbers`).
## A resolução (plano 2026-12-03-resolucoes) é só do port: o tamanho da janela, fora da tela cheia.

signal changed(key: String, value: bool)
## A tela cheia ou a resolução mudaram: as linhas de resolução dos menus se repintam.
signal window_changed
## O tamanho da HUD mudou (plano 2026-12-08-tamanho-da-hud): o SliceHud reescala as peças na hora.
signal hud_size_changed(scale: float)
## O estilo visual mudou (plano 2026-12-09-hd2d-nivel-1): o nó Hd2dStyle da run liga/desliga os efeitos.
signal visual_style_changed(style: String)
## Um volume mudou (plano 2026-12-08-som): as linhas de volume dos menus se repintam.
signal volume_changed(key: String, percent: int)

const SECTION := "ajustes"
const DEFAULTS := {"fullscreen": false, "fps": false, "damage_numbers": true, "strong_shake": true,
	"chat_notice": true}
## Linhas dos painéis de ajustes (chave, título, explicação), na ordem: Ajustes do acampamento e
## Configurações do menu de pausa leem daqui.
const ROWS: Array[Array] = [
	["fullscreen", "Tela cheia", "Ocupa a tela toda."],
	["fps", "Contador de FPS", "Mostra os quadros por segundo no canto."],
	["damage_numbers", "Números de dano", "Mostra o dano sobre os inimigos."],
	# Acessibilidade (plano 2026-12-08-elites, E3): desligado, o tremor e o clarão da chegada dos elites ficam bem mais leves.
	["strong_shake", "Tremor forte", "Tremor e clarão cheios na chegada dos elites."],
	["chat_notice", "Aviso de mensagem", "Avisa na partida quando um amigo escreve."],
]
## Tamanho da HUD da run (plano 2026-12-08-tamanho-da-hud): chave salva, nomes da linha e escala de cada nível.
## A única fonte das escalas; Grande (1,0) é a HUD como era antes da opção.
const HUD_SIZE_KEY := "hud_size"
const HUD_SIZES: Array[String] = ["large", "normal", "small"]
const HUD_SIZE_LABELS: Array[String] = ["Grande", "Normal", "Pequena"]
const HUD_SCALES: Array[float] = [1.0, 0.8, 0.64]
const HUD_SIZE_DEFAULT := "large"
## Estilo visual (plano 2026-12-09-hd2d-nivel-1): "classic" é o jogo como no web; "hd2d" liga tilt-shift, bloom, grade e luz 2D.
const VISUAL_STYLE_KEY := "visual_style"
const VISUAL_STYLES: Array[String] = ["classic", "hd2d"]
const VISUAL_STYLE_LABELS: Array[String] = ["Clássico", "HD-2D"]
const VISUAL_STYLE_DEFAULT := "classic"
## Opacidade dos golpes (plano 2026-12-10-tremor-e-opacidade): % do que os efeitos dos golpes do jogador desenham, para ver o
## campo no meio de muito efeito. Vai ao uniforme global de shader `attack_alpha` (todo shader de golpe multiplica o alfa por ele).
const ATTACK_OPACITY_KEY := "attack_opacity"
const ATTACK_OPACITIES: Array[int] = [100, 75, 50, 25, 0]
const ATTACK_OPACITY_DEFAULT := 100
signal attack_opacity_changed(percent: int)
## Volumes (plano 2026-12-08-som): chave salva → bus do AudioServer, título, explicação e padrão em %. O bus Ambience
## (floresta do acampamento e clima) manda para o Sfx, então "Efeitos" também regula o ambiente. Padrões 70% e 80%: com
## a curva quadrática dão 0,49 e 0,64 de ganho, perto dos 0,55 e 0,7 do web (js/core/audio.js, `settings`).
const VOLUME_ROWS: Array[Array] = [
	["music_volume", &"Music", "Música", "Acampamento e run.", 70],
	["sfx_volume", &"Sfx", "Efeitos", "Gritos, clima e floresta.", 80],
]
const VOLUME_STEP := 10
const FPS_EVERY := 0.25 ## s entre atualizações do contador
const RESOLUTION_KEY := "resolution"
const BASE_RESOLUTION := Vector2i(1280, 720) ## a do projeto; cabe em qualquer monitor suportado
## Tamanhos de janela oferecidos (16:9, 16:10 e ultrawide), em ordem de largura.
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(1920, 1200), Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160),
]

## Os testes trocam o arquivo para não mexer nos ajustes de quem joga.
var path := "user://settings.cfg"
## Os testes (headless, sem monitor) fingem um tamanho de monitor.
var screen_override := Vector2i.ZERO

var _values: Dictionary = DEFAULTS.duplicate()
var _hud_size := HUD_SIZE_DEFAULT
var _visual_style := VISUAL_STYLE_DEFAULT
var _attack_opacity := ATTACK_OPACITY_DEFAULT
var _volumes: Dictionary = {} ## chave → % (0..100, de VOLUME_STEP em VOLUME_STEP)
var _resolution := Vector2i.ZERO ## zero: o jogador nunca escolheu, a janela fica como abriu
var _fps_layer: CanvasLayer
var _fps_label: Label
var _fps_clock := 0.0
var _fps_held := false ## fim de run: o contador some com a HUD da partida (o ajuste não muda)


## O contador nasce em _init: scripts de teste (-s) podem ler ajustes antes do _ready do autoload.
func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_fps()


func _ready() -> void:
	# Em headless a janela nasce com 64 × 64 e, com a proporção livre, a vista ficaria quadrada:
	# os testes rodam na proporção de referência.
	if DisplayServer.get_name() == "headless":
		get_window().size = BASE_RESOLUTION
	load_file()


func _process(delta: float) -> void:
	if not _fps_layer.visible:
		return
	_fps_clock += delta
	if _fps_clock < FPS_EVERY:
		return
	_fps_clock = 0.0
	_fps_label.text = "%d FPS" % int(Engine.get_frames_per_second())


func get_value(key: String) -> bool:
	return bool(_values.get(key, DEFAULTS.get(key, false)))


func set_value(key: String, value: bool) -> void:
	if not DEFAULTS.has(key):
		push_error("ajuste desconhecido %s" % key)
		return
	_values[key] = value
	_apply(key)
	save_file()
	changed.emit(key, value)
	if key == "fullscreen":
		window_changed.emit()


## Monitor onde a janela está; zero quando não há como saber (headless).
func screen_size() -> Vector2i:
	if screen_override != Vector2i.ZERO:
		return screen_override
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


## As resoluções que cabem no monitor (todas, se o monitor é desconhecido).
func available_resolutions() -> Array[Vector2i]:
	var screen := screen_size()
	var out: Array[Vector2i] = []
	for r: Vector2i in RESOLUTIONS:
		if screen == Vector2i.ZERO or (r.x <= screen.x and r.y <= screen.y):
			out.append(r)
	if out.is_empty():
		out.append(BASE_RESOLUTION)
	return out


## A escolhida, ou a maior que cabe se ela não cabe neste monitor; sem escolha, a do projeto.
func get_resolution() -> Vector2i:
	if _resolution == Vector2i.ZERO:
		return BASE_RESOLUTION
	var list := available_resolutions()
	if list.has(_resolution):
		return _resolution
	var best := list[0]
	for r: Vector2i in list:
		if r.x * r.y > best.x * best.y:
			best = r
	return best


func set_resolution(value: Vector2i) -> void:
	if not RESOLUTIONS.has(value):
		push_error("resolução desconhecida %s" % str(value))
		return
	_resolution = value
	_apply_window()
	save_file()
	window_changed.emit()


## Passa para a próxima resolução que cabe no monitor, dando a volta.
func next_resolution() -> void:
	var list := available_resolutions()
	set_resolution(list[posmod(list.find(get_resolution()) + 1, list.size())])


## Texto da linha de resolução. Em tela cheia vale a do monitor, e a linha fica travada.
func resolution_text() -> String:
	if get_value("fullscreen"):
		var screen := screen_size()
		return "MONITOR" if screen == Vector2i.ZERO else "%d × %d" % [screen.x, screen.y]
	var r := get_resolution()
	return "< %d × %d >" % [r.x, r.y]


func resolution_hint() -> String:
	if get_value("fullscreen"):
		return "Em tela cheia vale a do monitor."
	return "Do monitor: ocupa a tela toda." if get_resolution() == screen_size() else "Tamanho da janela."


## Tamanho da HUD escolhido: "large", "normal" ou "small".
func get_hud_size() -> String:
	return _hud_size


## Escala das peças da HUD no tamanho escolhido (1,0 / 0,8 / 0,64).
func hud_scale() -> float:
	return HUD_SCALES[maxi(HUD_SIZES.find(_hud_size), 0)]


func set_hud_size(value: String) -> void:
	if not HUD_SIZES.has(value):
		push_error("tamanho de HUD desconhecido %s" % value)
		return
	_hud_size = value
	save_file()
	hud_size_changed.emit(hud_scale())


## Passa para o próximo tamanho (Grande → Normal → Pequena → Grande).
func next_hud_size() -> void:
	set_hud_size(HUD_SIZES[posmod(HUD_SIZES.find(_hud_size) + 1, HUD_SIZES.size())])


## Texto da linha do tamanho da HUD nos menus.
func hud_size_text() -> String:
	return "< %s >" % HUD_SIZE_LABELS[maxi(HUD_SIZES.find(_hud_size), 0)].to_upper()


## Opacidade dos golpes em % (100, 75, 50, 25 ou 0; com 0 os golpes do jogador não aparecem).
func get_attack_opacity() -> int:
	return _attack_opacity


func set_attack_opacity(percent: int) -> void:
	if not ATTACK_OPACITIES.has(percent):
		push_error("opacidade de golpe desconhecida %d" % percent)
		return
	_attack_opacity = percent
	_apply_attack_opacity()
	save_file()
	attack_opacity_changed.emit(percent)


## Passa para o próximo valor (100 → 75 → 50 → 25 → 0 → 100).
func next_attack_opacity() -> void:
	set_attack_opacity(ATTACK_OPACITIES[posmod(ATTACK_OPACITIES.find(_attack_opacity) + 1, ATTACK_OPACITIES.size())])


## Texto da linha de opacidade nos menus.
func attack_opacity_text() -> String:
	return "< %d%% >" % _attack_opacity


func _apply_attack_opacity() -> void:
	RenderingServer.global_shader_parameter_set("attack_alpha", float(_attack_opacity) / 100.0)


## Estilo visual escolhido: "classic" ou "hd2d".
func get_visual_style() -> String:
	return _visual_style


func is_hd2d() -> bool:
	return _visual_style == "hd2d"


func set_visual_style(value: String) -> void:
	if not VISUAL_STYLES.has(value):
		push_error("estilo visual desconhecido %s" % value)
		return
	_visual_style = value
	save_file()
	visual_style_changed.emit(_visual_style)


## Alterna Clássico ↔ HD-2D.
func next_visual_style() -> void:
	set_visual_style(VISUAL_STYLES[posmod(VISUAL_STYLES.find(_visual_style) + 1, VISUAL_STYLES.size())])


## Texto da linha do estilo visual nos menus.
func visual_style_text() -> String:
	return "< %s >" % VISUAL_STYLE_LABELS[maxi(VISUAL_STYLES.find(_visual_style), 0)].to_upper()


## Volume em % (0..100) de "music_volume" ou "sfx_volume".
func get_volume(key: String) -> int:
	return int(_volumes.get(key, _volume_default(key)))


func set_volume(key: String, percent: int) -> void:
	if _volume_row(key).is_empty():
		push_error("volume desconhecido %s" % key)
		return
	_volumes[key] = clampi(percent, 0, 100)
	_apply_volume(key)
	save_file()
	volume_changed.emit(key, get_volume(key))


## Sobe ou desce um passo (setas nas linhas de volume), sem dar a volta.
func step_volume(key: String, dir: int) -> void:
	set_volume(key, get_volume(key) + VOLUME_STEP * signi(dir))


## Enter/clique na linha: sobe um passo; depois de 100% volta ao mudo.
func next_volume(key: String) -> void:
	var v := get_volume(key)
	set_volume(key, 0 if v >= 100 else v + VOLUME_STEP)


## Texto da linha de volume nos menus.
func volume_text(key: String) -> String:
	var v := get_volume(key)
	return "< MUDO >" if v == 0 else "< %d%% >" % v


func _volume_row(key: String) -> Array:
	for row: Array in VOLUME_ROWS:
		if str(row[0]) == key:
			return row
	return []


func _volume_default(key: String) -> int:
	var row := _volume_row(key)
	return int(row[4]) if not row.is_empty() else 100


## Põe o volume no bus. Curva quadrática (50% ≈ −12 dB): soa mais uniforme ao ouvido que a linear; 0% = mudo.
func _apply_volume(key: String) -> void:
	var row := _volume_row(key)
	if row.is_empty():
		return
	var bus := AudioServer.get_bus_index(row[1] as StringName)
	if bus < 0:
		return
	var k := float(get_volume(key)) / 100.0
	AudioServer.set_bus_mute(bus, k <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(k * k, 0.0001)))


func load_file() -> void:
	_values = DEFAULTS.duplicate()
	_resolution = Vector2i.ZERO
	_hud_size = HUD_SIZE_DEFAULT
	_visual_style = VISUAL_STYLE_DEFAULT
	_attack_opacity = ATTACK_OPACITY_DEFAULT
	_volumes.clear()
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		for key: String in DEFAULTS.keys():
			_values[key] = bool(cfg.get_value(SECTION, key, DEFAULTS[key]))
		var saved: Variant = cfg.get_value(SECTION, RESOLUTION_KEY, Vector2i.ZERO)
		if saved is Vector2i and RESOLUTIONS.has(saved):
			_resolution = saved
		var hud_size := str(cfg.get_value(SECTION, HUD_SIZE_KEY, HUD_SIZE_DEFAULT))
		if HUD_SIZES.has(hud_size):
			_hud_size = hud_size
		var style := str(cfg.get_value(SECTION, VISUAL_STYLE_KEY, VISUAL_STYLE_DEFAULT))
		if VISUAL_STYLES.has(style):
			_visual_style = style
		var opacity := int(cfg.get_value(SECTION, ATTACK_OPACITY_KEY, ATTACK_OPACITY_DEFAULT))
		if ATTACK_OPACITIES.has(opacity):
			_attack_opacity = opacity
		for row: Array in VOLUME_ROWS:
			var key := str(row[0])
			_volumes[key] = clampi(int(cfg.get_value(SECTION, key, int(row[4]))), 0, 100)
	for key: String in DEFAULTS.keys():
		_apply(key)
	_apply_window()
	window_changed.emit()
	hud_size_changed.emit(hud_scale())
	visual_style_changed.emit(_visual_style)
	_apply_attack_opacity()
	attack_opacity_changed.emit(_attack_opacity)
	for row: Array in VOLUME_ROWS:
		_apply_volume(str(row[0]))
		volume_changed.emit(str(row[0]), get_volume(str(row[0])))


func save_file() -> void:
	var cfg := ConfigFile.new()
	for key: String in _values.keys():
		cfg.set_value(SECTION, key, _values[key])
	if _resolution != Vector2i.ZERO:
		cfg.set_value(SECTION, RESOLUTION_KEY, _resolution)
	cfg.set_value(SECTION, HUD_SIZE_KEY, _hud_size)
	cfg.set_value(SECTION, VISUAL_STYLE_KEY, _visual_style)
	cfg.set_value(SECTION, ATTACK_OPACITY_KEY, _attack_opacity)
	for row: Array in VOLUME_ROWS:
		cfg.set_value(SECTION, str(row[0]), get_volume(str(row[0])))
	var err := cfg.save(path)
	if err != OK:
		push_error("nao salvou ajustes em %s (%d)" % [path, err])


## Fim de run (RunDirector.hide_for_end): esconde o contador sem mudar o ajuste; `false` devolve (ao sair da cena).
func hold_fps(on: bool) -> void:
	_fps_held = on
	_fps_layer.visible = get_value("fps") and not on
	_fps_clock = FPS_EVERY


func fps_visible() -> bool:
	return _fps_layer.visible


func _apply(key: String) -> void:
	var on := get_value(key)
	match key:
		"fullscreen":
			if DisplayServer.get_name() != "headless":
				var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED
				if DisplayServer.window_get_mode() != mode:
					DisplayServer.window_set_mode(mode)
					# Ao sair da tela cheia, volta ao tamanho escolhido (depois de a janela mudar de modo).
					if not on:
						_apply_window.call_deferred()
		"fps":
			_fps_layer.visible = on and not _fps_held
			_fps_clock = FPS_EVERY
		"damage_numbers":
			DamageNumbers.enabled = on


## Dá à janela o tamanho escolhido e a centraliza. Do tamanho do monitor vai em tela cheia: uma janela
## desse tamanho é cortada pela barra do sistema. Sem escolha salva não mexe, para valer o `--resolution`
## das ferramentas. Usa a Window (e não o DisplayServer) para a vista acompanhar o novo tamanho.
func _apply_window() -> void:
	if _resolution == Vector2i.ZERO or get_value("fullscreen") or DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	var screen := window.current_screen
	var room := DisplayServer.screen_get_size(screen)
	var size := get_resolution()
	if size == room:
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	window.size = size
	window.position = DisplayServer.screen_get_position(screen) + (room - size) / 2


func _build_fps() -> void:
	_fps_layer = CanvasLayer.new()
	_fps_layer.name = "ContadorFPS"
	_fps_layer.layer = 100
	_fps_layer.visible = false
	add_child(_fps_layer)
	_fps_label = Label.new()
	# Discreto no canto inferior direito, na fonte da HUD (plano 2026-12-03-hud-da-run).
	_fps_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_fps_label.offset_left = -104.0
	_fps_label.offset_right = -10.0
	_fps_label.offset_top = -26.0
	_fps_label.offset_bottom = -8.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_font_override("font", UiStyle.bold)
	_fps_label.add_theme_font_size_override("font_size", 10)
	_fps_label.add_theme_color_override("font_color", Color(UiStyle.MUTED, 0.85))
	_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_fps_label.add_theme_constant_override("outline_size", 4)
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_layer.add_child(_fps_label)
