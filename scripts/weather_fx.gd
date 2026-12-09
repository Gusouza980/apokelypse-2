class_name WeatherFx
extends ColorRect

## Camada do clima em tela (plano 2026-12-08-clima, W3; decisão 3 do dono: bem mais marcado que o web, em pixel art,
## sem esconder a horda). Um retângulo de tela cheia com UM shader (shaders/weather_fx.gdshader), filho da camada da
## HUD logo acima da vinheta: fica sobre o mundo e embaixo das peças da HUD. Sem cópia de tela, sem nó por gota.
## Lê só o estado estático `Weather` (kind, lvl): a densidade e a cobertura do visual seguem a entrada e a saída de 3 s.
##
## Custo: sem clima o nó fica escondido e com `_process` desligado (nada roda, nada desenha). Acorda no sinal
## `started` do WeatherRun e volta a dormir quando Weather.kind fica "". Ligado: um punhado de uniformes por quadro.
##
## Relâmpago (só na chuva, fotossensibilidade): um clarão por vez com ataque curto e queda suave, pico ≤ FLASH_PEAK
## (sempre ≤ FLASH_MAX = 0,8), no máximo 2 pulsos por raio e um raio a cada STRIKE_MIN..STRIKE_MAX s (≤ 2 pulsos/s).

const SHADER := preload("res://shaders/weather_fx.gdshader")
const KIND_ID := {"sun": 1, "rain": 2, "sand": 3, "snow": 4, "fog": 5}
const FLASH_MAX := 0.8
const FLASH_PEAK := 0.38
const FLASH_ECHO := 0.22 ## segundo pulso (o "tremido" do relâmpago)
const ECHO_AFTER := 0.22 ## s entre os dois pulsos
const ATTACK := 0.05
const DECAY := 0.45
const STRIKE_MIN := 8.0
const STRIKE_MAX := 16.0
const STRIKE_LVL := 0.6 ## só relampeja com a chuva forte
const GROW_TIME := 20.0 ## s até a geada da neve cobrir as bordas
const LOG_SIZE := 32

const U_KIND := &"kind"
const U_LVL := &"lvl"
const U_T := &"t"
const U_VIEW := &"view"
const U_CAM := &"cam"
const U_ZOOM := &"zoom"
const U_FLASH := &"flash"
const U_GROW := &"grow"
const U_TINT := &"tint"
const U_PASS := &"pass_mode"
const GROUND_MARGIN := 96.0 ## px de mundo a mais em cada borda (a câmera anda entre dois quadros)
const GROUND_Y := -1.0e7 ## o nó do chão fica "acima" de tudo na ordenação por Y do mundo

var kind := "" ## clima à mostra ("" = dormindo)
var flash := 0.0 ## clarão atual (checks)
## Instantes (relógio do visual) em que cada pulso do relâmpago começou, os LOG_SIZE últimos (checks).
var pulse_log := PackedFloat32Array()
var _mat: ShaderMaterial
var _gmat: ShaderMaterial ## passada do chão (poças, respingos, brilhos de geada), no mundo sob os sprites
var _ground: Node2D
var _gfill: ColorRect
var _t := 0.0
var _on_t := 0.0
var _next_strike := 0.0
var _echo_at := -1.0
var _pulse_t := PackedFloat32Array([-99.0, -99.0]) ## início dos dois pulsos do raio atual
var _rng := RandomNumberGenerator.new() ## só visual: não mexe nos streams de jogo (Rng)
var _bound := false
var _warm := 0


func _init() -> void:
	name = "WeatherFx"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	_rng.seed = 0x5eed_c1a0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat
	# Um quadro visível com lvl 0 compila o shader no começo da run, não quando o 1º clima chega.
	_mat.set_shader_parameter(U_KIND, 0)
	visible = true
	_warm = 2
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_make_ground()
	_bind.call_deferred()


## Poças e respingos ficam deitados no chão: um nó do mundo (z -1, logo depois do mapa e antes das sombras e sprites)
## com a mesma shader em `pass_mode` 1. A shader usa a posição de mundo do pixel, então não depende da câmera.
func _make_ground() -> void:
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		return
	_gmat = ShaderMaterial.new()
	_gmat.shader = SHADER
	_gmat.set_shader_parameter(U_PASS, 1)
	_ground = Node2D.new()
	_ground.name = "WeatherGround"
	_ground.z_index = -1
	_ground.position = Vector2(0.0, GROUND_Y)
	_gfill = ColorRect.new()
	_gfill.color = Color.WHITE
	_gfill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gfill.material = _gmat
	_ground.add_child(_gfill)
	_ground.visible = false
	_attach.call_deferred(world)


func _attach(world: Node) -> void:
	world.add_child(_ground)
	world.move_child(_ground, 1)


func _bind() -> void:
	var wr := get_tree().get_first_node_in_group(WeatherRun.GROUP)
	if wr != null and not _bound:
		_bound = true
		wr.connect("started", _on_started)
	if Weather.kind != "":
		_on_started(Weather.kind)


func _on_started(k: String) -> void:
	if not KIND_ID.has(k):
		return
	if kind != k:
		_on_t = 0.0
	kind = k
	var def: Dictionary = Weather.kinds[k]
	var tn: Array = def["tint"]
	_mat.set_shader_parameter(U_KIND, int(KIND_ID[k]))
	_mat.set_shader_parameter(U_TINT, Color(float(tn[0]) / 255.0, float(tn[1]) / 255.0, float(tn[2]) / 255.0, float(tn[3])))
	_next_strike = _rng.randf_range(STRIKE_MIN * 0.5, STRIKE_MAX * 0.75)
	_warm = 0
	visible = true
	if _ground != null:
		_ground.visible = true
		_gmat.set_shader_parameter(U_KIND, int(KIND_ID[k]))
	set_process(true)


func _sleep() -> void:
	kind = ""
	flash = 0.0
	visible = false
	if _ground != null:
		_ground.visible = false
	set_process(false)


## true com a camada ligada (checks).
func awake() -> bool:
	return visible and is_processing() and kind != ""


func _process(delta: float) -> void:
	if _warm > 0:
		_warm -= 1
		if _warm == 0 and kind == "":
			_sleep()
		return
	if Weather.kind == "":
		_sleep()
		return
	if Weather.kind != kind:
		_on_started(Weather.kind)
	step(delta)


## Avança o visual `delta` s e manda os uniformes (separado de _process para os checks).
func step(delta: float) -> void:
	_t += delta
	_on_t += delta
	var lvl := Weather.lvl
	if kind == "rain":
		_lightning(delta, lvl)
	else:
		flash = 0.0
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		_mat.set_shader_parameter(U_CAM, cam.get_screen_center_position())
		_mat.set_shader_parameter(U_ZOOM, cam.zoom.x)
	if cam != null and _gfill != null:
		var half := size / (2.0 * cam.zoom.x) + Vector2(GROUND_MARGIN, GROUND_MARGIN)
		_gfill.position = cam.get_screen_center_position() - half - _ground.position
		_gfill.size = half * 2.0
		_gmat.set_shader_parameter(U_LVL, lvl)
		_gmat.set_shader_parameter(U_T, _t)
	_mat.set_shader_parameter(U_VIEW, size)
	_mat.set_shader_parameter(U_LVL, lvl)
	_mat.set_shader_parameter(U_T, _t)
	_mat.set_shader_parameter(U_FLASH, flash)
	_mat.set_shader_parameter(U_GROW, clampf(_on_t / GROW_TIME, 0.0, 1.0))


func _lightning(delta: float, lvl: float) -> void:
	_next_strike -= delta
	if _next_strike <= 0.0 and lvl >= STRIKE_LVL:
		_next_strike = _rng.randf_range(STRIKE_MIN, STRIKE_MAX)
		_pulse(0)
		_echo_at = _t + ECHO_AFTER if _rng.randf() < 0.6 else -1.0
	if _echo_at > 0.0 and _t >= _echo_at:
		_echo_at = -1.0
		_pulse(1)
	var f := 0.0
	for i in 2:
		var age := _t - _pulse_t[i]
		if age < 0.0 or age > ATTACK + DECAY:
			continue
		var peak := FLASH_PEAK if i == 0 else FLASH_ECHO
		var env := age / ATTACK if age < ATTACK else 1.0 - (age - ATTACK) / DECAY
		f = maxf(f, peak * env * env * lvl if age >= ATTACK else peak * env * lvl)
	flash = minf(f, FLASH_MAX)


func _pulse(i: int) -> void:
	_pulse_t[i] = _t
	if pulse_log.size() >= LOG_SIZE:
		pulse_log.remove_at(0)
	pulse_log.append(_t)
