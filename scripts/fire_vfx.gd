class_name FireVfx
extends RefCounted

const EASY_DAMAGE_MUL := 1.15


static func player_mul(tree: SceneTree) -> float:
	var player := tree.get_first_node_in_group("player") if tree else null
	var atk := 1.0
	var stab := 1.2
	var blaze := 1.0
	if player:
		if player.has_method("atk_total"):
			atk = float(player.call("atk_total"))
		if player.get("mono_fire") != null and not bool(player.get("mono_fire")):
			stab = 1.0
		if player.has_method("blaze_mul"):
			blaze = float(player.call("blaze_mul"))
	var mode_atk := EASY_DAMAGE_MUL
	if tree:
		var cfg := tree.root.get_node_or_null("RunConfig")
		if cfg and cfg.has_method("atk_mul"):
			mode_atk = float(cfg.call("atk_mul"))
	return mode_atk * atk * stab * blaze


static func tex(path: String) -> Texture2D:
	var image := load(path) as Texture2D
	return image


static func ramp(stops: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = offsets
	gradient.colors = stops
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture


static func flame_ramp() -> GradientTexture1D:
	return ramp(
		PackedColorArray([
			Color(1.0, 0.97, 0.85, 0.0),
			Color(1.0, 0.95, 0.7, 1.0),
			Color(1.0, 0.55, 0.12, 0.9),
			Color(0.85, 0.18, 0.02, 0.35),
			Color(0.15, 0.02, 0.0, 0.0),
		]),
		PackedFloat32Array([0.0, 0.08, 0.35, 0.7, 1.0])
	)


static func smoke_ramp() -> GradientTexture1D:
	return ramp(
		PackedColorArray([
			Color(0.55, 0.5, 0.46, 0.0),
			Color(0.45, 0.4, 0.36, 0.28),
			Color(0.25, 0.22, 0.2, 0.0),
		]),
		PackedFloat32Array([0.0, 0.35, 1.0])
	)


static func shrink() -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.35))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.05))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


## Máscara de luz das partículas e brilhos aditivos (plano 2026-12-09-hd2d-nivel-1, T4): fora do alcance da luz do
## jogador no HD-2D (máscara 1), para o aditivo não ser iluminado em dobro. As luzes de golpe (`light`) alcançam as duas
## máscaras (LIGHT_CULL_ALL), então no Clássico nada muda.
const LIGHT_MASK_ADDITIVE := 2
const LIGHT_CULL_ALL := 1 | LIGHT_MASK_ADDITIVE


static func add_blend() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return material


static func base_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.gravity = Vector3(0, -28, 0)
	material.scale_curve = shrink()
	material.color_ramp = flame_ramp()
	return material


static func emitter(amount: int, life: float, texture: Texture2D, additive: bool) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.amount = amount
	particles.lifetime = life
	particles.texture = texture
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	particles.visibility_rect = Rect2(-220, -140, 440, 280)
	particles.local_coords = true
	particles.interpolate = true
	if additive:
		particles.material = add_blend()
		particles.light_mask = LIGHT_MASK_ADDITIVE
	var process := base_material()
	if not additive:
		process.color_ramp = smoke_ramp()
		process.gravity = Vector3(8, -16, 0)
	particles.process_material = process
	return particles


static func glow(texture: Texture2D, color: Color) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.material = add_blend()
	sprite.light_mask = LIGHT_MASK_ADDITIVE
	sprite.modulate = color
	return sprite


static func burst(tree: SceneTree, at: Vector2, amount: int = 18, speed: float = 70.0) -> void:
	if tree == null:
		return
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return
	var puff := emitter(amount, 0.45, tex("res://assets/vfx/flame.png"), true)
	puff.one_shot = true
	puff.emitting = true
	puff.z_index = 3
	var process := puff.process_material as ParticleProcessMaterial
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 6.0
	process.spread = 180.0
	process.initial_velocity_min = speed * 0.35
	process.initial_velocity_max = speed
	process.gravity = Vector3(0, -24, 0)
	process.scale_min = 0.25
	process.scale_max = 0.7
	world.add_child(puff)
	puff.global_position = at
	var smoke := emitter(8, 0.7, tex("res://assets/vfx/spark.png"), false)
	smoke.one_shot = true
	smoke.emitting = true
	smoke.z_index = 2
	world.add_child(smoke)
	smoke.global_position = at
	tree.create_timer(0.8).timeout.connect(func() -> void:
		if is_instance_valid(puff):
			puff.queue_free()
		if is_instance_valid(smoke):
			smoke.queue_free()
	)


static func light(texture: Texture2D, color: Color, scale: float) -> PointLight2D:
	var point := PointLight2D.new()
	point.texture = texture
	point.texture_scale = scale
	point.color = color
	point.energy = 0.9
	point.blend_mode = Light2D.BLEND_MODE_ADD
	point.range_item_cull_mask = LIGHT_CULL_ALL
	return point


# --- Peças dos VFX de Brasa, Lança-chamas e Giro (docs/plans/2026-11-29-vfx-fogo.md) ---

## Lado da textura branca dos quads. Não usar 1 px: com `snap_2d_vertices_to_pixel` ligado, o
## retângulo −0,5..0,5 é arredondado antes da escala e o quad anda meio tamanho para o canto.
const QUAD_PX := 64.0

static var _white: Texture2D


## Textura branca QUAD_PX²: um Sprite2D com ela e `scale = tamanho / QUAD_PX` vira um quad de
## UV 0..1 para shader.
static func white() -> Texture2D:
	if _white == null:
		var image := Image.create(int(QUAD_PX), int(QUAD_PX), false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(image)
	return _white


static func shader_material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


static func quad(material: Material, size: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = white()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale = size / QUAD_PX
	sprite.material = material
	return sprite


## Faíscas: pontinhos aditivos branco → amarelo → vermelho, que sobem e apagam.
static func spark_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.gravity = Vector3(0, -70, 0)
	material.damping_min = 20.0
	material.damping_max = 60.0
	material.scale_min = 0.12
	material.scale_max = 0.32
	material.scale_curve = shrink()
	material.color_ramp = ramp(
		PackedColorArray([
			Color(1.0, 1.0, 0.9, 1.0),
			Color(1.0, 0.8, 0.3, 1.0),
			Color(1.0, 0.35, 0.05, 0.8),
			Color(0.6, 0.08, 0.0, 0.0),
		]),
		PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	)
	material.turbulence_enabled = false
	return material


## Fumaça escura que cresce, sobe e some (mistura normal).
static func soot_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.gravity = Vector3(6, -34, 0)
	material.damping_min = 10.0
	material.damping_max = 30.0
	material.scale_min = 0.35
	material.scale_max = 0.6
	material.angle_min = -180.0
	material.angle_max = 180.0
	material.angular_velocity_min = -40.0
	material.angular_velocity_max = 40.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(1.0, 1.6))
	var scale_tex := CurveTexture.new()
	scale_tex.curve = curve
	material.scale_curve = scale_tex
	material.color_ramp = ramp(
		PackedColorArray([
			Color(0.35, 0.3, 0.28, 0.0),
			Color(0.24, 0.21, 0.2, 0.3),
			Color(0.16, 0.15, 0.15, 0.0),
		]),
		PackedFloat32Array([0.0, 0.25, 1.0])
	)
	return material


## Emissor com material compartilhado (não alocar material por tiro).
static func particles(material: ParticleProcessMaterial, amount: int, life: float, texture: Texture2D, additive: bool) -> GPUParticles2D:
	var emit := GPUParticles2D.new()
	emit.amount = amount
	emit.lifetime = life
	emit.texture = texture
	emit.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	emit.visibility_rect = Rect2(-260, -200, 520, 400)
	emit.local_coords = false
	emit.process_material = material
	if additive:
		emit.material = add_blend()
	return emit


## --- Partículas em pixel art dos golpes de Fogo do jogador (plano 2026-12-10-fogo-pixel-art) ---
## As de cima (spark_material, soot_material, particles) ficam para o Moltres, o acampamento e as arenas. Estas são
## quadradinhos de 1–2 pixels de arte (PX = 2 px de mundo), sem filtro, em mistura normal e com a paleta curta e dura dos
## shaders (fire_pixel.gdshaderinc): troca de tom em degraus, sem degradê nem brilho somado.

const PX := 2.0

static var _px_dot: Texture2D


## Textura de 1 pixel de arte (PX × PX px, branca).
static func px_dot() -> Texture2D:
	if _px_dot == null:
		var image := Image.create(int(PX), int(PX), false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_px_dot = ImageTexture.create_from_image(image)
	return _px_dot


## Rampa em degraus (cada cor vale até o próximo ponto).
static func px_ramp(stops: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture1D:
	var texture := ramp(stops, offsets)
	texture.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	return texture


## Faísca de 1 ou 2 pixels de arte: amarelo-claro → amarelo → laranja → vermelho e some.
static func px_spark_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.gravity = Vector3(0, -70, 0)
	material.damping_min = 20.0
	material.damping_max = 60.0
	material.scale_min = 1.0
	material.scale_max = 2.0
	material.color_ramp = px_ramp(
		PackedColorArray([
			Color(1.0, 0.96, 0.74, 1.0),
			Color(1.0, 0.8, 0.24, 1.0),
			Color(1.0, 0.47, 0.08, 1.0),
			Color(0.84, 0.17, 0.04, 1.0),
			Color(0.84, 0.17, 0.04, 0.0),
		]),
		PackedFloat32Array([0.0, 0.2, 0.45, 0.75, 0.92])
	)
	return material


## Fuligem: grãos de 1–2 pixels de arte em dois tons escuros que sobem e somem.
static func px_soot_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.gravity = Vector3(6, -34, 0)
	material.damping_min = 10.0
	material.damping_max = 30.0
	material.scale_min = 1.0
	material.scale_max = 2.0
	material.color_ramp = px_ramp(
		PackedColorArray([
			Color(0.33, 0.24, 0.22, 0.8),
			Color(0.23, 0.15, 0.15, 0.8),
			Color(0.23, 0.15, 0.15, 0.0),
		]),
		PackedFloat32Array([0.0, 0.4, 0.85])
	)
	return material


## Faíscas do fogo-fátuo em degraus: branco-ciano → ciano → azul → violeta e some.
static func px_wisp_spark_ramp() -> GradientTexture1D:
	return px_ramp(
		PackedColorArray([
			Color(0.88, 1.0, 1.0, 1.0),
			Color(0.45, 0.88, 1.0, 1.0),
			Color(0.3, 0.45, 1.0, 1.0),
			Color(0.42, 0.18, 0.85, 1.0),
			Color(0.42, 0.18, 0.85, 0.0),
		]),
		PackedFloat32Array([0.0, 0.2, 0.45, 0.75, 0.92])
	)


## Emissor de pixels (material compartilhado; não alocar material por tiro).
static func px_particles(material: ParticleProcessMaterial, amount: int, life: float) -> GPUParticles2D:
	var emit := GPUParticles2D.new()
	emit.amount = amount
	emit.lifetime = life
	emit.texture = px_dot()
	emit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emit.visibility_rect = Rect2(-260, -200, 520, 400)
	emit.local_coords = false
	emit.process_material = material
	return emit


## Faíscas do fogo-fátuo: branco → ciano → azul → violeta.
static func wisp_spark_ramp() -> GradientTexture1D:
	return ramp(
		PackedColorArray([
			Color(0.9, 1.0, 1.0, 1.0),
			Color(0.45, 0.85, 1.0, 1.0),
			Color(0.35, 0.4, 1.0, 0.8),
			Color(0.35, 0.1, 0.6, 0.0),
		]),
		PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	)
