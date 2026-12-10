extends Node2D

## Jardim das Pegadas: a arena do Mew na fenda (docs/plans/2026-12-04-mew-jogo-da-imitacao.md).
## Substitui o rift_arena.gd só para o dex 151. Mesmo raio da arena genérica (11 tiles) e o mesmo
## limite de movimento (rift_system._keep); nada aqui tem colisão.
##
## Camadas (o nó fica em z −1, como a arena genérica, e as peças altas entram no y-sort do mundo):
## - Floor: um quad com shaders/mew_garden_floor.gdshader (pedra violeta, musgo, pólen, meio-fio,
##   gramado, sombra de nuvem).
## - Prints: as trilhas de pegadas no pólen, um _draw estático (um lote, um atlas).
## - GroundFx: terra escura sob os blocos, sombras dos blocos, dos cristais, das folhas no ar e da
##   cópia/Mew. Redesenha só durante a cena.
## - Loose: folhas e seixos soltos (struct-of-arrays, um _draw). Sobem no salto do templo.
## - Props (irmão no mundo, y-sort): cristais, o cristal alto do norte, os blocos enormes e o ator
##   da cena (cópia / Mew). Peças únicas do mapa, um nó cada.
## - Fx: partículas GPU (pólen no sol, tufos de pouso, terra caindo dos blocos, poeira do encaixe,
##   brilho da revelação, estouro da bolha, rastro do Mew).
## Tudo o que se mexe na cena é função do tempo `t` (mew_cue.gd): pular a cena cai no estado certo.
## Também é dona da música do Mew (bus Music), que entra no roteiro e acompanha a luta.

const Cue := preload("res://scripts/mew_cue.gd")
const ActorScript := preload("res://scripts/mew_actor.gd")
const FLOOR_SHADER := preload("res://shaders/mew_garden_floor.gdshader")
const ATLAS_SHADER := preload("res://shaders/mew_atlas.gdshader")
const CLOUD_SHADER := preload("res://shaders/mew_garden_clouds.gdshader")
const PULSE_SHADER := preload("res://shaders/mew_glow_pulse.gdshader")
const Kit := preload("res://scripts/cine_kit.gd")
const GLOW_TEX := preload("res://assets/vfx/glow.png")
const SMOKE_TEX := preload("res://assets/vfx/smoke.png")
const SPARK_TEX := preload("res://assets/vfx/spark.png")
const THEME_PATH := "res://assets/audio/mew/mew_theme.wav"
const THEME_META := "res://assets/audio/mew/mew_theme.json"

## 1 px de arte = 2 px de mundo (PmdSprite.ART, PX do web).
const ART := PmdSprite.ART
const TILE := 32.0
const RADIUS := 11.0 * TILE
const FLOOR_HALF := 1500.0
## O piso é assado uma vez nesta área (px de mundo, centrada na arena; 1 texel = 2 px). Cobre a vista
## da luta (raio de movimento + meia tela) e a da cena; além dela fica a cor do gramado distante.
const BAKE_HALF := 1120.0

## O cristal alto e estreito da metade norte, onde a cena começa e o Mew pousa.
const CRYSTAL_BASE := Vector2(0, -195)
const CRYSTAL_H := 136.0

const CRYSTAL_W := 36.0

## Blocos enormes da borda: canto da frente (centro x, linha do chão) e (largura, fundo do topo,
## altura da face, quanto sobe no salto do templo). O primeiro é o maior da arena.
const BLOCK_AT: Array[Vector2] = [
	Vector2(440, -24), Vector2(-406, -36), Vector2(-292, -280), Vector2(294, -292), Vector2(-394, 218),
	Vector2(410, 240), Vector2(-98, -398), Vector2(126, -402), Vector2(-216, 396), Vector2(228, 396),
]
const BLOCK_DIM: Array[Vector4] = [
	Vector4(224, 112, 112, 128), Vector4(124, 72, 58, 92), Vector4(104, 64, 52, 86), Vector4(112, 66, 54, 90),
	Vector4(116, 70, 54, 84), Vector4(132, 78, 60, 96), Vector4(96, 60, 46, 80), Vector4(104, 62, 48, 82),
	Vector4(92, 58, 44, 74), Vector4(96, 60, 44, 76),
]
## Perspectiva dos blocos: o topo desliza para longe do centro da arena (px por px de altura, na borda),
## o que mostra uma face lateral (como se a câmera estivesse sobre o centro).
const PARALLAX := 0.2
## Quanto o bloco afunda no encaixe ao bater (px) e por quanto tempo (s).
const BLOCK_SINK := 3.0
const BLOCK_SINK_T := 0.16
## Grupos de cristais rosados na borda (entre os blocos).
const CLUSTER_AT: Array[Vector2] = [
	Vector2(-312, 128), Vector2(-318, -112), Vector2(-178, -300), Vector2(186, -294), Vector2(340, 44),
	Vector2(244, 244), Vector2(-246, 246), Vector2(40, -352),
]
## Onde a trilha de patas redondas encontra um cristal (CLUSTER_AT[0]).
const TRAIL_CLUSTER := 0
## A folha larga onde a trilha sinuosa termina.
const BROAD_LEAF_AT := Vector2(-150, -98)

const N_LEAVES := 64
## Folhas pequenas desenhadas maiores que 1 px de arte = 2 px, para a silhueta ler de longe.
const LEAF_SCALE := 0.85
const N_PEBBLES := 64
const SEED := 151

const PINK_DEEP := Color(0.42, 0.13, 0.42)
const PINK_MID := Color(0.80, 0.34, 0.68)
const PINK_LIGHT := Color(0.99, 0.67, 0.87)
const PINK_PALE := Color(1.0, 0.9, 0.97)
const PINK_INK := Color(0.27, 0.07, 0.27)

var t := -1.0
var _cine := false
var _theme_loop := Vector2i.ZERO

# peças
var _floor: Node2D
var _bake: SubViewport
var _prints: Node2D
var _ground: Node2D
var _loose: MultiMeshInstance2D
var _stamp_mm: MultiMeshInstance2D
var _props: Node2D
var _fx: Node2D
var _north: Node2D
var _actor: Node2D
var _blocks: Array[Node2D] = []
var _clusters: Array[Node2D] = []
var _music: AudioStreamPlayer

# texturas geradas uma vez
var _shadow_tex: Texture2D
var _atlas: Texture2D
var _regions: Array[Rect2] = []
var _stamps: Texture2D
var _stamp_rects: Array[Rect2] = []
var _block_tex: Array[Texture2D] = []
var _earth_tex: Array[Texture2D] = []
var _rect_shadow: Texture2D
var _block_mesh: Array[ArrayMesh] = []
var _block_key := PackedVector3Array()

# blocos (estado por quadro)
var _bz := PackedFloat32Array()
var _brot := PackedFloat32Array()
var _bjit := PackedFloat32Array()

# cristais: base local ao grupo, (altura, largura, inclinação, gasto), grupo
var _cr_base := PackedVector2Array()
var _cr_dim := PackedVector4Array()
var _cr_group := PackedInt32Array()

# soltos (folhas e depois seixos), struct-of-arrays
var _kind := PackedInt32Array()
var _home := PackedVector2Array()
var _land := PackedVector2Array()
var _up := PackedFloat32Array()
var _rise := PackedFloat32Array()
var _rise_dur := PackedFloat32Array()
var _fall := PackedFloat32Array()
var _fall_dur := PackedFloat32Array()
var _rot0 := PackedFloat32Array()
var _spin := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _size := PackedFloat32Array()
var _pos := PackedVector2Array()
var _z := PackedFloat32Array()
var _ang := PackedFloat32Array()
## Achatamento da folha girando no próprio eixo (1 de frente, negativo mostra o verso).
var _flat := PackedFloat32Array()
var _tint := PackedColorArray()
var _airborne := false
var _uv_done := false

# pegadas: posição, ângulo, tipo de carimbo
var _print_at := PackedVector2Array()
var _print_ang := PackedFloat32Array()
var _print_kind := PackedInt32Array()
var _snake := PackedVector2Array()

# sombra do ator (cópia/Mew): chão (x, y) e altura; alpha 0 esconde
var actor_shadow := Vector3.ZERO
var actor_shadow_a := 0.0
var actor_shadow_w := 22.0

# partículas
var _motes: GPUParticles2D
var _puffs: Array[GPUParticles2D] = []
var _puff_next := 0
var _crumbs: Array[GPUParticles2D] = []
var _dust: Array[GPUParticles2D] = []
var _debris: Array[GPUParticles2D] = []
var _sparkle: GPUParticles2D
var _pop: GPUParticles2D
var _trail: GPUParticles2D


## Cristal grande da arena como abrigo dos ataques do Mew (plano ataques-dos-lendarios): a base, em mundo.
func hazard_blockers() -> PackedVector3Array:
	return PackedVector3Array([Vector3(global_position.x + CRYSTAL_BASE.x, global_position.y + CRYSTAL_BASE.y, 22.0)])


func _ready() -> void:
	z_index = -1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_textures()
	_build_loose()
	_build_prints()
	_build_crystals()
	_bz.resize(BLOCK_AT.size())
	_block_mesh.resize(BLOCK_AT.size())
	_block_key.resize(BLOCK_AT.size())
	_block_key.fill(Vector3(-1, -1, -1))
	_brot.resize(BLOCK_AT.size())
	_bjit.resize(BLOCK_AT.size())
	# piso assado: uma SubViewport desenha o shader uma vez (UPDATE_ONCE); depois é só uma textura
	_bake = SubViewport.new()
	_bake.name = "FloorBake"
	_bake.disable_3d = true
	_bake.size = Vector2i(int(BAKE_HALF), int(BAKE_HALF))
	_bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	var paint := ColorRect.new()
	paint.size = Vector2(_bake.size)
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR_SHADER
	mat.set_shader_parameter("radius", RADIUS)
	mat.set_shader_parameter("baked", true)
	mat.set_shader_parameter("span", Vector2(BAKE_HALF * 2.0, BAKE_HALF * 2.0))
	paint.material = mat
	_bake.add_child(paint)
	add_child(_bake)
	_floor = Node2D.new()
	_floor.name = "Floor"
	_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	var clouds := Node2D.new()
	clouds.name = "Clouds"
	var cmat := ShaderMaterial.new()
	cmat.shader = CLOUD_SHADER
	clouds.material = cmat
	clouds.draw.connect(func() -> void: clouds.draw_rect(Rect2(-BAKE_HALF, -BAKE_HALF, BAKE_HALF * 2.0, BAKE_HALF * 2.0), Color.WHITE))
	add_child(clouds)
	_prints = _layer("Prints", _draw_prints)
	_stamp_mm = _batch("Stamps", _stamps, _print_at.size())
	_prints.add_child(_stamp_mm)
	for i in _print_at.size():
		var r := _stamp_rects[_print_kind[i]]
		_stamp_mm.multimesh.set_instance_transform_2d(i, Transform2D(_print_ang[i], r.size * ART, 0.0, _print_at[i]))
		_stamp_mm.multimesh.set_instance_custom_data(i, _uv(_stamps, r))
	_ground = _layer("GroundFx", _draw_ground)
	_loose = _batch("Loose", _atlas, _kind.size(), true)
	add_child(_loose)
	# folhas e seixos giram no ar: filtro linear evita o serrilhado da pixel art rotacionada
	_loose.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fx = Node2D.new()
	_fx.name = "Fx"
	_fx.z_as_relative = false
	_fx.z_index = 3
	add_child(_fx)
	_make_fx()
	set_time(0.0, 0.0)


## Monta as peças altas (cristais, blocos, ator) num irmão com y-sort, para o jogador passar na
## frente e atrás delas. Chamar depois de o nó estar no mundo e posicionado.
func mount() -> void:
	var world := get_parent()
	if world == null or _props != null:
		return
	_props = Node2D.new()
	_props.name = "MewProps"
	_props.y_sort_enabled = true
	_props.position = position
	world.add_child(_props)
	for i in CLUSTER_AT.size():
		var node := Node2D.new()
		node.name = "Crystals%d" % i
		node.position = CLUSTER_AT[i]
		var tris := Tris.new()
		_draw_cluster(i, tris)
		var mesh := tris.mesh()
		node.draw.connect(func() -> void: node.draw_mesh(mesh, null))
		_props.add_child(node)
		var glow := Node2D.new()
		var pulse := ShaderMaterial.new()
		pulse.shader = PULSE_SHADER
		pulse.set_shader_parameter("phase", CLUSTER_AT[i].x * 0.01)
		glow.material = pulse
		glow.draw.connect(_draw_cluster_glow.bind(i, glow))
		node.add_child(glow)
		_clusters.append(node)
	_north = Node2D.new()
	_north.name = "NorthCrystal"
	_north.position = CRYSTAL_BASE
	var north_tris := Tris.new()
	_draw_north(north_tris)
	var north_mesh := north_tris.mesh()
	_north.draw.connect(func() -> void: _north.draw_mesh(north_mesh, null))
	_props.add_child(_north)
	var north_glow := Node2D.new()
	north_glow.material = FireVfx.add_blend()
	north_glow.draw.connect(_draw_north_glow.bind(north_glow))
	_north.add_child(north_glow)
	for i in BLOCK_AT.size():
		var block := Node2D.new()
		block.name = "Block%d" % i
		block.position = BLOCK_AT[i]
		block.draw.connect(_draw_block.bind(i))
		_props.add_child(block)
		_blocks.append(block)
	_actor = Node2D.new()
	_actor.name = "MewActor"
	_actor.set_script(ActorScript)
	_props.add_child(_actor)
	_actor.process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.name = "MewMusic"
	_music.bus = &"Music"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)


func _exit_tree() -> void:
	if _props and is_instance_valid(_props):
		_props.queue_free()
	if _music:
		_music.stop()
		_music.stream = null


func actor() -> Node2D:
	return _actor


## Ponta polida do cristal do norte, onde o Mew pousa (local ao jardim).
func crystal_tip() -> Vector2:
	return CRYSTAL_BASE + Vector2(0, -CRYSTAL_H + 4.0)


func begin_cine() -> void:
	_cine = true
	t = 0.0


func end_cine() -> void:
	_cine = false


# ---------------------------------------------------------------- tempo

func _process(delta: float) -> void:
	_tick_music(delta)
	if _cine or get_tree().paused:
		return
	# depois da cena, as folhas mais leves ainda caem com a luta começada
	if t < Cue.LAST_LEAF + 0.3:
		var prev := t
		t += delta
		set_time(t, prev)


## Põe tudo no instante `now` do roteiro. `prev` serve para disparar as partículas que nascem num
## marco (só quando o salto é pequeno: pular a cena não solta poeira).
func set_time(now: float, prev: float) -> void:
	t = now
	var stepped := now - prev < 0.25 and now > prev
	_update_blocks(now)
	_update_loose(now)
	_update_fx(now, prev, stepped)
	var air := now >= Cue.LEAVES0 - 0.02 and now < Cue.LAST_LEAF + 0.2
	if air != _airborne:
		_airborne = air
		# no ar, as folhas passam por cima de tudo; no chão, ficam sob quem pisa
		_loose.z_as_relative = not air
		_loose.z_index = 3 if air else 0
	_place_loose()
	_ground.queue_redraw()
	for b in _blocks:
		b.queue_redraw()


func _update_blocks(now: float) -> void:
	for i in BLOCK_AT.size():
		var dim := BLOCK_DIM[i]
		var lift := dim.w
		var r0 := Cue.BLOCKS0 + float(i) * 0.06
		var z := 0.0
		var jit := 0.0
		if now >= r0 and now < Cue.PERCH:
			var u := now - r0
			if u < 0.18:
				# tremor antes de soltar do chão
				jit = sin(u * 95.0 + float(i)) * 1.6
			else:
				var k := Kit.smooth(clampf((u - 0.18) / (Cue.BLOCKS_UP - Cue.BLOCKS0 - 0.18), 0.0, 1.0))
				z = lift * k + sin(now * 1.3 + float(i) * 1.7) * 3.0 * k
		elif now >= Cue.PERCH and now < Cue.BLOCKS_LAND:
			var hold := lift + sin(Cue.PERCH * 1.3 + float(i) * 1.7) * 3.0
			var v := (now - Cue.PERCH) / (Cue.BLOCKS_LAND - Cue.PERCH)
			z = hold * (1.0 - v * v)
		elif now >= Cue.BLOCKS_LAND and now < Cue.BLOCKS_LAND + BLOCK_SINK_T:
			# o peso: afunda um pouco no encaixe e assenta
			z = -BLOCK_SINK * sin((now - Cue.BLOCKS_LAND) / BLOCK_SINK_T * PI)
		_bz[i] = z
		_bjit[i] = jit
		_brot[i] = 0.035 * sin(now * 1.1 + float(i) * 2.3) * clampf(z / lift, 0.0, 1.0)
		var key := Vector3(snappedf(z, 0.25), snappedf(_brot[i], 0.0005), jit + (snappedf(now, 0.05) if z > 0.5 else 0.0))
		if key != _block_key[i]:
			_block_key[i] = key
			_block_mesh[i] = _build_block_mesh(i, now)


func _update_loose(now: float) -> void:
	for i in _kind.size():
		var leaf := _kind[i] <= 4
		var z := 0.0
		var at := _home[i]
		var ang := _rot0[i]
		if now >= _rise[i]:
			var u := clampf((now - _rise[i]) / _rise_dur[i], 0.0, 1.0)
			var e := 1.0 - pow(1.0 - u, 3.0)
			if now < _fall[i]:
				var bob := sin((now - _rise[i]) * 1.8 + _phase[i]) * (4.0 if leaf else 2.0) * e
				z = _up[i] * e + bob
				at = _home[i] + Vector2(sin(now * 0.9 + _phase[i]) * (5.0 if leaf else 1.0), 0.0) * e
				ang = _rot0[i] + (sin(now * 1.4 + _phase[i]) * 0.6 if leaf else _spin[i] * (now - _rise[i]))
			else:
				var start_z := _up[i] + sin((_fall[i] - _rise[i]) * 1.8 + _phase[i]) * (4.0 if leaf else 2.0)
				var v := clampf((now - _fall[i]) / _fall_dur[i], 0.0, 1.0)
				if leaf:
					# folha: cai devagar, balançando de um lado para o outro
					z = start_z * (1.0 - v)
					var sway := sin(v * TAU * 1.6 + _phase[i]) * 14.0 * (1.0 - v)
					at = _home[i].lerp(_land[i], Kit.smooth(v)) + Vector2(sway, 0.0)
					ang = _rot0[i] + sin(v * TAU * 1.6 + _phase[i]) * 0.9 * (1.0 - v) + (_land[i].x - _home[i].x) * 0.01 * v
				else:
					# seixo: cai como pedra (aceleração) e quica de leve
					z = start_z * (1.0 - v * v)
					at = _home[i].lerp(_land[i], v)
					ang = _rot0[i] + _spin[i] * (now - _rise[i])
					var after := now - (_fall[i] + _fall_dur[i])
					if after > 0.0 and after < 0.16:
						z = sin(after / 0.16 * PI) * 3.0
		_pos[i] = at
		_z[i] = maxf(0.0, z)
		_ang[i] = ang
		var flat := 1.0
		if leaf and now >= _rise[i] and z > 0.5:
			if now < _fall[i]:
				flat = 0.72 + 0.28 * cos((now - _rise[i]) * 2.4 + _phase[i])
			else:
				# caindo: a folha vira no próprio eixo e mostra o verso
				var v := clampf((now - _fall[i]) / _fall_dur[i], 0.0, 1.0)
				flat = cos(v * TAU * 2.2 + _phase[i])
				flat = signf(flat) * maxf(absf(flat), 0.2)
		_flat[i] = flat


func _update_fx(now: float, prev: float, stepped: bool) -> void:
	for i in BLOCK_AT.size():
		var dim := BLOCK_DIM[i]
		var crumbs := _crumbs[i]
		var r0 := Cue.BLOCKS0 + float(i) * 0.06
		# terra caindo de baixo do bloco: muita ao soltar do chão, um fio enquanto ele fica suspenso
		var on := now > r0 + 0.12 and now < Cue.PERCH
		crumbs.emitting = on and stepped
		crumbs.amount_ratio = 1.0 if now < Cue.BLOCKS_UP + 0.3 else 0.3
		crumbs.position = BLOCK_AT[i] + Vector2(0, -_bz[i] + 6.0)
		if stepped and prev < Cue.BLOCKS_LAND and now >= Cue.BLOCKS_LAND:
			var dust := _dust[i]
			dust.position = BLOCK_AT[i] + Vector2(0, -dim.y * 0.3)
			dust.restart()
			var bits := _debris[i]
			bits.position = BLOCK_AT[i] + Vector2(0, -4.0)
			bits.restart()
	if stepped and prev < Cue.SWAP and now >= Cue.SWAP and _actor:
		_sparkle.global_position = _actor.call("body_center")
		_sparkle.restart()


## Dois tufos de pólen no pouso (um de cada lado dos pés). `at` em coordenadas de mundo.
func puff(at: Vector2, width: float) -> void:
	for side in [-1.0, 1.0]:
		var e := _puffs[_puff_next]
		_puff_next = (_puff_next + 1) % _puffs.size()
		e.global_position = at + Vector2(side * width * 0.5, 2.0)
		var m := e.process_material as ParticleProcessMaterial
		m.direction = Vector3(side, -0.6, 0.0)
		e.restart()


## Estouro da bolha (mundo).
func pop(at: Vector2) -> void:
	_pop.global_position = at
	_pop.restart()


## Rastro de brilho do Mew no ar (mundo).
func trail(at: Vector2, on: bool) -> void:
	_trail.global_position = at
	_trail.emitting = on


# ---------------------------------------------------------------- música

func start_music() -> void:
	if _music == null or _music.playing:
		return
	var stream := Kit.load_theme(THEME_PATH, THEME_META)
	if stream == null:
		return
	_music.stream = stream
	_music.volume_db = -4.0
	_music.play()


func music_playing() -> bool:
	return _music != null and _music.playing


## Volume da música: abaixa com o menu de pausa e some no fim da luta ou da run.
func _tick_music(delta: float) -> void:
	Kit.tick_music(_music, get_tree(), delta)


# ---------------------------------------------------------------- desenho

func _layer(layer_name: String, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = layer_name
	node.draw.connect(painter)
	add_child(node)
	return node


func _draw_floor() -> void:
	# além da área assada, o gramado escurecido da borda (fora da vista na luta e na cena)
	_floor.draw_rect(Rect2(-FLOOR_HALF, -FLOOR_HALF, FLOOR_HALF * 2.0, FLOOR_HALF * 2.0), Color(0.11, 0.17, 0.1))
	_floor.draw_texture_rect(_bake.get_texture(), Rect2(-BAKE_HALF, -BAKE_HALF, BAKE_HALF * 2.0, BAKE_HALF * 2.0), false)


## Um lote de quads (MultiMesh) que leem pedaços de um atlas: uma chamada de desenho por camada.
func _batch(batch_name: String, tex: Texture2D, count: int, colors := false) -> MultiMeshInstance2D:
	var quad := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	mm.use_colors = colors
	mm.mesh = quad
	mm.instance_count = count
	var node := MultiMeshInstance2D.new()
	node.name = batch_name
	node.multimesh = mm
	node.texture = tex
	var mat := ShaderMaterial.new()
	mat.shader = ATLAS_SHADER
	node.material = mat
	return node


func _uv(tex: Texture2D, r: Rect2) -> Color:
	var size := Vector2(tex.get_width(), tex.get_height())
	return Color(r.position.x / size.x, r.position.y / size.y, r.size.x / size.x, r.size.y / size.y)


func _draw_prints() -> void:
	# o rastro sinuoso (algo sem patas), que termina debaixo da folha larga
	if _snake.size() > 1:
		_prints.draw_polyline(_snake, Color(0.95, 0.9, 0.7, 0.35), 7.0)
		_prints.draw_polyline(_snake, Color(0.16, 0.12, 0.22, 0.55), 4.0)


func _draw_ground() -> void:
	# o encaixe que nunca recebeu luz, sob cada bloco erguido (coberto quando o bloco está no lugar)
	for i in BLOCK_AT.size():
		if _bz[i] > 0.5:
			_draw_socket(i)
	# sombras: ficam no chão; quanto mais alto o bloco, maior, mais suave, mais fraca e mais deslocada
	# para longe do sol (noroeste)
	for i in BLOCK_AT.size():
		var dim := BLOCK_DIM[i]
		var z := maxf(_bz[i], 0.0)
		var k := clampf(z / 150.0, 0.0, 1.0)
		var foot := Rect2(BLOCK_AT[i] + Vector2(-dim.x * 0.5, -dim.y), Vector2(dim.x, dim.y))
		var spread := foot.grow(4.0 + z * 0.16)
		spread.position += Vector2(7.0 + z * 0.34, 5.0 + z * 0.12)
		_ground.draw_texture_rect(_rect_shadow, spread, false, Color(0.02, 0.0, 0.05, lerpf(0.75, 0.32, k)))
		if z < 0.5:
			# oclusão no pé da face da frente: o bloco assentado pesa no chão
			_ground.draw_rect(Rect2(foot.position.x - 2.0, foot.end.y - 2.0, dim.x + 6.0, 5.0), Color(0.02, 0.0, 0.04, 0.45))
	for i in _cr_base.size():
		var dim := _cr_dim[i]
		var at := CLUSTER_AT[_cr_group[i]] + _cr_base[i] + Vector2(dim.x * 0.12, 2.0)
		var size := Vector2(dim.y * 1.8 + dim.x * 0.25, dim.y * 0.9)
		_ground.draw_texture_rect(_shadow_tex, Rect2(at - size * 0.5, size), false, Color(0.12, 0.02, 0.14, 0.5))
	var north := CRYSTAL_BASE + Vector2(18, 3)
	_ground.draw_texture_rect(_shadow_tex, Rect2(north - Vector2(42, 12), Vector2(84, 24)), false, Color(0.12, 0.02, 0.14, 0.55))
	for i in _kind.size():
		var z := _z[i]
		if z < 0.5:
			continue
		var s := _size[i] * (1.0 if _kind[i] <= 4 else 0.8)
		var w := s * (1.0 + z * 0.006)
		var at := _pos[i] + Vector2(z * 0.08, 1.0)
		_ground.draw_texture_rect(_shadow_tex, Rect2(at - Vector2(w, w * 0.4), Vector2(w * 2.0, w * 0.8)), false, Color(0.05, 0.0, 0.08, clampf(0.55 - z * 0.0015, 0.22, 0.55)))
	if actor_shadow_a > 0.01:
		var z := actor_shadow.z
		var w := actor_shadow_w * (1.0 - clampf(z / 260.0, 0.0, 0.45))
		var at := Vector2(actor_shadow.x, actor_shadow.y)
		_ground.draw_texture_rect(_shadow_tex, Rect2(at - Vector2(w, w * 0.38), Vector2(w * 2.0, w * 0.76)), false, Color(0.03, 0.0, 0.06, actor_shadow_a * clampf(0.75 - z * 0.002, 0.3, 0.75)))


func _place_loose() -> void:
	var mm := _loose.multimesh
	for i in _kind.size():
		var r := _regions[_kind[i]]
		var at := _pos[i] - Vector2(0, _z[i])
		# no ar fica um pouco maior (mais perto da câmera), o que ajuda a ler a altura
		var near := 1.0 + _z[i] / 360.0
		var k := ART * near * (_size[i] / 10.0 * LEAF_SCALE if _kind[i] <= 3 else 1.0)
		mm.set_instance_transform_2d(i, Transform2D(_ang[i], r.size * k * Vector2(1.0, _flat[i]), 0.0, at))
		# o verso da folha é mais claro
		mm.set_instance_color(i, _tint[i] * (1.18 if _flat[i] < 0.0 else 1.0))
		if not _uv_done:
			mm.set_instance_custom_data(i, _uv(_atlas, r))
	_uv_done = true


func _draw_block(i: int) -> void:
	if _block_mesh[i]:
		_blocks[i].draw_mesh(_block_mesh[i], _block_tex[i])


## Ponto (x, y no chão, z de altura) do bloco projetado na tela: o topo desliza `par` px por px de
## altura (perspectiva), e o bloco todo gira `rot` em volta do centro (balanço na suspensão).
func _proj(x: float, y: float, z: float, par: float, pivot: Vector2, rot: float) -> Vector2:
	var p := Vector2(x + par * z, y - z)
	return pivot + (p - pivot).rotated(rot)


## Malha do bloco (uma chamada de desenho): face lateral (a que olha para o centro da arena), frente
## e topo com a textura gerada, luz e oclusão por vértice (topo aceso, base escura), arestas acesas
## e, quando ergue, a base irregular de pedra e terra, torrões e raízes penduradas balançando.
func _build_block_mesh(i: int, now: float) -> ArrayMesh:
	var dim := BLOCK_DIM[i]
	var w := dim.x
	var d := dim.y
	var h := dim.z
	var L := _bz[i]
	var T := L + h
	var par := clampf(BLOCK_AT[i].x / 420.0, -1.0, 1.0) * PARALLAX
	var pivot := Vector2(_bjit[i], -d * 0.5 - h * 0.5 - L)
	var rot := _brot[i]
	var tex := _block_tex[i]
	var th := float(tex.get_height())
	var dv := float(int(d / ART)) / th
	var hv := float(int(h / ART)) / th
	var m := Quads.new()
	m.white = Vector2(0.5 / float(tex.get_width()), (th - 0.5) / th)
	var x0 := -w * 0.5 + _bjit[i]
	var x1 := w * 0.5 + _bjit[i]
	# face lateral: a que dá para o centro (esquerda se o bloco está à direita)
	var sx := x0 if par > 0.0 else x1
	if absf(par) > 0.01:
		var side := PackedVector2Array([_proj(sx, 0.0, L, par, pivot, rot), _proj(sx, -d, L, par, pivot, rot), _proj(sx, -d, T, par, pivot, rot), _proj(sx, 0.0, T, par, pivot, rot)])
		var u0 := 0.0 if par > 0.0 else 0.82
		var u1 := 0.18 if par > 0.0 else 1.0
		var suv := PackedVector2Array([Vector2(u0, dv + hv), Vector2(u1, dv + hv), Vector2(u1, dv), Vector2(u0, dv)])
		m.quad(side, suv, PackedColorArray([Color(0.36, 0.33, 0.42), Color(0.3, 0.28, 0.36), Color(0.52, 0.5, 0.6), Color(0.6, 0.57, 0.66)]))
	# frente: clara em cima, escura junto ao chão (oclusão)
	var fl := _proj(x0, 0.0, L, par, pivot, rot)
	var fr := _proj(x1, 0.0, L, par, pivot, rot)
	var tl := _proj(x0, 0.0, T, par, pivot, rot)
	var tr := _proj(x1, 0.0, T, par, pivot, rot)
	m.quad(PackedVector2Array([fl, fr, tr, tl]), PackedVector2Array([Vector2(0, dv + hv), Vector2(1, dv + hv), Vector2(1, dv), Vector2(0, dv)]),
		PackedColorArray([Color(0.58, 0.55, 0.62), Color(0.58, 0.55, 0.62), Color(0.96, 0.93, 0.98), Color(0.96, 0.93, 0.98)]))
	# topo: aceso, mais ainda na aresta da frente
	var bl := _proj(x0, -d, T, par, pivot, rot)
	var br := _proj(x1, -d, T, par, pivot, rot)
	m.quad(PackedVector2Array([bl, br, tr, tl]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, dv), Vector2(0, dv)]),
		PackedColorArray([Color(0.88, 0.86, 0.92), Color(0.88, 0.86, 0.92), Color(1.06, 1.04, 1.06), Color(1.06, 1.04, 1.06)]))
	m.line(tl, tr, 1.5, Color(1, 0.97, 1, 0.45))
	m.line(tl if par > 0.0 else tr, bl if par > 0.0 else br, 1.2, Color(1, 0.97, 1, 0.25))
	if L > 0.5:
		var k := clampf(L / 30.0, 0.0, 1.0)
		var sway := sin(now * 2.3 + float(i)) * 2.5 * k
		# base irregular: pedra quebrada e terra presa, mais funda no meio
		var n := 10
		var jag := PackedVector2Array()
		var juv := PackedVector2Array()
		var jcol := PackedColorArray()
		var center := (fl + fr) * 0.5
		for j in n + 1:
			var u := float(j) / float(n)
			var depth := (8.0 + 14.0 * _h(i, j, 41) + 12.0 * sin(u * PI)) * k
			jag.append(_proj(lerpf(x0, x1, u), 0.0, L - depth, par, pivot, rot))
			juv.append(Vector2(u, dv + hv + (6.0 * clampf(depth / 34.0, 0.0, 1.0) + 1.0) / th))
			jcol.append(Color(0.42, 0.37, 0.36))
		for j in n:
			m.tri(center, jag[j], jag[j + 1], Vector2(0.5, dv + hv + 0.5 / th), juv[j], juv[j + 1], Color(0.7, 0.64, 0.6), jcol[j], jcol[j + 1])
		var tuv := Vector2(0.5, dv + hv + 0.5 / th)
		m.tri(fl, center, jag[0], tuv, tuv, juv[0], Color(0.7, 0.64, 0.6), Color(0.7, 0.64, 0.6), jcol[0])
		m.tri(fr, jag[n], center, tuv, juv[n], tuv, Color(0.7, 0.64, 0.6), jcol[n], Color(0.7, 0.64, 0.6))
		# pedras quebradas presas na base (lascas mais claras)
		for c in 5:
			var j := 1 + int(_h(i, c, 48) * float(n - 2))
			var at := jag[j].lerp(center, 0.35 + 0.3 * _h(i, c, 49))
			var r := (3.0 + 4.0 * _h(i, c, 50)) * k
			var tuv0 := Vector2(_h(i, c, 52), dv + hv * 0.5)
			m.quad(PackedVector2Array([at + Vector2(-r, -r * 0.4), at + Vector2(r * 0.8, -r * 0.6), at + Vector2(r, r * 0.5), at + Vector2(-r * 0.6, r * 0.7)]),
				PackedVector2Array([tuv0, tuv0, tuv0, tuv0]), PackedColorArray([Color(0.75, 0.72, 0.8), Color(0.62, 0.6, 0.68), Color(0.45, 0.42, 0.5), Color(0.55, 0.52, 0.6)]))
		# raízes e torrões pendurados, balançando
		for r in 5:
			var j := 1 + int(_h(i, r, 43) * float(n - 2))
			var root_at := jag[j]
			var length := (12.0 + 18.0 * _h(i, r, 44)) * k
			var prev := root_at
			for seg in 4:
				var u := float(seg + 1) / 4.0
				var nxt := root_at + Vector2(sway * u * u + sin(u * 4.0 + float(r)) * 2.0, length * u)
				m.line(prev, nxt, 1.6 - 0.3 * u, Color(0.64, 0.52, 0.38, 0.95))
				prev = nxt
		for c in 4:
			var j := int(_h(i, c, 45) * float(n))
			var at := jag[j] + Vector2(sway * 0.6, (4.0 + 6.0 * _h(i, c, 46)) * k)
			var r := (2.0 + 2.5 * _h(i, c, 47)) * k
			m.quad(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]),
				PackedVector2Array([tuv, tuv, tuv, tuv]), PackedColorArray([Color(0.5, 0.42, 0.36), Color(0.45, 0.38, 0.32), Color(0.4, 0.34, 0.3), Color(0.45, 0.38, 0.32)]))
	return m.mesh()


## O encaixe que o bloco deixa: borda de terra rasgada, parede do fundo com estratos que escurecem
## para baixo, paredes laterais (a da esquerda na sombra), fundo úmido e uma aresta acesa na frente.
func _draw_socket(i: int) -> void:
	var dim := BLOCK_DIM[i]
	var foot := Rect2(BLOCK_AT[i] + Vector2(-dim.x * 0.5, -dim.y), Vector2(dim.x, dim.y))
	var rim := PackedVector2Array()
	var uvs := PackedVector2Array()
	var steps := int((dim.x + dim.y) * 2.0 / 9.0)
	for j in steps:
		var u := float(j) / float(steps)
		var perim := u * (dim.x + dim.y) * 2.0
		var p: Vector2
		if perim < dim.x:
			p = foot.position + Vector2(perim, 0)
		elif perim < dim.x + dim.y:
			p = foot.position + Vector2(dim.x, perim - dim.x)
		elif perim < dim.x * 2.0 + dim.y:
			p = foot.end - Vector2(perim - dim.x - dim.y, 0)
		else:
			p = foot.position + Vector2(0, dim.y - (perim - dim.x * 2.0 - dim.y))
		p += (p - foot.get_center()).normalized() * (1.0 + 4.0 * _h(i, j, 51))
		rim.append(p)
		uvs.append((p - foot.position) / foot.size)
	# borda de grama e musgo arrancados
	_ground.draw_polyline(rim + PackedVector2Array([rim[0]]), Color(0.17, 0.24, 0.13), 5.0)
	_ground.draw_polygon(rim, PackedColorArray([Color(0.55, 0.5, 0.5)]), uvs, _earth_tex[i])
	var wall := clampf(dim.y * 0.32, 12.0, 26.0)
	var x0 := foot.position.x
	var x1 := foot.end.x
	var y0 := foot.position.y
	var y1 := foot.end.y
	var lip := Color(0.4, 0.29, 0.2)
	var deep := Color(0.03, 0.02, 0.02)
	_ground.draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1 - 6, y0 + wall), Vector2(x0 + 6, y0 + wall)]), PackedColorArray([lip, lip, deep, deep]))
	for s in 3:
		var sy := y0 + wall * (0.25 + 0.25 * float(s))
		_ground.draw_line(Vector2(x0 + 3 + float(s) * 2.0, sy), Vector2(x1 - 3 - float(s) * 2.0, sy), Color(0.3, 0.21, 0.15, 0.5 - 0.12 * float(s)), 1.0)
	_ground.draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x0 + 6, y0 + wall), Vector2(x0 + 6, y1 - 2), Vector2(x0, y1)]), PackedColorArray([Color(0.12, 0.08, 0.07), deep, deep, Color(0.1, 0.07, 0.06)]))
	_ground.draw_polygon(PackedVector2Array([Vector2(x1, y0), Vector2(x1 - 6, y0 + wall), Vector2(x1 - 6, y1 - 2), Vector2(x1, y1)]), PackedColorArray([lip, Color(0.12, 0.08, 0.06), Color(0.12, 0.08, 0.06), Color(0.3, 0.22, 0.16)]))
	_ground.draw_polygon(PackedVector2Array([Vector2(x0 + 6, y0 + wall), Vector2(x1 - 6, y0 + wall), Vector2(x1 - 6, y0 + wall + 14), Vector2(x0 + 6, y0 + wall + 14)]), PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0)]))
	for r in 4:
		var rx := lerpf(x0 + 10.0, x1 - 10.0, _h(i, r, 53))
		_ground.draw_line(Vector2(rx, y0 + 2.0), Vector2(rx + 3.0 - 6.0 * _h(i, r, 54), y0 + wall * (0.5 + 0.4 * _h(i, r, 55))), Color(0.62, 0.52, 0.38, 0.8), 1.2)
	_ground.draw_line(Vector2(x0, y1 + 1.0), Vector2(x1, y1 + 1.0), Color(0.62, 0.56, 0.6, 0.8), 2.0)


func _draw_cluster(i: int, node: Tris) -> void:
	# de trás para frente (y crescente): a ordem foi gerada assim
	for c in _cr_base.size():
		if _cr_group[c] != i:
			continue
		var dim := _cr_dim[c]
		_crystal(node, _cr_base[c], dim.x, dim.y, dim.z, dim.w > 0.5)


func _draw_cluster_glow(i: int, glow: Node2D) -> void:
	for c in _cr_base.size():
		if _cr_group[c] != i:
			continue
		var dim := _cr_dim[c]
		var center := _cr_base[c] + Vector2(dim.z * dim.x * 0.5, -dim.x * 0.5)
		var s := dim.x * 1.5
		glow.draw_texture_rect(GLOW_TEX, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(0.9, 0.35, 0.7, 0.32))


## O cristal alto do norte: um prisma de três faces visíveis (sombra, meio, luz), com a ponta
## polida e lisa onde o Mew pousa, e dois cristais pequenos colados na base.
func _draw_north(n: Tris) -> void:
	_crystal(n, Vector2(-21, -2), 40.0, 15.0, -0.28, false)
	var h := CRYSTAL_H
	var w := CRYSTAL_W
	var shoulder := -h * 0.84
	var xs: Array[float] = [-w * 0.5, -w * 0.16, w * 0.22, w * 0.5]
	var lean := 1.5
	var tip := Vector2(lean + 1.0, -h)
	var tops: Array[Vector2] = [
		Vector2(xs[0] * 0.86 + lean, shoulder), Vector2(xs[1] * 0.6 + lean, shoulder - h * 0.07),
		Vector2(xs[2] * 0.6 + lean, shoulder - h * 0.07), Vector2(xs[3] * 0.86 + lean, shoulder),
	]
	var bottom := func(x: float) -> Vector2: return Vector2(x, 3.0 - 3.0 * (1.0 - absf(x) / (w * 0.5)))
	var lo: Array[Color] = [PINK_DEEP.darkened(0.1), PINK_MID.darkened(0.15), PINK_LIGHT.darkened(0.12)]
	var hi: Array[Color] = [PINK_MID, PINK_LIGHT, PINK_PALE]
	for f in 3:
		var b0: Vector2 = bottom.call(xs[f])
		var b1: Vector2 = bottom.call(xs[f + 1])
		n.draw_polygon(PackedVector2Array([b0, b1, tops[f + 1], tops[f]]), PackedColorArray([lo[f], lo[f], hi[f], hi[f]]))
		n.draw_polygon(PackedVector2Array([tops[f], tops[f + 1], tip]), PackedColorArray([hi[f], hi[f], PINK_PALE]))
	# arestas acesas e veios internos
	for e in [1, 2]:
		var b: Vector2 = bottom.call(xs[e])
		n.draw_line(b, tops[e], Color(1, 0.9, 0.98, 0.75), 1.5)
		n.draw_line(tops[e], tip, Color(1, 0.95, 1, 0.8), 1.2)
	n.draw_line(Vector2(xs[2] + 5.0, -10.0), Vector2(xs[2] * 0.6 + lean + 3.0, shoulder + 8.0), Color(1, 1, 1, 0.35), 2.0)
	n.draw_line(Vector2(xs[1] + 4.0, -24.0), Vector2(xs[1] + 7.0, -h * 0.55), Color(1, 0.85, 0.95, 0.25), 1.0)
	var outline := PackedVector2Array([bottom.call(xs[0]), tops[0], tip, tops[3], bottom.call(xs[3])])
	n.draw_polyline(outline, PINK_INK, 2.0)
	# a ponta gasta: lisa, arredondada e com brilho de polimento
	var cap := tip + Vector2(0, 5.0)
	n.draw_circle(cap, 7.5, PINK_LIGHT)
	n.draw_arc(cap, 7.5, PI * 1.05, PI * 1.95, 12, PINK_INK, 2.0)
	n.draw_circle(cap + Vector2(-2.5, -2.0), 2.6, Color(1, 1, 1, 0.95))
	n.draw_line(cap + Vector2(-6, 1.5), cap + Vector2(5, 2.5), Color(1, 1, 1, 0.4), 1.0)
	_crystal(n, Vector2(20, 4), 30.0, 13.0, 0.3, true)


func _draw_north_glow(glow: Node2D) -> void:
	var s := CRYSTAL_H * 1.3
	glow.draw_texture_rect(GLOW_TEX, Rect2(Vector2(-s * 0.4, -CRYSTAL_H * 0.5 - s * 0.5), Vector2(s * 0.8, s)), false, Color(0.9, 0.35, 0.72, 0.3))
	var tip := Vector2(0, -CRYSTAL_H + 4.0)
	glow.draw_texture_rect(GLOW_TEX, Rect2(tip - Vector2(22, 22), Vector2(44, 44)), false, Color(1.0, 0.75, 0.9, 0.35))


## Cristal facetado: face esquerda na sombra, direita acesa (o sol vem do noroeste, mas o rosa
## transmite luz), aresta central clara, contorno escuro. Gasto: a ponta foi polida e arredondada
## por alguém que pousa sempre ali.
func _crystal(on: Tris, base: Vector2, h: float, w: float, lean: float, worn: bool) -> void:
	var top := base + Vector2(lean * h, -h)
	var bl := base + Vector2(-w * 0.5, 0.0)
	var br := base + Vector2(w * 0.5, 0.0)
	var sl := base + Vector2(-w * 0.44 + lean * h * 0.78, -h * 0.78)
	var sr := base + Vector2(w * 0.44 + lean * h * 0.78, -h * 0.78)
	var rb := base + Vector2(w * 0.08, 1.5)
	var rm := base + Vector2(w * 0.06 + lean * h * 0.78, -h * 0.8)
	var left := PackedVector2Array([bl, rb, rm, top, sl])
	var right := PackedVector2Array([rb, br, sr, top, rm])
	on.draw_polygon(left, PackedColorArray([PINK_DEEP, PINK_DEEP.lerp(PINK_MID, 0.3), PINK_MID, PINK_LIGHT, PINK_MID.lerp(PINK_DEEP, 0.3)]))
	on.draw_polygon(right, PackedColorArray([PINK_MID, PINK_MID.lerp(PINK_DEEP, 0.2), PINK_LIGHT, PINK_PALE, PINK_LIGHT]))
	# veios internos e um reflexo comprido
	on.draw_line(rb.lerp(rm, 0.1) + Vector2(w * 0.12, 0), rm.lerp(top, 0.2) + Vector2(w * 0.08, 0), Color(1, 0.92, 0.98, 0.45), maxf(1.0, w * 0.08))
	on.draw_line(rb, rm, Color(1, 0.86, 0.96, 0.7), 1.5)
	on.draw_line(rm, top, Color(1, 0.95, 1, 0.8), 1.5)
	on.draw_polyline(PackedVector2Array([bl, sl, top, sr, br]), PINK_INK, 2.0)
	if worn:
		var cap := top + Vector2(0.0, w * 0.2)
		on.draw_circle(cap, w * 0.26, PINK_LIGHT)
		on.draw_arc(cap, w * 0.26, PI * 1.05, PI * 1.95, 12, PINK_INK, 2.0)
		on.draw_circle(cap + Vector2(-w * 0.07, -w * 0.08), w * 0.1, Color(1, 1, 1, 0.9))
		on.draw_line(cap + Vector2(-w * 0.18, w * 0.02), cap + Vector2(w * 0.16, w * 0.04), Color(1, 1, 1, 0.35), 1.0)


# ---------------------------------------------------------------- partículas

func _make_fx() -> void:
	# pólen solto no sol, sempre (também na luta): pouco, lento, claro
	_motes = _emitter(56, 7.0, SPARK_TEX, true, _ramp(Color(1, 0.97, 0.78), Color(1, 0.9, 0.6), Color(0.9, 0.8, 0.5)))
	_motes.preprocess = 7.0
	var mm := _motes.process_material as ParticleProcessMaterial
	mm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mm.emission_box_extents = Vector3(RADIUS * 1.2, RADIUS * 1.05, 0)
	mm.direction = Vector3(0.4, -1, 0)
	mm.spread = 70.0
	mm.initial_velocity_min = 3.0
	mm.initial_velocity_max = 12.0
	mm.scale_min = 0.08
	mm.scale_max = 0.18
	mm.turbulence_enabled = false
	_motes.emitting = true
	# tufos de pólen dos pousos (reaproveitados)
	for i in 6:
		var e := _emitter(10, 0.8, SMOKE_TEX, false, _ramp(Color(1, 0.96, 0.82, 0.8), Color(0.95, 0.9, 0.72, 0.5), Color(0.9, 0.85, 0.7, 0.0)))
		e.one_shot = true
		e.explosiveness = 0.9
		var m := e.process_material as ParticleProcessMaterial
		m.spread = 35.0
		m.initial_velocity_min = 20.0
		m.initial_velocity_max = 55.0
		m.damping_min = 60.0
		m.damping_max = 90.0
		m.gravity = Vector3(0, -6, 0)
		m.scale_min = 0.25
		m.scale_max = 0.5
		_puffs.append(e)
	for i in BLOCK_AT.size():
		var dim := BLOCK_DIM[i]
		# terra caindo de baixo do bloco enquanto ele sobe
		var c := _emitter(26, 0.6, SPARK_TEX, false, _ramp(Color(0.3, 0.22, 0.16), Color(0.24, 0.17, 0.12), Color(0.2, 0.14, 0.1)))
		var cm := c.process_material as ParticleProcessMaterial
		cm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		cm.emission_box_extents = Vector3(dim.x * 0.45, 2, 0)
		cm.direction = Vector3(0, 1, 0)
		cm.spread = 15.0
		cm.initial_velocity_min = 5.0
		cm.initial_velocity_max = 30.0
		cm.gravity = Vector3(0, 420, 0)
		cm.scale_min = 0.12
		cm.scale_max = 0.28
		_crumbs.append(c)
		# poeira do encaixe
		var d := _emitter(34, 1.3, SMOKE_TEX, false, _ramp(Color(0.86, 0.8, 0.9, 0.85), Color(0.7, 0.64, 0.74, 0.55), Color(0.5, 0.45, 0.56, 0.0)))
		d.one_shot = true
		d.explosiveness = 0.95
		var dm := d.process_material as ParticleProcessMaterial
		dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		dm.emission_box_extents = Vector3(dim.x * 0.55, dim.y * 0.3, 0)
		dm.direction = Vector3(0, -0.3, 0)
		dm.spread = 180.0
		dm.initial_velocity_min = 30.0
		dm.initial_velocity_max = 90.0
		dm.damping_min = 70.0
		dm.damping_max = 110.0
		dm.scale_min = 0.8
		dm.scale_max = 1.6
		_dust.append(d)
		# lascas e pedrinhas que pulam no impacto do encaixe
		var b := _emitter(20, 0.75, SPARK_TEX, false, _ramp(Color(0.62, 0.58, 0.64), Color(0.42, 0.36, 0.34), Color(0.3, 0.25, 0.22)))
		b.one_shot = true
		b.explosiveness = 1.0
		var bm := b.process_material as ParticleProcessMaterial
		bm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		bm.emission_box_extents = Vector3(dim.x * 0.5, 3, 0)
		bm.direction = Vector3(0, -1, 0)
		bm.spread = 65.0
		bm.initial_velocity_min = 70.0
		bm.initial_velocity_max = 170.0
		bm.gravity = Vector3(0, 520, 0)
		bm.scale_min = 0.2
		bm.scale_max = 0.42
		_debris.append(b)
	# revelação: faíscas rosas e brancas
	_sparkle = _emitter(46, 0.9, SPARK_TEX, true, _ramp(Color.WHITE, Color(1, 0.7, 0.9), Color(0.9, 0.4, 0.8)))
	_sparkle.one_shot = true
	_sparkle.explosiveness = 0.92
	var sm := _sparkle.process_material as ParticleProcessMaterial
	sm.spread = 180.0
	sm.initial_velocity_min = 60.0
	sm.initial_velocity_max = 170.0
	sm.damping_min = 120.0
	sm.damping_max = 200.0
	sm.scale_min = 0.25
	sm.scale_max = 0.55
	# estouro da bolha
	_pop = _emitter(28, 0.55, SPARK_TEX, true, _ramp(Color.WHITE, Color(1, 0.8, 0.95), Color(0.85, 0.55, 1.0)))
	_pop.one_shot = true
	_pop.explosiveness = 1.0
	var pm := _pop.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3(0, 0, 1)
	pm.emission_ring_radius = 22.0
	pm.emission_ring_inner_radius = 18.0
	pm.emission_ring_height = 0.0
	pm.spread = 180.0
	pm.initial_velocity_min = 30.0
	pm.initial_velocity_max = 70.0
	pm.scale_min = 0.18
	pm.scale_max = 0.35
	# rastro do Mew voando
	_trail = _emitter(40, 0.5, SPARK_TEX, true, _ramp(Color.WHITE, Color(1, 0.72, 0.92), Color(0.8, 0.45, 0.95)))
	var tm := _trail.process_material as ParticleProcessMaterial
	tm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	tm.emission_sphere_radius = 8.0
	tm.spread = 180.0
	tm.initial_velocity_min = 4.0
	tm.initial_velocity_max = 18.0
	tm.scale_min = 0.12
	tm.scale_max = 0.3


func _emitter(amount: int, life: float, tex: Texture2D, additive: bool, ramp: GradientTexture1D) -> GPUParticles2D:
	var e := GPUParticles2D.new()
	e.amount = amount
	e.lifetime = life
	e.texture = tex
	e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	e.local_coords = false
	e.emitting = false
	e.visibility_rect = Rect2(-1600, -1600, 3200, 3200)
	if additive:
		e.material = FireVfx.add_blend()
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.gravity = Vector3.ZERO
	m.color_ramp = ramp
	m.scale_curve = FireVfx.shrink()
	e.process_material = m
	_fx.add_child(e)
	return e


func _ramp(a: Color, b: Color, c: Color) -> GradientTexture1D:
	var c0 := a
	c0.a = 0.0
	var c3 := c
	c3.a = 0.0
	return FireVfx.ramp(PackedColorArray([c0, a, b, c3]), PackedFloat32Array([0.0, 0.12, 0.55, 1.0]))


# ---------------------------------------------------------------- montagem (uma vez, com seed)

func _build_loose() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var n := N_LEAVES + N_PEBBLES
	_up.resize(n)
	_rise.resize(n)
	_rise_dur.resize(n)
	_fall.resize(n)
	_fall_dur.resize(n)
	_rot0.resize(n)
	_spin.resize(n)
	_phase.resize(n)
	_size.resize(n)
	_z.resize(n)
	_ang.resize(n)
	_flat.resize(n)
	_flat.fill(1.0)
	_tint.resize(n)
	_kind.resize(n)
	_home.resize(n)
	_land.resize(n)
	_pos.resize(n)
	var latest := 0
	for i in n:
		var leaf := i < N_LEAVES
		var at := Vector2.ZERO
		if i == 0:
			at = BROAD_LEAF_AT
		else:
			# mais perto da borda e dos cristais; o centro fica quase limpo para a luta
			for _try in 8:
				var ang := rng.randf() * TAU
				var r := sqrt(rng.randf_range(0.12, 1.0)) * (RADIUS - 22.0)
				at = Vector2(cos(ang), sin(ang)) * r
				if r > 110.0 and absf(ang - PI * 0.5) > 0.22:
					break
		_home[i] = at
		_phase[i] = rng.randf() * TAU
		_rot0[i] = rng.randf() * TAU
		var shade := rng.randf_range(0.86, 1.1)
		_tint[i] = Color(shade, shade, shade)
		if leaf and rng.randf() < 0.08:
			_tint[i] = Color(1.12, 0.78, 0.92) # algumas folhas rosadas, de perto dos cristais
		if leaf:
			var roll := rng.randf()
			_kind[i] = 4 if i == 0 else (0 if roll < 0.3 else (1 if roll < 0.55 else (2 if roll < 0.75 else 3)))
			_size[i] = 10.0 if i == 0 else rng.randf_range(8.5, 12.5)
			_up[i] = rng.randf_range(40.0, 120.0) if i > 0 else 70.0
			_rise[i] = Cue.LEAVES0 + rng.randf() * 0.45
			_rise_dur[i] = rng.randf_range(0.7, 1.1)
			_fall[i] = Cue.PERCH + rng.randf() * 0.7
			_fall_dur[i] = _up[i] / rng.randf_range(38.0, 70.0)
			_land[i] = at + Vector2(rng.randf_range(-36.0, 36.0), rng.randf_range(-6.0, 18.0))
			_spin[i] = 0.0
			if _fall[i] + _fall_dur[i] > _fall[latest] + _fall_dur[latest]:
				latest = i
		else:
			_kind[i] = 5 + rng.randi_range(0, 3)
			_size[i] = rng.randf_range(5.0, 8.0)
			_up[i] = rng.randf_range(24.0, 72.0)
			_rise[i] = Cue.PEBBLES0 + rng.randf() * 0.4
			_rise_dur[i] = rng.randf_range(0.5, 0.8)
			# os seixos descem junto com os blocos
			_fall[i] = Cue.PERCH + rng.randf() * 0.05
			_fall_dur[i] = Cue.BLOCKS_LAND - _fall[i]
			_land[i] = at + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-2.0, 2.0))
			_spin[i] = rng.randf_range(-3.0, 3.0)
	# a última folha ainda está caindo quando a batalha começa (pousa em LAST_LEAF)
	var last := 1 if latest == 0 else latest
	_fall_dur[last] = Cue.LAST_LEAF - _fall[last]
	_up[last] = maxf(_up[last], 110.0)


func _build_prints() -> void:
	# 1) patas redondas desde perto da entrada até um cristal da borda
	var cl := CLUSTER_AT[TRAIL_CLUSTER]
	_trail_line([Vector2(-26, 300), Vector2(-120, 248), Vector2(-220, 190), cl + Vector2(18, 30)], 0, 15.0, 5.0)
	# 2) do outro lado do cristal saem pegadas de três dedos…
	_trail_line([cl + Vector2(10, -34), Vector2(-282, 40), Vector2(-262, -20), Vector2(-220, -58)], 1, 19.0, 6.0)
	# 3) …que viram uma linha sinuosa e terminam sob a folha larga
	for k in 26:
		var u := float(k) / 25.0
		var p := Vector2(-220, -58).lerp(BROAD_LEAF_AT + Vector2(-4, 2), u)
		p += Vector2(-0.4, 1.0).normalized() * sin(u * TAU * 2.2) * 9.0
		_snake.append(p)
	# outras espécies, nenhuma rumo à saída
	_trail_line([Vector2(300, 190), Vector2(262, 100), Vector2(250, 30), Vector2(276, -50)], 3, 17.0, 5.0)
	_hops([Vector2(108, -252), Vector2(160, -214), Vector2(200, -176), Vector2(238, -130)], 2, 22.0)
	var ring: Array[Vector2] = []
	for k in 9:
		var a := deg_to_rad(205.0 + 16.0 * float(k))
		ring.append(CRYSTAL_BASE + Vector2(cos(a) * 54.0, sin(a) * 30.0 + 22.0))
	_trail_line(ring, 4, 10.0, 3.0)
	_trail_line([Vector2(-150, -170), Vector2(-150, -230), Vector2(-132, -292)], 5, 26.0, 9.0)
	_trail_line([Vector2(118, 268), Vector2(150, 230), Vector2(170, 196), Vector2(206, 168)], 4, 7.0, 3.0)


## Carimbos alternando esquerda e direita ao longo da linha, virados no sentido da caminhada.
func _trail_line(points: Array, kind: int, stride: float, side: float) -> void:
	var travelled := 0.0
	var step := 0
	for s in range(points.size() - 1):
		var a: Vector2 = points[s]
		var b: Vector2 = points[s + 1]
		var seg := a.distance_to(b)
		var dir := (b - a) / maxf(seg, 0.001)
		var normal := Vector2(-dir.y, dir.x)
		var at := travelled
		while at < seg:
			var p := a + dir * at + normal * side * (1.0 if step % 2 == 0 else -1.0)
			_print_at.append(p)
			_print_ang.append(dir.angle() + PI * 0.5)
			_print_kind.append(kind)
			step += 1
			at += stride
		travelled = at - seg


## Pássaro: os dois pés juntos a cada pulo.
func _hops(points: Array, kind: int, stride: float) -> void:
	for s in range(points.size() - 1):
		var a: Vector2 = points[s]
		var b: Vector2 = points[s + 1]
		var dir := (b - a).normalized()
		var normal := Vector2(-dir.y, dir.x)
		var n := int(a.distance_to(b) / stride)
		for k in n:
			var p := a + dir * stride * float(k)
			for side in [-1.0, 1.0]:
				_print_at.append(p + normal * 4.0 * side)
				_print_ang.append(dir.angle() + PI * 0.5 + side * 0.15)
				_print_kind.append(kind)


func _build_crystals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 3
	for g in CLUSTER_AT.size():
		var out := CLUSTER_AT[g].normalized()
		var count := rng.randi_range(3, 5)
		var bases: Array[Vector3] = []
		for k in count:
			var h := rng.randf_range(24.0, 62.0) if k > 0 else rng.randf_range(50.0, 68.0)
			bases.append(Vector3(rng.randf_range(-22.0, 22.0), rng.randf_range(-9.0, 8.0), h))
		bases.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
		for b in bases:
			var lean := clampf(out.x * 0.22 + b.x * 0.008 + rng.randf_range(-0.08, 0.08), -0.35, 0.35)
			var worn := 1.0 if rng.randf() < 0.45 else 0.0
			_cr_base.append(Vector2(b.x, b.y))
			_cr_dim.append(Vector4(b.z, rng.randf_range(10.0, 18.0), lean, worn))
			_cr_group.append(g)


# ---------------------------------------------------------------- texturas geradas

func _build_textures() -> void:
	_shadow_tex = _soft_ellipse()
	_rect_shadow = _soft_rect()
	_build_atlas()
	_build_stamps()
	for i in BLOCK_AT.size():
		var dim := BLOCK_DIM[i]
		_block_tex.append(_bake_block(int(dim.x / ART), int(dim.y / ART), int(dim.z / ART), i))
		_earth_tex.append(_bake_earth(int(dim.x / ART), int(dim.y / ART), i))


## Sombra retangular de bordas macias (blocos).
func _soft_rect() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var e := minf(minf(float(x) + 0.5, 63.5 - float(x)), minf(float(y) + 0.5, 63.5 - float(y))) / 14.0
			var a := clampf(e, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return ImageTexture.create_from_image(img)


func _soft_ellipse() -> Texture2D:
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 64:
			var d := Vector2((float(x) - 31.5) / 32.0, (float(y) - 15.5) / 16.0).length()
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return ImageTexture.create_from_image(img)


func _build_atlas() -> void:
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	_regions.clear()
	# quatro silhuetas de folha (lança, oval pontuda, coração, três lobos) e a folha larga
	_leaf(img, Rect2i(0, 0, 15, 7), 0, Color(0.36, 0.56, 0.22), Color(0.16, 0.3, 0.1), Color(0.58, 0.76, 0.34))
	_leaf(img, Rect2i(16, 0, 13, 9), 1, Color(0.58, 0.62, 0.2), Color(0.32, 0.34, 0.09), Color(0.8, 0.82, 0.38))
	_leaf(img, Rect2i(30, 0, 12, 10), 2, Color(0.74, 0.5, 0.2), Color(0.44, 0.24, 0.08), Color(0.92, 0.72, 0.36))
	_leaf(img, Rect2i(43, 0, 14, 11), 3, Color(0.24, 0.45, 0.2), Color(0.1, 0.24, 0.09), Color(0.42, 0.64, 0.3))
	_leaf(img, Rect2i(0, 12, 26, 15), 1, Color(0.3, 0.52, 0.22), Color(0.14, 0.28, 0.1), Color(0.52, 0.72, 0.32))
	_pebble(img, Rect2i(28, 13, 4, 3), Color(0.52, 0.48, 0.58))
	_pebble(img, Rect2i(34, 13, 5, 4), Color(0.44, 0.4, 0.5))
	_pebble(img, Rect2i(41, 13, 3, 3), Color(0.62, 0.56, 0.64))
	_pebble(img, Rect2i(46, 13, 6, 4), Color(0.4, 0.36, 0.46))
	_atlas = ImageTexture.create_from_image(img)


## Meia largura da lâmina em `u` (0 no talo, 1 na ponta), de 0 a 1.
func _leaf_half(shape: int, u: float) -> float:
	var s := sin(PI * clampf(u, 0.0, 1.0))
	match shape:
		0:
			return pow(s, 0.75) * (1.0 - 0.3 * u)
		1:
			return pow(s, 0.55) * (1.0 - 0.55 * u * u)
		2:
			return pow(s, 0.45) * (1.0 - 0.2 * u)
		_:
			return pow(s, 0.6) * (0.72 + 0.28 * cos(u * TAU * 2.5 - 0.6))


func _leaf_in(shape: int, x: int, y: int, r: Rect2i, stem: int) -> bool:
	if x < stem or x >= r.size.x or y < 0 or y >= r.size.y:
		return false
	var u := (float(x - stem) + 0.5) / float(r.size.x - stem)
	var v := ((float(y) + 0.5) / float(r.size.y) * 2.0 - 1.0)
	# coração: entalhe na base
	if shape == 2 and u < 0.16 and absf(v) < 0.3 - u:
		return false
	return absf(v) <= _leaf_half(shape, u) + 0.04


## Folha em pixel art, deitada da esquerda (talo) para a direita (ponta): contorno escuro, metade de
## cima mais clara, nervura central e nervuras laterais em diagonal.
func _leaf(img: Image, r: Rect2i, shape: int, base: Color, dark: Color, light: Color) -> void:
	_regions.append(Rect2(r))
	var stem := 2
	var mid := r.size.y / 2
	for y in r.size.y:
		for x in r.size.x:
			if not _leaf_in(shape, x, y, r, stem):
				continue
			var edge := not (_leaf_in(shape, x - 1, y, r, stem) and _leaf_in(shape, x + 1, y, r, stem) and _leaf_in(shape, x, y - 1, r, stem) and _leaf_in(shape, x, y + 1, r, stem))
			var c := base
			if y < mid:
				c = base.lerp(light, 0.45)
			var side := absi(y - mid)
			var along := x - stem
			if y == mid and along < r.size.x - stem - 1:
				c = light.lerp(base, 0.25)
			elif side > 0 and posmod(along - side * 2, 4) == 0 and along > 1:
				c = c.lerp(light, 0.35)
			if edge:
				c = dark
			img.set_pixelv(r.position + Vector2i(x, y), c)
	# cabinho
	for x in stem + 1:
		img.set_pixelv(r.position + Vector2i(x, mid), dark.lerp(Color(0.35, 0.25, 0.12), 0.4))


func _pebble(img: Image, r: Rect2i, base: Color) -> void:
	_regions.append(Rect2(r))
	for y in r.size.y:
		for x in r.size.x:
			var u := (float(x) + 0.5) / float(r.size.x) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(r.size.y) * 2.0 - 1.0
			if u * u + v * v > 1.15:
				continue
			var c := base
			if u + v < -0.6:
				c = base.lightened(0.35)
			elif u + v > 0.7:
				c = base.darkened(0.4)
			img.set_pixelv(r.position + Vector2i(x, y), c)


const STAMPS := [
	["..#.#..", ".#...#.", ".......", "..###..", ".#####.", ".#####.", "..###.."],
	["#..#..#", "#..#..#", ".#.#.#.", ".#.#.#.", "..###..", "..###..", "...#..."],
	["#.#.#", ".###.", "..#..", "..#..", "..#..", "..#.."],
	[".#.#.", "##.##", "##.##", "##.##", ".#.#."],
	["##", "##"],
	["#...#...#", "#...#...#", ".#..#..#.", ".##.#.##.", "..#####..", ".#######.", ".#######.", "..#####..", "...###..."],
]


## Carimbos das pegadas: '#' é onde o pólen foi afundado (a pedra aparece, mais escura); o pólen
## empurrado fica num rebordo claro do lado de baixo e da direita.
func _build_stamps() -> void:
	var img := Image.create(48, 12, false, Image.FORMAT_RGBA8)
	var x0 := 0
	for rows: Array in STAMPS:
		var h := rows.size() + 1
		var w: int = str(rows[0]).length() + 1
		for y in h:
			for x in w:
				var pressed: bool = y < rows.size() and x < rows[0].length() and rows[y][x] == "#"
				var px := Vector2i(x0 + x, y)
				if pressed:
					img.set_pixelv(px, Color(0.15, 0.11, 0.2, 0.62))
				else:
					var left: bool = x > 0 and y < rows.size() and x - 1 < rows[0].length() and rows[y][x - 1] == "#"
					var above: bool = y > 0 and x < rows[0].length() and rows[y - 1][x] == "#"
					if left or above:
						img.set_pixelv(px, Color(0.98, 0.93, 0.72, 0.42))
		_stamp_rects.append(Rect2(x0, 0, w, h))
		x0 += w + 1
	_stamps = ImageTexture.create_from_image(img)


func _h(x: int, y: int, s: int) -> float:
	var n := x * 374761393 + y * 668265263 + s * 1442695041
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


func _vn(x: float, y: float, s: int) -> float:
	var xi := int(floor(x))
	var yi := int(floor(y))
	var fx := x - float(xi)
	var fy := y - float(yi)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := lerpf(_h(xi, yi, s), _h(xi + 1, yi, s), fx)
	var b := lerpf(_h(xi, yi + 1, s), _h(xi + 1, yi + 1, s), fx)
	return lerpf(a, b, fy)


## Bloco de pedra do templo, em px de arte: topo claro com musgo e pólen, face da frente com
## estratos, rachaduras, musgo escorrendo e, nos maiores, uma espiral entalhada gasta. As arestas
## têm lascas (pixels transparentes). Embaixo, 8 linhas de terra com pedrinhas e raízes (a base
## irregular quando o bloco sobe) e uma linha branca (traços sem textura na mesma malha).
func _bake_block(w: int, d: int, h: int, s: int) -> Texture2D:
	var img := Image.create(w, d + h + 9, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in w:
			var n := _vn(float(x) * 0.4, float(y) * 0.4, s + 61)
			var c := Color(0.2, 0.14, 0.1).lerp(Color(0.34, 0.24, 0.16), n)
			if _h(x, y, s + 62) > 0.9:
				c = Color(0.46, 0.42, 0.46)
			elif _h(x / 2, y, s + 63) > 0.93:
				c = Color(0.62, 0.52, 0.38)
			img.set_pixel(x, d + h + y, c)
	for x in w:
		img.set_pixel(x, d + h + 8, Color.WHITE)
	var top := Color(0.6, 0.55, 0.67)
	var face := Color(0.4, 0.34, 0.48)
	var moss := Color(0.3, 0.44, 0.2)
	var moss_lit := Color(0.45, 0.6, 0.27)
	var glyph := w >= 56
	var gc := Vector2(float(w) * 0.5, float(d) + float(h) * 0.48)
	var gr := minf(float(h) * 0.32, float(w) * 0.16)
	for y in d + h:
		for x in w:
			var c: Color
			var n := _vn(float(x) * 0.25, float(y) * 0.25, s) * 0.6 + _h(x, y, s + 7) * 0.4
			# lascas nas arestas: topo de trás, quinas e laterais
			var rim := y == 0 or x == 0 or x == w - 1 or (y == 1 and (x < 2 or x > w - 3))
			if rim and _h(x, y, s + 71) > 0.62:
				continue
			if y == d and _h(x, 3, s + 72) > 0.8:
				continue
			if y < d:
				c = top * (0.86 + 0.2 * n)
				var m := _vn(float(x) * 0.12, float(y) * 0.18, s + 11)
				if m > 0.58:
					c = moss_lit if _h(x, y, s + 3) > 0.5 else moss
				elif _h(x, y, s + 5) > 0.94:
					c = Color(0.95, 0.9, 0.7)
				if y == 0:
					c = c.lightened(0.15)
				if y >= d - 2:
					c = c.lightened(0.22)
				if x == 0:
					c = c.darkened(0.15)
			else:
				var v := float(y - d) / float(h)
				c = face * (1.05 - 0.35 * v) * (0.88 + 0.2 * n)
				if (y - d) % 7 == 6 and _h(x / 5, y, s) > 0.3:
					c = c.darkened(0.3)
				if _h(x, 0, s + 9) > 0.9 and _h(x, y, s + 4) > 0.2:
					c = c.darkened(0.25)
				# musgo escorrendo da aresta
				var drip := int(_h(x, 1, s + 13) * 6.0 * _vn(float(x) * 0.2, 0.5, s + 11))
				if y - d < drip:
					c = moss.lerp(c, 0.25)
				if glyph:
					var p := Vector2(float(x) + 0.5, float(y) + 0.5) - gc
					var ang := atan2(p.y, p.x)
					var spiral := fmod(p.length() / gr * 3.0 - ang / TAU + 10.0, 1.0)
					if p.length() < gr and spiral < 0.22:
						c = c.darkened(0.35)
					elif p.length() < gr and spiral < 0.32 and p.y > 0.0:
						c = c.lightened(0.18)
				if y == d + h - 1:
					c = c.darkened(0.45)
				if x == 0 or x == w - 1:
					c = c.darkened(0.2)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	return tex


## A terra que fica embaixo do bloco: escura e úmida, com raízes claras e borda de musgo.
func _bake_earth(w: int, d: int, s: int) -> Texture2D:
	var img := Image.create(w + 2, d + 2, false, Image.FORMAT_RGBA8)
	for y in d + 2:
		for x in w + 2:
			var u := (float(x) + 0.5) / float(w + 2) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(d + 2) * 2.0 - 1.0
			var edge := maxf(absf(u), absf(v))
			var blob := pow(absf(u), 6.0) + pow(absf(v), 6.0)
			if blob > 1.0:
				continue
			var n := _vn(float(x) * 0.3, float(y) * 0.3, s + 21)
			var c := Color(0.09, 0.06, 0.06).lerp(Color(0.2, 0.13, 0.1), n)
			if _h(x, y, s + 22) > 0.992:
				c = Color(0.5, 0.42, 0.34)
			if absf(sin(float(x) * 0.35 + _vn(float(y) * 0.2, 0.0, s) * 4.0)) < 0.06 and _h(x / 3, y / 3, s) > 0.6:
				c = Color(0.62, 0.55, 0.42)
			if edge > 0.9:
				c = Color(0.18, 0.3, 0.14).lerp(c, 0.3)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## Triângulos com cor por vértice, com a mesma cara da API de desenho do CanvasItem (polígono, linha,
## círculo, arco). Os cristais são estáticos: viram uma malha por grupo, uma chamada de desenho cada.
class Tris:
	var verts := PackedVector2Array()
	var cols := PackedColorArray()

	func draw_polygon(pts: PackedVector2Array, c: PackedColorArray) -> void:
		for i in range(1, pts.size() - 1):
			_tri(pts[0], pts[i], pts[i + 1], c[0], c[i], c[i + 1])

	func draw_line(a: Vector2, b: Vector2, col: Color, width: float) -> void:
		var d := (b - a).normalized().orthogonal() * width * 0.5
		_tri(a + d, b + d, b - d, col, col, col)
		_tri(a + d, b - d, a - d, col, col, col)

	func draw_polyline(pts: PackedVector2Array, col: Color, width: float) -> void:
		for i in pts.size() - 1:
			draw_line(pts[i], pts[i + 1], col, width)
		for i in range(1, pts.size() - 1):
			draw_circle(pts[i], width * 0.5, col)

	func draw_circle(c: Vector2, r: float, col: Color) -> void:
		var n := 14
		for i in n:
			var a0 := TAU * float(i) / float(n)
			var a1 := TAU * float(i + 1) / float(n)
			_tri(c, c + Vector2.from_angle(a0) * r, c + Vector2.from_angle(a1) * r, col, col, col)

	func draw_arc(c: Vector2, r: float, a0: float, a1: float, seg: int, col: Color, width: float) -> void:
		for i in seg:
			var p0 := c + Vector2.from_angle(lerpf(a0, a1, float(i) / float(seg))) * r
			var p1 := c + Vector2.from_angle(lerpf(a0, a1, float(i + 1) / float(seg))) * r
			draw_line(p0, p1, col, width)

	func _tri(a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
		verts.append(a)
		verts.append(b)
		verts.append(c)
		cols.append(ca)
		cols.append(cb)
		cols.append(cc)

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_COLOR] = cols
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m


## Triângulos com textura e cor por vértice (blocos): uma malha, uma chamada de desenho por bloco.
## `white` é a coordenada de um texel branco da textura, para traços sem textura (raízes, arestas).
class Quads:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var white := Vector2.ZERO

	func tri(a: Vector2, b: Vector2, c: Vector2, ua: Vector2, ub: Vector2, uc: Vector2, ca: Color, cb: Color, cc: Color) -> void:
		verts.append(a)
		verts.append(b)
		verts.append(c)
		uvs.append(ua)
		uvs.append(ub)
		uvs.append(uc)
		cols.append(ca)
		cols.append(cb)
		cols.append(cc)

	func quad(p: PackedVector2Array, uv: PackedVector2Array, c: PackedColorArray) -> void:
		tri(p[0], p[1], p[2], uv[0], uv[1], uv[2], c[0], c[1], c[2])
		tri(p[0], p[2], p[3], uv[0], uv[2], uv[3], c[0], c[2], c[3])

	func line(a: Vector2, b: Vector2, width: float, col: Color) -> void:
		var d := (b - a).normalized().orthogonal() * width * 0.5
		quad(PackedVector2Array([a + d, b + d, b - d, a - d]), PackedVector2Array([white, white, white, white]), PackedColorArray([col, col, col, col]))

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = cols
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m
