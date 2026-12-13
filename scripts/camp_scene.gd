extends Node2D

## Cenário do acampamento da tela inicial (plano acampamento-inicio).
## Cada aba do menu é um lugar; a câmera desliza até ele. Só peças únicas, nada de massa.
## O chão é o terrain.gdshader da clareira (o claro de terra do centro vira o acampamento),
## a mata em volta usa as árvores de tree_painter.gd e as peças vêm de assets/camp
## (tools/paint_camp.gd).

## Clique numa peça do cenário: `tab` é o lugar mais perto; `action` é o que a peça abre
## direto ("dex", "gacha") ou vazio.
signal prop_clicked(tab: String, action: String)

const PmdSprite := preload("res://scripts/pmd_sprite.gd")
const ClearingMap := preload("res://scripts/clearing_map.gd")
const ShinyFx := preload("res://scripts/shiny_fx.gd")
const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
const TREE_SHADER := preload("res://shaders/tree_sway.gdshader")
const Vfx := preload("res://scripts/fire_vfx.gd")

const PX := 2.0 ## 1 px de arte = 2 px de mundo, como no jogo web
const TILE := 32
## Mapa do acampamento em tiles: 64 × 40 centrado na origem (cobre o que a câmera alcança).
const HALF_X := 32
const HALF_Y := 20
## Elipse da clareira em tiles: dentro dela não nasce árvore nem rocha.
const CLEAR_RX := 12.5
const CLEAR_RY := 8.0
const TREE_DENSITY := 0.34
const PLACE_ROOM := 150.0 ## px de mundo livres em volta do centro de cada lugar
const ROCK_CHANCE := 0.1
const POND := Vector2(-12.0, -6.5)
const POND_R := Vector2(3.2, 2.0)

## Centro de cada lugar, em px de mundo; é para onde a câmera olha.
const PLACES := {
	"play": Vector2(0, 20),
	"collection": Vector2(-235, -70),
	"progress": Vector2(245, -85),
	"market": Vector2(-235, 140),
	"journal": Vector2(240, 140),
}
## Abas que já abrem algo. As outras ganham a placa "Em breve".
const OPEN_PLACES: Array[String] = ["play", "collection", "progress", "market", "journal"]
## Peças: textura, pé (px de mundo) e espelhar.
const PROPS: Array[Dictionary] = [
	{"tex": "campfire", "at": Vector2(0, 44)},
	{"tex": "log_seat", "at": Vector2(4, -6)},
	{"tex": "log_seat", "at": Vector2(98, 52), "flip": true},
	{"tex": "book_stump", "at": Vector2(-262, -44)},
	{"tex": "gacha_machine", "at": Vector2(-196, -52)},
	{"tex": "barrel", "at": Vector2(-300, -56)},
	{"tex": "tent_research_open", "at": Vector2(245, -48)},
	{"tex": "crate", "at": Vector2(312, -40)},
	{"tex": "crate", "at": Vector2(326, -58)},
	{"tex": "barrel", "at": Vector2(180, -44)},
	{"tex": "stall_kecleon", "at": Vector2(-235, 178)},
	{"tex": "crate", "at": Vector2(-316, 176)},
	{"tex": "notice_board", "at": Vector2(240, 176)},
	{"tex": "barrel", "at": Vector2(294, 174)},
]
## Olhos na mata (T7): pares que abrem, piscam e somem na borda escura, longe do fogo.
const RING_STEPS := 48
const EYE_PAIRS := 6
const EYE_SEED := 99
const EYE_OPEN := Vector2(1.4, 3.2) ## s abertos (mín., máx.)
const EYE_SHUT := Vector2(3.0, 9.0) ## s sumidos
const EYE_BLINK := 0.12
const EYE_GAP := 8.0 ## px de mundo entre os dois olhos
const EYE_SIZE := Vector2(6, 4) ## 3 × 2 px de arte
const EYE_DARK := 330.0 ## px do fogo: fora da luz forte
const EYE_PLACE_GAP := 120.0 ## px dos centros dos lugares
const EYE_NOWHERE := Vector2(1.0e6, 1.0e6) ## sem canto escuro à vista: fica fechado
const PANEL_SPACE := 470.0 ## px de tela da borda esquerda do painel da aba até a borda direita
const EYE_COLORS: Array[Color] = [Color(2.4, 2.1, 0.5), Color(2.6, 0.6, 0.4), Color(1.2, 2.4, 2.4)]
## Peças que abrem uma tela direto ao clicar.
const PROP_ACTIONS := {"book_stump": "dex", "gacha_machine": "gacha", "tent_research_open": "upgrades", "stall_kecleon": "shop"}
## Placa "Em breve" de cada lugar fechado (pé, px de mundo).
const SIGNS := {}
## O painel da aba ocupa a direita da tela; o lugar fica no meio do espaço livre à esquerda.
const PANEL_SHIFT := Vector2(220, 0)
const ZOOM_PLAY := 1.0
## Zoom inteiro em px de tela por px de arte (1 → 2; 2 → 4), para os pixels saírem iguais.
const ZOOM_PLACE := 2.0
const MOVE_TIME := 0.45
const PARTNER_SPOT := Vector2(-50, 50)

## Noite (T3). O CanvasModulate só tinge o mundo; a UI fica em CanvasLayer própria.
const NIGHT := Color(0.32, 0.36, 0.56)
const FIRE_AT := Vector2(0, 32) ## base da chama, logo acima do pé da fogueira
const FIRE_COLOR := Color(1.0, 0.6, 0.28)
const FIRE_ENERGY := 1.35
const FIRE_REACH := 2.9 ## escala da textura de luz (256 px): ~370 px de raio
const FLICKER := 0.22 ## quanto a energia varia com o ruído
## Sombras da fogueira desenhadas no chão (não as do Light2D, que vão até a borda da luz e
## viravam cunhas pretas enormes com a luz tão perto das peças): elipse que sai do pé para
## longe do fogo, mais longa e mais fraca quanto mais longe.
const SHADOW_LEN := Vector2(14.0, 46.0) ## comprimento perto / longe, px de mundo
const SHADOW_FADE := 380.0 ## distância em que a sombra some
const GACHA_GLOW := Vector2(-196, -88)
## Lampião dentro da tenda de pesquisa aberta (px de arte 28,16 da textura de 56 × 46).
const TENT_LAMP := Vector2(245, -106)
## Brilho do mural quando há prêmio do Diário esperando.
const BOARD_GLOW := Vector2(240, 140)
## Linha da folha SpriteCollab: 0 baixo, 1 baixo-direita, 2 direita (pmd_sprite.gd).
const PARTNER_FACING := 1
const HOP_PX := 10.0
const HOP_TIME := 0.32

var _camera: Camera2D
var _tween: Tween
var _partner: PmdSprite
var _actors: Node2D
var _marks: Node2D
var _font: Font
var _focus := "play"
var _tree_mat: ShaderMaterial
var _fire_light: PointLight2D
var _noise: FastNoiseLite
var _clock := 0.0
var _partner_dex := -1
var _partner_hops := 0
## Pé e meia largura (px de mundo) de quem faz sombra no chão.
var _casters: Array[Vector3] = []
var _clickable: Array[Sprite2D] = []
var _board: Sprite2D
var _board_light: PointLight2D
## Imagem de cada textura clicável, lida uma vez (o teste de pixel roda a cada movimento do mouse).
var _images: Dictionary = {}
var _hover := ""
var _eyes: Node2D
var _eye_at := PackedVector2Array()
var _eye_clock := PackedFloat32Array() ## tempo até a próxima troca de estado
var _eye_open := PackedByteArray()
var _eye_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_font = load("res://assets/fonts/Silkscreen-Bold.ttf")
	_build_ground()
	_marks = Node2D.new()
	_marks.name = "Marcas"
	_marks.z_index = -3
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	_actors = Node2D.new()
	_actors.name = "Pecas"
	_actors.y_sort_enabled = true
	add_child(_actors)
	_build_trees()
	_build_props()
	var holder := Node2D.new()
	holder.name = "Parceiro"
	holder.position = PLACES["play"] + PARTNER_SPOT
	_actors.add_child(holder)
	_partner = PmdSprite.new()
	holder.add_child(_partner)
	_casters.append(Vector3(holder.position.x, holder.position.y, 16.0))
	_build_night()
	_build_eyes()
	_camera = Camera2D.new()
	_camera.name = "Camera"
	add_child(_camera)
	_camera.make_current()
	focus("play", true)


func _process(delta: float) -> void:
	if _partner:
		_partner.advance(delta)
	_clock += delta
	# Tremor da fogueira: ruído suave (com seed) em energia e alcance.
	var n := _noise.get_noise_1d(_clock * 9.0)
	var m := _noise.get_noise_1d(_clock * 3.0 + 100.0)
	_fire_light.energy = FIRE_ENERGY + n * FLICKER
	_fire_light.texture_scale = FIRE_REACH * (1.0 + m * 0.05)
	_fire_light.offset = Vector2(n * 2.0, m * 2.0)
	_tick_eyes(delta)
	_marks.queue_redraw()


## Leva a câmera até o lugar da aba. `instant` pula a animação (abertura da tela, testes).
func focus(tab: String, instant: bool = false) -> void:
	if not PLACES.has(tab):
		return
	_focus = tab
	var target := camera_target()
	var zoom := _zoom_for(tab)
	if _tween:
		_tween.kill()
	if instant:
		_camera.position = target
		_camera.zoom = Vector2(zoom, zoom)
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_camera, "position", target, MOVE_TIME)
	_tween.tween_property(_camera, "zoom", Vector2(zoom, zoom), MOVE_TIME)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_at(get_global_mouse_position())
		return
	var press := event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT:
		return
	if click_at(get_global_mouse_position()):
		get_viewport().set_input_as_handled()


## Acha a peça sob `world` (a da frente ganha) e avisa. Devolve se acertou alguma.
func click_at(world: Vector2) -> bool:
	var hit := _prop_at(world)
	if hit == null:
		return false
	prop_clicked.emit(nearest_place(hit.position), str(PROP_ACTIONS.get(str(hit.get_meta("prop")), "")))
	return true


## Mouse sobre uma peça: anel claro no lugar dela e cursor de mão. Devolve o lugar ("" = nada).
func hover_at(world: Vector2) -> String:
	var hit := _prop_at(world)
	var place := nearest_place(hit.position) if hit else ""
	if place != _hover:
		_hover = place
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if place != "" else Input.CURSOR_ARROW)
	return place


func hovered() -> String:
	return _hover


func _prop_at(world: Vector2) -> Sprite2D:
	var hit: Sprite2D = null
	for s in _clickable:
		var local := s.to_local(world)
		if not s.get_rect().has_point(local):
			continue
		# Pixel transparente não conta: dá para clicar no que está atrás.
		var img: Image = _images[str(s.get_meta("prop"))]
		var px := Vector2i(int(local.x - s.offset.x), int(local.y - s.offset.y))
		if s.flip_h:
			px.x = img.get_width() - 1 - px.x
		if px.x < 0 or px.y < 0 or px.x >= img.get_width() or px.y >= img.get_height() or img.get_pixelv(px).a < 0.5:
			continue
		if hit == null or s.position.y > hit.position.y:
			hit = s
	return hit


static func nearest_place(at: Vector2) -> String:
	var best := "play"
	var best_d := INF
	for id: String in PLACES.keys():
		var d := (PLACES[id] as Vector2).distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = id
	return best


func focused() -> String:
	return _focus


func camera_target() -> Vector2:
	return PLACES[_focus] + PANEL_SHIFT / _zoom_for(_focus)


## Troca o Pokémon ao lado da fogueira (folha Idle de data/sprites_meta.json).
func set_partner(dex: int, book: Dictionary) -> void:
	if _partner == null:
		return
	var changed := _partner.dex != dex or _partner_dex < 0
	_partner_dex = dex
	# Virado para baixo-direita: olha a fogueira e a câmera ao mesmo tempo.
	_partner.facing = PARTNER_FACING
	# Brilhante (plano shinies, S5): o parceiro da fogueira usa a folha brilhante se o jogador escolheu jogar com ela.
	var save := get_node_or_null("/root/SaveGame")
	_partner.shiny = save != null and bool(save.call("partner_shiny")) and dex == int(save.call("partner_dex"))
	# Skin escolhida na Pokédex (plano skins-e-shinies-do-web, F3): folha da skin, carregada só agora.
	_partner.skin = str(save.call("partner_skin")) if save != null and dex == int(save.call("partner_dex")) else ""
	_partner.use_line(dex, book)
	ShinyFx.dress_player(_partner.get_parent() as Node2D, _partner.shiny, Vector2(0, -22))
	if changed and _partner_hops > 0:
		_hop()
	_partner_hops += 1


## Prêmios do Diário esperando: mural com papéis novos e brilho.
func set_journal_pending(count: int) -> void:
	if _board == null:
		return
	var fresh := count > 0
	_board.texture = load("res://assets/camp/%s.png" % ("notice_board_new" if fresh else "notice_board"))
	_board_light.visible = fresh


func journal_glows() -> bool:
	return _board_light != null and _board_light.visible


func partner_dex() -> int:
	return _partner_dex


## Pulinho do parceiro novo (troca na Pokédex): sobe 10 px e volta, com uma lufada de brasas.
func _hop() -> void:
	var body := _partner.get_parent() as Node2D
	var base: Vector2 = PLACES["play"] + PARTNER_SPOT
	var hop := create_tween().set_trans(Tween.TRANS_QUAD)
	hop.tween_property(body, "position", base + Vector2(0, -HOP_PX), HOP_TIME * 0.5).set_ease(Tween.EASE_OUT)
	hop.tween_property(body, "position", base, HOP_TIME * 0.5).set_ease(Tween.EASE_IN)
	# Lufada de faíscas no pé (evento raro de UI: um nó temporário é aceitável, CLAUDE.md 1.1).
	var puff := _embers_fx()
	puff.amount = 14
	puff.lifetime = 0.9
	puff.one_shot = true
	puff.explosiveness = 0.9
	puff.position = base
	puff.z_index = 2
	add_child(puff)
	puff.emitting = true
	puff.finished.connect(puff.queue_free)


func _zoom_for(tab: String) -> float:
	return ZOOM_PLAY if tab == "play" else ZOOM_PLACE


# ---------------------------------------------------------------- montagem

static func kind_at(tx: int, ty: int) -> int:
	var p := (Vector2(tx, ty) - POND) / POND_R
	if p.length_squared() < 1.0:
		return ClearingMap.Gen.LIQUID
	if not _near_place(tx, ty) and _ring(tx, ty) > 1.0 and _ring(tx, ty) < 1.5 and PmdHash.unit(tx >> 1, ty >> 1, 63) < ROCK_CHANCE:
		return ClearingMap.Gen.WALL
	return ClearingMap.Gen.FLOOR


static func has_tree(tx: int, ty: int) -> bool:
	if kind_at(tx, ty) != ClearingMap.Gen.FLOOR or _ring(tx, ty) <= 1.0 or _near_place(tx, ty):
		return false
	var p := (Vector2(tx, ty) - POND) / (POND_R + Vector2(1.5, 1.5))
	if p.length_squared() < 1.0:
		return false
	return ((tx + ty) & 1) == 0 and PmdHash.unit(tx, ty, 62) < TREE_DENSITY


## Tile perto de um lugar: sem árvore nem rocha, para a peça não ficar espremida na mata.
static func _near_place(tx: int, ty: int) -> bool:
	var at := Vector2((float(tx) + 0.5) * TILE, (float(ty) + 0.5) * TILE)
	for id: String in PLACES.keys():
		if (PLACES[id] as Vector2).distance_squared_to(at) < PLACE_ROOM * PLACE_ROOM:
			return true
	return false


## Distância normalizada à borda da clareira (1 = borda), com tremor para não sair elipse lisa.
static func _ring(tx: int, ty: int) -> float:
	var e := Vector2(float(tx) / CLEAR_RX, float(ty) / CLEAR_RY).length_squared()
	return e + (PmdHash.unit(tx, ty, 61) - 0.5) * 0.35


func _build_ground() -> void:
	var span := Vector2i(HALF_X * 2, HALF_Y * 2)
	var data := Image.create(span.x, span.y, false, Image.FORMAT_RGBA8)
	for j in span.y:
		for i in span.x:
			var tx := i - HALF_X
			var ty := j - HALF_Y
			data.set_pixel(i, j, Color8(kind_at(tx, ty), 255 if has_tree(tx, ty) else 0, 0, 255))
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter("map_tex", ImageTexture.create_from_image(data))
	mat.set_shader_parameter("map_origin", Vector2i(-HALF_X, -HALF_Y))
	mat.set_shader_parameter("map_size", span)
	var a := Vector2(-HALF_X * TILE, -HALF_Y * TILE)
	var b := -a
	var ground := Polygon2D.new()
	ground.name = "Chao"
	ground.polygon = PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	ground.material = mat
	ground.z_index = -5
	add_child(ground)


func _build_trees() -> void:
	var textures: Array[Texture2D] = []
	for img in WorldBake.load_trees():
		textures.append(ImageTexture.create_from_image(img))
	_tree_mat = ShaderMaterial.new()
	_tree_mat.shader = TREE_SHADER
	for ty in range(-HALF_Y, HALF_Y + 2):
		for tx in range(-HALF_X, HALF_X):
			if not has_tree(tx, ty):
				continue
			var tex: Texture2D = textures[ClearingMap.tree_index(tx, ty)]
			var tree := Sprite2D.new()
			tree.texture = tex
			tree.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tree.material = _tree_mat
			tree.scale = Vector2(PX, PX)
			tree.offset = Vector2(0, -tex.get_height() * 0.5 + 1.0)
			tree.position = ClearingMap.tree_foot(tx, ty)
			_actors.add_child(tree)


func _build_props() -> void:
	for row in PROPS:
		_add_prop(str(row["tex"]), row["at"], bool(row.get("flip", false)))
	for id: String in SIGNS.keys():
		var sign := _add_prop("sign_soon", SIGNS[id], false)
		var text := Node2D.new()
		# Origem no meio da tábua (px de arte da placa); o texto volta à escala do mundo.
		text.position = Vector2(0, -15)
		text.scale = Vector2(1.0 / PX, 1.0 / PX)
		text.draw.connect(_draw_soon.bind(text))
		sign.add_child(text)


func _add_prop(name: String, at: Vector2, flip: bool) -> Sprite2D:
	var tex := load("res://assets/camp/%s.png" % name) as Texture2D
	var s := Sprite2D.new()
	s.name = name
	# O nome do nó muda quando se repete (caixote, barril); a peça fica guardada no meta.
	s.set_meta("prop", name)
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.flip_h = flip
	s.scale = Vector2(PX, PX)
	# Pé no meio da base: o Y-sort usa a posição, então quem passa por trás some atrás.
	s.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height() + 1.0)
	s.position = at
	_actors.add_child(s)
	if name != "campfire":
		_casters.append(Vector3(at.x, at.y, tex.get_width() * PX * 0.36))
	_clickable.append(s)
	if name == "notice_board":
		_board = s
	if not _images.has(name):
		_images[name] = tex.get_image()
	return s


# ---------------------------------------------------------------- desenho

func _draw_soon(node: Node2D) -> void:
	node.draw_string(_font, Vector2(-26, 4), "EM BREVE", HORIZONTAL_ALIGNMENT_CENTER, 52.0, 8, Color("3a2412"))


## Sombras no chão e o anel sob o lugar da aba aberta, pulsando devagar.
func _draw_marks() -> void:
	var fire := FIRE_AT + _fire_light.offset
	for c in _casters:
		var foot := Vector2(c.x, c.y)
		var away := foot - fire
		var dist := away.length()
		var fade := clampf(1.0 - dist / SHADOW_FADE, 0.0, 1.0)
		# Contato: elipse escura sob o pé, sempre.
		_marks.draw_set_transform(foot, 0.0, Vector2(c.z, c.z * 0.3))
		_marks.draw_circle(Vector2.ZERO, 1.0, Color(0, 0, 0, 0.32))
		if fade <= 0.0 or dist < 1.0:
			continue
		var length := lerpf(SHADOW_LEN.x, SHADOW_LEN.y, clampf(dist / SHADOW_FADE, 0.0, 1.0))
		var dir := away / dist
		_marks.draw_set_transform(foot + dir * length * 0.5, dir.angle(), Vector2(length * 0.62, c.z * 0.55))
		_marks.draw_circle(Vector2.ZERO, 1.0, Color(0, 0, 0, 0.42 * fade))
	_marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var pulse := 0.5 + 0.5 * sin(_clock * 2.4)
	_ring_at(_focus, Color(1.0, 0.82, 0.25, 0.35 + 0.25 * pulse))
	if _hover != "" and _hover != _focus:
		_ring_at(_hover, Color(1.0, 1.0, 1.0, 0.3))


func _ring_at(place: String, c: Color) -> void:
	var at: Vector2 = PLACES[place]
	var r := Vector2(92, 34) if place != "play" else Vector2(110, 42)
	var n := RING_STEPS
	for k in n:
		var a0 := TAU * float(k) / float(n)
		var a1 := TAU * float(k + 1) / float(n)
		var c0 := at + Vector2(0, 44) + Vector2(cos(a0) * r.x, sin(a0) * r.y)
		var c1 := at + Vector2(0, 44) + Vector2(cos(a1) * r.x, sin(a1) * r.y)
		_marks.draw_line(c0, c1, c, 2.0)


# ---------------------------------------------------------------- noite e fogo (T3)

static func _radial(size: int, stops: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = offsets
	g.colors = stops
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = size
	t.height = size
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t


func _build_night() -> void:
	var night := CanvasModulate.new()
	night.name = "Noite"
	night.color = NIGHT
	add_child(night)
	_noise = FastNoiseLite.new()
	_noise.seed = 7
	_noise.frequency = 0.5
	var falloff := _radial(256,
		PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)]),
		PackedFloat32Array([0.0, 0.3, 0.65, 1.0]))
	_fire_light = PointLight2D.new()
	_fire_light.name = "LuzFogueira"
	_fire_light.texture = falloff
	_fire_light.texture_scale = FIRE_REACH
	_fire_light.color = FIRE_COLOR
	_fire_light.energy = FIRE_ENERGY
	_fire_light.position = FIRE_AT
	add_child(_fire_light)
	# Brilho frio da cúpula do gacha: chama o olho para a Coleção. Sem sombra.
	var glow := PointLight2D.new()
	glow.name = "LuzGacha"
	glow.texture = falloff
	glow.texture_scale = 0.55
	glow.color = Color(0.45, 0.8, 1.0)
	glow.energy = 0.7
	glow.position = GACHA_GLOW
	add_child(glow)
	# Lampião aceso na tenda de pesquisa: o Progresso está aberto. Sem sombra.
	var lamp := PointLight2D.new()
	lamp.name = "LuzTenda"
	lamp.texture = falloff
	lamp.texture_scale = 0.6
	lamp.color = Color(1.0, 0.78, 0.45)
	lamp.energy = 0.85
	lamp.position = TENT_LAMP
	add_child(lamp)
	_board_light = PointLight2D.new()
	_board_light.name = "LuzMural"
	_board_light.texture = falloff
	_board_light.texture_scale = 0.5
	_board_light.color = Color(1.0, 0.85, 0.45)
	_board_light.energy = 0.9
	_board_light.position = BOARD_GLOW
	_board_light.visible = false
	add_child(_board_light)
	var fire := Node2D.new()
	fire.name = "Fogo"
	fire.position = FIRE_AT
	fire.z_index = 1
	add_child(fire)
	fire.add_child(_flames())
	fire.add_child(_embers_fx())
	var smoke := _smoke()
	smoke.z_index = 2
	fire.add_child(smoke)
	add_child(_fireflies())


func _flames() -> GPUParticles2D:
	var p := Vfx.emitter(36, 0.6, Vfx.tex("res://assets/vfx/flame.png"), true)
	p.name = "Chamas"
	var m := Vfx.base_material()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(9, 2, 0)
	m.direction = Vector3(0, -1, 0)
	m.spread = 8.0
	m.initial_velocity_min = 28.0
	m.initial_velocity_max = 48.0
	m.gravity = Vector3(0, -40, 0)
	m.scale_min = 0.5
	m.scale_max = 0.7
	p.process_material = m
	p.use_fixed_seed = true
	p.seed = 11
	return p


func _embers_fx() -> GPUParticles2D:
	var p := Vfx.emitter(16, 2.6, Vfx.tex("res://assets/vfx/spark.png"), true)
	p.name = "Brasas"
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.local_coords = false
	p.visibility_rect = Rect2(-200, -320, 400, 360)
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(10, 3, 0)
	m.direction = Vector3(0, -1, 0)
	m.spread = 20.0
	m.initial_velocity_min = 30.0
	m.initial_velocity_max = 70.0
	m.gravity = Vector3(0, -6, 0)
	m.damping_min = 6.0
	m.damping_max = 12.0
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 8.0
	m.turbulence_noise_scale = 2.5
	m.turbulence_influence_min = 0.08
	m.turbulence_influence_max = 0.2
	m.scale_min = 0.18
	m.scale_max = 0.3
	m.color_ramp = Vfx.ramp(
		PackedColorArray([Color(1, 0.95, 0.6, 1), Color(1, 0.55, 0.15, 1), Color(0.8, 0.15, 0.02, 0.6), Color(0.4, 0.05, 0, 0)]),
		PackedFloat32Array([0.0, 0.25, 0.7, 1.0]))
	p.process_material = m
	p.use_fixed_seed = true
	p.seed = 12
	return p


func _smoke() -> GPUParticles2D:
	var p := Vfx.emitter(9, 4.5, Vfx.tex("res://assets/vfx/smoke.png"), false)
	p.name = "Fumaca"
	p.position = Vector2(0, -18)
	p.local_coords = false
	p.visibility_rect = Rect2(-200, -360, 400, 400)
	p.preprocess = 4.0
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(6, 2, 0)
	m.direction = Vector3(0.25, -1, 0)
	m.spread = 12.0
	m.initial_velocity_min = 16.0
	m.initial_velocity_max = 26.0
	m.gravity = Vector3(5, -4, 0)
	m.scale_min = 0.5
	m.scale_max = 0.8
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.6))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	m.scale_curve = grow_tex
	m.color_ramp = Vfx.smoke_ramp()
	p.process_material = m
	p.use_fixed_seed = true
	p.seed = 13
	return p


## Vaga-lumes na borda da mata: um anel em volta da clareira (achatado como ela).
func _fireflies() -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.name = "VagaLumes"
	p.amount = 36
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.scale = Vector2(1.0, CLEAR_RY / CLEAR_RX)
	var dot := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	p.texture = ImageTexture.create_from_image(dot)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.material = Vfx.add_blend()
	p.visibility_rect = Rect2(-HALF_X * TILE, -HALF_X * TILE, HALF_X * TILE * 2, HALF_X * TILE * 2)
	p.use_fixed_seed = true
	p.seed = 4243
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3(0, 0, 1)
	# Da beira da luz até a mata: a câmera mostra quase só a clareira.
	m.emission_ring_radius = CLEAR_RX * TILE * 1.1
	m.emission_ring_inner_radius = CLEAR_RX * TILE * 0.6
	m.emission_ring_height = 0.0
	m.direction = Vector3(0, -1, 0)
	m.spread = 180.0
	m.initial_velocity_min = 3.0
	m.initial_velocity_max = 9.0
	m.gravity = Vector3(0, -1.0, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 6.0
	m.turbulence_noise_scale = 3.0
	m.turbulence_influence_min = 0.05
	m.turbulence_influence_max = 0.12
	# Cor acima de 1: o CanvasModulate da noite escurece tudo, e o vaga-lume deve brilhar.
	m.color = Color(2.6, 2.5, 1.1)
	var blink := Gradient.new()
	blink.offsets = PackedFloat32Array([0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 1.0])
	blink.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.15), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var curve := GradientTexture1D.new()
	curve.gradient = blink
	m.alpha_curve = curve
	p.process_material = m
	return p


# ---------------------------------------------------------------- olhos na mata (T7)

## Olhos nascem nos cantos escuros do que a câmera mostra agora (a mata quase não aparece:
## o painel cobre a direita), fora da luz do fogo, longe dos lugares e fora das peças.
func _build_eyes() -> void:
	_eye_rng.seed = EYE_SEED
	_eyes = Node2D.new()
	_eyes.name = "Olhos"
	_eyes.z_index = 1
	_eyes.draw.connect(_draw_eyes)
	add_child(_eyes)
	_eye_at.resize(EYE_PAIRS)
	_eye_clock.resize(EYE_PAIRS)
	_eye_open.resize(EYE_PAIRS)
	for i in EYE_PAIRS:
		_eye_at[i] = _eye_spot()
		_eye_open[i] = 0
		_eye_clock[i] = _eye_rng.randf_range(0.5, EYE_SHUT.y)


func _eye_spot() -> Vector2:
	var view := _free_view()
	for _try in 40:
		var at := Vector2(_eye_rng.randf_range(view.position.x, view.end.x), _eye_rng.randf_range(view.position.y, view.end.y))
		if at.distance_to(FIRE_AT) < EYE_DARK or _prop_at(at) != null:
			continue
		var free := true
		for id: String in PLACES.keys():
			if (PLACES[id] as Vector2).distance_to(at) < EYE_PLACE_GAP:
				free = false
		if free:
			return at
	return EYE_NOWHERE


## Parte do mundo à vista e fora do painel (à esquerda dele, entre a barra e o rodapé).
func _free_view() -> Rect2:
	var center := _camera.position if _camera else camera_target()
	var zoom := _camera.zoom.x if _camera else _zoom_for(_focus)
	var view := get_viewport().get_visible_rect().size
	var top_left := center + (Vector2(16, 72) - view * 0.5) / zoom
	var bottom_right := center + (view - Vector2(PANEL_SPACE, 44) - view * 0.5) / zoom
	return Rect2(top_left, bottom_right - top_left)


func _tick_eyes(delta: float) -> void:
	var dirty := false
	for i in EYE_PAIRS:
		_eye_clock[i] -= delta
		if _eye_clock[i] > 0.0:
			continue
		dirty = true
		if _eye_open[i] == 0:
			if _eye_at[i] == EYE_NOWHERE:
				_eye_at[i] = _eye_spot()
				_eye_clock[i] = EYE_SHUT.x
				continue
			_eye_open[i] = 1
			_eye_clock[i] = _eye_rng.randf_range(EYE_OPEN.x, EYE_OPEN.y)
		else:
			# Some e reaparece noutro ponto da mata.
			_eye_open[i] = 0
			_eye_clock[i] = _eye_rng.randf_range(EYE_SHUT.x, EYE_SHUT.y)
			_eye_at[i] = _eye_spot()
	# Piscada no meio do tempo aberto também pede redesenho.
	if dirty or _any_blinking():
		_eyes.queue_redraw()


func _any_blinking() -> bool:
	for i in EYE_PAIRS:
		if _eye_open[i] == 1 and absf(_eye_clock[i] - EYE_OPEN.x * 0.5) < EYE_BLINK + 0.05:
			return true
	return false


func _draw_eyes() -> void:
	for i in EYE_PAIRS:
		if _eye_open[i] == 0:
			continue
		# Pisca uma vez: fecha EYE_BLINK s quando o relógio passa da metade do mínimo aberto.
		if absf(_eye_clock[i] - EYE_OPEN.x * 0.5) < EYE_BLINK:
			continue
		var c := EYE_COLORS[i % EYE_COLORS.size()]
		var at := _eye_at[i]
		_eyes.draw_rect(Rect2(at + Vector2(-EYE_GAP * 0.5 - EYE_SIZE.x, 0), EYE_SIZE), c)
		_eyes.draw_rect(Rect2(at + Vector2(EYE_GAP * 0.5, 0), EYE_SIZE), c)


func eye_spots() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in EYE_PAIRS:
		out.append(_eye_at[i])
	return out
