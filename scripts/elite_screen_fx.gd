class_name EliteScreenFx
extends ColorRect

## Tela da chegada do elite (plano 2026-12-08-elites, E3): vinheta escura que pulsa como batida de coração no presságio e
## aperta no grito, e um clarão suave na cor do afixo quando o elite grita. Um retângulo de tela cheia com UM shader
## (shaders/elite_screen.gdshader), filho da camada da HUD logo depois do clima: sobre o mundo e embaixo das peças.
## Sem cópia de tela. Dorme (escondido, `_process` desligado) fora da entrada; acorda em `omen`/`scream`.
##
## Fotossensibilidade (mesmo limite do relâmpago do clima, weather_fx.gd): um pulso por grito, pico ≤ FLASH_PEAK_CAP
## (sempre ≤ FLASH_MAX = 0,8), e pulsos com menos de PULSE_GAP s de distância são descartados (≤ 2 pulsos por segundo,
## mesmo com dois elites gritando juntos).

const SHADER := preload("res://shaders/elite_screen.gdshader")
const GROUP := &"elite_screen"
const FLASH_MAX := 0.8
const FLASH_PEAK_CAP := 0.38
const PULSE_GAP := 0.5
const LOG_SIZE := 16
const BEAT_HZ := 1.25 ## batidas de coração por segundo na vinheta do presságio
const VIG_IN := 0.12
const VIG_OUT := 0.5

const U_VIEW := &"view"
const U_VIG := &"vig"
const U_TINT := &"tint"
const U_FLASH := &"flash"

var flash := 0.0 ## clarão atual (checks)
var vig := 0.0 ## força da vinheta atual (checks)
var pulse_log := PackedFloat32Array() ## instantes (relógio do visual) de cada pulso do clarão
var _t := 0.0
var _omen_left := 0.0
var _omen_total := 1.0
var _omen_vig := 0.0
var _scream_left := 0.0
var _scream_total := 1.0
var _scream_vig := 0.0
var _flash_at := -99.0
var _peak := 0.0
var _attack := 0.06
var _decay := 0.55
var _tint := Color.WHITE
var _mat: ShaderMaterial


func _init() -> void:
	name = "EliteScreenFx"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	add_to_group(GROUP)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_attack = Elite.en("flash_attack")
	_decay = Elite.en("flash_decay")
	_sleep()


static func of(tree: SceneTree) -> EliteScreenFx:
	return tree.get_first_node_in_group(GROUP) as EliteScreenFx if tree != null else null


## Presságio: a vinheta cresce e bate por `secs` s, até `strength` (0..1).
func omen(col: Color, secs: float, strength: float) -> void:
	_tint = col
	_omen_total = maxf(secs, 0.01)
	_omen_left = secs
	_omen_vig = strength
	_wake()


## Grito: vinheta forte por `secs` s e um pulso de clarão de pico `peak` (cortado em FLASH_PEAK_CAP).
func scream(col: Color, secs: float, strength: float, peak: float) -> void:
	_tint = col
	_scream_total = maxf(secs, 0.01)
	_scream_left = secs
	_scream_vig = strength
	_wake()
	if peak > 0.0 and _t - _flash_at >= PULSE_GAP:
		_flash_at = _t
		_peak = minf(peak, FLASH_PEAK_CAP)
		if pulse_log.size() >= LOG_SIZE:
			pulse_log.remove_at(0)
		pulse_log.append(_t)


func awake() -> bool:
	return visible and is_processing()


func _wake() -> void:
	visible = true
	set_process(true)
	_mat.set_shader_parameter(U_TINT, Vector3(_tint.r, _tint.g, _tint.b))


func _sleep() -> void:
	visible = false
	set_process(false)
	flash = 0.0
	vig = 0.0


func _process(delta: float) -> void:
	step(delta)


## Avança `delta` s e manda os uniformes (separado de _process para os checks).
func step(delta: float) -> void:
	_t += delta
	var v := 0.0
	if _omen_left > 0.0:
		_omen_left -= delta
		var k := 1.0 - maxf(_omen_left, 0.0) / _omen_total
		var ph := fmod(_t * BEAT_HZ, 1.0)
		var beat := exp(-pow((ph - 0.06) * 16.0, 2.0)) + 0.7 * exp(-pow((ph - 0.28) * 16.0, 2.0))
		v = _omen_vig * smoothstep(0.0, 0.35, k) * (0.65 + 0.35 * beat)
	if _scream_left > 0.0:
		_scream_left -= delta
		var since := _scream_total - _scream_left
		var env := clampf(since / VIG_IN, 0.0, 1.0) * clampf(maxf(_scream_left, 0.0) / VIG_OUT, 0.0, 1.0)
		v = maxf(v, _scream_vig * env)
	vig = v
	var age := _t - _flash_at
	var f := 0.0
	if age >= 0.0 and age < _attack + _decay:
		if age < _attack:
			f = _peak * age / _attack
		else:
			var e := 1.0 - (age - _attack) / _decay
			f = _peak * e * e
	flash = minf(f, FLASH_MAX)
	_mat.set_shader_parameter(U_VIEW, size)
	_mat.set_shader_parameter(U_VIG, vig)
	_mat.set_shader_parameter(U_FLASH, flash)
	if _omen_left <= 0.0 and _scream_left <= 0.0 and age >= _attack + _decay:
		_sleep()
