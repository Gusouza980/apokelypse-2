extends GPUParticles2D

## Aura do Pokémon mega em jogo (plano 2026-12-08-megaevolucao, M3, fase 8): brasas quadradas de 1 px de arte que
## sobem do corpo na cor do tipo da forma (o tipo novo da mega, se houver). Um único GPUParticles2D filho do
## jogador, ~16 partículas na GPU: nenhum custo no laço de massa nem por quadro na CPU.

const NAME := "MegaAura"
const LIFT := Vector2(0, -20) ## centro do corpo, px de mundo acima dos pés
const ART := 2.0 ## 1 px de arte = 2 px de mundo (PmdSprite.ART)


## Liga a aura em `host` (uma vez; chamar de novo não duplica).
static func attach(host: Node2D, stone_dex: int) -> Node:
	if host == null:
		return null
	var old := host.get_node_or_null(NAME)
	if old != null:
		return old
	var aura: GPUParticles2D = (load("res://scripts/mega_aura.gd") as GDScript).new()
	aura.name = NAME
	aura.call("setup", UiIcons.type_color(accent_type(stone_dex)))
	host.add_child(aura)
	return aura


## Tipo que dá cor à forma mega: o primeiro tipo que a mega ganha em relação à espécie base; senão o primeiro.
static func accent_type(stone_dex: int) -> String:
	var mega: Array = MegaEvo.types_for(stone_dex)
	var base: Array = Stats.mon_of(stone_dex).get("types", ["normal"])
	for t: Variant in mega:
		if not base.has(t):
			return str(t)
	if not mega.is_empty():
		return str(mega[0])
	return str(base[0]) if not base.is_empty() else "normal"


func setup(tint: Color) -> void:
	position = LIFT
	amount = 16
	lifetime = 1.1
	preprocess = 0.5
	local_coords = false
	texture = _dot()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(14, 10, 1)
	m.direction = Vector3(0, -1, 0)
	m.spread = 25.0
	m.initial_velocity_min = 14.0
	m.initial_velocity_max = 34.0
	m.gravity = Vector3(0, -22, 0)
	m.damping_min = 4.0
	m.damping_max = 8.0
	# Quadradinhos de 1 ou 2 px de arte (sem escala contínua: pixel inteiro).
	m.scale_min = ART
	m.scale_max = ART * 2.0
	var steps := Gradient.new()
	steps.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	steps.offsets = PackedFloat32Array([0.0, 0.18, 0.55, 0.85])
	steps.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(tint.lightened(0.45), 0.9), Color(tint, 0.75), Color(tint.darkened(0.3), 0.35)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = steps
	m.color_ramp = ramp
	process_material = m


static func _dot() -> ImageTexture:
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color.WHITE)
	return ImageTexture.create_from_image(img)
