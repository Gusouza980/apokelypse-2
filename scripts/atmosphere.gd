extends Node2D

const Vfx := preload("res://scripts/fire_vfx.gd")

## Ar da clareira (plano 2026-11-29-visual-cenario, 2.4): pólen e fachos de sol presos à câmera;
## folhas caindo das copas, névoa sobre os lagos e vaga-lumes emitidos de pontos fixos do mapa
## (um emissor por efeito, sem nó por peça). Não altera o controle. Mapa infinito (plano 2026-12-08-mapa-infinito):
## os pontos de emissão são os da janela do ClearingMap (que tem a mesma área do mapa antigo, então a densidade
## fica igual) e são trocados quando ela anda (`atmo_version`).

const PX := 2
const CameraFollow := preload("res://scripts/camera_follow.gd")
## Folga do pólen além da vista e da área visível das partículas além da emissão, px de mundo.
const POLLEN_PAD := Vector2(75, 62)
const POLLEN_BLEED := Vector2(60, 80)
## Fachos de sol em relação ao centro da tela.
const SHAFTS: Array[Vector2] = [Vector2(-330, -250), Vector2(-60, -290), Vector2(250, -240)]

var _pollen: GPUParticles2D
var _shafts: Node2D
var _leaf_fx: GPUParticles2D
var _mist_fx: GPUParticles2D
var _fly_fx: Array[GPUParticles2D] = []
var _map: Node
var _seen := -1
## Tema do local (plano kanto K2): pólen, fachos, neblina e esporos (SiteTheme `air`).
var _theme: SiteTheme
var _fog: Polygon2D
var _fog_mat: ShaderMaterial
var _spores: Array[GPUParticles2D] = []
var _player: Node2D
const FOG_SHADER := preload("res://shaders/forest_air.gdshader")


func _ready() -> void:
	z_index = 4
	_theme = SiteTheme.current()
	_pollen = _make_pollen()
	_pollen.amount = maxi(1, _theme.pollen)
	_pollen.emitting = _theme.pollen > 0
	_pollen.visible = _theme.pollen > 0
	_leaves()
	_mist()
	_fireflies()
	_make_shafts()
	if _theme.spores > 0:
		_make_spores()
	if _theme.fog > 0.0:
		_make_fog()
	_fit_pollen()
	get_viewport().size_changed.connect(_fit_pollen)
	# O mapa (irmão anterior) já montou a janela inicial: os pontos entram antes do primeiro quadro, com o preprocess.
	_map = get_tree().get_first_node_in_group("clearing_map")
	if _map != null:
		_seen = int(_map.get("atmo_version"))
		_refill()


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var focus := cam.get_screen_center_position()
	_pollen.global_position = focus
	_shafts.global_position = focus
	for p in _spores:
		p.global_position = focus
	if _fog != null:
		_fog.global_position = focus
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node2D
		_fog_mat.set_shader_parameter("player", _player.global_position if _player != null else focus)
	if not is_instance_valid(_map):
		_map = get_tree().get_first_node_in_group("clearing_map")
	if _map != null and int(_map.get("atmo_version")) != _seen:
		_seen = int(_map.get("atmo_version"))
		_refill()


## Troca os pontos de emissão pelos da janela atual do mapa.
func _refill() -> void:
	var area: Rect2 = _map.call("window_rect")
	_set_spots(_leaf_fx, _map.call("atmo_spots", "leaf"), area)
	_set_spots(_mist_fx, _map.call("atmo_spots", "mist"), area)
	var fly: PackedVector2Array = _map.call("atmo_spots", "fly")
	for p in _fly_fx:
		_set_spots(p, fly, area)


func _set_spots(particles: GPUParticles2D, spots: PackedVector2Array, area: Rect2) -> void:
	var material := particles.process_material as ParticleProcessMaterial
	particles.visibility_rect = area
	particles.emitting = not spots.is_empty()
	if spots.is_empty():
		return
	material.emission_point_texture = _points(spots)
	material.emission_point_count = spots.size()


## A caixa do pólen acompanha o mundo à vista (muda com a proporção da janela).
func _fit_pollen() -> void:
	var view := get_viewport().get_visible_rect().size
	var ext := view / CameraFollow.zoom_for(view) * 0.5 + POLLEN_PAD
	(_pollen.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(ext.x, ext.y, 1.0)
	var seen := ext + POLLEN_BLEED
	_pollen.visibility_rect = Rect2(-seen, seen * 2.0)
	for p in _spores:
		(p.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(ext.x, ext.y, 1.0)
		p.visibility_rect = Rect2(-seen, seen * 2.0)
	if _fog != null:
		var half := view / CameraFollow.zoom_for(view) * 0.5 + POLLEN_PAD
		_fog.polygon = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])


## Quadradinho branco de 1 px de arte (2×2 px de mundo), para partículas nítidas.
func _dot() -> ImageTexture:
	var image := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


func _fade(peak: float) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, peak), Color(1, 1, 1, peak), Color(1, 1, 1, 0)])
	var tex := GradientTexture1D.new()
	tex.gradient = gradient
	return tex


## Textura de pontos de emissão (posições relativas ao emissor, que fica na origem do mundo). RGF = 2 floats de 32
## bits por texel, o mesmo formato de um PackedVector2Array: os bytes vão direto, sem laço.
func _points(spots: PackedVector2Array) -> ImageTexture:
	var image := Image.create_from_data(spots.size(), 1, false, Image.FORMAT_RGF, spots.to_byte_array())
	return ImageTexture.create_from_image(image)


## Emissor por pontos, ainda sem pontos (vêm do mapa em _refill).
func _world_emitter() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	return material


func _make_pollen() -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = "Pollen"
	particles.amount = 90
	particles.lifetime = 8.0
	particles.preprocess = 6.0
	particles.local_coords = false
	particles.texture = _dot()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.direction = Vector3(0.6, -0.4, 0)
	material.spread = 60.0
	material.initial_velocity_min = 4.0
	material.initial_velocity_max = 14.0
	material.gravity = Vector3(5, -1, 0)
	material.color = Color(1.0, 0.95, 0.74)
	material.alpha_curve = _fade(0.55)
	particles.process_material = material
	add_child(particles)
	return particles


## Folha virando no ar: 4 quadros de 5×5 px de arte, em tons de cinza (a cor vem da rampa).
func _leaf_strip() -> ImageTexture:
	var image := Image.create(20, 5, false, Image.FORMAT_RGBA8)
	var hi := Color(1, 1, 1)
	var lo := Color(0.62, 0.62, 0.62)
	var frames := [
		[Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 3)],
		[Vector2i(1, 3), Vector2i(2, 2), Vector2i(3, 1), Vector2i(2, 3), Vector2i(3, 2)],
		[Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3)],
		[Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(1, 2), Vector2i(2, 3)],
	]
	for f in frames.size():
		var pts: Array = frames[f]
		for i in pts.size():
			var p: Vector2i = pts[i]
			image.set_pixel(f * 5 + p.x, p.y, hi if i < 3 else lo)
	return ImageTexture.create_from_image(image)


## Pontos (clearing_map._stamp): 4 por árvore em volta da copa, por hash do tile.
func _leaves() -> void:
	var particles := GPUParticles2D.new()
	particles.name = "Leaves"
	particles.amount = 160
	particles.lifetime = 6.0
	particles.preprocess = 6.0
	particles.emitting = false
	particles.texture = _leaf_strip()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var canvas := CanvasItemMaterial.new()
	canvas.particles_animation = true
	canvas.particles_anim_h_frames = 4
	canvas.particles_anim_v_frames = 1
	canvas.particles_anim_loop = true
	particles.material = canvas
	var material := _world_emitter()
	material.direction = Vector3(1, 0.4, 0)
	material.spread = 40.0
	material.initial_velocity_min = 4.0
	material.initial_velocity_max = 12.0
	material.gravity = Vector3(6, 13, 0)
	material.scale_min = float(PX)
	material.scale_max = float(PX)
	material.anim_speed_min = 4.0
	material.anim_speed_max = 9.0
	var tones := Gradient.new()
	tones.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
	tones.colors = PackedColorArray([Color("#3f8a3a"), Color("#64b252"), Color("#c9b347"), Color("#d27a3a")])
	var ramp := GradientTexture1D.new()
	ramp.gradient = tones
	material.color_initial_ramp = ramp
	material.alpha_curve = _fade(1.0)
	particles.process_material = material
	add_child(particles)
	_leaf_fx = particles


## Pontos: o centro de cada tile de lago.
func _mist() -> void:
	var particles := GPUParticles2D.new()
	particles.name = "Mist"
	particles.z_as_relative = false
	particles.z_index = -2
	particles.amount = 120
	particles.lifetime = 7.0
	particles.preprocess = 7.0
	particles.emitting = false
	particles.texture = Vfx.tex("res://assets/vfx/smoke.png")
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var material := _world_emitter()
	material.direction = Vector3(1, -0.3, 0)
	material.spread = 50.0
	material.initial_velocity_min = 3.0
	material.initial_velocity_max = 9.0
	material.gravity = Vector3(2, -3, 0)
	material.scale_min = 0.8
	material.scale_max = 1.5
	material.color = Color(0.82, 0.9, 0.95)
	material.alpha_curve = _fade(0.09)
	particles.process_material = material
	add_child(particles)
	_mist_fx = particles


## Pontos: 2 por árvore e por chão com lago logo acima (margem).
func _fireflies() -> void:
	var particles := GPUParticles2D.new()
	particles.name = "Fireflies"
	particles.amount = 110
	particles.lifetime = 7.0
	particles.preprocess = 7.0
	particles.emitting = false
	particles.texture = _dot()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.material = Vfx.add_blend()
	particles.light_mask = Vfx.LIGHT_MASK_ADDITIVE
	var material := _world_emitter()
	material.direction = Vector3(0, -1, 0)
	material.spread = 180.0
	material.initial_velocity_min = 3.0
	material.initial_velocity_max = 10.0
	material.gravity = Vector3(0, -1.5, 0)
	material.turbulence_enabled = true
	material.turbulence_noise_strength = 6.0
	material.turbulence_noise_scale = 3.0
	material.turbulence_influence_min = 0.05
	material.turbulence_influence_max = 0.12
	material.color = Color(1.0, 0.95, 0.45)
	# Pisca: acende e apaga duas vezes na vida.
	var blink := Gradient.new()
	blink.offsets = PackedFloat32Array([0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 1.0])
	blink.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.15), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var curve := GradientTexture1D.new()
	curve.gradient = blink
	material.alpha_curve = curve
	particles.process_material = material
	# Semente fixa: o halo (cópia abaixo) nasce nos mesmos lugares que o ponto.
	particles.use_fixed_seed = true
	particles.seed = 4242
	add_child(particles)
	# Halo suave em volta de cada vaga-lume: o mesmo emissor com textura de brilho.
	var glow := particles.duplicate() as GPUParticles2D
	glow.name = "FireflyGlow"
	glow.texture = Vfx.tex("res://assets/vfx/glow.png")
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var glow_mat := material.duplicate() as ParticleProcessMaterial
	glow_mat.scale_min = 0.16
	glow_mat.scale_max = 0.16
	glow_mat.color = Color(0.85, 1.0, 0.35, 0.35)
	glow.process_material = glow_mat
	add_child(glow)
	_fly_fx = [particles, glow]


func _make_shafts() -> void:
	_shafts = Node2D.new()
	_shafts.name = "Shafts"
	add_child(_shafts)
	var texture := Vfx.tex("res://assets/vfx/shaft.png")
	for i in SHAFTS.size():
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.material = Vfx.add_blend()
		sprite.light_mask = Vfx.LIGHT_MASK_ADDITIVE
		sprite.position = SHAFTS[i]
		sprite.rotation = -0.35 + float(i) * 0.18
		sprite.scale = Vector2(1.6, 2.2)
		sprite.modulate = Color(1, 0.95, 0.8, _theme.shafts)
		sprite.name = "Shaft%d" % i
		_shafts.add_child(sprite)


# ---------------- mata (Floresta de Viridian, plano kanto K2)

## Neblina: um quad do tamanho da vista com forest_air.gdshader, por cima do mundo e embaixo da HUD.
func _make_fog() -> void:
	_fog = Polygon2D.new()
	_fog.name = "ForestFog"
	_fog_mat = ShaderMaterial.new()
	_fog_mat.shader = FOG_SHADER
	_fog_mat.set_shader_parameter("fog_color", _theme.fog_color)
	_fog_mat.set_shader_parameter("fog_alpha", _theme.fog)
	_fog_mat.set_shader_parameter("clear_r", _theme.fog_clear)
	_fog.material = _fog_mat
	add_child(_fog)


## Esporos: pontinhos que brilham e sobem devagar, presos à vista como o pólen, com um halo suave (o mesmo emissor
## com a textura de brilho, como os vaga-lumes).
func _make_spores() -> void:
	var particles := GPUParticles2D.new()
	particles.name = "Spores"
	particles.amount = _theme.spores
	particles.lifetime = 9.0
	particles.preprocess = 8.0
	particles.local_coords = false
	particles.texture = _dot()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.material = Vfx.add_blend()
	particles.light_mask = Vfx.LIGHT_MASK_ADDITIVE
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.direction = Vector3(0.3, -1.0, 0)
	material.spread = 50.0
	material.initial_velocity_min = 3.0
	material.initial_velocity_max = 9.0
	material.gravity = Vector3(2.0, -2.5, 0)
	material.turbulence_enabled = true
	material.turbulence_noise_strength = 4.0
	material.turbulence_noise_scale = 4.0
	material.turbulence_influence_min = 0.04
	material.turbulence_influence_max = 0.1
	material.color = _theme.spore_color
	material.alpha_curve = _fade(0.85)
	particles.process_material = material
	particles.use_fixed_seed = true
	particles.seed = 5151
	add_child(particles)
	var glow := particles.duplicate() as GPUParticles2D
	glow.name = "SporeGlow"
	glow.texture = Vfx.tex("res://assets/vfx/glow.png")
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var glow_mat := material.duplicate() as ParticleProcessMaterial
	glow_mat.scale_min = 0.12
	glow_mat.scale_max = 0.12
	glow_mat.color = Color(_theme.spore_color, 0.3)
	glow.process_material = glow_mat
	add_child(glow)
	_spores = [particles, glow]
