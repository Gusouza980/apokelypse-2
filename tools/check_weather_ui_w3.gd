extends SceneTree

## Clima, visual e HUD (plano 2026-12-08-clima, W3): a camada de tela dorme sem clima e acorda com ele, segue a
## intensidade na entrada e na saída, o relâmpago respeita o limite de clarão e de frequência, os 5 climas ligam a
## camada e o indicador da HUD (ícone, nome, contagem, ≤ 4 redesenhos/s) e o aviso de chegada leva o ícone.
## Sem janela o shader não é desenhado: a compilação dos 5 climas é conferida pela captura (capture_weather_w3.gd).

const KINDS: Array[String] = ["sun", "rain", "sand", "snow", "fog"]
const KIND_ID := {"sun": 1, "rain": 2, "sand": 3, "snow": 4, "fog": 5}
const DT := 1.0 / 60.0

var _scene: Node
var _frames := 0
var _fail := ""
var _W: GDScript
var _fx: Node
var _piece: Node
var _hud: Node


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 1e-3


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	match _frames:
		5:
			_W = load("res://scripts/weather.gd")
			# Fora de "playing": o relógio do clima só anda quando o check manda (WeatherRun não avança).
			get_first_node_in_group("run").set("state", "stress")
			_W.call("clear")
			_hud = _scene.get_node("HUD")
			_fx = _hud.get_node_or_null("WeatherFx")
			_piece = _hud.call("piece", "Weather")
			_check(_fx != null, "camada WeatherFx na HUD")
			_check(_piece != null, "peça Weather na HUD")
		8:
			if _fail == "":
				_asleep("sem clima")
				get_first_node_in_group("weather_run").call("begin", "rain", 60.0)
		10:
			if _fail == "":
				_run()
				_W.call("clear")
		13:
			if _fail == "":
				_asleep("depois do clima")
			print("ERROR: %s" % _fail if _fail != "" else "WEATHER_UI_W3_OK")
			quit(1 if _fail != "" else 0)
			return true
	return false


## Sem clima: camada escondida e sem _process; indicador escondido.
func _asleep(when: String) -> void:
	_check(not bool(_fx.get("visible")), "camada escondida %s" % when)
	_check(not _fx.is_processing(), "camada sem _process %s" % when)
	_check(not bool(_fx.call("awake")), "camada dormindo %s" % when)
	_check(not bool(_piece.get("visible")) and str(_piece.call("shown_kind")) == "", "indicador escondido %s" % when)


func _run() -> void:
	var mat: ShaderMaterial = _fx.get("material")
	# Acordou com o sinal `started` e o aviso de chegada leva o ícone do clima.
	_check(bool(_fx.call("awake")) and str(_fx.get("kind")) == "rain", "camada acorda com a chuva")
	_check(int(mat.get_shader_parameter("kind")) == 2, "shader no modo chuva")
	var journal := root.get_node("Journal")
	var toast_icon: TextureRect = journal.get("_toast_icon")
	_check(toast_icon.texture != null and toast_icon.visible, "aviso de chegada com o ícone do clima")
	_check(str(journal.call("toast_text")) == "Chuva", "aviso de chegada com o nome (%s)" % journal.call("toast_text"))
	_hud.set_process(false) # a peça só anda pelo check daqui em diante
	# Entrada e saída: o shader recebe a intensidade do Weather.
	_W.call("start", "snow", 10.0)
	_fx.call("step", 0.0)
	_check(_near(float(mat.get_shader_parameter("lvl")), 0.0), "entrada começa em 0")
	_W.call("advance", 1.5)
	_fx.call("step", 0.0)
	_check(_near(float(mat.get_shader_parameter("lvl")), 0.5) and _near(float(mat.get_shader_parameter("lvl")), float(_W.get("lvl"))), "entrada no meio (%s)" % mat.get_shader_parameter("lvl"))
	_W.call("advance", 2.0)
	_fx.call("step", 0.0)
	_check(_near(float(mat.get_shader_parameter("lvl")), 1.0), "pico")
	_W.call("advance", 5.0)
	_fx.call("step", 0.0)
	_check(_near(float(mat.get_shader_parameter("lvl")), 0.5), "saída no meio (%s)" % mat.get_shader_parameter("lvl"))
	_check(float(mat.get_shader_parameter("grow")) > 0.0, "geada cresce na neve")
	# Os 5 climas: camada no modo certo, indicador com ícone 12 × 12, nome e contagem; ≤ 4 redesenhos/s.
	for k in KINDS:
		_W.call("start", k, 60.0, true)
		_fx.call("_process", DT)
		_fx.call("step", DT)
		_check(str(_fx.get("kind")) == k and int(mat.get_shader_parameter("kind")) == int(KIND_ID[k]), "%s: shader no modo certo" % k)
		_check(bool(_fx.get("visible")), "%s: camada visível" % k)
		_piece.call("tick", DT)
		_check(str(_piece.call("shown_kind")) == k, "%s: indicador mostra o clima" % k)
		var ic: Texture2D = _piece.call("icon")
		_check(ic != null and ic.get_size() == Vector2(12, 12), "%s: ícone 12×12" % k)
		_check(str(_piece.call("time_text")) == "0:57", "%s: contagem %s" % [k, _piece.call("time_text")])
		var r0 := int(_piece.get("redraws"))
		for i in 60: # 1 s de chegada (o salto anda a 12 Hz por 0,75 s)
			_W.call("advance", DT)
			_piece.call("tick", DT)
		var r1 := int(_piece.get("redraws"))
		for i in 600: # 10 s depois da chegada
			_W.call("advance", DT)
			_piece.call("tick", DT)
		var steady := int(_piece.get("redraws")) - r1
		_check(steady <= 41 and steady >= 10, "%s: %d redesenhos em 10 s (≤ 4 Hz)" % [k, steady])
		_check(r1 - r0 <= 14, "%s: chegada com %d redesenhos" % [k, r1 - r0])
		_check(str(_piece.call("time_text")) in ["0:46", "0:47"], "%s: contagem desce (%s)" % [k, _piece.call("time_text")])
		_check(_near(float(_fx.get("flash")), 0.0) or k == "rain", "%s: sem relâmpago fora da chuva" % k)
	# Relâmpago: 10 min de chuva forte, passo a passo. Clarão ≤ 0,8, ≤ 3 pulsos por segundo, raios a ≥ 8 s.
	_W.call("start", "rain", 1.0e6, true)
	_fx.call("_on_started", "rain")
	(_fx.get("pulse_log") as PackedFloat32Array).clear()
	var peak := 0.0
	var onsets := PackedFloat32Array()
	var seen := 0
	var clock := 0.0
	for i in 36000:
		_fx.call("step", DT)
		clock += DT
		peak = maxf(peak, float(_fx.get("flash")))
		var log_now: PackedFloat32Array = _fx.get("pulse_log")
		var n := log_now.size()
		if n != seen or (n > 0 and onsets.size() > 0 and log_now[n - 1] != onsets[onsets.size() - 1]):
			onsets.append(log_now[n - 1])
			seen = n
	_check(peak <= 0.8 + 1e-4, "clarão máximo %.3f ≤ 0,8" % peak)
	_check(peak > 0.1, "relampeja (pico %.3f)" % peak)
	_check(onsets.size() >= 40, "raios em 10 min: %d pulsos" % onsets.size())
	var worst := 0
	var strike_gap := 1.0e9
	for i in onsets.size():
		var c := 0
		for j in range(i, onsets.size()):
			if onsets[j] - onsets[i] < 1.0:
				c += 1
		worst = maxi(worst, c)
		if i > 0 and onsets[i] - onsets[i - 1] > 1.0:
			strike_gap = minf(strike_gap, onsets[i] - onsets[i - 1])
	_check(worst <= 3, "no máximo 3 pulsos por segundo (%d)" % worst)
	_check(strike_gap >= 8.0 - ECHO_SLACK, "raios a pelo menos 8 s (%.2f)" % strike_gap)
	_hud.set_process(true)


const ECHO_SLACK := 0.3 ## o eco de um raio fica a ECHO_AFTER s do raio, então o intervalo entre raios vem de pulso a pulso
