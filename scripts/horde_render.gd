class_name HordeRender
extends Node2D

## Desenho da horda em lote (plano horda-em-lote, T6). Filho do HordeSystem.
## - Todas as folhas Idle/Walk do elenco viram um atlas, montado uma vez no _ready.
## - Um único MultiMeshInstance2D desenha a horda toda, em ordem de Y (pés), num só draw call.
##   Um MultiMesh por folha deixaria a ordem por Y valer só dentro de cada espécie.
## - Barras de vida, só de quem levou dano (como js/entities/enemy.js:1274), no _draw deste nó,
##   por cima dos sprites.
## Supõe que o HordeSystem está na origem do mundo: horde.pos já é coordenada de desenho.
##
## Alinhamento com o PmdSprite: com rendering/2d/snap/snap_2d_transforms_to_pixel, o Godot
## arredonda a origem de cada CanvasItem na tela (depois da câmera, zoom k ≈ 1,13), e o pai já
## arredondado é repassado aos filhos: mundo T' = floor(Tc + 0,5), corpo S = floor(T' + k·x + 0,5),
## sprite = floor(S − k·2a + 0,5). O MultiMesh só tem a origem do nó arredondada (T'), não a de
## cada instância, então cada instância recebe o canto de mundo que cai nesse pixel, e a borda
## oposta também é arredondada (os vértices da instância são arredondados na tela; medido).
## Medido em 2026-11-29: em parte das posições o Sprite2D ainda cai 1 px adiante, por uma regra
## interna do Godot que não foi isolada. O check_horde aceita até 1 px de diferença de âncora.

const Wild := preload("res://scripts/wild_enemy.gd")
const SHADER := preload("res://shaders/horde_sheet.gdshader")
## 1 px de arte = 2 px de mundo (PmdSprite.ART, G.Sprites.PX no web).
const ART := PmdSprite.ART
## 4096 (o máximo seguro de textura no GL Compatibility): o elenco da run tem ~57 espécies e, em 2048, o atlas passava de 4096 de altura.
const ATLAS_WIDTH := 4096
const ATLAS_GAP := 2
const PAGE_ENCODE := 8192.0
const MAX_ATK_PAGES := 3
## 8 floats do Transform2D + 4 da cor + 4 do custom.
const STRIDE := 16
const INDEX_BITS := 12  # até 4096 inimigos na chave de ordenação
## Y da chave em 1/256 px: o Y-sort dos nós compara o y real, não o pixel.
const Y_SUBSTEPS := 256.0
const Y_OFFSET := 1 << 30  # y positivo na chave
const KEY_EMPTY := 0x7FFFFFFFFFFFFFFF
## Meio lado do retângulo de culling (px de mundo): bem além de onde o jogador consegue andar numa run.
const WORLD_AABB := 4.0e7
## Sinais no alfa da instância (lidos pelo horde_sheet.gdshader): 1 - 0,25 × reforçado - 0,5 × escudo.
## O escudo é uma aura ciano que segue a silhueta, no próprio shader da horda (plano 2026-12-03-melhorias-visuais-da-run,
## item 1): sem desenho extra. Antes era uma bolha fixa num MultiMesh à parte, deslocada em espécies grandes ou pequenas.
const SIGN_PACKED := 0.25
const SIGN_SHIELD := 0.5
## Fantasma da Torre Pokémon (plano kanto, K6; SiteTheme.phantom_near/far): só aparece perto do jogador (o shader dissolve o
## corpo pela distância). 1/8 no alfa, abaixo dos outros dois sinais.
const SIGN_PHANTOM := 0.125
const SIGN_ABOVE := 0.0625
## Medo (golpes-sombrio, T6): o inimigo assustado treme 1 px para os lados (a cada 2 quadros) e a tinta puxa para o lilás.
const FEAR_SHAKE := 1.0
const FEAR_TINT := Color(1.0, 0.8, 1.0)
## Marcador de apoio (losango do escudeiro e do invocador, enemy.js draw), num MultiMesh à parte com o shader
## horde_overlay.gdshader: quad de MARK_SIZE px com a base MARK_GAP px acima do ponto mais alto do sprite da espécie.
const OVERLAY_SHADER := preload("res://shaders/horde_overlay.gdshader")
const MARK_SIZE := 14.0
const MARK_GAP := 4.0
## 8 floats do Transform2D + 4 da cor (sem custom).
const MARK_STRIDE := 12

var _horde: HordeSystem
var _sprites: MultiMeshInstance2D
var _ov_mm: MultiMesh
var _ov_rid: RID
var _ov_buf := PackedFloat32Array()
var _mm: MultiMesh
var _mm_rid: RID
var _buf := PackedFloat32Array()
var _keys := PackedInt64Array()
var _last_n := 0
var _bars := false
# Transform do canvas (câmera) do quadro atual: escala, origem e origem arredondada do nó.
var _kx := 1.0
var _ky := 1.0
var _tsnap := Vector2.ZERO
# Altura do ponto mais alto do sprite acima dos pés, em px de arte, por espécie (Idle e Walk, todos os quadros).
var _species_top := PackedFloat32Array()
# Origem de cada folha no atlas (índice = espécie * ANIMS_PER_SPECIES + anim, como HordeSystem.sheet_*).
var _sheet_page := PackedInt32Array()
var _sheet_ox := PackedFloat32Array()
var _sheet_oy := PackedFloat32Array()
var _atk_textures: Array[ImageTexture] = []
var _empty_atk_tex: ImageTexture
var _material: ShaderMaterial
var _depth_linked := false
var _above_mask := 0
## Fantasmas que só aparecem perto (Torre Pokémon): espécie -> 1 se é do tipo Fantasma (do elenco da run), raios e jogador.
var _phantom_sp := PackedByteArray()
var _phantom_near := 0.0
var _phantom_far := 0.0
var _player: Node2D


func setup(horde: HordeSystem) -> void:
	_horde = horde
	# Depois do Camera2D (prioridade 0), para ler o transform da câmera deste quadro.
	process_priority = 1000
	var atlas := _build_atlas()
	var cap := horde.capacity
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = _unit_quad()
	_mm.instance_count = cap
	_mm.visible_instance_count = 0
	# Culling: com o buffer escrito direto (multimesh_set_buffer), o retângulo do MultiMesh não
	# acompanha as instâncias e o Godot recortava a horda inteira quando a câmera saía de onde
	# os primeiros nasceram. Com o mapa infinito (plano 2026-12-08-mapa-infinito) o retângulo fixo é enorme
	# (WORLD_AABB px de cada lado da origem): a horda sempre está perto da câmera, então nunca é recortada.
	_mm.custom_aabb = AABB(Vector3(-WORLD_AABB, -WORLD_AABB, -1.0), Vector3(WORLD_AABB * 2.0, WORLD_AABB * 2.0, 2.0))
	_mm_rid = _mm.get_rid()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	_sprites = MultiMeshInstance2D.new()
	_sprites.name = "Sprites"
	_sprites.multimesh = _mm
	_sprites.texture = atlas
	_sprites.material = mat
	_material = mat
	_apply_atk_atlases()
	_sprites.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Atrás do próprio nó: as barras (_draw deste nó) ficam por cima dos sprites.
	_sprites.show_behind_parent = true
	add_child(_sprites)
	_ov_mm = MultiMesh.new()
	_ov_mm.transform_format = MultiMesh.TRANSFORM_2D
	_ov_mm.use_colors = true
	_ov_mm.mesh = _mm.mesh
	_ov_mm.instance_count = cap
	_ov_mm.visible_instance_count = 0
	_ov_mm.custom_aabb = _mm.custom_aabb
	_ov_rid = _ov_mm.get_rid()
	var ov_mat := ShaderMaterial.new()
	ov_mat.shader = OVERLAY_SHADER
	var ov := MultiMeshInstance2D.new()
	ov.name = "Marks"
	ov.multimesh = _ov_mm
	ov.material = ov_mat
	add_child(ov)
	_ov_buf.resize(cap * MARK_STRIDE)
	_ov_buf.fill(0.0)
	_buf.resize(cap * STRIDE)
	_buf.fill(0.0)
	_keys.resize(cap)
	_keys.fill(KEY_EMPTY)


func _process(_delta: float) -> void:
	if _horde == null:
		return
	if not _depth_linked:
		_link_depth()
	_fill()


## Profundidade com as árvores: o mapa entrega a textura e atualiza o veil (plano visual-cenario, 8).
func _link_depth() -> void:
	_depth_linked = true
	var theme := SiteTheme.current()
	_phantom_near = theme.phantom_near
	_phantom_far = theme.phantom_far
	_link_phantom()
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map and map.has_method("use_tree_depth"):
		map.call("use_tree_depth", _material)
		if _material.get_shader_parameter("relief_mode") == true:
			_above_mask = HordeSystem.FLAG_HOVERS
	if map and map.has_method("use_weather_fog"):
		map.call("use_weather_fog", _material) # névoa do clima (plano 2026-12-08-clima-no-mapa)


## Escreve o buffer do MultiMesh com os vivos em ordem de Y. Sem alocação.
func _fill() -> void:
	var h := _horde
	var n := h.count
	var pos := h.pos
	var flags := h.flags
	var hp := h.hp
	var max_hp := h.max_hp
	var species := h.species
	var frame := h.frame
	var facing := h.facing
	var flash := h.flash
	var lift := h.lift
	var shield := h.shield
	var fear := h.fear_left ## Medo (golpes-sombrio, T6): o assustado treme e fica pálido-lilás
	var shiver := Engine.get_process_frames()
	var kind := h.kind
	var sheet_w := h.sheet_w
	var sheet_h := h.sheet_h
	var sheet_n := h.sheet_n
	var sheet_rows := h.sheet_rows
	var sheet_ax := h.sheet_ax
	var sheet_ay := h.sheet_ay
	var dead := HordeSystem.FLAG_DEAD
	var walk := HordeSystem.FLAG_WALK
	var atk_flag := HordeSystem.FLAG_ATK
	var packed := HordeSystem.FLAG_PACKED
	var tint_g := Wild.FLASH_TINT.g
	var tint_b := Wild.FLASH_TINT.b
	var ct := get_canvas_transform()
	_kx = ct.x.x
	_ky = ct.y.y
	_tsnap = (ct.origin + Vector2(0.5, 0.5)).floor()
	var kx := _kx
	var ky := _ky
	var tsx := _tsnap.x
	var tsy := _tsnap.y
	# Chave = (y + offset) << bits | índice. Mortos e vagas vão para o fim com KEY_EMPTY.
	var any_hurt := false
	# Névoa (plano 2026-12-08-clima-no-mapa): longe do jogador, sem marcador de apoio (o corpo some no shader).
	var fog_on := WeatherMap.fog > 0.5
	var fog_c := WeatherMap.fog_center
	var fog_r2 := WeatherMap.fog_far * WeatherMap.fog_far
	# Fantasmas da Torre: o centro da revelação é o jogador (o shader dissolve pela distância).
	var ph_on := not _phantom_sp.is_empty()
	var ph_c := Vector2.ZERO
	var ph_r2 := _phantom_far * _phantom_far
	var ph_n := _phantom_sp.size()
	if ph_on:
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node2D
		ph_c = _player.global_position if _player != null else Vector2.ZERO
		_material.set_shader_parameter("phantom", Vector4(ph_c.x, ph_c.y, _phantom_near, _phantom_far))
	for i in n:
		if (flags[i] & dead) != 0:
			_keys[i] = KEY_EMPTY
			continue
		_keys[i] = ((int(floor(pos[i].y * Y_SUBSTEPS)) + Y_OFFSET) << INDEX_BITS) | i
		if hp[i] < max_hp[i]:
			any_hurt = true
	for i in range(n, _last_n):
		_keys[i] = KEY_EMPTY
	_last_n = n
	_keys.sort()
	var visible := 0
	var ov := 0
	var mask := (1 << INDEX_BITS) - 1
	for k in n:
		var key := _keys[k]
		if key == KEY_EMPTY:
			break
		var i := key & mask
		var f_i := flags[i]
		var anim := HordeSystem.ANIM_ATK if (f_i & atk_flag) != 0 else (HordeSystem.ANIM_WALK if (f_i & walk) != 0 else HordeSystem.ANIM_IDLE)
		var sheet := species[i] * HordeSystem.ANIMS_PER_SPECIES + anim
		var w := float(sheet_w[sheet])
		var fh := float(sheet_h[sheet])
		var col := mini(frame[i], sheet_n[sheet] - 1)
		var row := mini(facing[i], sheet_rows[sheet] - 1)
		# Canto do quadro com o pixel (ax, ay) nos pés, no pixel de tela em que o Sprite2D cairia.
		var at := pos[i]
		var afraid := fear[i] > 0.0
		if afraid:
			at.x += FEAR_SHAKE if ((shiver + i) & 2) != 0 else -FEAR_SHAKE
		var sx := floorf(tsx + kx * at.x + 0.5)
		var sy := floorf(tsy + ky * (at.y - lift[i]) + 0.5)
		var left := floorf(sx - kx * sheet_ax[sheet] * ART + 0.5)
		var top := floorf(sy - ky * sheet_ay[sheet] * ART + 0.5)
		var right := floorf(left + kx * w * ART + 0.5)
		var bottom := floorf(top + ky * fh * ART + 0.5)
		var b := visible * STRIDE
		_buf[b] = (right - left) / kx
		_buf[b + 1] = 0.0
		_buf[b + 2] = 0.0
		_buf[b + 3] = (left - tsx) / kx
		_buf[b + 4] = 0.0
		_buf[b + 5] = (bottom - top) / ky
		_buf[b + 6] = 0.0
		_buf[b + 7] = (top - tsy) / ky
		var flashing := flash[i] > 0.0
		# r = Y dos pés (mundo), para a profundidade com as árvores; o shader usa 1 como tinta.
		_buf[b + 8] = at.y
		_buf[b + 9] = tint_g if flashing else (FEAR_TINT.g if afraid else 1.0)
		_buf[b + 10] = tint_b if flashing else (FEAR_TINT.b if afraid else 1.0)
		var phantom := ph_on and species[i] < ph_n and _phantom_sp[species[i]] == 1
		var signs := (SIGN_PACKED if (f_i & packed) != 0 else 0.0) + (SIGN_SHIELD if shield[i] > 0.0 else 0.0) + (SIGN_PHANTOM if phantom else 0.0)
		_buf[b + 11] = 1.0 - signs - (SIGN_ABOVE if (f_i & _above_mask) != 0 else 0.0)
		_buf[b + 12] = _sheet_ox[sheet] + float(col) * w
		_buf[b + 13] = _sheet_oy[sheet] + float(_sheet_page[sheet]) * PAGE_ENCODE + float(row) * fh
		_buf[b + 14] = w
		_buf[b + 15] = fh
		visible += 1
		var kd := kind[i]
		if (kd == HordeSystem.KIND_SHIELDER or kd == HordeSystem.KIND_SUMMONER) and not (fog_on and at.distance_squared_to(fog_c) > fog_r2) and not (phantom and at.distance_squared_to(ph_c) > ph_r2):
			# Losango acima da cabeça, pela altura real do sprite da espécie.
			var o := ov * MARK_STRIDE
			var head := floorf(sy - ky * (_species_top[species[i]] * ART + MARK_GAP) + 0.5)
			_ov_buf[o] = MARK_SIZE
			_ov_buf[o + 3] = (sx - tsx) / kx - MARK_SIZE * 0.5
			_ov_buf[o + 5] = MARK_SIZE
			_ov_buf[o + 7] = (head - tsy) / ky - MARK_SIZE
			var mark := h.SHIELDER_COLOR if kd == HordeSystem.KIND_SHIELDER else h.SUMMONER_COLOR
			_ov_buf[o + 8] = mark.r
			_ov_buf[o + 9] = mark.g
			_ov_buf[o + 10] = mark.b
			_ov_buf[o + 11] = 1.0
			ov += 1
	RenderingServer.multimesh_set_buffer(_mm_rid, _buf)
	_mm.visible_instance_count = visible
	RenderingServer.multimesh_set_buffer(_ov_rid, _ov_buf)
	_ov_mm.visible_instance_count = ov
	if any_hurt or _bars:
		queue_redraw()
	_bars = any_hurt


func _draw() -> void:
	var h := _horde
	if h == null:
		return
	var half := Wild.HP_BAR_WIDTH * 0.5
	var fog_on := WeatherMap.fog > 0.5 # névoa: barra só de quem está à vista
	var fog_c := WeatherMap.fog_center
	var fog_r2 := WeatherMap.fog_far * WeatherMap.fog_far
	var ph_n := _phantom_sp.size() # Fantasma longe (Torre): sem barra
	var ph_c := _player.global_position if ph_n > 0 and _player != null and is_instance_valid(_player) else Vector2.ZERO
	var ph_r2 := _phantom_far * _phantom_far
	for i in h.count:
		if (h.flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		if h.hp[i] >= h.max_hp[i]:
			continue
		if fog_on and h.pos[i].distance_squared_to(fog_c) > fog_r2:
			continue
		if ph_n > 0 and h.species[i] < ph_n and _phantom_sp[h.species[i]] == 1 and h.pos[i].distance_squared_to(ph_c) > ph_r2:
			continue
		# Origem do inimigo no pixel em que o nó wild_enemy cairia (mesma regra do _fill).
		var p := h.pos[i]
		var at := Vector2((floorf(_tsnap.x + _kx * p.x + 0.5) - _tsnap.x) / _kx, (floorf(_tsnap.y + _ky * p.y + 0.5) - _tsnap.y) / _ky)
		var fill := clampf(h.hp[i] / maxf(h.max_hp[i], 1.0), 0.0, 1.0)
		draw_rect(Rect2(at.x - half, at.y + Wild.HP_BAR_Y, Wild.HP_BAR_WIDTH, Wild.HP_BAR_HEIGHT), Wild.HP_BAR_BACK)
		var tone := Wild.HP_BAR_OK if fill > Wild.HP_BAR_LOW_AT else Wild.HP_BAR_LOW
		draw_rect(Rect2(at.x - half, at.y + Wild.HP_BAR_Y, Wild.HP_BAR_WIDTH * fill, Wild.HP_BAR_HEIGHT), tone)


## Elenco novo (HordeSystem.set_cast): refaz o atlas e a origem das folhas. Sem inimigos vivos.
func rebuild_atlas() -> void:
	_sprites.texture = _build_atlas()
	_apply_atk_atlases()
	_link_phantom()


func _apply_atk_atlases() -> void:
	if _material == null:
		return
	if _empty_atk_tex == null:
		var blank := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		blank.fill(Color(0, 0, 0, 0))
		_empty_atk_tex = ImageTexture.create_from_image(blank)
	for p in MAX_ATK_PAGES:
		var tex: Texture2D = _atk_textures[p] if p < _atk_textures.size() else _empty_atk_tex
		_material.set_shader_parameter("atk_atlas_%d" % p, tex)


## Quais espécies do elenco são Fantasma (só com o tema que esconde os Fantasmas; uma vez por elenco).
func _link_phantom() -> void:
	_phantom_sp.resize(0)
	if _phantom_far <= 0.0 or _horde == null or _horde.run_cast == null:
		_material.set_shader_parameter("phantom", Vector4(0.0, 0.0, 0.0, 0.0))
		return
	var defs := _horde.run_cast.defs
	_phantom_sp.resize(defs.size())
	for sid in defs.size():
		_phantom_sp[sid] = 1 if (defs[sid].get("types", []) as Array).has("ghost") else 0


## Junta as folhas Idle/Walk de cada espécie na página 0 e as de ataque (`Shoot`/`Charge`) em páginas extras ≤ 4096×4096.
func _build_atlas() -> ImageTexture:
	var h := _horde
	var per := HordeSystem.ANIMS_PER_SPECIES
	var sheets := h.sheet_w.size()
	var sp_count := h.species_dex.size()
	var images: Array[Image] = []
	images.resize(sheets)
	var base_order: Array[int] = []
	var atk_order: Array[int] = []
	for sp in sp_count:
		for anim in per:
			var s := sp * per + anim
			if anim == HordeSystem.ANIM_ATK:
				if h.species_has_atk[sp] == 0 or h.sheet_n[s] <= 0:
					continue
				var atk_name := h.species_atk_anim[sp]
				var apath := "res://assets/pokemon/%d/%s.png" % [h.species_dex[sp], atk_name]
				var atex := load(apath) as Texture2D
				var aimg: Image = atex.get_image() if atex else null
				if aimg == null:
					continue
				if aimg.is_compressed():
					aimg.decompress()
				aimg.convert(Image.FORMAT_RGBA8)
				images[s] = aimg
				atk_order.append(s)
				continue
			var anim_name := "Walk" if anim == HordeSystem.ANIM_WALK else "Idle"
			var path := "res://assets/pokemon/%d/%s.png" % [h.species_dex[sp], anim_name]
			var tex := load(path) as Texture2D
			var img: Image = tex.get_image() if tex else null
			if img == null:
				push_error("HordeRender: folha ausente %s" % path)
				img = Image.create(h.sheet_w[s] * h.sheet_n[s], h.sheet_h[s] * h.sheet_rows[s], false, Image.FORMAT_RGBA8)
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			images[s] = img
			base_order.append(s)

	_sheet_page.resize(sheets)
	_sheet_page.fill(0)
	_sheet_ox.resize(sheets)
	_sheet_ox.fill(0.0)
	_sheet_oy.resize(sheets)
	_sheet_oy.fill(0.0)

	# Página 0: apenas Idle e Walk (idêntica para o check_horde).
	base_order.sort_custom(func(a: int, b: int) -> bool: return images[a].get_height() > images[b].get_height())
	var x := 0
	var y := 0
	var shelf := 0
	for s in base_order:
		var img := images[s]
		if x + img.get_width() > ATLAS_WIDTH:
			x = 0
			y += shelf + ATLAS_GAP
			shelf = 0
		_sheet_page[s] = 0
		_sheet_ox[s] = x
		_sheet_oy[s] = y
		x += img.get_width() + ATLAS_GAP
		shelf = maxi(shelf, img.get_height())
	_measure_tops(images)
	var atlas := Image.create(ATLAS_WIDTH, maxi(1, y + shelf), false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	for s in base_order:
		var img := images[s]
		atlas.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(int(_sheet_ox[s]), int(_sheet_oy[s])))

	# Páginas 1..MAX_ATK_PAGES: folhas de ataque em lotes ≤ 4096×4096 para GL Compatibility.
	_atk_textures.clear()
	atk_order.sort_custom(func(a: int, b: int) -> bool: return images[a].get_height() > images[b].get_height())
	var cur_list: Array[int] = []
	var page_lists: Array[Array] = []
	var page_heights: Array[int] = []
	var ax := 0
	var ay := 0
	var ashelf := 0
	for s in atk_order:
		var img := images[s]
		var iw := img.get_width()
		var ih := img.get_height()
		if ax + iw > ATLAS_WIDTH:
			ax = 0
			ay += ashelf + ATLAS_GAP
			ashelf = 0
		if ay + ih > ATLAS_WIDTH and not cur_list.is_empty():
			if page_lists.size() + 1 >= MAX_ATK_PAGES:
				# Sem espaço nas páginas extras: desativa folha de ataque além do limite sem estourar 4096.
				h.species_has_atk[s / per] = 0
				continue
			page_lists.append(cur_list)
			page_heights.append(maxi(1, ay + ashelf))
			cur_list = []
			ax = 0
			ay = 0
			ashelf = 0
		_sheet_page[s] = page_lists.size() + 1
		_sheet_ox[s] = ax
		_sheet_oy[s] = ay
		cur_list.append(s)
		ax += iw + ATLAS_GAP
		ashelf = maxi(ashelf, ih)
	if not cur_list.is_empty():
		page_lists.append(cur_list)
		page_heights.append(maxi(1, ay + ashelf))
	for p in page_lists.size():
		var pimg := Image.create(ATLAS_WIDTH, page_heights[p], false, Image.FORMAT_RGBA8)
		pimg.fill(Color(0, 0, 0, 0))
		for s_var: Variant in page_lists[p]:
			var s := int(s_var)
			var img := images[s]
			pimg.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(int(_sheet_ox[s]), int(_sheet_oy[s])))
		_atk_textures.append(ImageTexture.create_from_image(pimg))

	return ImageTexture.create_from_image(atlas)


## Ponto mais alto do corpo acima dos pés (px de arte), por espécie, para o marcador de apoio. Uma faixa por
## linha de quadros da folha: get_used_rect dá o topo mais alto entre os quadros daquela direção.
func _measure_tops(images: Array[Image]) -> void:
	var h := _horde
	var per := HordeSystem.ANIMS_PER_SPECIES
	var n := h.species_dex.size()
	_species_top.resize(n)
	for sp in n:
		var top := 0.0
		for anim in 2:
			var s := sp * per + anim
			var img := images[s]
			if img == null:
				continue
			var fh := h.sheet_h[s]
			for row in h.sheet_rows[s]:
				var used := img.get_region(Rect2i(0, row * fh, img.get_width(), fh)).get_used_rect()
				if used.size.y > 0:
					top = maxf(top, h.sheet_ay[s] - float(used.position.y))
		_species_top[sp] = top


## Quad de (0, 0) a (1, 1) com UV igual à posição.
func _unit_quad() -> ArrayMesh:
	var verts := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh
