extends Node2D

const Gen := preload("res://scripts/world_gen.gd")
const TREE_SHADER := preload("res://shaders/tree_sway.gdshader")
const DECO := preload("res://scripts/scenery_deco.gd")
## Tronco: raio e altura do pé no tile, os de PROP.tree no web (r 13, p.y = fundo do tile − 4).
const TREE_R := 13.0
const TREE_FOOT_Y := 28

## Mapa aberto, gerado por semente, no mesmo critério do jogo web. Infinito (plano 2026-12-08-mapa-infinito).
## O bosque é chão, água, muro e árvore. A fenda cobre um disco por cima.
##
## Janela: tudo o que o mapa desenha ou que os sistemas em lote leem direto (textura de terreno, profundidade das
## árvores, grade de tiro, decoração, árvores e pontos da atmosfera) cobre WIN_CW × WIN_CH pedaços de 16 × 16 tiles em
## volta da câmera. Cada pedaço tem uma vaga fixa (cx mod WIN_CW, cy mod WIN_CH): as texturas são toroidais (o shader
## lê tile mod tamanho) e, quando a janela anda um pedaço, só as vagas que mudaram são refeitas, com um orçamento de
## tempo por quadro (STREAM_USEC). A grade de tiro é re-ancorada (os dados deslizam) para os leitores em lote
## continuarem com `shot_origin` + índice direto. Margem mínima da janela além do centro: 3,5 pedaços (1792 px) na
## horizontal e 2 (1024 px) na vertical; a vista do jogo tem no máximo ~1130 × 618 px de mundo de cada lado do centro
## numa janela comum, então o pedaço novo entra bem longe da tela.

const WIN_CW := 8
const WIN_CH := 5
const WIN_TW := WIN_CW * Gen.CHUNK ## 128 tiles
const WIN_TH := WIN_CH * Gen.CHUNK ## 80 tiles
const SLOTS := WIN_CW * WIN_CH
## Orçamento por quadro para refazer vagas e pré-gerar pedaços (µs). Um pedaço custa ~1,3 ms de terreno e ~1 a 2 ms
## de carimbo; o orçamento é conferido depois de cada pedaço, então o pior quadro fica perto de orçamento + 1 pedaço.
const STREAM_USEC := 1500
## Pré-geração: a janela em volta de onde a câmera estará em LEAD_S s (velocidade média), com 1 pedaço de folga.
const LEAD_S := 1.5
## Salto maior que isso (teleporte: fenda, laboratório, check) refaz a janela inteira no mesmo quadro.
const JUMP_CHUNKS := 1
## Linha da árvore na textura de profundidade: ty mod DEPTH_WRAP + 1 (0 = sem árvore). O shader recupera o ty
## absoluto pelo mais próximo da linha do próprio pixel (a copa fica a poucos tiles do pé).
const DEPTH_WRAP := 254
const _NONE := 0x7FFFFFFF

## Tema do local da run (SiteTheme): o mapa de sempre sem local.
var theme: SiteTheme
var _veil_c := Vector2.ZERO
var _veil_r := -1.0
var _veil_hide := -1.0
var _disc_on := false
var _disc_c := Vector2.ZERO
var _disc_r := -1.0
var _disc_hide := -1.0
var _tree_tex: Array[Texture2D] = []
var _tree_mat: ShaderMaterial
var _terrain_mat: ShaderMaterial
var _depth_style := false ## HD-2D ligado (Hd2dStyle)
var _tree_img: Array[Image] = []
## Silhueta de cada árvore em corridas horizontais (y, x0, x1) para carimbar a profundidade com fill_rect.
var _tree_runs: Array[PackedInt32Array] = []
var _tree_w := 0
var _tree_h := 0
## Profundidade das árvores para quem é desenhado em lote por cima delas (horda): por pixel de
## arte da janela, a linha (codificada, DEPTH_WRAP) do pé da árvore mais à frente que cobre o pixel.
var _depth_img: Image
var relief: Obstacles.Relief
## Usina (PlantLayout): cabos do piso nos canais B e A da textura de tiles, e o estado dos geradores para os shaders.
var _plant := false
var _plant_gen := PackedVector4Array()
## Zona Safari (SafariLayout), jardim de Celadon (CeladonLayout) e aldeia de Fuchsia (FuchsiaLayout): decoração, árvores, canais do
## chão, bases e profundidade saem prontos do pedaço de lá. null nos outros mapas.
var _plots: GDScript
var _garden := false ## Ginásio de Celadon
var _village := false ## Ginásio de Fuchsia
var _foam := false ## Ilhas Espuma: efeito de chão por tile (SeafoamLayout.ground)
var _ruins := false ## Ruínas de Alph: o mesmo, com AlphArt
var _mall := false ## Ginásio de Goldenrod: o mesmo, com GoldenrodArt
var _theater := false ## Ginásio de Ecruteak: o mesmo, com EcruteakArt
var _dojo := false ## Ginásio de Cianwood: o mesmo, com CianwoodArt
var _azalea := false ## Ginásio de Azalea: o mesmo, com AzaleaArt
var _olivine := false ## Ginásio de Olivine: o mesmo, com OlivineArt
var _blackthorn := false ## Ginásio de Blackthorn: o mesmo, com BlackthornArt
var _silver := false ## Monte Prateado: o mesmo, com SilverArt
var _burned := false ## Torre Queimada: o mesmo, com BurnedArt
var _winter := false ## Ginásio de Mahogany: o mesmo, com MahoganyArt
var _lake := false ## Lago da Fúria: cais e altura de cada tile (RageArt)
var _whirl := false ## Ilhas Redemoinho: zona e luz de cada tile (WhirlArt)
var _bell := false ## Torre Sino: matéria e distância às peças de cada tile (BellArt)
var _tower := false ## Torre Sprout: zona e claridade de cada tile (SproutArt)
var _aerie := false ## Ginásio de Violet: corrida de vento e piso de cada tile (VioletArt)
var _climb := false ## Estrada Vitória: o que se vê, a sala e o entulho de cada tile (VictoryArt)
var _slot_land: Array[SafariLayout.Chunk] = []
var _relief_dirty := false
var _depth_tex: ImageTexture
var _depth_users: Array[ShaderMaterial] = []
var _map_bytes := PackedByteArray()
var _map_img: Image
var _map_tex: ImageTexture
var _ground: Polygon2D
var _deco: MultiMeshInstance2D
## Clima no mapa (plano 2026-12-08-clima-no-mapa): neve, seca, areia e chão molhado no cenário; névoa na horda.
var weather_map: WeatherMap
## Grade de bloqueio de tiro (plano colisao-e-origem-dos-golpes, T1; js/world/world.js
## projectileBlock): células de SHOT_CELL px; 1 = muro, 2 = tronco (círculo TREE_R no pé), 0 = livre.
## Líquido não bloqueia, como no web. Cobre a janela; os sistemas em lote leem o array direto e relêem quando
## `shot_version` muda (obstáculo novo ou janela que andou). Fora da janela é livre (não há mais borda).
const SHOT_CELL := 8
const SHOT_WALL := 1
const SHOT_TRUNK := 2
## Obstáculo circular (altar, baú com cadeado; Obstacles): refeito quando Obstacles.version muda.
const SHOT_PROP := 3
const _SHOT_PER := Gen.TILE / SHOT_CELL
var shot_grid := PackedByteArray()
var shot_cols := WIN_TW * _SHOT_PER
var shot_rows := WIN_TH * _SHOT_PER
var shot_origin := Vector2.ZERO
## Sobe a cada refeita das células de obstáculo ou da janela; o ShotSystem relê a grade quando muda.
var shot_version := 0
var _props_seen := -1
var _prop_cells := PackedInt32Array()

## Janela atual (pedaço do canto) e o que cada vaga tem.
var _win := Vector2i(_NONE, _NONE)
var _slot_cx := PackedInt32Array()
var _slot_cy := PackedInt32Array()
var _slot_ready := PackedByteArray()
var _slot_phase := PackedByteArray()
var _slot_trees: Array[Array] = []
var _slot_deco: Array[PackedFloat32Array] = []
var _slot_leaf: Array[PackedVector2Array] = []
var _slot_mist: Array[PackedVector2Array] = []
var _slot_fly: Array[PackedVector2Array] = []
var _queue := PackedInt32Array()
var _tree_pool: Array[Sprite2D] = []
var _tree_made := 0
var _map_dirty := false
var _depth_dirty := false
var _deco_dirty := false
var _atmo_dirty := false
var _focus := Vector2.ZERO
var _vel := Vector2.ZERO
var _focus_ok := false
var _deco_spots: Array[Vector3] = []
## Sobe quando os pontos da atmosfera da janela mudam (atmosphere.gd relê).
var atmo_version := 0
## Diagnóstico (checks e medição): µs do fluxo no último quadro e o pior desde o começo; vagas refeitas.
var stream_usec := 0
var stream_usec_max := 0
var slots_stamped := 0


func _ready() -> void:
	add_to_group("clearing_map")
	var host := get_parent()
	if host and not host.is_in_group("world"):
		host.add_to_group("world")
	# Tema do local (plano kanto, K2): regras de árvore, conjunto de árvores, paleta do chão e mato.
	theme = SiteTheme.current()
	Gen.configure(theme)
	# Mecânicas do chão do local (plano 2026-12-11-mapas-interativos): a grade é carimbada junto com cada pedaço.
	MapFx.configure(theme.site)
	_tree_tex = _pixel_trees()
	_tree_mat = ShaderMaterial.new()
	_tree_mat.shader = TREE_SHADER
	_plant = theme.site == PlantLayout.SITE
	if _plant:
		PlantLayout.ensure()
	_garden = theme.site == CeladonLayout.SITE
	_village = theme.site == FuchsiaLayout.SITE
	_plots = CeladonLayout if _garden else (FuchsiaLayout if _village else (SafariLayout if theme.site == SafariLayout.SITE else null))
	if _plots != null:
		_plots.begin()
	_foam = theme.site == SeafoamLayout.SITE
	_climb = theme.site == VictoryLayout.SITE
	_tower = theme.site == SproutLayout.SITE
	_aerie = theme.site == VioletLayout.SITE
	_ruins = theme.site == AlphLayout.SITE
	_mall = theme.site == GoldenrodLayout.SITE
	_theater = theme.site == EcruteakLayout.SITE
	_dojo = theme.site == CianwoodLayout.SITE
	_azalea = theme.site == AzaleaLayout.SITE
	_burned = theme.site == BurnedLayout.SITE
	_winter = theme.site == MahoganyLayout.SITE
	_olivine = theme.site == OlivineLayout.SITE
	_lake = theme.site == RageLayout.SITE
	_whirl = theme.site == WhirlLayout.SITE
	_blackthorn = theme.site == BlackthornLayout.SITE
	_bell = theme.site == BellLayout.SITE
	_silver = theme.site == SilverLayout.SITE
	if _climb:
		VictoryArt.begin()
	_build_terrain()
	if theme.site == "cerulean_cave" or theme.site == "elite_four" or _plant:
		relief = Obstacles.Relief.new(_depth_img, theme.site == "elite_four", _plant)
	elif _foam:
		relief = Obstacles.Relief.seafoam(_depth_img)
	elif _climb:
		relief = Obstacles.Relief.victory(_depth_img)
	elif _tower:
		relief = Obstacles.Relief.sprout(_depth_img)
	elif _aerie:
		relief = Obstacles.Relief.violet(_depth_img)
	elif _ruins:
		relief = Obstacles.Relief.alph(_depth_img)
	elif _mall:
		relief = Obstacles.Relief.goldenrod(_depth_img)
	elif _theater:
		relief = Obstacles.Relief.ecruteak(_depth_img)
	elif _dojo:
		relief = Obstacles.Relief.cianwood(_depth_img)
	elif _azalea:
		relief = Obstacles.Relief.azalea(_depth_img)
	elif _olivine:
		relief = Obstacles.Relief.olivine(_depth_img)
	elif _blackthorn:
		relief = Obstacles.Relief.blackthorn(_depth_img)
	elif _silver:
		relief = Obstacles.Relief.silver(_depth_img)
	elif _burned:
		relief = Obstacles.Relief.burned(_depth_img)
	elif _winter:
		relief = Obstacles.Relief.mahogany(_depth_img)
	elif _lake:
		relief = Obstacles.Relief.lake(_depth_img)
	elif _whirl:
		relief = Obstacles.Relief.whirl(_depth_img)
	elif _bell:
		relief = Obstacles.Relief.bell(_depth_img)
	elif _plots != null:
		relief = Obstacles.Relief.bare(_depth_img)
	Obstacles.relief = relief
	_slot_cx.resize(SLOTS)
	_slot_cy.resize(SLOTS)
	_slot_ready.resize(SLOTS)
	_slot_phase.resize(SLOTS)
	_slot_phase.fill(0)
	_slot_cx.fill(_NONE)
	_slot_cy.fill(_NONE)
	_slot_ready.fill(0)
	for s in SLOTS:
		_slot_trees.append([])
		_slot_deco.append(PackedFloat32Array())
		_slot_leaf.append(PackedVector2Array())
		_slot_mist.append(PackedVector2Array())
		_slot_fly.append(PackedVector2Array())
		_slot_land.append(null)
	shot_grid.resize(shot_cols * shot_rows)
	shot_grid.fill(0)
	weather_map = WeatherMap.new()
	add_child(weather_map)
	weather_map.add_scene_material(_terrain_mat)
	weather_map.add_scene_material(_tree_mat)
	weather_map.add_scene_material(_deco.get("_mat") as ShaderMaterial)
	# A janela inicial fica pronta já no carregamento (na origem ou onde o jogador estiver).
	var player := get_tree().get_first_node_in_group("player") as Node2D if is_inside_tree() else null
	_focus = player.global_position if player != null else Vector2.ZERO
	_move_window(_focus, true)
	if MapFx.active:
		var mech := Node.new()
		mech.name = "MapMechanics"
		mech.set_script(load("res://scripts/map_mechanics.gd"))
		add_child(mech)


func _exit_tree() -> void:
	if relief != null and Obstacles.relief == relief:
		Obstacles.relief = null


func relief_texture() -> Texture2D:
	return _depth_tex if relief != null else null


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var cam := get_viewport().get_camera_2d()
	var focus := cam.get_screen_center_position() if cam else _focus
	if _focus_ok and delta > 0.0:
		var step := focus - _focus
		if step.length() > float(Gen.CHUNK_PX):
			_vel = Vector2.ZERO
		else:
			_vel = _vel.lerp(step / delta, minf(1.0, delta * 2.0))
	_focus = focus
	_focus_ok = true
	if _foam:
		SeafoamArt.warm(focus)
	_move_window(focus, false)
	_pump(t0, STREAM_USEC)
	if Obstacles.version != _props_seen:
		_stamp_props()
	stream_usec = Time.get_ticks_usec() - t0
	stream_usec_max = maxi(stream_usec_max, stream_usec)


## Retângulo do mundo que a janela cobre agora.
func window_rect() -> Rect2:
	return Rect2(Vector2(_win) * float(Gen.CHUNK_PX), Vector2(WIN_CW, WIN_CH) * float(Gen.CHUNK_PX))


## Pedaço do canto da janela.
func window_origin() -> Vector2i:
	return _win


## Fila de vagas a refazer vazia (checks).
func stream_idle() -> bool:
	return _queue.is_empty()


## Põe a janela no ponto e refaz tudo agora (checks e cenas que mudam o jogador de lugar).
func warp_to(point: Vector2) -> void:
	_focus = point
	_vel = Vector2.ZERO
	_move_window(point, true)
	_stamp_props()


## O terreno dos tiles de `area` mudou (SeafoamLayout): o chão, o efeito e a colisão mudam agora; a decoração, nos quadros
## seguintes. O campo de caminho relê o terreno sozinho.
func retile(area: Rect2i) -> void:
	var c0 := Vector2i(area.position.x >> 4, area.position.y >> 4)
	var c1 := Vector2i((area.end.x - 1) >> 4, (area.end.y - 1) >> 4)
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			Gen.forget(cx, cy)
	for s in SLOTS:
		if _slot_cx[s] < c0.x or _slot_cx[s] > c1.x or _slot_cy[s] < c0.y or _slot_cy[s] > c1.y:
			continue
		MapFx.clear_slot(s, _slot_cx[s], _slot_cy[s])
		_stamp_ground(s, _slot_cx[s] * Gen.CHUNK, _slot_cy[s] * Gen.CHUNK)
		_slot_ready[s] = 0
		_slot_phase[s] = 1
		if not _queue.has(s):
			_queue.append(s)


func hold_disc(center: Vector2, radius: float) -> void:
	release_disc()
	_disc_c = _veil_c
	_disc_r = _veil_r
	_disc_hide = _veil_hide
	_disc_on = true
	_veil_c = center
	_veil_r = radius
	_veil_hide = radius + 520.0
	_sync_veil()
	_suspend_relief(true)


func release_disc() -> void:
	if not _disc_on:
		return
	_veil_c = _disc_c
	_veil_r = _disc_r
	_veil_hide = _disc_hide
	_disc_on = false
	_sync_veil()
	_suspend_relief(false)


func open_disc(center: Vector2, radius: float) -> void:
	_veil_c = center
	_veil_r = radius
	_veil_hide = radius + 980.0
	_sync_veil()
	_suspend_relief(true)


func _suspend_relief(value: bool) -> void:
	if relief == null or relief.suspended == value:
		return
	relief.suspended = value
	if value:
		_depth_img.fill(Color.BLACK)
		_depth_tex.update(_depth_img)
	else:
		if _plots != null:
			for s in SLOTS:
				_plots.stamp_depth(_slot_cx[s], _slot_cy[s], _depth_img)
		_apply_deco()
	_props_seen = -1


func sanctuary_depth(feet: PackedVector2Array, variants: PackedInt32Array) -> void:
	if relief == null:
		return
	relief.suspended = false
	relief.pillars(feet, variants)
	_depth_tex.update(_depth_img)


func solid(point: Vector2) -> bool:
	if _veil_r > 0.0:
		var gap := point.distance_to(_veil_c)
		if gap < _veil_r - 28.0:
			# Arena do ginásio (ArenaGrid, plano kanto K3): pilares e muros dela bloqueiam dentro do disco.
			if relief != null and relief.sanctuary:
				return relief.blocks(point, 0.0)
			return ArenaGrid.active and ArenaGrid.solid_at(point)
		if gap < _veil_r:
			return true
	var tx := int(floor(point.x / float(Gen.TILE)))
	var ty := int(floor(point.y / float(Gen.TILE)))
	if Gen.terrain(tx, ty) != Gen.FLOOR:
		return true
	for b in range(-1, 2):
		for a in range(-1, 2):
			if not Gen.is_tree(tx + a, ty + b):
				continue
			if point.distance_squared_to(tree_foot(tx + a, ty + b)) < TREE_R * TREE_R:
				return true
	return Obstacles.blocks(point, 0.0)


## Valor da grade de tiro em `point` (fora da janela: livre). A fenda (veil) manda por cima: dentro do
## disco é livre, no anel da borda é muro. Para um ponto só; os laços em lote leem `shot_grid` direto
## e usam `veil()` uma vez por tique.
func shot_block(point: Vector2) -> int:
	if _veil_r > 0.0:
		var gap := point.distance_to(_veil_c)
		if gap < _veil_r - 28.0:
			return SHOT_WALL if ArenaGrid.active and ArenaGrid.shot_solid_at(point) else 0
		if gap < _veil_r:
			return SHOT_WALL
	var c := int(floor((point.x - shot_origin.x) / SHOT_CELL))
	var r := int(floor((point.y - shot_origin.y) / SHOT_CELL))
	if c < 0 or r < 0 or c >= shot_cols or r >= shot_rows:
		return 0
	return shot_grid[r * shot_cols + c]


## Fenda aberta: centro em xy, raio em z (≤ 0 sem fenda).
func veil() -> Vector3:
	return Vector3(_veil_c.x, _veil_c.y, _veil_r)


## Pé do tronco da árvore do tile, como p.x, p.y do web (js/world/world.js, makeProp):
## centro do tile em x e fundo do tile − 4 em y. É também a origem do Y-sort do Sprite2D, então
## quem está acima do pé desenha atrás da copa e quem está abaixo desenha na frente.
static func tree_foot(tx: int, ty: int) -> Vector2:
	return Vector2(tx * Gen.TILE + Gen.TILE / 2, ty * Gen.TILE + TREE_FOOT_Y)


## Empurra um círculo para fora de muros e troncos, deslizando (porte de collide() em
## js/world/world.js): caixa do tile para muro, círculo r + 13 para árvore, duas passadas.
## Dentro da fenda (veil), só vale o anel de muro dela.
func push_out(at: Vector2, r: float) -> Vector2:
	if _veil_r > 0.0:
		var off := at - _veil_c
		if off.length() < _veil_r:
			var room := maxf(_veil_r - 28.0 - r, 0.0)
			var inner := _veil_c + off.limit_length(room)
			if ArenaGrid.active:
				inner = ArenaGrid.push(inner, r)
				inner = _veil_c + (inner - _veil_c).limit_length(room)
			if relief != null and relief.sanctuary:
				inner = relief.push_in_disc(inner, r, _veil_c, room)
			return inner
	var e := at
	var size := float(Gen.TILE)
	for pass_ in 2:
		var t0x := int(floor((e.x - r) / size))
		var t1x := int(floor((e.x + r) / size))
		var t0y := int(floor((e.y - r) / size))
		var t1y := int(floor((e.y + r) / size))
		for ty in range(t0y, t1y + 1):
			for tx in range(t0x, t1x + 1):
				if Gen.terrain(tx, ty) == Gen.WALL:
					var box := Rect2(tx * size, ty * size, size, size)
					var q := Vector2(clampf(e.x, box.position.x, box.end.x), clampf(e.y, box.position.y, box.end.y))
					var d := e - q
					var d2 := d.length_squared()
					if d2 >= r * r:
						pass
					elif d2 > 1e-6:
						e += d / sqrt(d2) * (r - sqrt(d2))
					else:
						# Centro dentro da caixa: sai pelo lado mais perto.
						var l := e.x - box.position.x
						var rr := box.end.x - e.x
						var u := e.y - box.position.y
						var dn := box.end.y - e.y
						var m := minf(minf(l, rr), minf(u, dn))
						if m == l:
							e.x = box.position.x - r
						elif m == rr:
							e.x = box.end.x + r
						elif m == u:
							e.y = box.position.y - r
						else:
							e.y = box.end.y + r
		# Troncos: os vizinhos também, porque o pé fica perto do fundo do tile.
		var cx := int(floor(e.x / size))
		var cy := int(floor(e.y / size))
		for b in range(-1, 2):
			for a in range(-1, 2):
				if not Gen.is_tree(cx + a, cy + b):
					continue
				var foot := tree_foot(cx + a, cy + b)
				if _veil_hide > 0.0 and foot.distance_to(_veil_c) <= _veil_hide:
					continue
				var min_d := r + TREE_R
				var away := e - foot
				var dist2 := away.length_squared()
				if dist2 < min_d * min_d:
					var dist := maxf(sqrt(dist2), 0.01)
					e = foot + away / dist * min_d
		e = Obstacles.push(e, r)
	return e


# ---------------------------------------------------------------- janela

## Janela cujo centro fica mais perto do foco: [w, w + WIN) pedaços.
static func window_for(focus: Vector2) -> Vector2i:
	var size := float(Gen.CHUNK_PX)
	return Vector2i(roundi(focus.x / size - WIN_CW * 0.5), roundi(focus.y / size - WIN_CH * 0.5))


func _move_window(focus: Vector2, sync: bool) -> void:
	var w := window_for(focus)
	if w == _win and not sync:
		return
	var jump := sync or _win.x == _NONE or absi(w.x - _win.x) > JUMP_CHUNKS or absi(w.y - _win.y) > JUMP_CHUNKS
	# As células de obstáculo saem antes de a grade andar; _stamp_props as refaz na posição nova.
	for i in _prop_cells:
		if shot_grid[i] == SHOT_PROP:
			shot_grid[i] = 0
	if jump:
		shot_grid.fill(0)
	elif w != _win:
		_shift_shot(w - _win)
	_win = w
	shot_origin = Vector2(w) * float(Gen.CHUNK_PX)
	_prop_cells.clear()
	_props_seen = -1
	shot_version += 1
	_ground.position = shot_origin
	_queue.clear()
	for s in SLOTS:
		var sx := s % WIN_CW
		var sy := s / WIN_CW
		var cx := w.x + posmod(sx - w.x, WIN_CW)
		var cy := w.y + posmod(sy - w.y, WIN_CH)
		if _slot_cx[s] == cx and _slot_cy[s] == cy and _slot_ready[s] == 1 and not jump:
			continue
		# Vaga nova, salto ou vaga ainda pela metade: recomeça do zero (as etapas já feitas são refeitas).
		_release(s)
		_slot_cx[s] = cx
		_slot_cy[s] = cy
		MapFx.clear_slot(s, cx, cy)
		_slot_ready[s] = 0
		_slot_phase[s] = 0
		_queue.append(s)
	# Mais perto do foco primeiro.
	var fc := Gen.chunk_of(focus)
	var order: Array[Vector2i] = []
	for s in _queue:
		order.append(Vector2i(absi(_slot_cx[s] - fc.x) + absi(_slot_cy[s] - fc.y), s))
	order.sort()
	for i in order.size():
		_queue[i] = order[i].y
	if jump:
		_pump(Time.get_ticks_usec(), 1 << 40)
		_stamp_props()


## Refaz vagas pendentes e pré-gera pedaços até gastar `budget` µs desde `t0` (confere depois de cada pedaço).
func _pump(t0: int, budget: int) -> void:
	var stamped := false
	while not _queue.is_empty():
		var s := _queue[0]
		if _stamp_step(s):
			_queue.remove_at(0)
		stamped = true
		if Time.get_ticks_usec() - t0 >= budget:
			break
	if _queue.is_empty() and Time.get_ticks_usec() - t0 < budget and not (_plots != null and (_depth_dirty or _relief_dirty)):
		_prefetch(t0, budget)
	if _map_dirty:
		_map_dirty = false
		_map_img.set_data(WIN_TW, WIN_TH, false, Image.FORMAT_RGBA8, _map_bytes)
		_map_tex.update(_map_img)
	# Zona Safari, Celadon e Fuchsia: a textura da profundidade (5 MB) e a decoração da janela sobem uma vez só, com a fila vazia, cada uma no seu
	# quadro. O que entra está a mais de 600 px da vista, e estes poucos quadros de atraso não aparecem.
	if _plots != null and budget <= STREAM_USEC and (_depth_dirty or _relief_dirty):
		if stamped or not _queue.is_empty():
			return
		if _relief_dirty:
			_relief_dirty = false
			_apply_deco()
		else:
			_depth_dirty = false
			_depth_tex.update(_depth_img)
		return
	if _depth_dirty:
		_depth_dirty = false
		_depth_tex.update(_depth_img)
	if _queue.is_empty() and _relief_dirty:
		_relief_dirty = false
		_deco_dirty = true
	if _deco_dirty:
		_deco_dirty = false
		_apply_deco()
	if stamped:
		_props_seen = -1
	if _atmo_dirty and _queue.is_empty():
		_atmo_dirty = false
		atmo_version += 1


## Pré-gera o terreno da janela em volta de onde a câmera vai estar, com 1 pedaço de folga (as bordas leem vizinhos).
func _prefetch(t0: int, budget: int) -> void:
	var w := window_for(_focus + _vel * LEAD_S)
	for cy in range(w.y - 1, w.y + WIN_CH + 1):
		for cx in range(w.x - 1, w.x + WIN_CW + 1):
			if Gen.has_chunk(cx, cy):
				continue
			Gen.ensure_chunk(cx, cy)
			if Time.get_ticks_usec() - t0 >= budget:
				return


## Devolve o que a vaga tinha: árvores para o depósito e decoração e atmosfera vazias.
func _release(s: int) -> void:
	var list: Array = _slot_trees[s]
	for sprite: Sprite2D in list:
		sprite.visible = false
		_tree_pool.append(sprite)
	list.clear()
	_slot_land[s] = null
	if not _slot_deco[s].is_empty():
		_slot_deco[s] = PackedFloat32Array()
		_deco_dirty = true
	_slot_leaf[s] = PackedVector2Array()
	_slot_mist[s] = PackedVector2Array()
	_slot_fly[s] = PackedVector2Array()
	_atmo_dirty = true


## Carimba o pedaço da vaga em tudo o que a janela guarda, em etapas (uma por chamada, para o orçamento por quadro
## ser conferido entre elas; cada uma custa de ~0,1 a ~0,5 ms): 0 terreno, grade de tiro e pontos da atmosfera;
## 1 a DECO_STEPS decoração (DECO_ROWS linhas de tiles por etapa); depois a profundidade das árvores e as árvores.
## Devolve true quando a vaga fica pronta.
const DECO_STEPS := 4
const SAFARI_NEAR: Array[Vector2i] = [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
const DECO_ROWS := Gen.CHUNK / DECO_STEPS


func _stamp_step(s: int) -> bool:
	var cx := _slot_cx[s]
	var cy := _slot_cy[s]
	var tx0 := cx * Gen.CHUNK
	var ty0 := cy * Gen.CHUNK
	var phase := int(_slot_phase[s])
	# Zona Safari, Celadon e Fuchsia: antes do chão, o pedaço; antes da profundidade, os vizinhos que entram pela borda. Poucas filas por vez.
	if _plots != null and phase <= DECO_STEPS + 1:
		var near := SAFARI_NEAR[phase]
		if not _plots.warm(cx + near.x, cy + near.y):
			return false
	if phase == 0:
		_stamp_ground(s, tx0, ty0)
	elif _plots != null and phase <= DECO_STEPS:
		if phase == 1:
			_slot_land[s] = _plots.chunk(cx, cy)
			if _garden: # a azaleia cura: mesma célula e mesma pegada de sempre
				for a in (_slot_land[s] as CeladonLayout.Plot).azaleas:
					MapFx.stamp_prop(tx0 + a.z % Gen.CHUNK, ty0 + a.z / Gen.CHUNK, DECO.AZALEA, a.x, a.y)
			elif _village: # o musgo roxo deixa lento: idem
				for m in (_slot_land[s] as FuchsiaLayout.Plot).moss:
					MapFx.stamp_prop(tx0 + m.z % Gen.CHUNK, ty0 + m.z / Gen.CHUNK, DECO.MOSS, m.x, m.y)
	elif phase <= DECO_STEPS:
		_stamp_deco(s, tx0, ty0, phase - 1)
	elif phase == DECO_STEPS + 1:
		if _plots != null:
			if not relief.suspended:
				if not _plots.stamp_step(cx, cy, _depth_img):
					return false
				_depth_dirty = true
			_relief_dirty = true
		elif relief == null:
			_stamp_depth(tx0, ty0)
			_depth_dirty = true
		else:
			_relief_dirty = true
	else:
			var trees: Array = _slot_trees[s]
			if not _tree_tex.is_empty() and _plots == null:
				for j in Gen.CHUNK:
					for i in Gen.CHUNK:
						if Gen.is_tree(tx0 + i, ty0 + j):
							trees.append(_place_tree(tx0 + i, ty0 + j))
			_slot_ready[s] = 1
			slots_stamped += 1
			return true
	_slot_phase[s] += 1
	return false


## Vaga inteira de uma vez (checks e medição).
func _stamp(s: int) -> void:
	while not _stamp_step(s):
		pass


func _stamp_ground(s: int, tx0: int, ty0: int) -> void:
	var leaf := PackedVector2Array()
	var mist := PackedVector2Array()
	var fly := PackedVector2Array()
	var land: SafariLayout.Chunk = _plots.chunk(tx0 / Gen.CHUNK, ty0 / Gen.CHUNK) if _plots != null else null
	var c0 := (tx0 - _win.x * Gen.CHUNK) * _SHOT_PER
	var r0 := (ty0 - _win.y * Gen.CHUNK) * _SHOT_PER
	for j in Gen.CHUNK:
		var ty := ty0 + j
		var my := posmod(ty, WIN_TH)
		for i in Gen.CHUNK:
			var tx := tx0 + i
			var kind := Gen.terrain(tx, ty)
			var tree := Gen.is_tree(tx, ty)
			var o := (my * WIN_TW + (tx & (WIN_TW - 1))) * 4
			_map_bytes[o] = kind
			_map_bytes[o + 1] = (255 if tree else 0) if _plots == null else land.land[j * Gen.CHUNK + i]
			if _plant:
				_map_bytes[o + 2] = PlantLayout.cable(tx, ty)
				_map_bytes[o + 3] = PlantLayout.cable_step(tx, ty)
			elif _plots != null:
				_map_bytes[o + 2] = land.trail[j * Gen.CHUNK + i]
				_map_bytes[o + 3] = land.tall[j * Gen.CHUNK + i]
			elif _climb:
				if VictoryArt.unseen(tx, ty):
					_map_bytes[o] = Gen.WALL
				_map_bytes[o + 2] = VictoryArt.room_of(tx, ty) + 1
				_map_bytes[o + 3] = VictoryArt.mark(tx, ty)
			elif _tower:
				_map_bytes[o + 2] = SproutArt.zone(tx, ty)
				_map_bytes[o + 3] = SproutArt.light(tx, ty)
			elif _aerie:
				_map_bytes[o + 2] = VioletArt.zone(tx, ty)
				_map_bytes[o + 3] = VioletArt.ground(tx, ty)
			elif _ruins:
				_map_bytes[o + 2] = AlphArt.zone(tx, ty)
				_map_bytes[o + 3] = AlphArt.light(tx, ty)
			elif _mall:
				_map_bytes[o + 2] = GoldenrodArt.zone(tx, ty)
				_map_bytes[o + 3] = GoldenrodArt.light(tx, ty)
			elif _theater:
				_map_bytes[o + 2] = EcruteakArt.zone(tx, ty)
				_map_bytes[o + 3] = EcruteakArt.lamp(tx, ty)
			elif _dojo:
				_map_bytes[o + 2] = CianwoodArt.zone(tx, ty)
				_map_bytes[o + 3] = CianwoodLayout.seg(Vector2i(tx, ty)) + 1
			elif _azalea:
				_map_bytes[o + 2] = AzaleaArt.zone(tx, ty)
				_map_bytes[o + 3] = AzaleaArt.light(tx, ty)
			elif _olivine:
				_map_bytes[o + 2] = OlivineArt.zone(tx, ty)
				_map_bytes[o + 3] = OlivineArt.light(tx, ty)
			elif _blackthorn:
				_map_bytes[o + 2] = BlackthornArt.zone(tx, ty)
				_map_bytes[o + 3] = BlackthornArt.light(tx, ty)
			elif _silver:
				_map_bytes[o + 2] = SilverArt.zone(tx, ty)
				_map_bytes[o + 3] = SilverArt.light(tx, ty)
			elif _burned:
				_map_bytes[o + 2] = BurnedArt.zone(tx, ty)
				_map_bytes[o + 3] = BurnedArt.light(tx, ty)
			elif _winter:
				_map_bytes[o + 2] = MahoganyArt.zone(tx, ty)
				_map_bytes[o + 3] = MahoganyArt.hearth(tx, ty)
			elif _lake:
				_map_bytes[o + 2] = RageArt.zone(tx, ty)
				_map_bytes[o + 3] = RageLayout.dock(tx, ty)
			elif _whirl:
				_map_bytes[o + 2] = WhirlLayout.zone(tx, ty)
				_map_bytes[o + 3] = WhirlArt.glow(tx, ty)
			elif _bell:
				_map_bytes[o + 2] = BellArt.zone(tx, ty)
				_map_bytes[o + 3] = BellArt.field(tx, ty)
			if kind == Gen.WALL:
				for r in _SHOT_PER:
					var row := (r0 + j * _SHOT_PER + r) * shot_cols + c0 + i * _SHOT_PER
					for c in _SHOT_PER:
						shot_grid[row + c] = SHOT_WALL
			elif kind == Gen.LIQUID:
				if _plots == null or _village: # Safari e Celadon: sem névoa sobre o lago; o pântano fumega
					mist.append(Vector2(tx * Gen.TILE + 16, ty * Gen.TILE + 16))
				if not _foam:
					MapFx.stamp_liquid(tx, ty)
			elif tree or Gen.terrain(tx, ty - 1) == Gen.LIQUID:
				fly.append(Vector2(tx * Gen.TILE + 16 + 20, ty * Gen.TILE + 4))
				fly.append(Vector2(tx * Gen.TILE - 12, ty * Gen.TILE + 24))
			if _foam:
				var g := SeafoamLayout.ground(tx, ty)
				_map_bytes[o + 2] = g * 32
				_map_bytes[o + 3] = SeafoamArt.mark(tx, ty)
				if g != SeafoamLayout.G_NONE:
					MapFx.stamp_tile(tx, ty, g)
			if tree:
				for k in 4:
					var x := tx * Gen.TILE + 16 + int((PmdHash.unit(tx, ty, 300 + k) - 0.5) * 48.0)
					var y := ty * Gen.TILE + 28 - 36 - int(PmdHash.unit(tx, ty, 310 + k) * 40.0)
					leaf.append(Vector2(x, y))
	_stamp_trunks(tx0, ty0, c0, r0)
	_slot_leaf[s] = leaf
	# Gruta das Ilhas Espuma: a espuma já é o ar do canal; névoa macia e vagalume de lagoa não são daqui.
	_slot_mist[s] = PackedVector2Array() if _foam or _climb or _tower or _aerie or _ruins or _mall or _azalea or _theater or _dojo or _burned or _winter or _olivine or _lake or _whirl or _blackthorn or _bell or _silver else mist
	_slot_fly[s] = PackedVector2Array() if _foam or _climb or _tower or _aerie or _ruins or _mall or _azalea or _theater or _dojo or _burned or _winter or _olivine or _lake or _whirl or _blackthorn or _bell or _silver else fly
	_map_dirty = true
	_atmo_dirty = true
	shot_version += 1


## Decoração do pedaço em DECO_STEPS partes (`part` = 0..DECO_STEPS - 1); a última entrega o buffer da vaga.
func _stamp_deco(s: int, tx0: int, ty0: int, part: int) -> void:
	if theme.site == "elite_four":
		return
	var deco := _deco as DECO
	if part == 0:
		_deco_spots.clear()
	for j in range(part * DECO_ROWS, (part + 1) * DECO_ROWS):
		for i in Gen.CHUNK:
			if Gen.terrain(tx0 + i, ty0 + j) == Gen.FLOOR or _lake:
				var before := _deco_spots.size()
				deco.tile(tx0 + i, ty0 + j, _deco_spots)
				for k in range(before, _deco_spots.size()):
					var sp: Vector3 = _deco_spots[k]
					if MapFx.cell_code[int(sp.z)] != 0:
						MapFx.stamp_prop(tx0 + i, ty0 + j, int(sp.z), sp.x, sp.y)
	if part == DECO_STEPS - 1:
		_slot_deco[s] = deco.pack(_deco_spots)
		_deco_dirty = true


## Células de tronco do pedaço (as árvores do pedaço e do anel de 1 tile em volta, recortadas no pedaço).
func _stamp_trunks(tx0: int, ty0: int, c0: int, r0: int) -> void:
	var reach := int(ceil(TREE_R / float(SHOT_CELL))) + 1
	var side := Gen.CHUNK * _SHOT_PER
	for ty in range(ty0 - 1, ty0 + Gen.CHUNK + 1):
		for tx in range(tx0 - 1, tx0 + Gen.CHUNK + 1):
			if not Gen.is_tree(tx, ty):
				continue
			var foot := tree_foot(tx, ty)
			var fc := int(floor((foot.x - shot_origin.x) / SHOT_CELL))
			var fr := int(floor((foot.y - shot_origin.y) / SHOT_CELL))
			for r in range(maxi(fr - reach, r0), mini(fr + reach + 1, r0 + side)):
				for c in range(maxi(fc - reach, c0), mini(fc + reach + 1, c0 + side)):
					var mid := shot_origin + Vector2((c + 0.5) * SHOT_CELL, (r + 0.5) * SHOT_CELL)
					if mid.distance_squared_to(foot) < TREE_R * TREE_R and shot_grid[r * shot_cols + c] == 0:
						shot_grid[r * shot_cols + c] = SHOT_TRUNK


## Silhueta parada de cada árvore (sem o balanço, ±2 px no topo) carimbada no bloco do pedaço; onde duas se
## cobrem, fica a de pé mais embaixo (a que o Y-sort desenha por cima): carimbo de cima para baixo.
func _stamp_depth(tx0: int, ty0: int) -> void:
	var bx0 := tx0 * ART
	var by0 := ty0 * ART
	var side := Gen.CHUNK * ART
	var ox := posmod(bx0, WIN_TW * ART) - bx0
	var oy := posmod(by0, WIN_TH * ART) - by0
	_depth_img.fill_rect(Rect2i(bx0 + ox, by0 + oy, side, side), Color(0, 0, 0))
	var mx := (_tree_w / 2) / ART + 2
	var my := _tree_h / ART + 2
	for ty in range(ty0 - 1, ty0 + Gen.CHUNK + my):
		var code := Color(float(posmod(ty, DEPTH_WRAP) + 1) / 255.0, 0, 0)
		for tx in range(tx0 - mx, tx0 + Gen.CHUNK + mx):
			if not Gen.is_tree(tx, ty):
				continue
			var k := tree_index(tx, ty)
			var img := _tree_img[k]
			var left := tx * ART + ART / 2 - img.get_width() / 2
			var top := ty * ART + (TREE_FOOT_Y + 2) / PX - img.get_height()
			var runs := _tree_runs[k]
			for q in range(0, runs.size(), 3):
				var y := top + runs[q]
				if y < by0 or y >= by0 + side:
					continue
				var x0 := maxi(left + runs[q + 1], bx0)
				var x1 := mini(left + runs[q + 2], bx0 + side)
				if x1 > x0:
					_depth_img.fill_rect(Rect2i(x0 + ox, y + oy, x1 - x0, 1), code)


## Desliza a grade de tiro quando a janela anda `d` pedaços (|d| ≤ 1 em cada eixo); o que entra fica livre até a vaga
## ser carimbada.
func _shift_shot(d: Vector2i) -> void:
	var sx := d.x * Gen.CHUNK * _SHOT_PER
	var sy := d.y * Gen.CHUNK * _SHOT_PER
	var c0 := maxi(0, -sx)
	var c1 := mini(shot_cols, shot_cols - sx)
	var pre := PackedByteArray()
	pre.resize(c0)
	pre.fill(0)
	var post := PackedByteArray()
	post.resize(shot_cols - c1)
	post.fill(0)
	var blank := PackedByteArray()
	blank.resize(shot_cols)
	blank.fill(0)
	var out := PackedByteArray()
	for r in shot_rows:
		var orow := r + sy
		if orow < 0 or orow >= shot_rows:
			out.append_array(blank)
			continue
		out.append_array(pre)
		out.append_array(shot_grid.slice(orow * shot_cols + c0 + sx, orow * shot_cols + c1 + sx))
		out.append_array(post)
	shot_grid = out


## Refaz as células SHOT_PROP da grade de tiro a partir de Obstacles (só onde não há muro nem tronco).
func _stamp_props() -> void:
	_props_seen = Obstacles.version
	shot_version += 1
	for i in _prop_cells:
		if i < shot_grid.size() and shot_grid[i] == SHOT_PROP:
			shot_grid[i] = 0
	_prop_cells.clear()
	var extra := relief.count if relief != null and not relief.suspended and not relief.sanctuary else 0
	for k in Obstacles.count + extra:
		var index := k - Obstacles.count
		var foot := Obstacles.pos[k] if index < 0 else relief.centers[index]
		var rr := Obstacles.rad[k] if index < 0 else relief.radii[index]
		var reach := int(ceil(rr / float(SHOT_CELL))) + 1
		var fc := int(floor((foot.x - shot_origin.x) / SHOT_CELL))
		var fr := int(floor((foot.y - shot_origin.y) / SHOT_CELL))
		for r in range(fr - reach, fr + reach + 1):
			for c in range(fc - reach, fc + reach + 1):
				if c < 0 or r < 0 or c >= shot_cols or r >= shot_rows:
					continue
				var mid := shot_origin + Vector2((c + 0.5) * SHOT_CELL, (r + 0.5) * SHOT_CELL)
				if mid.distance_squared_to(foot) < rr * rr and shot_grid[r * shot_cols + c] == 0:
					shot_grid[r * shot_cols + c] = SHOT_PROP
					_prop_cells.append(r * shot_cols + c)


## Pontos da atmosfera na janela: "leaf" (copas), "mist" (lagos) ou "fly" (vaga-lumes: árvores e margens).
func atmo_spots(kind: String) -> PackedVector2Array:
	var src: Array[PackedVector2Array] = _slot_leaf if kind == "leaf" else (_slot_mist if kind == "mist" else _slot_fly)
	var out := PackedVector2Array()
	for s in SLOTS:
		out.append_array(src[s])
	return out


## Junta a decoração das vagas, de cima para baixo por linha de pedaços (dentro do pedaço já vem ordenada por y).
func _apply_deco() -> void:
	var buf := PackedFloat32Array()
	if _plots != null:
		_safari_deco(buf)
	for row in (0 if _plots != null else WIN_CH):
		var cy := _win.y + row
		for col in WIN_CW:
			var cx := _win.x + col
			var s := posmod(cy, WIN_CH) * WIN_CW + posmod(cx, WIN_CW)
			if _slot_cx[s] == cx and _slot_cy[s] == cy:
				buf.append_array(_slot_deco[s])
	(_deco as DECO).apply(buf, window_rect())
	if relief != null and not relief.suspended and not relief.sanctuary and _queue.is_empty():
		if theme.site == "elite_four":
			relief.league(window_rect())
		elif _plots != null:
			relief.fixed(_safari_bases())
		elif _plant:
			relief.plant(buf)
		elif _foam:
			relief.foam(buf, window_rect())
		elif _climb:
			relief.climb(buf)
			relief.stamp_gates(window_rect())
		elif _tower:
			relief.tower(buf, window_rect())
			relief.stamp_gates(window_rect())
		elif _aerie:
			relief.aerie(buf)
		elif _ruins:
			relief.ruins(buf)
		elif _mall:
			relief.mall(buf)
		elif _theater:
			relief.theater(buf)
		elif _dojo:
			relief.dojo(buf)
		elif _azalea:
			relief.glasshouse(buf)
		elif _olivine:
			relief.beacon(buf)
		elif _blackthorn:
			relief.dragon_den(buf)
		elif _silver:
			relief.mountain(buf)
		elif _burned:
			relief.scorched(buf)
		elif _winter:
			relief.winterhouse(buf)
		elif _lake:
			relief.flooded(buf)
		elif _whirl:
			relief.whirls(buf)
		elif _bell:
			relief.belfry(buf)
		else:
			relief.cave(buf)
		if _plots == null:
			_depth_tex.update(_depth_img)
		_props_seen = -1


## Fila de tiles por fila de tiles, atravessando os pedaços: as copas largas não ficam por baixo do capim do pedaço vizinho.
func _safari_deco(buf: PackedFloat32Array) -> void:
	for row in WIN_CH:
		for j in Gen.CHUNK:
			for col in WIN_CW:
				var land := _slot_land[posmod(_win.y + row, WIN_CH) * WIN_CW + posmod(_win.x + col, WIN_CW)]
				if land != null:
					buf.append_array(land.buf.slice(land.rows[j], land.rows[j + 1]))


func _safari_bases() -> PackedVector3Array:
	var out := PackedVector3Array()
	for land in _slot_land:
		if land != null:
			out.append_array(land.bases)
	return out


## Cercas que a manada derrubou (SafariLayout.fell): desenho e bases mudam agora; a silhueta da profundidade é recarimbada nos
## quadros seguintes, nos pedaços em volta de cada ponto. O campo de caminho lê as bases a cada 0,35 s (Obstacles.close_tiles).
func safari_fell(spots: PackedVector2Array) -> void:
	for s in SLOTS:
		if _slot_land[s] == null:
			continue
		_slot_land[s] = SafariLayout.chunk(_slot_cx[s], _slot_cy[s])
		var area := Rect2(Vector2(_slot_cx[s], _slot_cy[s]) * float(Gen.CHUNK_PX), Vector2.ONE * float(Gen.CHUNK_PX)).grow(120.0)
		for at in spots:
			if area.has_point(at) and not _queue.has(s):
				_slot_ready[s] = 0
				_slot_phase[s] = DECO_STEPS + 1
				_queue.append(s)
	_apply_deco()
	# Com fila, _apply_deco deixa as bases para depois; aqui elas saem no mesmo tick do desenho.
	if relief != null and not relief.suspended and not relief.sanctuary:
		relief.fixed(_safari_bases())
		_props_seen = -1


func _place_tree(tx: int, ty: int) -> Sprite2D:
	var sprite: Sprite2D
	if _tree_pool.is_empty():
		sprite = Sprite2D.new()
		sprite.name = "GenTree_%d" % _tree_made
		_tree_made += 1
		sprite.centered = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.material = _tree_mat
		sprite.scale = Vector2(PX, PX)
		# Adiado: a janela inicial é montada no _ready, com o mundo (pai) ainda montando os filhos.
		get_parent().add_child.call_deferred(sprite)
	else:
		sprite = _tree_pool.pop_back()
	# Silhueta como no web: variant = H(tx, ty, 51)·6 (js/world/world.js, drawProp).
	var tex: Texture2D = _tree_tex[tree_index(tx, ty)]
	sprite.texture = tex
	# Pé da árvore 2 px abaixo de p.y = fundo do tile − 4, como no web.
	sprite.offset = Vector2(0, -tex.get_height() * 0.5 + 1.0)
	sprite.position = tree_foot(tx, ty)
	sprite.visible = not _veiled(sprite.position)
	return sprite


func _veiled(foot: Vector2) -> bool:
	return _veil_hide > 0.0 and foot.distance_to(_veil_c) <= _veil_hide


## Chão, muros e água: um quad do tamanho da janela com terrain.gdshader (plano visual-cenario 2.1), que anda com
## a janela. O tipo e a árvore de cada tile vão numa textura de dados toroidal (um texel por tile).
func _build_terrain() -> void:
	_map_bytes.resize(WIN_TW * WIN_TH * 4)
	_map_bytes.fill(0)
	for i in range(3, _map_bytes.size(), 4):
		_map_bytes[i] = 255
	_map_img = Image.create_from_data(WIN_TW, WIN_TH, false, Image.FORMAT_RGBA8, _map_bytes)
	_map_tex = ImageTexture.create_from_image(_map_img)
	_depth_img = Image.create(WIN_TW * ART, WIN_TH * ART, false, Image.FORMAT_RG8 if _plots != null else Image.FORMAT_R8)
	_depth_tex = ImageTexture.create_from_image(_depth_img)
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = GroundShader.of(GroundShader.styles_of(theme))
	_terrain_mat.set_shader_parameter("map_tex", _map_tex)
	_terrain_mat.set_shader_parameter("map_size", Vector2i(WIN_TW, WIN_TH))
	_terrain_mat.set_shader_parameter("wrap", true)
	_apply_ground_theme()
	var w := float(WIN_TW * Gen.TILE)
	var h := float(WIN_TH * Gen.TILE)
	_ground = Polygon2D.new()
	_ground.name = "TerrainLayer"
	_ground.polygon = PackedVector2Array([Vector2.ZERO, Vector2(w, 0.0), Vector2(w, h), Vector2(0.0, h)])
	_ground.material = _terrain_mat
	_ground.z_index = -5
	add_child(_ground)
	_deco = MultiMeshInstance2D.new()
	_deco.name = "Deco"
	_deco.set_script(DECO)
	_deco.z_index = -4
	add_child(_deco)
	(_deco as DECO).use_theme(theme)
	_dress_deco_depth(_depth_style)


## O shader da Liga desenha os relevos na própria superfície. Mantém grade e colisão nas transições.
func dress_league_hall(stage: int, cfg: Dictionary) -> void:
	theme = SiteTheme.chamber(cfg)
	_deco.hide()
	relief.stage = stage
	_terrain_mat.set_shader_parameter("hall_cells", relief.placements)
	if not relief.suspended:
		relief.league(window_rect())
		_depth_tex.update(_depth_img)
		_stamp_props()
	_terrain_mat.set_shader_parameter("reliefs", load("res://assets/maps/league_reliefs.png"))
	_terrain_mat.set_shader_parameter("hall", stage)
	_terrain_mat.set_shader_parameter("hall_origin", _focus * 0.5)
	var wave := create_tween()
	wave.tween_method(_hall_wave, 0.0, 600.0, 1.25)
	wave.tween_callback(_hall_wave.bind(-1.0))
	_apply_ground_theme()


## Usina: o gerador de pé em `at` (`stands`: a silhueta dele encobre quem passa atrás) e a luz do setor (`lit`) no piso e nas
## lâmpadas das máquinas dele.
func set_plant_generator(at: Vector2, stands: bool, lit: bool) -> void:
	if not _plant:
		return
	var i := PlantLayout.gens.find(at)
	if i < 0:
		return
	_plant_gen[i].z = 1.0 if lit else 0.0
	_terrain_mat.set_shader_parameter("plant_gen", _plant_gen)
	var mask := 0
	for k in _plant_gen.size():
		if _plant_gen[k].z > 0.5:
			mask |= 1 << k
	(_deco.material as ShaderMaterial).set_shader_parameter("plant_lit", mask)
	var guest := relief.guests.find(at)
	if stands == (guest >= 0):
		return
	if stands:
		relief.guests.append(at)
	else:
		relief.guests.remove_at(guest)
	_deco_dirty = true


## Ilhas Espuma: a rachadura do tile mudou (SeafoamTide.cracks). Só o desenho.
func mark_foam(tile: Vector2i) -> void:
	if window_rect().has_point(Vector2(tile) * float(Gen.TILE)):
		_map_bytes[(posmod(tile.y, WIN_TH) * WIN_TW + posmod(tile.x, WIN_TW)) * 4 + 3] = SeafoamArt.mark(tile.x, tile.y)
		_map_dirty = true


## Torre Queimada: o canal B do tile (estágio do piso) muda sem carimbar o pedaço de novo.
func mark_burned(tile: Vector2i) -> void:
	if window_rect().has_point(Vector2(tile) * float(Gen.TILE)):
		_map_bytes[(posmod(tile.y, WIN_TH) * WIN_TW + posmod(tile.x, WIN_TW)) * 4 + 2] = BurnedArt.zone(tile.x, tile.y)
		_map_dirty = true


## Ilhas Espuma, por pedra: px de arte já raspados do sulco, setas acesas e a frente do gelo no canal (SeafoamTide).
func set_foam_rails(gone: Vector3, near: Vector3, front: Vector3) -> void:
	_terrain_mat.set_shader_parameter("foam_gone", gone)
	_terrain_mat.set_shader_parameter("foam_call", near)
	_terrain_mat.set_shader_parameter("foam_front", front)


## A pedra `i` está em `at`: a silhueta dela anda no campo de profundidade (a cada SeafoamRock.STEP px).
func set_foam_rock(i: int, at: Vector2) -> void:
	if _foam and relief != null and relief.move_guest(i, at, window_rect()):
		_depth_dirty = true


## Estrada Vitória: a silhueta da fachada da porta com o pé em `foot` (null: saiu).
func set_gate_mask(foot: Vector2, mask: Image) -> void:
	if not (_climb or _tower) or relief == null:
		return
	if mask == null:
		relief.gates.erase(foot)
	else:
		relief.gates[foot] = mask
	_deco_dirty = true


## Torre Sprout: as peças soltas que estão paradas (x, y do pé, peça), para a silhueta delas entrar na profundidade.
func set_loose(list: PackedVector3Array) -> void:
	if _tower and relief != null:
		relief.loose = list
		_deco_dirty = true


## Torre Sprout, Ginásio de Violet e Ruínas de Alph: um uniforme do piso (terrain_sprout, terrain_violet, terrain_alph) ou das peças (scenery_deco.gdshader).
func set_tower(name_: StringName, value: Variant, deco := false) -> void:
	(_deco.material as ShaderMaterial if deco else _terrain_mat).set_shader_parameter(name_, value)


func _hall_wave(radius: float) -> void:
	_terrain_mat.set_shader_parameter("hall_wave", radius)


## Profundidade do HD-2D no chão e nos muros, só onde o tema pede (`hd2d_depth`). Só desenho: grades e colisão não mudam. O
## Hd2dStyle pode chamar antes do _ready do mapa; aí o _apply_ground_theme aplica.
func set_depth_style(on: bool) -> void:
	_depth_style = on
	if _terrain_mat == null:
		return
	var deep := depth_active()
	_terrain_mat.set_shader_parameter("f_depth", deep)
	if _deco != null:
		_dress_deco_depth(deep)


## A profundidade do HD-2D está ligada aqui agora (Hd2dStyle: copas em primeiro plano).
func depth_active() -> bool:
	return _depth_style and theme.hd2d_depth


func _dress_deco_depth(on: bool) -> void:
	var mat := _deco.material as ShaderMaterial
	if not theme.hd2d_depth or mat == null:
		return
	mat.set_shader_parameter("f_depth", on)
	mat.set_shader_parameter("map_tex", _map_tex)
	mat.set_shader_parameter("map_size", Vector2i(WIN_TW, WIN_TH))


func _apply_ground_theme() -> void:
	_terrain_mat.set_shader_parameter("ground_style", theme.ground_style)
	set_depth_style(_depth_style)
	if _foam:
		_terrain_mat.set_shader_parameter("foam_rail", SeafoamArt.rails())
	_terrain_mat.set_shader_parameter("wall_moss", theme.wall_moss)
	_terrain_mat.set_shader_parameter("water_tint", Vector3(theme.water_tint.r, theme.water_tint.g, theme.water_tint.b))
	if theme.ground_style == 0:
		return
	var moss := PackedVector3Array()
	for c in theme.ground_moss:
		moss.append(Vector3(c.r, c.g, c.b))
	var litter := PackedVector3Array()
	for c in theme.ground_litter:
		litter.append(Vector3(c.r, c.g, c.b))
	_terrain_mat.set_shader_parameter("f_moss", moss)
	_terrain_mat.set_shader_parameter("f_litter", litter)
	_terrain_mat.set_shader_parameter("f_dapple", theme.ground_dapple)
	_terrain_mat.set_shader_parameter("f_shade", theme.ground_shade)
	if _plant:
		_plant_gen.clear()
		for g in PlantLayout.gens:
			_plant_gen.append(Vector4(floorf(g.x * 0.5), floorf(g.y * 0.5), 0.0, 0.0))
		_terrain_mat.set_shader_parameter("plant_gen", _plant_gen)
		_terrain_mat.set_shader_parameter("plant_art", DECO.PLANT_ART)


## A sombra das árvores escondidas pela fenda some junto (uniform veil do terrain.gdshader), e os Sprite2D também.
func _sync_veil() -> void:
	# O líquido escondido sob o disco (fenda, laboratório) não freia nem arrasta quem anda sozinho (free_step).
	MapFx.veil = Vector3(_veil_c.x, _veil_c.y, _veil_r)
	for list: Array in _slot_trees:
		for sprite: Sprite2D in list:
			sprite.visible = not _veiled(sprite.position)
	if _terrain_mat == null:
		return
	var hide := _veil_hide if _veil_r > 0.0 else -1.0
	_terrain_mat.set_shader_parameter("veil", Vector3(_veil_c.x, _veil_c.y, hide))
	if theme.hd2d_depth:
		(_deco.material as ShaderMaterial).set_shader_parameter("veil", Vector3(_veil_c.x, _veil_c.y, hide))
	for mat in _depth_users:
		mat.set_shader_parameter("veil", Vector3(_veil_c.x, _veil_c.y, hide))


## Liga o teste de profundidade com as árvores num material (horde_sheet.gdshader).
func use_tree_depth(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("tree_depth", _depth_tex)
	mat.set_shader_parameter("tile_px", float(Gen.TILE))
	mat.set_shader_parameter("foot_y", float(TREE_FOOT_Y))
	mat.set_shader_parameter("depth_wrap", float(DEPTH_WRAP))
	mat.set_shader_parameter("depth_on", true)
	mat.set_shader_parameter("relief_mode", relief != null)
	_depth_users.append(mat)
	_sync_veil()


## Névoa do clima num material da horda (horde_sheet.gdshader): o inimigo comum esmaece longe do jogador.
func use_weather_fog(mat: ShaderMaterial) -> void:
	if is_instance_valid(weather_map):
		weather_map.add_horde_material(mat)


static func tree_index(tx: int, ty: int) -> int:
	var shape := int(PmdHash.unit(tx, ty, 51) * 6.0) % TREE_SHAPES
	var warm := 1 if PmdHash.unit(tx, ty, 52) < 0.3 else 0
	return shape * 2 + warm


## Árvores: 6 silhuetas (ordem do web) × 2 paletas, pintadas por tree_painter.gd.
const PX := 2
const ART := 16 ## px de arte por tile
const TREE_SHAPES := 6


func _pixel_trees() -> Array[Texture2D]:
	_tree_img = WorldBake.load_trees(theme.tree_set if theme != null else "")
	var out: Array[Texture2D] = []
	_tree_runs.clear()
	for img in _tree_img:
		out.append(ImageTexture.create_from_image(img))
		_tree_w = maxi(_tree_w, img.get_width())
		_tree_h = maxi(_tree_h, img.get_height())
		var runs := PackedInt32Array()
		for y in img.get_height():
			var start := -1
			for x in img.get_width() + 1:
				var on := x < img.get_width() and img.get_pixel(x, y).a > 0.5
				if on and start < 0:
					start = x
				elif not on and start >= 0:
					runs.append_array(PackedInt32Array([y, start, x]))
					start = -1
		_tree_runs.append(runs)
	return out
