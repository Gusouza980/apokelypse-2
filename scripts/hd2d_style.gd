class_name Hd2dStyle
extends Node

## Interruptor do estilo visual HD-2D (plano 2026-12-09-hd2d-nivel-1). Fica na clareira, ouve o ajuste
## `visual_style` de GameSettings e expõe `active`. Ele mesmo monta e desmonta os efeitos, para não depender da ordem
## de `_ready` de outros nós (a clareira pode já nascer em HD-2D):
##   T2: camada de tela `Hd2dScreen` (CanvasLayer LAYER, entre o mundo e a HUD) com UM ColorRect e o shader
##       hd2d_screen (tilt-shift + grade); a vinheta da HUD (`HUD/Vignette`) ganha parâmetros mais quentes;
##       os números de dano sobem para a camada nítida `Hd2dSharp` (SHARP_LAYER, segue a câmera), acima do passe.
##   T3: bloom no mesmo shader (sem passe extra).
##   T4: o `Grade` (CanvasModulate) escurece para AMBIENT e o jogador ganha um PointLight2D quente (`Hd2dLight`). Golpes e
##       projéteis em massa NÃO ganham luz: o halo deles vem do bloom. Partículas aditivas usam a máscara de luz
##       FireVfx.LIGHT_MASK_ADDITIVE, fora do alcance desta luz (só as luzes de golpe as iluminam, como no Clássico).
##   Nível 2: o chão da floresta ganha profundidade (ClearingMap.set_depth_style) e o passe de tela desenha copas em primeiro
##       plano nas bordas, com parallax, sem nó nem passe novo.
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

## Luz 2D (T4): ambiente (cor do Grade) e a luz quente do jogador.
const AMBIENT := Color(0.8, 0.79, 0.84)
const PLAYER_LIGHT_COLOR := Color(1.0, 0.78, 0.52)
const PLAYER_LIGHT_ENERGY := 0.38
const PLAYER_LIGHT_SCALE := 2.6 ## textura de LIGHT_TEX px: raio útil ~ LIGHT_TEX × escala / 2 px de mundo
const PLAYER_LIGHT_LIFT := Vector2(0.0, -14.0) ## do pé ao meio do corpo
const LIGHT_TEX := 256

## Copas em primeiro plano (nível 2, P3): quanto a camada anda por px de mundo da câmera (o chão é 1), o período do desenho
## (hd2d_screen.gdshader) e os segundos para sumir quando um disco de luta esconde as árvores do mapa.
const CANOPY_PARALLAX := 1.45
const CANOPY_WRAP := 6144.0
const CANOPY_FADE := 0.6

static var _light_tex: GradientTexture2D

var active := false

var _screen: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _sharp: CanvasLayer
var _vignette: CanvasItem
var _grade: CanvasModulate
var _classic_grade := Color.WHITE
var _light: PointLight2D
var _seen_height := 0.0
var _map: Node
var _canopy := 0.0 ## força posta no shader
var _canopy_open := 1.0 ## 0 durante a luta em disco


func _ready() -> void:
	set_process(false)
	process_priority = 100 # depois da câmera: o parallax usa a posição deste quadro
	_map = get_parent().get_node_or_null("ClearingMap")
	_vignette = get_parent().get_node_or_null("HUD/Vignette") as CanvasItem
	_grade = get_parent().get_node_or_null("Grade") as CanvasModulate
	if _grade != null:
		_classic_grade = _grade.color
	var store := get_node_or_null("/root/GameSettings")
	if store == null:
		return
	store.connect("visual_style_changed", _on_style_changed)
	_on_style_changed(str(store.call("get_visual_style")))


func _exit_tree() -> void:
	# A run acabou com o HD-2D ligado: os números voltam a não ter hospedeiro especial na próxima cena.
	if _sharp != null:
		_sharp.remove_from_group(DamageNumbers.HOST_GROUP)
	# A vinheta é um sub-recurso da cena (compartilhado entre instâncias): volta ao Clássico.
	_reset_vignette()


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


## Luz do jogador (checks).
func player_light() -> PointLight2D:
	return _light


func _process(delta: float) -> void:
	var h := get_viewport().get_visible_rect().size.y
	if h != _seen_height:
		_fit(h)
	_update_canopy(delta)


## Copas em primeiro plano: só onde o chão tem profundidade. Somem durante a luta em disco (veil do mapa), que esconde as árvores e
## enche as bordas de avisos.
func _update_canopy(delta: float) -> void:
	if _map == null:
		return
	var was := _canopy
	var fighting := (_map.call("veil") as Vector3).z > 0.0
	_canopy_open = move_toward(_canopy_open, 0.0 if fighting else 1.0, delta / CANOPY_FADE)
	_canopy = _canopy_open if bool(_map.call("depth_active")) else 0.0
	if _canopy != was:
		_mat.set_shader_parameter(&"canopy", _canopy)
	if _canopy <= 0.0:
		return
	var view := get_viewport().get_visible_rect().size
	var to_screen := get_viewport().get_canvas_transform()
	var zoom := maxf(to_screen.get_scale().x, 0.01)
	var center := to_screen.affine_inverse() * (view * 0.5)
	_mat.set_shader_parameter(&"canopy_shift", (center * CANOPY_PARALLAX).posmod(CANOPY_WRAP))
	_mat.set_shader_parameter(&"canopy_view", view)
	_mat.set_shader_parameter(&"canopy_scale", 1.0 / zoom)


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
	if _grade != null:
		_grade.color = AMBIENT
	var player := get_parent().get_node_or_null("Charmander") as Node2D
	if player != null:
		_light = PointLight2D.new()
		_light.name = "Hd2dLight"
		_light.texture = _light_texture()
		_light.texture_scale = PLAYER_LIGHT_SCALE
		_light.color = PLAYER_LIGHT_COLOR
		_light.energy = PLAYER_LIGHT_ENERGY
		_light.blend_mode = Light2D.BLEND_MODE_ADD
		_light.range_item_cull_mask = 1 # sem FireVfx.LIGHT_MASK_ADDITIVE: não ilumina partículas aditivas
		_light.position = PLAYER_LIGHT_LIFT
		player.add_child(_light)
	_set_ground_depth(true)
	_fit(get_viewport().get_visible_rect().size.y)
	_canopy = 0.0
	_update_canopy(CANOPY_FADE) # já nasce inteiro
	set_process(true)


static func _light_texture() -> GradientTexture2D:
	if _light_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.8))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.4, Color(1, 1, 1, 0.45))
		_light_tex = GradientTexture2D.new()
		_light_tex.gradient = g
		_light_tex.fill = GradientTexture2D.FILL_RADIAL
		_light_tex.fill_from = Vector2(0.5, 0.5)
		_light_tex.fill_to = Vector2(1.0, 0.5)
		_light_tex.width = LIGHT_TEX
		_light_tex.height = LIGHT_TEX
	return _light_tex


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
		_canopy = 0.0
	if _light != null:
		_light.free()
		_light = null
	if _grade != null:
		_grade.color = _classic_grade
	_set_ground_depth(false)
	_reset_vignette()


## Nível 2 (plano 2026-12-29-hd2d-nivel-2-floresta): sombras longas e muros altos, nos locais cujo tema tem `hd2d_depth`.
func _set_ground_depth(on: bool) -> void:
	if _map != null:
		_map.call("set_depth_style", on)


func _reset_vignette() -> void:
	if _vignette != null and _vignette.material is ShaderMaterial:
		var vm := _vignette.material as ShaderMaterial
		for key in VIG_KEYS:
			vm.set_shader_parameter(key, null) # volta ao padrão do shader (Clássico)
