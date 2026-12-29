class_name BodyHalo
extends Sprite2D

## Contorno claro de 1 px de arte e o corpo do jogador a meia tinta, por cima da horda (Zona Safari, S2v, e Ilhas Espuma, S3v): no capim dourado o
## Charmander laranja sumia quando os inimigos o cobriam. O corpo de verdade continua no lugar dele na ordem de sempre.
## Só aparece quando algo na frente (inimigo, chefe, pedra do recinto, árvore, rocha) tampa parte do corpo: a conta soma as
## áreas cobertas LOOK vezes por segundo, liga acima de COVER_ON e desliga abaixo de COVER_OFF depois de HOLD s, com quatro
## degraus de alfa na entrada e na saída. Copia o quadro do PmdSprite de quem é filho.

const PixelIcon := preload("res://scripts/pixel_icon.gd")
const LINE := preload("res://shaders/body_halo.gdshader")

const LOOK := 1.0 / 15.0
const COVER_ON := 0.34 ## fração do corpo tampada
const COVER_OFF := 0.16
const HOLD := 0.25 ## s livre antes de sair: a horda anda e a borda não pisca
const FADE := 9.0 ## alfa por segundo (entra e sai em ~0,11 s)
const REACH := 110.0 ## px abaixo do pé do jogador em que ainda cabe o pé de quem o tampa (o Onix é o mais alto)
const ROCK := Vector2(44.0, 120.0) ## o mesmo, da pilha de pedras do recinto
const CROWD_R := 190.0 ## px em volta em que se conta a horda (Estrada Vitória)
const CROWD_ON := 5
const SAMPLES := 9 ## pontos do corpo lidos na textura de profundidade do cenário

var _body: PmdSprite
var _horde: HordeSystem
var _near := PackedInt32Array()
var _look := 0.0
var _hold := 0.0
var _alpha := 0.0
var _flag: Sprite2D ## só na Estrada Vitória
var _crowd := 0
var _clock := 0.0
var _top_of: Texture2D
var _top_y := 0.0


static func attach(body: PmdSprite) -> void:
	var h := BodyHalo.new()
	h.name = "BodyHalo"
	h._body = body
	body.add_child(h)


func _ready() -> void:
	z_as_relative = false
	z_index = 2 # acima de quem anda (0 e 1), abaixo dos efeitos de golpe (3+)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = false
	region_enabled = true
	var mat := ShaderMaterial.new()
	mat.shader = LINE
	if SiteTheme.current().site == SeafoamLayout.SITE:
		# Gelo e espuma são brancos e a horda é azul: aqui o fio é da cor da luz da subida e o corpo aparece quase inteiro.
		mat.set_shader_parameter("line", Color(1.0, 0.90, 0.42, 1.0))
		mat.set_shader_parameter("ghost", 0.86)
	elif SiteTheme.current().site in [CeladonLayout.SITE, FuchsiaLayout.SITE]:
		# Gramado verde, flor rosa e roxa, cascalho creme; em Fuchsia, brejo escuro, telha azul e musgo malva: o fio é amarelo-claro, com o corpo quase inteiro.
		mat.set_shader_parameter("line", Color(1.0, 0.95, 0.55, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site in [SproutLayout.SITE, AlphLayout.SITE]:
		# Madeira, lanternas e arenito são cor de âmbar: o fio é branco e o corpo aparece quase inteiro.
		mat.set_shader_parameter("line", Color(1.0, 0.98, 0.92, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site == VioletLayout.SITE:
		# Madeira clara e céu: o fio é violeta escuro, a cor do beiral.
		mat.set_shader_parameter("line", Color(0.17, 0.10, 0.42, 1.0))
		mat.set_shader_parameter("ghost", 0.92)
	elif SiteTheme.current().site == GoldenrodLayout.SITE:
		# Rosa, roxo e néon por toda parte: o fio é verde-água claro, a única cor que as lojas quase não usam.
		mat.set_shader_parameter("line", Color(0.62, 1.0, 0.78, 1.0))
		mat.set_shader_parameter("ghost", 0.92)
	elif SiteTheme.current().site == EcruteakLayout.SITE:
		# Penumbra azul, velas âmbar e cortina carmim: o fio é ciano claro, que o teatro não usa.
		mat.set_shader_parameter("line", Color(0.55, 1.0, 0.98, 1.0))
		mat.set_shader_parameter("ghost", 0.92)
	elif SiteTheme.current().site == CianwoodLayout.SITE:
		# Rocha, cedro e bambu são ocres e verdes, a água é ciano: o fio é rosa vivo, que o dojo não usa.
		mat.set_shader_parameter("line", Color(1.0, 0.62, 0.90, 1.0))
		mat.set_shader_parameter("ghost", 0.92)
	elif SiteTheme.current().site == AzaleaLayout.SITE:
		# Seda e ladrilho são claros e a mata é verde: o fio é laranja, que não existe na estufa.
		mat.set_shader_parameter("line", Color(1.0, 0.72, 0.32, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site == MahoganyLayout.SITE:
		# Mogno vermelho, neve e gelo azul: o fio é verde-limão, que a casa não usa.
		mat.set_shader_parameter("line", Color(0.80, 1.0, 0.45, 1.0))
		mat.set_shader_parameter("ghost", 0.92)
	elif SiteTheme.current().site == BlackthornLayout.SITE:
		# Pedra lilás, lava coral e água azul: o fio é marfim, com o fantasma cheio.
		mat.set_shader_parameter("line", Color(1.0, 0.96, 0.80, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site == SilverLayout.SITE:
		# Neve clara de todo tom: o fio é azul-noite cheio, que só o corpo do jogador tem.
		mat.set_shader_parameter("line", Color(0.10, 0.12, 0.42, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site == OlivineLayout.SITE:
		# Azul de noite e ouro do facho: o fio é coral, que só o corpo do jogador tem.
		mat.set_shader_parameter("line", Color(1.0, 0.50, 0.44, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site == BurnedLayout.SITE:
		# Tudo é cinza e azul de chuva: o fio é âmbar, que só o corpo do jogador tem.
		mat.set_shader_parameter("line", Color(1.0, 0.80, 0.36, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site == RageLayout.SITE:
		# Água, areia molhada e chuva são frias; o vermelho é da Equipe Rocket: o fio é amarelo-claro.
		mat.set_shader_parameter("line", Color(1.0, 0.90, 0.46, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site == WhirlLayout.SITE:
		# Rocha violeta, água e limo que brilha: o fio é laranja-claro, que só o corpo do jogador tem.
		mat.set_shader_parameter("line", Color(1.0, 0.74, 0.40, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site == BellLayout.SITE:
		# Bordo, bronze e palha são quentes; a laca e a laje são verde-petróleo: o fio é branco-gelo.
		mat.set_shader_parameter("line", Color(0.90, 0.98, 1.0, 1.0))
		mat.set_shader_parameter("ghost", 0.9)
	elif SiteTheme.current().site == VictoryLayout.SITE:
		# Pedra e brasa são quentes como o Charmander, há Charmanders na horda, o escudo dela é ciano e o reforço, dourado: o fio
		# é branco, o corpo aparece inteiro e a flâmula da Liga paira sobre ele. Liga com gente em volta, não só quando tampado.
		mat.set_shader_parameter("line", Color(1.0, 0.98, 0.92, 1.0))
		mat.set_shader_parameter("ghost", 1.0)
		_flag = Sprite2D.new()
		_flag.name = "Flag"
		_flag.texture = PixelIcon.texture("league_flag")
		_flag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_flag)
	material = mat
	_near.resize(64)
	visible = false


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		var part := covered()
		# na arena do Moltres (fogo por toda parte) o destaque fica ligado a luta inteira
		if (_flag != null and (_crowd >= CROWD_ON or get_tree().get_first_node_in_group(&"pyre_arena") != null)) or part >= COVER_ON or (_hold > 0.0 and part >= COVER_OFF):
			_hold = HOLD
	_hold = maxf(0.0, _hold - delta)
	_alpha = move_toward(_alpha, 1.0 if _hold > 0.0 else 0.0, delta * FADE)
	visible = _alpha > 0.0
	if not visible:
		return
	self_modulate.a = ceilf(_alpha * 4.0) / 4.0
	if texture != _body.texture:
		texture = _body.texture
	if region_rect != _body.region_rect:
		region_rect = _body.region_rect
		(material as ShaderMaterial).set_shader_parameter("frame", Vector4(region_rect.position.x, region_rect.position.y, region_rect.end.x, region_rect.end.y))
	offset = _body.offset
	if _flag != null:
		# Balança em passos de 1 px de arte, acima do quadro de Idle mais alto da espécie.
		_clock = fmod(_clock + delta, 1.0)
		_flag.position = Vector2(offset.x + floorf(region_rect.size.x * 0.5) + 0.5, _top() - 7.0 + (1.0 if _clock < 0.5 else 0.0))


## Alto do corpo em px de arte, do nó do sprite para cima (negativo). Lido uma vez por folha.
func _top() -> float:
	if _top_of != texture:
		_top_of = texture
		var used := texture.get_image().get_region(Rect2i(region_rect)).get_used_rect()
		_top_y = offset.y + float(used.position.y)
	return _top_y


## Fração do corpo (0 a 1 ou mais, somando quem se sobrepõe) tampada por quem tem o pé na frente do pé do jogador.
func covered() -> float:
	var foot := (_body.get_parent() as Node2D).global_position
	var half := _body.region_rect.size.x * absf(_body.scale.x) * 0.26
	var tall := _body.region_rect.size.y * absf(_body.scale.y) * 0.5
	var sum := 0.0
	if _horde == null or not is_instance_valid(_horde):
		_horde = get_tree().get_first_node_in_group("horde") as HordeSystem
	if _horde != null and _horde.count > 0:
		# a altura de cada espécie é a do próprio sprite (HordeRender._species_top, px de arte = 2 px de mundo)
		var tops: PackedFloat32Array = _horde.renderer.get("_species_top") if _horde.renderer != null else PackedFloat32Array()
		_crowd = _horde.grid.query_circle(foot, CROWD_R, _near) if _flag != null else 0
		var n := _horde.grid.query_circle(foot + Vector2(0.0, REACH * 0.5), half + REACH * 0.5, _near)
		for k in n:
			var i := _near[k]
			if i < _horde.count and (_horde.flags[i] & HordeSystem.FLAG_DEAD) == 0:
				var h := (tops[_horde.species[i]] if _horde.species[i] < tops.size() else 19.0) * 2.0
				sum += _overlap(_horde.pos[i] - foot, Vector2(h * 0.42, h * 0.9), half, tall)
	for b: Node2D in get_tree().get_nodes_in_group("boss"):
		if b.visible:
			var rad := float(b.get("radius")) if b.get("radius") != null else 24.0
			sum += _overlap(b.global_position - foot, Vector2(rad * 1.1, rad * 2.4), half, tall, b.z_index > 0)
	for b: Node2D in get_tree().get_nodes_in_group("arena_block"):
		sum += _overlap(b.global_position - foot, ROCK, half, tall)
	return sum + _scenery(foot, half, tall)


## Parte do corpo (retângulo de meia largura `half` e altura `tall` acima do pé) dentro do de alguém com o pé em `d`.
## `over`: desenhado por cima em qualquer posição (chefes e selvagens em nó têm z 1; o jogador, 0).
func _overlap(d: Vector2, size: Vector2, half: float, tall: float, over: bool = false) -> float:
	if d.y <= 1.0 and not over:
		return 0.0 # atrás ou na mesma linha
	var w := minf(half, d.x + size.x) - maxf(-half, d.x - size.x)
	var h := minf(tall, size.y - d.y) - maxf(0.0, -d.y) # acima do pé do jogador: do pé de quem tampa até o topo dele
	return maxf(0.0, w) * maxf(0.0, h) / maxf(1.0, half * 2.0 * tall)


## Árvores e rochas: os mesmos códigos da textura de profundidade que o shader do corpo lê (relief_depth.gdshaderinc). O
## capim (canal G) não conta: ele só vela a metade de baixo.
func _scenery(foot: Vector2, half: float, tall: float) -> float:
	var img := Obstacles.relief.depth if Obstacles.relief != null and not Obstacles.relief.suspended else null
	if img == null:
		return 0.0
	var hit := 0
	for k in SAMPLES:
		var at := foot + Vector2(float(k % 3 - 1) * half * 0.7, -tall * (0.15 + 0.35 * float(k / 3)))
		var ap := Vector2i((at * 0.5).floor())
		var c := img.get_pixel(posmod(ap.x, img.get_width()), posmod(ap.y, img.get_height()))
		if c.r8 > 0 and c.g < 0.5 and float(ap.y + c.r8 - 1) * 2.0 > foot.y:
			hit += 1
	return float(hit) / float(SAMPLES)
