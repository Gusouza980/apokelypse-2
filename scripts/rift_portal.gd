extends Node2D

## Portal da fenda em pixel-art (plano 2026-12-03-melhorias-visuais-da-run, item 2). O desenho todo
## (rasgo, anéis, faíscas, halo, sombra e poça de luz no chão) sai do shader rift_portal.gdshader, num
## quad de GRID px de arte (ART px de mundo cada), com o chão na linha GROUND_ROW: a origem do nó é o
## ponto do chão sob a fenda. Continua aceso com a árvore pausada, para a viagem não congelar.

## 1 px de arte = 2 px de mundo (PmdSprite.ART).
const ART := PmdSprite.ART
const GRID := Vector2i(48, 64)
const GROUND_ROW := 56
## Topo da fenda aberta acima do chão (px de mundo): o rótulo "FENDA" do HUD fica acima disto.
const TOP := 46.0 * ART
const LIGHT_COLOR := Color("c9a6ff")

var age := 0.0
var life := 1.0
var pull := 0.0
var _mat: ShaderMaterial
var _light: PointLight2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 2
	var image := Image.create(GRID.x, GRID.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(image)
	sprite.centered = false
	sprite.scale = Vector2(ART, ART)
	sprite.position = Vector2(-GRID.x * 0.5, -GROUND_ROW) * ART
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/rift_portal.gdshader")
	_mat.set_shader_parameter("grid", Vector2(GRID))
	_mat.set_shader_parameter("ground_row", float(GROUND_ROW))
	sprite.material = _mat
	add_child(sprite)
	# Luz violeta suave no meio da fenda: tinge o chão e quem passa perto.
	_light = PointLight2D.new()
	_light.color = LIGHT_COLOR
	_light.texture = _glow()
	_light.texture_scale = 2.4
	_light.position = Vector2(0, -24.0 * ART)
	_light.blend_mode = PointLight2D.BLEND_MODE_ADD
	_light.range_item_cull_mask = FireVfx.LIGHT_CULL_ALL
	add_child(_light)


func set_gate(open_age: float, remain: float, swallow: float) -> void:
	age = open_age
	var fade_in := clampf(open_age * 2.0, 0.0, 1.0)
	var fade_out := clampf(remain / 1.5, 0.0, 1.0)
	life = fade_in * fade_out
	pull = swallow


func _process(_delta: float) -> void:
	_mat.set_shader_parameter("power", life)
	_mat.set_shader_parameter("pull", pull)
	_light.energy = (0.55 + sin(age * 4.0) * 0.15 + pull * 1.2) * life


func _glow() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 32.0
			var glow := clampf(1.0 - d, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, glow * glow))
	return ImageTexture.create_from_image(image)
