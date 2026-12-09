class_name Hd2dStyle
extends Node

## Interruptor do estilo visual HD-2D (plano 2026-12-09-hd2d-nivel-1). Fica na clareira, ouve o ajuste
## `visual_style` de GameSettings e expõe `active`. Ele mesmo monta e desmonta os efeitos, para não depender da ordem
## de `_ready` de outros nós (a clareira pode já nascer em HD-2D):
##   T2: camada de tela `Hd2dScreen` (CanvasLayer LAYER, entre o mundo e a HUD) com UM ColorRect e o shader
##       hd2d_screen (tilt-shift + grade); a vinheta da HUD (`HUD/Vignette`) ganha parâmetros mais quentes;
##       os números de dano sobem para a camada nítida `Hd2dSharp` (SHARP_LAYER, segue a câmera), acima do passe.
## Clássico = nada instanciado: as camadas são criadas ao ligar e liberadas ao desligar, e a vinheta volta aos padrões.
## A HUD fica na camada 3 (slice_clearing.tscn), acima das duas.

signal toggled(active: bool)

const SCREEN_SHADER := preload("res://shaders/hd2d_screen.gdshader")
const LAYER := 1 ## passe de tela: acima do mundo (0), abaixo da camada nítida e da HUD
const SHARP_LAYER := 2 ## números de dano nítidos, seguindo a câmera
const BASE_HEIGHT := 720.0 ## altura lógica em que os níveis de desfoque foram afinados

## Vinheta da HUD no HD-2D (o Clássico usa os padrões do shader).
const VIG_TINT := Color(0.07, 0.04, 0.03)
const VIG_STRENGTH := 0.6
const VIG_INNER := 0.3
const VIG_OUTER := 0.8
const VIG_KEYS: Array[StringName] = [&"tint", &"strength", &"inner", &"outer"]

var active := false

var _screen: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _sharp: CanvasLayer
var _vignette: CanvasItem
var _seen_height := 0.0


func _ready() -> void:
	set_process(false)
	_vignette = get_parent().get_node_or_null("HUD/Vignette") as CanvasItem
	var store := get_node_or_null("/root/GameSettings")
	if store == null:
		return
	store.connect("visual_style_changed", _on_style_changed)
	_on_style_changed(str(store.call("get_visual_style")))


func _exit_tree() -> void:
	# A run acabou com o HD-2D ligado: os números voltam a não ter hospedeiro especial na próxima cena.
	if _sharp != null:
		_sharp.remove_from_group(DamageNumbers.HOST_GROUP)


func _on_style_changed(style: String) -> void:
	var now := style == "hd2d"
	if now == active:
		return
	active = now
	if active:
		_build()
	else:
		_teardown()
	toggled.emit(active)


## Camada do passe de tela (checks).
func screen_layer() -> CanvasLayer:
	return _screen


## Camada nítida dos números (checks).
func sharp_layer() -> CanvasLayer:
	return _sharp


func _process(_delta: float) -> void:
	var h := get_viewport().get_visible_rect().size.y
	if h != _seen_height:
		_fit(h)


func _fit(h: float) -> void:
	_seen_height = h
	_mat.set_shader_parameter(&"res_lod", log(maxf(h, 1.0) / BASE_HEIGHT) / log(2.0))


func _build() -> void:
	# As camadas são filhas deste nó (não da clareira): dá para montá-las no próprio _ready, sem esperar ninguém.
	_screen = CanvasLayer.new()
	_screen.name = "Hd2dScreen"
	_screen.layer = LAYER
	_mat = ShaderMaterial.new()
	_mat.shader = SCREEN_SHADER
	_rect = ColorRect.new()
	_rect.name = "Pass"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(_rect)
	add_child(_screen)

	_sharp = CanvasLayer.new()
	_sharp.name = "Hd2dSharp"
	_sharp.layer = SHARP_LAYER
	_sharp.follow_viewport_enabled = true
	_sharp.add_to_group(DamageNumbers.HOST_GROUP)
	add_child(_sharp)
	DamageNumbers.move_to(_sharp)

	if _vignette != null and _vignette.material is ShaderMaterial:
		var vm := _vignette.material as ShaderMaterial
		vm.set_shader_parameter(&"tint", Vector3(VIG_TINT.r, VIG_TINT.g, VIG_TINT.b))
		vm.set_shader_parameter(&"strength", VIG_STRENGTH)
		vm.set_shader_parameter(&"inner", VIG_INNER)
		vm.set_shader_parameter(&"outer", VIG_OUTER)
	_fit(get_viewport().get_visible_rect().size.y)
	set_process(true)


func _teardown() -> void:
	set_process(false)
	if _sharp != null:
		_sharp.remove_from_group(DamageNumbers.HOST_GROUP)
		DamageNumbers.move_to(get_tree().get_first_node_in_group("world"))
		_sharp.free()
		_sharp = null
	if _screen != null:
		_screen.free()
		_screen = null
		_rect = null
		_mat = null
	if _vignette != null and _vignette.material is ShaderMaterial:
		var vm := _vignette.material as ShaderMaterial
		for key in VIG_KEYS:
			vm.set_shader_parameter(key, null) # volta ao padrão do shader (Clássico)
