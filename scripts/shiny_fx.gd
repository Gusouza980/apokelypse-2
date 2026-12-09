extends RefCounted

## Visual do Pokémon brilhante (plano docs/plans/2026-12-08-shinies.md, S7). Só desenho; nada mexe em estado de jogo nem sorteia com
## a RNG da simulação (as partículas usam a aleatoriedade própria do CPUParticles2D, que não entra na simulação).
## - `dress(enemy)`: o inimigo brilhante (UM nó WildEnemy, raro) ganha o brilho no material do sprite (shaders/shiny_glint.gdshader) e
##   um filho ShinyAura: halo azul-claro que respira com raios dourados e anel prismático (shaders/shiny_halo.gdshader, só TIME),
##   estrelinhas de 4 pontas que nascem em volta (um CPUParticles2D). A seta na borda da tela com ele fora da vista é da HUD
##   (hud_shiny_arrows.gd, plano 2026-12-08-melhorias-treinador, T2), que substituiu a seta de mundo deste arquivo.
## - `caught(tree, feet)`: rajada dourada e anel azul no lugar da captura (um nó ShinyBurst que se apaga sozinho em BURST_LIFE s,
##   mais luz e faíscas nos lotes FireFx e Parts).
## - `Stars.texture()`: a estrelinha de 4 pontas (branca, colorida pela rampa de quem usa), feita uma vez.

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const GLINT := preload("res://shaders/shiny_glint.gdshader")
const HALO := preload("res://shaders/shiny_halo.gdshader")
const BLUE := Color("9ae6ff") ## halo do web (enemy.js:1156)
const GOLD := Color("ffd86a")
const BODY := Vector2(0, -18) ## meio do corpo, acima dos pés
const HALO_EXTENT := Vector2(46, 46)
const BURST_EXTENT := Vector2(78, 78)
const BURST_LIFE := 0.9
const STAR_PX := 15 ## lado da textura da estrelinha

static var _glint: ShaderMaterial


## Liga o visual do brilhante no nó `enemy` (com o filho "Sprite"). Uma vez por nó.
static func dress(enemy: Node2D) -> void:
	if enemy == null or enemy.has_node("ShinyAura"):
		return
	var sprite := enemy.get_node_or_null("Sprite") as CanvasItem
	if sprite:
		sprite.material = glint_material()
	var aura := ShinyAura.new()
	aura.name = "ShinyAura"
	enemy.add_child(aura)


## Brilhos do Pokémon que o JOGADOR joga com o brilhante (plano 2026-12-08-shinies, pedido do dono: não só a paleta; sem halo): estrelinhas douradas
## que sobem do corpo e ficam para trás quando ele anda. Liga ou desliga o filho "ShinySparkles" de `host` (o nó do jogador ou o suporte do parceiro da fogueira).
static func dress_player(host: Node2D, on: bool, lift := BODY) -> void:
	if host == null:
		return
	var old := host.get_node_or_null("ShinySparkles")
	if not on:
		if old != null:
			old.queue_free()
		return
	if old != null:
		return
	var sparkles := PlayerSparkles.new()
	sparkles.name = "ShinySparkles"
	sparkles.position = lift
	host.add_child(sparkles)


## Material do brilho para sprites do mundo (PmdSprite: quadro de ~40 px de arte). Compartilhado: os parâmetros não mudam por nó.
static func glint_material() -> ShaderMaterial:
	if _glint == null:
		_glint = ShaderMaterial.new()
		_glint.shader = GLINT
		_glint.set_shader_parameter("span", 40.0)
		_glint.set_shader_parameter("pixel", 1.0)
	return _glint


## Material do brilho para um retrato de interface (TextureRect de `side` px, `art` px de tela por pixel de arte). Um por retrato.
static func glint_for_ui(side: float, art: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLINT
	m.set_shader_parameter("span", side)
	m.set_shader_parameter("pixel", art)
	m.set_shader_parameter("strength", 0.55)
	return m


## O brilhante foi capturado em `feet` (pés): clarão em estrela dourada, anel azul pelo chão, estrelinhas e faíscas.
static func caught(tree: SceneTree, feet: Vector2) -> void:
	if tree == null:
		return
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return
	var burst := ShinyBurst.new()
	burst.name = "ShinyBurst"
	world.add_child(burst)
	burst.global_position = feet
	var body := feet + BODY
	Fx.spawn(tree, Fx.L_FLASH, body, Vector2(130, 130), 0.4, Fx.LIGHT_ELECTRIC)
	Fx.spawn(tree, Fx.L_GROUND, feet, Vector2(220, 110), 0.8, Fx.LIGHT_ICE)
	Parts.burst(tree, Parts.SPARK, body, 14, 260.0, -PI * 0.5, TAU, GOLD, 2.0, 0.5, feet.y + 4.0)
	Parts.burst(tree, Parts.MOTE, body, 8, 120.0, -PI * 0.5, TAU, BLUE, 2.0, 0.7)
	Cam.kick_in(tree, 1.2)


## Estrelinha de 4 pontas e o jeito dela piscar, compartilhados pelo halo, pelo estouro e por quem usa de fora (ex.: o ícone).
class Stars:
	static var _star: ImageTexture

	## A estrelinha de 4 pontas (branca, com miolo e pontas finas), 15 × 15 px.
	static func texture() -> ImageTexture:
		if _star != null:
			return _star
		var img := Image.create(STAR_PX, STAR_PX, false, Image.FORMAT_RGBA8)
		var c := float(STAR_PX - 1) * 0.5
		for y in STAR_PX:
			for x in STAR_PX:
				var dx := absf(float(x) - c) / c
				var dy := absf(float(y) - c) / c
				# Braços em losango fino nos eixos e um miolo redondo.
				var arm := maxf(1.0 - dx - dy * 4.0, 0.0) + maxf(1.0 - dy - dx * 4.0, 0.0)
				var core := maxf(0.0, 1.0 - (dx * dx + dy * dy) * 6.0)
				var a := clampf(arm * 1.6 + core, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_star = ImageTexture.create_from_image(img)
		return _star


	## Rampa das estrelinhas: nascem douradas, passam pelo branco e somem em azul-claro.
	static func ramp() -> Gradient:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color(GOLD, 0.0), Color(1.0, 0.97, 0.85, 1.0), Color(BLUE, 0.9), Color(BLUE, 0.0)])
		return g


	## Tamanho ao longo da vida: abre, segura e fecha (o "piscar" da estrela).
	static func twinkle() -> Curve:
		var c := Curve.new()
		c.add_point(Vector2(0.0, 0.0))
		c.add_point(Vector2(0.3, 1.0))
		c.add_point(Vector2(0.6, 0.7))
		c.add_point(Vector2(1.0, 0.0))
		return c


## Halo e estrelinhas, filhos do brilhante (morrem com ele).
class ShinyAura:
	extends Node2D

	const SPARKLES := 9

	var _halo: Node2D
	var _sparkles: CPUParticles2D

	func _ready() -> void:
		_halo = Node2D.new()
		_halo.name = "Halo"
		_halo.z_index = -1
		var hm := ShaderMaterial.new()
		hm.shader = HALO
		hm.set_shader_parameter("mode", 0)
		hm.set_shader_parameter("extent", HALO_EXTENT)
		hm.set_shader_parameter("body", BODY)
		_halo.material = hm
		_halo.draw.connect(_draw_halo)
		add_child(_halo)
		_sparkles = CPUParticles2D.new()
		_sparkles.name = "Sparkles"
		_sparkles.z_index = 1
		_sparkles.texture = Stars.texture()
		_sparkles.amount = SPARKLES
		_sparkles.lifetime = 1.1
		_sparkles.preprocess = 1.1
		_sparkles.local_coords = false
		_sparkles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_sparkles.emission_rect_extents = Vector2(20, 22)
		_sparkles.position = BODY
		_sparkles.direction = Vector2(0, -1)
		_sparkles.spread = 40.0
		_sparkles.gravity = Vector2(0, -14)
		_sparkles.initial_velocity_min = 4.0
		_sparkles.initial_velocity_max = 14.0
		_sparkles.angle_min = -20.0
		_sparkles.angle_max = 20.0
		_sparkles.scale_amount_min = 0.55
		_sparkles.scale_amount_max = 1.1
		_sparkles.scale_amount_curve = Stars.twinkle()
		_sparkles.color_ramp = Stars.ramp()
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_sparkles.material = add
		add_child(_sparkles)

	func _draw_halo() -> void:
		_halo.draw_rect(Rect2(-HALO_EXTENT, HALO_EXTENT * 2.0), Color.WHITE)


## Estrelinhas que saem do corpo do Pokémon do jogador: mais soltas e mais lentas que as do selvagem, sem halo nem anel no chão.
class PlayerSparkles:
	extends CPUParticles2D

	func _ready() -> void:
		z_index = 1
		texture = Stars.texture()
		amount = 14
		lifetime = 1.3
		preprocess = 1.3
		local_coords = false ## ficam onde nasceram: o Pokémon anda e deixa um rastro de brilhos
		emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		emission_rect_extents = Vector2(16, 18)
		direction = Vector2(0, -1)
		spread = 60.0
		gravity = Vector2(0, -10)
		initial_velocity_min = 6.0
		initial_velocity_max = 18.0
		angle_min = -25.0
		angle_max = 25.0
		scale_amount_min = 0.5
		scale_amount_max = 1.2
		scale_amount_curve = Stars.twinkle()
		color_ramp = Stars.ramp()
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = add


## Estouro da captura: um quad com o shader do halo no modo 1 e uma rajada de estrelinhas; some sozinho.
class ShinyBurst:
	extends Node2D

	var _age := 0.0
	var _mat: ShaderMaterial
	var _flare: Node2D

	func _ready() -> void:
		z_index = 4
		_flare = Node2D.new()
		_mat = ShaderMaterial.new()
		_mat.shader = HALO
		_mat.set_shader_parameter("mode", 1)
		_mat.set_shader_parameter("extent", BURST_EXTENT)
		_mat.set_shader_parameter("body", BODY)
		_mat.set_shader_parameter("t", 0.0)
		_flare.material = _mat
		_flare.draw.connect(func() -> void: _flare.draw_rect(Rect2(-BURST_EXTENT, BURST_EXTENT * 2.0), Color.WHITE))
		add_child(_flare)
		var p := CPUParticles2D.new()
		p.texture = Stars.texture()
		p.one_shot = true
		p.explosiveness = 0.92
		p.amount = 22
		p.lifetime = 0.85
		p.position = BODY
		p.direction = Vector2(0, -1)
		p.spread = 180.0
		p.gravity = Vector2(0, 90)
		p.initial_velocity_min = 70.0
		p.initial_velocity_max = 190.0
		p.damping_min = 60.0
		p.damping_max = 120.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		p.scale_amount_curve = Stars.twinkle()
		p.color_ramp = Stars.ramp()
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = add
		add_child(p)
		p.emitting = true

	func _process(delta: float) -> void:
		_age += delta
		_mat.set_shader_parameter("t", _age / BURST_LIFE)
		if _age >= BURST_LIFE:
			queue_free()
