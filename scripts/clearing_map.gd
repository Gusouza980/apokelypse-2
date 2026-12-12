extends Node2D

const Gen := preload("res://scripts/world_gen.gd")
const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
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
var _tree_img: Array[Image] = []
## Silhueta de cada árvore em corridas horizontais (y, x0, x1) para carimbar a profundidade com fill_rect.
var _tree_runs: Array[PackedInt32Array] = []
var _tree_w := 0
var _tree_h := 0
## Profundidade das árvores para quem é desenhado em lote por cima delas (horda): por pixel de
## arte da janela, a linha (codificada, DEPTH_WRAP) do pé da árvore mais à frente que cobre o pixel.
var _depth_img: Image
var relief: Obstacles.Relief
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
	_build_terrain()
	if theme.site == "cerulean_cave" or theme.site == "elite_four":
		relief = Obstacles.Relief.new(_depth_img, theme.site == "elite_four")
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
	if _queue.is_empty() and Time.get_ticks_usec() - t0 < budget:
		_prefetch(t0, budget)
	if _map_dirty:
		_map_dirty = false
		_map_img.set_data(WIN_TW, WIN_TH, false, Image.FORMAT_RGBA8, _map_bytes)
		_map_tex.update(_map_img)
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
const DECO_ROWS := Gen.CHUNK / DECO_STEPS


func _stamp_step(s: int) -> bool:
	var cx := _slot_cx[s]
	var cy := _slot_cy[s]
	var tx0 := cx * Gen.CHUNK
	var ty0 := cy * Gen.CHUNK
	var phase := int(_slot_phase[s])
	if phase == 0:
		_stamp_ground(s, tx0, ty0)
	elif phase <= DECO_STEPS:
		_stamp_deco(s, tx0, ty0, phase - 1)
	elif phase == DECO_STEPS + 1:
		if relief == null:
			_stamp_depth(tx0, ty0)
			_depth_dirty = true
		else:
			_relief_dirty = true
	else:
			var trees: Array = _slot_trees[s]
			if not _tree_tex.is_empty():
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
			_map_bytes[o + 1] = 255 if tree else 0
			if kind == Gen.WALL:
				for r in _SHOT_PER:
					var row := (r0 + j * _SHOT_PER + r) * shot_cols + c0 + i * _SHOT_PER
					for c in _SHOT_PER:
						shot_grid[row + c] = SHOT_WALL
			elif kind == Gen.LIQUID:
				mist.append(Vector2(tx * Gen.TILE + 16, ty * Gen.TILE + 16))
				MapFx.stamp_liquid(tx, ty)
			elif tree or Gen.terrain(tx, ty - 1) == Gen.LIQUID:
				fly.append(Vector2(tx * Gen.TILE + 16 + 20, ty * Gen.TILE + 4))
				fly.append(Vector2(tx * Gen.TILE - 12, ty * Gen.TILE + 24))
			if tree:
				for k in 4:
					var x := tx * Gen.TILE + 16 + int((PmdHash.unit(tx, ty, 300 + k) - 0.5) * 48.0)
					var y := ty * Gen.TILE + 28 - 36 - int(PmdHash.unit(tx, ty, 310 + k) * 40.0)
					leaf.append(Vector2(x, y))
	_stamp_trunks(tx0, ty0, c0, r0)
	_slot_leaf[s] = leaf
	_slot_mist[s] = mist
	_slot_fly[s] = fly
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
			if Gen.terrain(tx0 + i, ty0 + j) == Gen.FLOOR:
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
	for row in WIN_CH:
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
		else:
			relief.cave(buf)
		_depth_tex.update(_depth_img)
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
	_depth_img = Image.create(WIN_TW * ART, WIN_TH * ART, false, Image.FORMAT_R8)
	_depth_tex = ImageTexture.create_from_image(_depth_img)
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = TERRAIN_SHADER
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


func _hall_wave(radius: float) -> void:
	_terrain_mat.set_shader_parameter("hall_wave", radius)


func _apply_ground_theme() -> void:
	_terrain_mat.set_shader_parameter("ground_style", theme.ground_style)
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
