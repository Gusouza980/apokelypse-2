extends Node2D

## Câmara Funda das Ilhas Espuma: a arena do Articuno na fenda (roteiro "Articuno — O Gelo que Respira",
## plano docs/plans/2026-12-11-articuno-pixel-art.md). Substitui o rift_arena.gd só para o dex 144 (mesmo
## nome de nó "RiftArena": a limpeza do rift_system._finish vale igual). Mesmo raio de movimento da arena
## genérica (rift_system._keep); só as quatro colunas de gelo têm colisão (`push_out`) e bloqueiam o Sopro
## Polar (`hazard_blockers`).
##
## Pixel art no padrão do jogo: 1 px de arte = 2 px de mundo em tudo (arte, shaders, lascas, gotas, neve);
## cores só da paleta da arena (tools/gen_articuno_art.py) mais as duas luzes (branco gelado e ciano frio);
## brilho por bandas, xadrez e Bayer, nunca por textura borrada; clarões e níveis de luz em degraus. A arte
## estática sai de tools/gen_articuno_art.py (seed 144): grotto.png, frost.png (dados do shader do chão),
## falls.png, falls_back.png, pillar.png e shard.png.
##
## Camadas (o nó fica em z −1, como as outras arenas; o que precisa ficar acima do jogador usa z absoluto):
## - Grotto (o abismo em volta e grotto.png), Ice (shaders/articuno_ice.gdshader: corrente sob o gelo, geada,
##   anel que canta, névoa, cintilações), FallsBack (a alcova) e GroundFx (sombras, lascas no chão);
## - ArticunoPillars: as 4 colunas, nós no mundo com ordenação por Y (o parceiro passa na frente e atrás);
## - ArticunoActor, FallsFront (shaders/articuno_falls.gdshader: o corpo aparece por trás da retícula do
##   gelo), AirFx (gotas, baforadas, olho, lascas no ar, cortina de neve do voo) e Air
##   (shaders/articuno_snow.gdshader: o feixe do teto e a neve, com relógio próprio).
## Tudo o que se mexe na cena é função do tempo `t` (articuno_cue.gd): pular cai no estado certo.
## Também é dona da música do Articuno (bus Music) e do ambiente da luta (ar da gruta e gotas).

const Cue := preload("res://scripts/articuno_cue.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const ActorScript := preload("res://scripts/articuno_actor.gd")
const ICE_SHADER := preload("res://shaders/articuno_ice.gdshader")
const SNOW_SHADER := preload("res://shaders/articuno_snow.gdshader")
const FALLS_SHADER := preload("res://shaders/articuno_falls.gdshader")
const ART_DIR := "res://assets/arena/articuno/%s.png"
const AUDIO := "res://assets/audio/articuno/%s.wav"
const THEME_PATH := "res://assets/audio/articuno/articuno_theme.wav"
const THEME_META := "res://assets/audio/articuno/articuno_theme.json"
const DATA_PATH := "res://data/legend_attacks.json"
const DEX := 144

## 1 px de arte = 2 px de mundo (PmdSprite.ART, PX do web).
const ART := PmdSprite.ART
const TILE := 32.0
## Geometria (px de mundo, local à arena; "tela" = y − altura). Igual a tools/gen_articuno_art.py.
const GROTTO_HALF := 640.0
const FLOOR_R := 352.0
const FALLS_BASE := Vector2(0, -372) ## pé da cachoeira congelada
const FALLS_FRAME := Vector2(160, 128) ## quadro de falls.png (texels)
const OVAL_C := Vector2(24, -40) ## oval de luz do buraco do teto
const OVAL_R := Vector2(120, 84)
const PARTNER_FROM := Vector2(0, 470) ## o parceiro sobe da água pela rampa do sul…
const PARTNER_AT := Vector2(0, 120) ## …e para no lago
const SLEEP_FEET := Vector2(0, -392) ## o Articuno dentro da cachoeira
const SLEEP_LIFT := 40.0
const ARTICUNO_END := Vector2(0, -112) ## onde o Articuno paira quando a luta começa
## A volta rasante: (pés no chão x, y; altura) nos instantes Cue.LAP_T.
const LAP: Array[Vector3] = [Vector3(0, -392, 40), Vector3(250, -140, 70), Vector3(190, 210, 70), Vector3(0, 150, 90), Vector3(-230, 40, 70), Vector3(0, -112, 40)]
## Câmera da cena (centros, local à arena). CAM_LAKE fica 40 px ao norte do roteiro ((0, −90)) para a base
## da cachoeira e o parceiro caberem juntos entre as faixas de cinema.
const CAM_FALLS := Vector2(0, -420)
const CAM_PARTNER := Vector2(0, 200)
const CAM_LAKE := Vector2(0, -130)
const CAM_FALLS2 := Vector2(0, -410)
const CAM_WIDE := Vector2(0, -60)
## Coluna de gelo: quadro de pillar.png (texels) e o pé dentro dele.
const PILLAR_FRAME := Vector2(32, 64)
const PILLAR_FOOT := Vector2(16, 60)
## Estados da coluna: limpa (antes da geada), com geada (início da luta), rachada, quebrada.
const P_CLEAN := 0
const P_FROST := 1
const P_CRACKED := 2
const P_BROKEN := 3
## De onde pingam as gotas: (x, y do pingente, y do chão).
const DRIP_SPOTS: Array[Vector3] = [Vector3(-112, -470, -340), Vector3(150, -398, -312), Vector3(-250, -336, -244), Vector3(236, -344, -256), Vector3(-196, -372, -286)]
const DRIP_SPOT_OF: Array[int] = [0, 1, 4, 3, 2, 0, 2] ## pingente de cada gota de Cue.DRIPS
const FREEZE_SPOT := 3 ## a gota que congela no ar
const FIGHT_DRIP_EVERY := 4.2
## Onde cada rachadura da cachoeira nasce (texels do quadro): dali caem as lasquinhas.
const CRACK_AT: Array[Vector2] = [Vector2(70, 50), Vector2(92, 84), Vector2(78, 100)]
const VAPOR_AT := Vector2(76, 66)
const N_BURST := 48 ## lascas do estouro da cachoeira
const N_PILLAR_CRACK := 6 ## lascas de uma coluna que racha…
const N_PILLAR_BREAK := 14 ## …e que quebra
const MAX_SHARDS := N_BURST + 4 * (N_PILLAR_CRACK + N_PILLAR_BREAK)
const SNOW_GRAIN_SPEED := 3.0 ## px de arte por s: os grãos quase parados no feixe
const SNOW_FALL_SPEED := 34.0 ## a neve do despertar
const SNOW_FIGHT_SPEED := 14.0 ## a neve da luta
const SNOW_FIGHT := 0.35 ## densidade da neve da luta (só no oval e no feixe)
const CURRENT_SPEED := 16.0 ## px de arte por s da corrente sob o gelo
const SEED := 144

## Paleta (a mesma de tools/gen_articuno_art.py e dos shaders).
const C_ABYSS := Color("#070b16")
const C_ICE1 := Color("#3f7ea6")
const C_ICE2 := Color("#6fa9cc")
const C_FROST0 := Color("#4f6a94")
const C_FROST1 := Color("#a8d2e8")
const C_SNOW := Color("#dcecf6")
const C_LIGHT_A := Color("#f2fbff")
const C_LIGHT_B := Color("#9ff3ff")

var t := -1.0
var _cine := false
## Onde o diretor pôs o parceiro (local à arena) e para onde ele olha: as baforadas saem do focinho.
var partner_at := PARTNER_AT
var partner_face := Vector2(0, -1)
## Sombra do Articuno no chão: (x, y do chão, altura) e se aparece.
var actor_shadow := Vector3.ZERO
var actor_shadow_on := false

var _grotto: Node2D
var _ice: Node2D
var _ice_mat: ShaderMaterial
var _falls_back: Node2D
var _ground: Node2D
var _actor: Node2D
var _falls_front: Node2D
var _falls_mat: ShaderMaterial
var _airfx: Node2D
var _air: Node2D
var _air_mat: ShaderMaterial
var _posts: Node2D ## as colunas em pé, no mundo (ordenadas por Y com o parceiro)
var _post_sprites: Array[Sprite2D] = []
var _music: AudioStreamPlayer
var _room: AudioStreamPlayer
var _drip: AudioStreamPlayer2D
var _crack: AudioStreamPlayer2D
var _bank := Kit.Bank.new(AUDIO)
var _atmosphere: CanvasItem ## o ar da clareira (pólen, folhas, fachos): some enquanto a gruta existe
var _tex: Dictionary = {}
var _hazards: Node ## LegendHazards da luta (legend_brain._bind_arena): de onde se lê a vida das colunas

# colunas (data/legend_attacks.json → legends.144.arena): pés locais à arena, raios e estado
var _pillars := PackedVector2Array()
var _block_r := 43.0
var _foot_r := 22.0
var _pillar_state := PackedInt32Array()
var _pillar_frost_at := PackedFloat32Array() ## quando a geada chega ao pé de cada coluna (s do roteiro)
var _frost_img: Image

# estado por quadro (função de t)
var _light := 1.0
var _falls_frame := 0
var _glow := 0
var _answer := 0
var _ring_r := -1.0
var _ring_at := Vector2.ZERO
var _mist := -1.0
var _settle := -1.0
var _flow := 0.0
var _snow_t := 0.0
var _snow_density := 0.0
var _snow_spread := 0.0
var _fight_t := 0.0 ## relógio da luta (cintilações, gotas)
var _fight_drip_t0 := -10.0 ## quando a gota da luta em curso saiu do pingente
var _fight_drip_spot := 0
var _fight_drip_next := 1.6
var _busy_until := 0.0 ## enquanto t < isto há lascas ou gotas se mexendo na luta (redesenha)

# lascas de gelo (struct-of-arrays, pool fixo): o estouro da cachoeira e as das colunas
var _sh_n := 0
var _sh_t0 := PackedFloat32Array() ## quando sai (relógio t)
var _sh_from := PackedVector2Array() ## de onde sai (tela)
var _sh_land := PackedVector2Array() ## onde toca o chão
var _sh_air := PackedFloat32Array() ## s no ar
var _sh_arc := PackedFloat32Array() ## altura do arco
var _sh_slide := PackedVector2Array() ## quanto desliza no gelo depois de cair
var _sh_slide_for := PackedFloat32Array()
var _sh_push := PackedVector2Array() ## o empurrão das asas (só as do estouro)
var _sh_pose := PackedInt32Array()
var _sh_spin := PackedFloat32Array()


func _ready() -> void:
	z_index = -1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_pillars()
	_frost_img = _art("frost").get_image()
	_pillar_state.resize(_pillars.size())
	_pillar_frost_at.resize(_pillars.size())
	for i in _pillars.size():
		_pillar_frost_at[i] = frost_time(_pillars[i])
	_build_shards()
	_grotto = _layer("Grotto", _draw_grotto)
	_grotto.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ice = _layer("Ice", func() -> void: _ice.draw_texture_rect(_art("frost"), Rect2(-FLOOR_R, -FLOOR_R, FLOOR_R * 2.0, FLOOR_R * 2.0), false))
	_ice.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ice_mat = ShaderMaterial.new()
	_ice_mat.shader = ICE_SHADER
	_ice_mat.set_shader_parameter("frost_t", Cue.FROST_T)
	_ice_mat.set_shader_parameter("settle_for", Cue.SETTLE_FOR)
	_ice_mat.set_shader_parameter("oval_c", OVAL_C)
	_ice_mat.set_shader_parameter("oval_r", OVAL_R)
	_ice.material = _ice_mat
	_falls_back = _layer("FallsBack", func() -> void: _falls_back.draw_texture_rect(_art("falls_back"), _falls_rect(), false))
	_falls_back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground = _layer("GroundFx", _draw_ground)
	_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_posts()
	_actor = Node2D.new()
	_actor.name = "ArticunoActor"
	_actor.set_script(ActorScript)
	add_child(_actor)
	_actor.process_mode = Node.PROCESS_MODE_ALWAYS
	_abs_z(_actor, 2)
	_falls_front = _layer("FallsFront", _draw_falls_front)
	_falls_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_falls_mat = ShaderMaterial.new()
	_falls_mat.shader = FALLS_SHADER
	_falls_front.material = _falls_mat
	_abs_z(_falls_front, 3)
	_airfx = _layer("AirFx", _draw_airfx)
	_airfx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_abs_z(_airfx, 4)
	_air = _layer("Air", _draw_air)
	_air_mat = ShaderMaterial.new()
	_air_mat.shader = SNOW_SHADER
	_air_mat.set_shader_parameter("oval_c", OVAL_C)
	_air_mat.set_shader_parameter("oval_r", OVAL_R)
	_air.material = _air_mat
	_abs_z(_air, 5)
	set_time(0.0, 0.0)


## Peças que dependem do mundo (música, ambiente, as colunas). Chamar depois de o nó estar no mundo.
func mount() -> void:
	if _music != null:
		return
	_music = AudioStreamPlayer.new()
	_music.name = "ArticunoMusic"
	_music.bus = &"Music"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	_room = AudioStreamPlayer.new()
	_room.name = "ArticunoRoom"
	_room.bus = &"Sfx"
	_room.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_room)
	_drip = _player_2d("ArticunoDrip")
	_crack = _player_2d("ArticunoPillarSfx")
	# as colunas ficam no mundo, ordenadas por Y junto com o parceiro (saem com a arena)
	var host := get_parent()
	if host and _posts.get_parent() == null:
		host.add_child(_posts)
		_posts.global_position = global_position
	# a gruta é fechada: o pólen, as folhas e os fachos de sol da clareira não pertencem a ela
	_atmosphere = host.get_node_or_null("Atmosphere") as CanvasItem if host else null
	if _atmosphere:
		_atmosphere.visible = false


func _exit_tree() -> void:
	if _posts and is_instance_valid(_posts):
		_posts.queue_free()
	if _atmosphere and is_instance_valid(_atmosphere):
		_atmosphere.visible = true
	for p in [_music, _room]:
		if p:
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).stream = null
	for p in [_drip, _crack]:
		if p:
			(p as AudioStreamPlayer2D).stop()
			(p as AudioStreamPlayer2D).stream = null


func actor() -> Node2D:
	return _actor


func begin_cine() -> void:
	_cine = true
	t = 0.0


func end_cine() -> void:
	_cine = false
	# a luta: geada fosca, corrente parada, neve só no oval e no feixe, colunas com geada
	set_time(maxf(t, Cue.END), Cue.END)
	_snow_density = SNOW_FIGHT
	_snow_spread = 0.0
	_apply_snow()
	_air.queue_redraw()
	_start_room()


# ---------------------------------------------------------------- colunas de gelo (peças de jogo)

## Lê as colunas de data/legend_attacks.json (posições do web em tiles, centro do tile).
func _load_pillars() -> void:
	var tiles: Array = [[-6, -3], [6, -3], [-5, 5], [5, 5]]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		var legends: Dictionary = (parsed as Dictionary).get("legends", {})
		var arena: Dictionary = (legends.get(str(DEX), {}) as Dictionary).get("arena", {})
		tiles = arena.get("pillars_tiles", tiles)
		_block_r = floorf(float(arena.get("pillar_block_r_tiles", 1.35)) * TILE)
		_foot_r = float(arena.get("pillar_foot_r", 22.0))
	_pillars.clear()
	for p in tiles:
		_pillars.append(Vector2((float(p[0]) + 0.5) * TILE, (float(p[1]) + 0.5) * TILE))


## Pés das colunas (local à arena).
func pillars() -> PackedVector2Array:
	return _pillars


func pillar_state(i: int) -> int:
	return _pillar_state[i]


## Bloqueadores dos ataques do Articuno (plano ataques-dos-lendarios): as 4 colunas de gelo, em mundo.
## O Sopro Polar para nelas e as racha; dois sopros quebram uma (legend_brain._block_hp).
func hazard_blockers() -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in _pillars:
		out.append(Vector3(global_position.x + p.x, global_position.y + p.y, _block_r))
	return out


## A luta começou: o cérebro do chefe entrega os perigos, de onde a arena lê a vida de cada coluna.
func bind_hazards(hazards: Node) -> void:
	_hazards = hazards


## Empurra um corpo de raio `r` (mundo) para fora do pé das colunas que ainda estão em pé.
func push_out(at: Vector2, r: float) -> Vector2:
	var e := at
	for i in _pillars.size():
		if _pillar_state[i] == P_BROKEN:
			continue
		var base := global_position + _pillars[i]
		var d := e - base
		var lim := r + _foot_r
		var d2 := d.length_squared()
		if d2 < lim * lim:
			e = base + (d / sqrt(d2) if d2 > 1e-6 else Vector2.DOWN) * lim
	return e


## Põe a coluna `i` no estado `state`. Na luta (`live`), rachar e quebrar soltam lascas e som.
func _set_pillar(i: int, state: int, live: bool) -> void:
	if _pillar_state[i] == state:
		return
	var before := _pillar_state[i]
	_pillar_state[i] = state
	_post_sprites[i].region_rect = Rect2(float(state) * PILLAR_FRAME.x, 0, PILLAR_FRAME.x, PILLAR_FRAME.y)
	_ground.queue_redraw()
	if not live or state <= before:
		return
	if state == P_CRACKED:
		_spawn_chips(i, N_PILLAR_CRACK, 0)
		_pillar_sound(i, "pillar_crack")
	elif state == P_BROKEN:
		_spawn_chips(i, N_PILLAR_BREAK, N_PILLAR_CRACK)
		_pillar_sound(i, "pillar_break")


func _pillar_sound(i: int, sound: String) -> void:
	if _crack == null:
		return
	_crack.position = _pillars[i]
	_crack.stream = _bank.get_stream(sound)
	_crack.volume_db = -3.0
	_crack.play()


## Lê a vida das 4 colunas nos perigos da luta (4 leituras por quadro, fora de laço de massa).
func _read_pillars() -> void:
	if _hazards == null or not is_instance_valid(_hazards):
		return
	var hp: PackedFloat32Array = _hazards.get("blocker_hp")
	var blocks: PackedVector3Array = _hazards.get("blockers")
	for i in mini(_pillars.size(), hp.size()):
		var state := P_FROST
		if blocks[i].z <= 0.0 or hp[i] <= 0.0:
			state = P_BROKEN
		elif hp[i] < 2.0:
			state = P_CRACKED
		_set_pillar(i, state, true)


# ---------------------------------------------------------------- consultas (diretor, checks, captura)

func light() -> float:
	return _light


func falls_frame() -> int:
	return _falls_frame


func heart_glow() -> int:
	return _glow


func ring_radius() -> float:
	return _ring_r


func ring_center() -> Vector2:
	return _ring_at


func snow_density() -> float:
	return _snow_density


func snow_spread() -> float:
	return _snow_spread


func frost_settled() -> bool:
	return _settle >= Cue.SETTLE_FOR


## Quando a geada chega ao ponto `at` (local à arena), em s do roteiro (lido de frost.png).
func frost_time(at: Vector2) -> float:
	var half := float(_frost_img.get_width()) * 0.5
	var tx := clampi(int(floorf(at.x / ART + half)), 0, _frost_img.get_width() - 1)
	var ty := clampi(int(floorf(at.y / ART + half)), 0, _frost_img.get_height() - 1)
	return lerpf(Cue.FROST_T.x, Cue.FROST_T.y, _frost_img.get_pixel(tx, ty).r)


func frost_reached(at: Vector2, now: float) -> bool:
	return now >= frost_time(at)


## Velocidade da corrente sob o gelo em `now` (px de arte por s): corre, desacelera e para.
func current_speed(now: float) -> float:
	if now >= Cue.CURRENT_STOP.y:
		return 0.0
	if now <= Cue.CURRENT_STOP.x:
		return CURRENT_SPEED
	return CURRENT_SPEED * (Cue.CURRENT_STOP.y - now) / (Cue.CURRENT_STOP.y - Cue.CURRENT_STOP.x)


## Quanto a corrente já andou até `now` (px de arte): a integral de current_speed.
func _flow_at(now: float) -> float:
	var a := Cue.CURRENT_STOP.x
	var b := Cue.CURRENT_STOP.y
	if now <= a:
		return CURRENT_SPEED * now
	var k := minf(now, b) - a
	return CURRENT_SPEED * (a + k - k * k / (2.0 * (b - a)))


## Quantas gotas (líquidas) estão no ar em `now` na cena.
func drips_in_air(now: float) -> int:
	var n := 0
	for at in Cue.DRIPS:
		if now >= at and now < at + Cue.DRIP_FALL and at + Cue.DRIP_FALL <= Cue.DRIP_FREEZE:
			n += 1
	if now >= Cue.DRIP_FREEZE - 0.25 and now < Cue.DRIP_FREEZE:
		n += 1
	return n


## Quantas lascas do estouro estão dentro da arena (no chão) em `now`.
func shards_in_arena(now: float) -> int:
	var n := 0
	for i in N_BURST:
		if now >= _sh_t0[i] + _sh_air[i] and _shard_ground(i, now).length() < FLOOR_R:
			n += 1
	return n


## Alguma lasca do estouro ainda se mexe em `now`?
func shards_moving(now: float) -> bool:
	for i in N_BURST:
		if now >= _sh_t0[i] and _shard_ground(i, now).distance_squared_to(_shard_ground(i, now + 0.05)) > 0.01:
			return true
		if now >= _sh_t0[i] and now < _sh_t0[i] + _sh_air[i]:
			return true
	return false


func music_playing() -> bool:
	return _music != null and _music.playing


func room_playing() -> bool:
	return _room != null and _room.playing


# ---------------------------------------------------------------- tempo

func _process(delta: float) -> void:
	Kit.tick_music(_music, get_tree(), delta)
	if _cine or get_tree().paused:
		return
	# na luta: cintilações do lago, neve no feixe, gotas da parede, colunas que racham
	_fight_t += delta
	t += delta
	_snow_t += delta * SNOW_FIGHT_SPEED
	_ice_mat.set_shader_parameter("glint_t", _fight_t)
	_air_mat.set_shader_parameter("snow_t", _snow_t)
	_read_pillars()
	var rift := get_tree().get_first_node_in_group("rift")
	var phase := str(rift.call("phase")) if rift and rift.has_method("phase") else "fight"
	if phase == "won" or phase == "lost":
		if _room and _room.playing:
			_room.volume_db = move_toward(_room.volume_db, -60.0, 50.0 * delta)
	elif _fight_t >= _fight_drip_next:
		_fight_drip_next = _fight_t + FIGHT_DRIP_EVERY
		_fight_drip_spot = (_fight_drip_spot + 2) % DRIP_SPOTS.size()
		_fight_drip_t0 = t
		_busy_until = maxf(_busy_until, t + Cue.DRIP_FALL + 0.25)
	if _fight_drip_t0 > 0.0 and t >= _fight_drip_t0 + Cue.DRIP_FALL and _drip:
		var spot := DRIP_SPOTS[_fight_drip_spot]
		_fight_drip_t0 = -10.0
		_drip.position = Vector2(spot.x, spot.z)
		_drip.stream = _bank.get_stream("drip")
		_drip.volume_db = -8.0
		_drip.pitch_scale = 0.9 + 0.08 * float(_fight_drip_spot)
		_drip.play()
	if t < _busy_until:
		_ground.queue_redraw()
		_airfx.queue_redraw()


## Põe tudo no instante `now` do roteiro.
func set_time(now: float, _prev: float) -> void:
	t = now
	_light = light_at(now)
	var tint := tint_for(_light)
	var rgb := Vector3(tint.r, tint.g, tint.b)
	_grotto.modulate = tint
	_falls_back.modulate = tint
	if _posts and is_instance_valid(_posts):
		_posts.modulate = tint
	# o chão: corrente, geada, anel, névoa
	_settle = now - Cue.SETTLE if now >= Cue.SETTLE else -1.0
	_flow = _flow_at(now)
	_ring_r = -1.0
	var ring_step := 0
	var sing := (now - Cue.SING) / Cue.SING_FOR
	var wing := (now - Cue.WINGS) / 0.36
	if sing >= 0.0 and sing < 1.0:
		_ring_r = floorf(sing * Cue.SING_R / ART) * ART + ART
		_ring_at = PARTNER_AT
		ring_step = int(sing * 3.0)
	elif wing >= 0.0 and wing < 1.0:
		# o anel de pressão das asas, a partir do pé da cachoeira
		_ring_r = floorf((30.0 + wing * 300.0) / ART) * ART
		_ring_at = Vector2(0, -FLOOR_R)
		ring_step = int(wing * 3.0)
	_mist = -1.0
	for e in Cue.EXHALE:
		var u := (now - e) / Cue.EXHALE_FOR
		if u >= 0.0 and u < 1.0:
			_mist = floorf(u * 33.0) / 33.0 # anda em passos de 2 quadros
	_ice_mat.set_shader_parameter("frost_now", now)
	_ice_mat.set_shader_parameter("settle", _settle)
	_ice_mat.set_shader_parameter("flow", floorf(_flow))
	_ice_mat.set_shader_parameter("ring_r", _ring_r)
	_ice_mat.set_shader_parameter("ring_at", _ring_at)
	_ice_mat.set_shader_parameter("ring_step", ring_step)
	_ice_mat.set_shader_parameter("mist", _mist)
	_ice_mat.set_shader_parameter("glint_t", _fight_t)
	# a cachoeira: quadro (rachaduras, aberta), o contorno que acende nas batidas, a resposta ao canto
	_falls_frame = 0
	if now >= Cue.BURST:
		_falls_frame = 4
	else:
		for c in Cue.CRACK:
			if now >= c:
				_falls_frame += 1
	_glow = 0
	if now < Cue.BURST:
		for h in Cue.HEART:
			if now >= h:
				_glow += 1 if now >= h + 0.12 else 2 # a batida acende dois degraus e fica com um
		if now >= Cue.CRACK[0]:
			_glow = 3 if int((now - Cue.CRACK[0]) * 8.0) % 2 == 0 else 2 # a luz de dentro, pulsando
		_glow = mini(_glow, 3)
	_answer = 0
	var ans := (now - Cue.ANSWER) / Cue.ANSWER_FOR
	if ans >= 0.0 and ans < 1.0:
		_answer = int(ans * 4.0) + 1
	_falls_mat.set_shader_parameter("frame_rect", Vector4(float(_falls_frame) / 5.0, 0.0, 0.2, 1.0))
	_falls_mat.set_shader_parameter("glow", _glow)
	_falls_mat.set_shader_parameter("answer", _answer)
	_falls_mat.set_shader_parameter("tint", rgb)
	# as colunas: a geada chega a cada uma na sua hora; o anel do canto dá um brilho de 2 quadros
	if _cine or _hazards == null:
		for i in _pillars.size():
			_set_pillar(i, P_FROST if now >= _pillar_frost_at[i] else P_CLEAN, false)
			var hit := Cue.SING + PARTNER_AT.distance_to(_pillars[i]) / Cue.SING_R * Cue.SING_FOR
			_post_sprites[i].self_modulate = Color(1.7, 2.2, 2.4) if now >= hit and now < hit + 2.0 * Cue.FRAME else Color.WHITE
	# a neve: grãos quase parados, parada no HUSH, caindo depois do despertar
	_snow_t = _snow_clock(now)
	_snow_density = 0.0
	_snow_spread = 0.0
	if now >= Cue.SETTLE:
		_snow_density = 1.0 if now < Cue.END - 0.4 else (0.7 if now < Cue.END else SNOW_FIGHT)
		_snow_spread = 0.66 if now < Cue.SETTLE + 0.3 else (0.33 if now < Cue.END - 0.3 else 0.0)
	elif now >= Cue.SNOW.x:
		var su := minf((now - Cue.SNOW.x) / (Cue.SNOW.y - Cue.SNOW.x), 1.0)
		_snow_density = 0.4 + 0.2 * minf(floorf(su * 4.0), 3.0)
		_snow_spread = minf(floorf(su * 4.0) + 1.0, 4.0) / 4.0
	elif now >= Cue.AIR_SNOW:
		_snow_density = 0.4
	_apply_snow()
	if _actor:
		_actor.set("tint", tint)
	_grotto.queue_redraw()
	_falls_front.queue_redraw()
	_ground.queue_redraw()
	_airfx.queue_redraw()


func _apply_snow() -> void:
	_air_mat.set_shader_parameter("snow_t", floorf(_snow_t))
	_air_mat.set_shader_parameter("density", _snow_density)
	_air_mat.set_shader_parameter("spread", _snow_spread)
	_air_mat.set_shader_parameter("light", maxf(_light, 0.8))


## Relógio da neve (px de arte caídos) em `now`: anda devagar de AIR_SNOW a HUSH, para, e volta em SNOW.
func _snow_clock(now: float) -> float:
	if now < Cue.AIR_SNOW:
		return 0.0
	var grains := (minf(now, Cue.HUSH) - Cue.AIR_SNOW) * SNOW_GRAIN_SPEED
	if now < Cue.SNOW.x:
		return grains
	var ramp := Cue.SNOW.y - Cue.SNOW.x
	var k := minf(now - Cue.SNOW.x, ramp)
	return grains + SNOW_FALL_SPEED * (k * k / (2.0 * ramp) + maxf(now - Cue.SNOW.y, 0.0))


## Nível de luz da cena em `now`, em 4 degraus (1 = luz da luta). O diretor usa no parceiro.
func light_at(now: float) -> float:
	if now >= Cue.SETTLE:
		return 1.0
	if now >= Cue.TAKEOFF:
		return 0.9
	if now >= Cue.BURST:
		return 1.0
	if now >= Cue.HUSH:
		return 0.62 # o ar para: a cena escurece um degrau
	return 0.78


## Cor de modulação para o nível de luz: azulada no escuro.
func tint_for(level: float) -> Color:
	if level >= 0.999:
		return Color.WHITE
	return Color(level * 0.86, level * 0.92, minf(level * 1.08 + 0.04, 1.0))


# ---------------------------------------------------------------- a volta rasante (o diretor move o Articuno por aqui)

## Pés no chão (x, y) e altura (z) do Articuno em `now` (de TAKEOFF até END): spline pelos pontos de LAP.
func lap_at(now: float) -> Vector3:
	var n := LAP.size()
	if now >= Cue.HOVER:
		var k := Kit.smooth((now - Cue.HOVER) / (Cue.END - Cue.HOVER))
		return Vector3(ARTICUNO_END.x, ARTICUNO_END.y, LAP[n - 1].z * (1.0 - k))
	if now <= Cue.LAP_T[0]:
		return LAP[0]
	for i in n - 1:
		var t0 := Cue.LAP_T[i]
		var t1 := Cue.LAP_T[i + 1]
		if now < t1:
			var u := (now - t0) / (t1 - t0)
			var p0 := LAP[maxi(i - 1, 0)]
			var p3 := LAP[mini(i + 2, n - 1)]
			return _catmull(p0, LAP[i], LAP[i + 1], p3, u)
	return LAP[n - 1]


## Direção do voo na tela em `now` (para a linha do sprite).
func lap_dir(now: float) -> Vector2:
	var a := lap_at(now)
	var b := lap_at(now + 0.03)
	var d := Vector2(b.x - a.x, (b.y - b.z) - (a.y - a.z))
	if d.length_squared() < 0.5:
		return Vector2(0, 1)
	return d


func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * u3)


# ---------------------------------------------------------------- música e ambiente

func start_music() -> void:
	if _music == null or _music.playing:
		return
	var stream := Kit.load_theme(THEME_PATH, THEME_META)
	if stream == null:
		return
	_music.stream = stream
	_music.volume_db = -3.0
	_music.play()


## O ar da gruta na luta (baixo; o da cena é do diretor, que o corta no silêncio).
func _start_room() -> void:
	if _room == null or _room.playing:
		return
	_room.stream = _bank.looped("cave_room")
	_room.volume_db = -20.0
	_room.play()


func _player_2d(node_name: String) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.name = node_name
	p.bus = &"Sfx"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.max_distance = 1500.0
	p.attenuation = 1.3
	add_child(p)
	return p


# ---------------------------------------------------------------- lascas (struct-of-arrays)

func _build_shards() -> void:
	_sh_t0.resize(MAX_SHARDS)
	_sh_air.resize(MAX_SHARDS)
	_sh_arc.resize(MAX_SHARDS)
	_sh_slide_for.resize(MAX_SHARDS)
	_sh_spin.resize(MAX_SHARDS)
	_sh_from.resize(MAX_SHARDS)
	_sh_land.resize(MAX_SHARDS)
	_sh_slide.resize(MAX_SHARDS)
	_sh_push.resize(MAX_SHARDS)
	_sh_pose.resize(MAX_SHARDS)
	_sh_t0.fill(INF)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for i in N_BURST:
		# sai da face da cachoeira, voa para o sul em arco, cai no anel ou no lago e desliza até parar
		var from := FALLS_BASE + Vector2(rng.randf_range(-70.0, 70.0), rng.randf_range(-190.0, -40.0))
		var land := Vector2(from.x * 1.5 + rng.randf_range(-70.0, 70.0), rng.randf_range(-320.0, -70.0))
		var air := rng.randf_range(Cue.SHARD_LAND.x, Cue.SHARD_LAND.y) - Cue.BURST
		var slide := Vector2(rng.randf_range(-0.5, 0.5), 1.0).normalized() * rng.randf_range(24.0, 90.0)
		var push := Vector2(signf(land.x) * rng.randf_range(0.2, 1.0), rng.randf_range(0.5, 1.0)).normalized() * rng.randf_range(8.0, 22.0)
		var rest := _clear_of_pillars(land + slide + push)
		_sh_t0[i] = Cue.BURST
		_sh_from[i] = from
		_sh_land[i] = land
		_sh_air[i] = air
		_sh_arc[i] = rng.randf_range(40.0, 120.0)
		_sh_slide[i] = rest - push - land
		_sh_slide_for[i] = minf(Cue.WINGS - 0.05 - (Cue.BURST + air), 0.55)
		_sh_push[i] = push
		_sh_pose[i] = rng.randi() % 6
		_sh_spin[i] = rng.randf_range(10.0, 18.0)
	_sh_n = N_BURST


## Tira o ponto de repouso de dentro do pé de uma coluna e o mantém dentro da arena.
func _clear_of_pillars(at: Vector2) -> Vector2:
	var e := at.limit_length(FLOOR_R - 24.0)
	for p in _pillars:
		var d := e - p
		if d.length_squared() < 30.0 * 30.0:
			e = p + (d.normalized() if d.length_squared() > 0.01 else Vector2.DOWN) * 30.0
	return e


## Solta `count` lascas da coluna `i` (vagas fixas da coluna no pool, a partir de `slot0`).
func _spawn_chips(i: int, count: int, slot0: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED * 31 + i * 7 + slot0
	var base := N_BURST + i * (N_PILLAR_CRACK + N_PILLAR_BREAK) + slot0
	var foot := _pillars[i]
	for k in count:
		var s := base + k
		var ang := rng.randf() * TAU
		var dir := Vector2(cos(ang), sin(ang) * 0.6)
		_sh_t0[s] = t
		_sh_from[s] = foot + Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-90.0, -30.0))
		_sh_land[s] = foot + dir * rng.randf_range(26.0, 56.0)
		_sh_air[s] = rng.randf_range(0.22, 0.42)
		_sh_arc[s] = rng.randf_range(16.0, 44.0)
		_sh_slide[s] = dir * rng.randf_range(10.0, 44.0)
		_sh_slide_for[s] = rng.randf_range(0.35, 0.7)
		_sh_push[s] = Vector2.ZERO
		_sh_pose[s] = rng.randi() % 6
		_sh_spin[s] = rng.randf_range(10.0, 18.0)
	_sh_n = MAX_SHARDS
	_busy_until = maxf(_busy_until, t + 1.3)


## Onde a lasca `i` está no chão em `now` (depois de cair): desliza com atrito e para.
func _shard_ground(i: int, now: float) -> Vector2:
	var k := now - _sh_t0[i] - _sh_air[i]
	if k <= 0.0:
		return _sh_land[i]
	var at := _sh_land[i] + _sh_slide[i] * Kit.ease_out(k / _sh_slide_for[i])
	if _sh_push[i] != Vector2.ZERO:
		at += _sh_push[i] * Kit.ease_out((now - Cue.WINGS) / (Cue.SHARD_REST - Cue.WINGS - 0.1))
	return at


## Pose de giro da lasca (troca de quadro enquanto se mexe; parada, fica na pose em que parou).
func _shard_pose(i: int, now: float) -> int:
	var moving := minf(now - _sh_t0[i], _sh_air[i] + _sh_slide_for[i])
	return (_sh_pose[i] + int(moving * _sh_spin[i])) % 6


func _draw_shards(on: CanvasItem, airborne: bool) -> void:
	var tex := _art("shard")
	for i in _sh_n:
		var age := t - _sh_t0[i]
		if age < 0.0:
			continue
		var flying := age < _sh_air[i]
		if flying != airborne:
			continue
		var at: Vector2
		if flying:
			var u := age / _sh_air[i]
			at = _sh_from[i].lerp(_sh_land[i], u) - Vector2(0, _sh_arc[i] * 4.0 * u * (1.0 - u))
		else:
			at = _shard_ground(i, t)
		at = Vector2(floorf(at.x / ART) * ART, floorf(at.y / ART) * ART)
		on.draw_texture_rect_region(tex, Rect2(at - Vector2(8, 10), Vector2(16, 16)), Rect2(float(_shard_pose(i, t)) * 8.0, 0, 8, 8))


# ---------------------------------------------------------------- desenho

func _layer(layer_name: String, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = layer_name
	node.draw.connect(painter)
	add_child(node)
	return node


func _abs_z(node: CanvasItem, z: int) -> void:
	node.z_as_relative = false
	node.z_index = z


func _art(art_name: String) -> Texture2D:
	if not _tex.has(art_name):
		_tex[art_name] = load(ART_DIR % art_name) as Texture2D
	return _tex[art_name]


## Hash determinístico 0..1 (sem RNG de estado: a cena é função do tempo).
func _h(a: int, b: int) -> float:
	var x := sin(float(a) * 127.1 + float(b) * 311.7) * 43758.5453
	return x - floorf(x)


## Um bloco de `w` × `h` px de arte com o canto em `at` (px de mundo), na grade de arte.
func _px(on: CanvasItem, at: Vector2, w: float, h: float, c: Color) -> void:
	on.draw_rect(Rect2(floorf(at.x / ART) * ART, floorf(at.y / ART) * ART, w * ART, h * ART), c)


func _falls_rect() -> Rect2:
	return Rect2(FALLS_BASE.x - FALLS_FRAME.x, FALLS_BASE.y - FALLS_FRAME.y * ART, FALLS_FRAME.x * ART, FALLS_FRAME.y * ART)


## Canto de um texel do quadro da cachoeira (local à arena).
func _falls_px(texel: Vector2) -> Vector2:
	return _falls_rect().position + texel * ART


func _draw_grotto() -> void:
	# a gruta é fechada: abismo em volta da arte (a câmera da cena enquadra além dela)
	_grotto.draw_rect(Rect2(-2800, -2800, 5600, 5600), C_ABYSS)
	_grotto.draw_texture_rect(_art("grotto"), Rect2(-GROTTO_HALF, -GROTTO_HALF, GROTTO_HALF * 2.0, GROTTO_HALF * 2.0), false)


func _draw_falls_front() -> void:
	_falls_front.draw_texture_rect_region(_art("falls"), _falls_rect(), Rect2(float(_falls_frame) * FALLS_FRAME.x, 0, FALLS_FRAME.x, FALLS_FRAME.y))


func _draw_air() -> void:
	# na luta, só a caixa do feixe e do oval (a neve não sai dali); na cena, a gruta inteira
	if _cine or t < Cue.END:
		_air.draw_rect(Rect2(-460, -640, 920, 1020), Color.WHITE)
	else:
		_air.draw_rect(Rect2(OVAL_C.x - OVAL_R.x - 360.0, OVAL_C.y - 230.0, OVAL_R.x * 2.0 + 360.0, 230.0 + OVAL_R.y), Color.WHITE)


## As colunas em pé: um nó por coluna (4 peças únicas do mapa) num contêiner com ordenação por Y; a
## origem de cada uma é o pé, então o parceiro passa na frente quando está abaixo do pé e atrás quando
## está acima.
func _build_posts() -> void:
	_posts = Node2D.new()
	_posts.name = "ArticunoPillars"
	_posts.y_sort_enabled = true
	var tex := _art("pillar")
	for i in _pillars.size():
		var spr := Sprite2D.new()
		spr.name = "Pillar%d" % i
		spr.texture = tex
		spr.centered = false
		spr.region_enabled = true
		spr.region_rect = Rect2(0, 0, PILLAR_FRAME.x, PILLAR_FRAME.y)
		spr.scale = Vector2(ART, ART)
		spr.position = _pillars[i]
		spr.offset = -PILLAR_FOOT # o pé da arte fica na origem do nó
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_posts.add_child(spr)
		_post_sprites.append(spr)


## Sombra em xadrez: elipse de `w` × `h` px de arte em volta de `c`.
func _shadow(c: Vector2, w: float, h: float) -> void:
	var cx := floorf(c.x / ART)
	var cy := floorf(c.y / ART)
	for y in range(-int(h), int(h) + 1):
		for x in range(-int(w), int(w) + 1):
			if (x + y) & 1:
				continue
			var e := (float(x) / w) * (float(x) / w) + (float(y) / maxf(h, 1.0)) * (float(y) / maxf(h, 1.0))
			if e <= 1.0:
				_ground.draw_rect(Rect2((cx + float(x)) * ART, (cy + float(y)) * ART, ART, ART), C_ABYSS)


func _draw_ground() -> void:
	# sombra das colunas (as quebradas ficam só com o toco)
	for i in _pillars.size():
		_shadow(_pillars[i] + Vector2(6, 2), 13.0 if _pillar_state[i] != P_BROKEN else 9.0, 4.0)
	# sombra do Articuno voando: elipse em xadrez, encolhe com a altura
	if actor_shadow_on:
		var w := floorf(clampf(20.0 - actor_shadow.z / 12.0, 9.0, 20.0))
		_shadow(Vector2(actor_shadow.x, actor_shadow.y), w, floorf(w * 0.4))
	_draw_shards(_ground, false)
	# as asas abrem: a névoa é soprada para os lados (traços de xadrez correndo rente ao chão)
	var sw := t - Cue.WINGS
	if sw >= 0.0 and sw < 0.4:
		for k in 10:
			var side := -1.0 if k % 2 == 0 else 1.0
			var reach := 50.0 + sw * 520.0 * (0.5 + _h(k, 71))
			var at := Vector2(side * reach, -FLOOR_R + 14.0 + _h(k, 72) * 70.0)
			var n := 4 + int(_h(k, 73) * 5.0) - int(sw * 10.0)
			for j in maxi(n, 0):
				_px(_ground, at + Vector2(side * float(j) * 2.0 * ART, 0), 1, 1, C_FROST1)


func _draw_airfx() -> void:
	var now := t
	var f := Cue.FRAME
	# 1. gotas dos pingentes: 1 × 2 px de arte caindo; estouram em 3 px no chão
	for i in Cue.DRIPS.size():
		var at := Cue.DRIPS[i]
		if at + Cue.DRIP_FALL > Cue.DRIP_FREEZE:
			continue
		_drop(DRIP_SPOTS[DRIP_SPOT_OF[i]], now - at)
	if _fight_drip_t0 > 0.0:
		_drop(DRIP_SPOTS[_fight_drip_spot], now - _fight_drip_t0)
	# 2. a gota que congela no ar: vira um cristal de 2 × 2 que cai girando em 4 poses
	var spot := DRIP_SPOTS[FREEZE_SPOT]
	var mid := lerpf(spot.y, spot.z, 0.3)
	var fz := now - Cue.DRIP_FREEZE
	if fz >= -0.25 and fz < 0.0:
		_px(_airfx, Vector2(spot.x, lerpf(spot.y, mid, (fz + 0.25) / 0.25)), 1, 2, C_FROST1)
	elif fz >= 0.0 and fz < Cue.FREEZE_FALL:
		var u := fz / Cue.FREEZE_FALL
		var at2 := Vector2(spot.x, lerpf(mid, spot.z, u * u))
		var pose := int(fz * 14.0) % 4
		if fz < 2.0 * f:
			_px(_airfx, at2 - Vector2(ART, ART), 4, 4, C_LIGHT_A) # o instante em que congela
		elif pose == 0 or pose == 2:
			_px(_airfx, at2, 2, 2, C_LIGHT_B)
			_px(_airfx, at2, 1, 1, C_LIGHT_A)
		else:
			_px(_airfx, at2 + Vector2(ART if pose == 1 else 0.0, 0), 1, 1, C_LIGHT_A)
			_px(_airfx, at2 + Vector2(0.0 if pose == 1 else ART, ART), 1, 1, C_LIGHT_B)
	elif fz >= Cue.FREEZE_FALL and fz < Cue.FREEZE_FALL + 0.15:
		_px(_airfx, Vector2(spot.x - ART, spot.z), 1, 1, C_LIGHT_A)
		_px(_airfx, Vector2(spot.x + ART * 2.0, spot.z - ART), 1, 1, C_LIGHT_B)
	# 3. baforadas de vapor do parceiro (4 degraus até sumir; maiores depois que o gelo canta)
	if now >= Cue.BREATH0 and now < Cue.END:
		var k := floori((now - Cue.BREATH0) / Cue.BREATH_EVERY)
		var age := now - Cue.BREATH0 - float(k) * Cue.BREATH_EVERY
		if age < 0.6:
			var step := int(age / 0.15)
			var big := Cue.BREATH0 + float(k) * Cue.BREATH_EVERY >= Cue.SING
			var size := maxi((6 if big else 4) - step, 2)
			var mouth := partner_at + Vector2(partner_face.x * 14.0, -26.0 + partner_face.y * 6.0)
			var at3 := mouth + Vector2(partner_face.x * float(step) * 3.0, -float(step) * 2.0 * ART)
			for y in size - 1:
				for x in size:
					if step >= 3 and (x + y) & 1:
						continue
					if (x == 0 or x == size - 1) and (y == 0 or y == size - 2) and size > 2:
						continue
					_px(_airfx, at3 + Vector2(float(x) - float(size) * 0.5, float(y)) * ART, 1, 1, C_FROST1 if step < 3 else C_FROST0)
	# 4. o olho dentro do gelo: 2 × 1 px, 3 quadros aceso e 3 degraus apagando
	var ek := int(floorf((now - Cue.EYE) / f))
	if ek >= 0 and ek < 12 and _actor:
		var eye: Vector2 = _actor.call("sleep_eye")
		var shade: Color = [C_LIGHT_A, C_LIGHT_B, C_ICE2, C_ICE1][ek / 3]
		_px(_airfx, eye, 2, 1, shade)
		if ek < 3:
			_px(_airfx, eye + Vector2(-ART, 0), 1, 1, C_LIGHT_B)
			_px(_airfx, eye + Vector2(2.0 * ART, 0), 1, 1, C_LIGHT_B)
	# 5. lasquinhas que caem de cada rachadura (6 por rachadura)
	for i in Cue.CRACK.size():
		var ck := now - Cue.CRACK[i]
		if ck < 0.0 or ck >= 0.5:
			continue
		var from := _falls_px(CRACK_AT[i])
		for j in 6:
			var u := ck / (0.32 + 0.18 * _h(i * 6 + j, 31))
			if u >= 1.0:
				continue
			var x := from.x + (_h(i * 6 + j, 32) - 0.5) * 70.0 * (0.4 + u)
			var y := lerpf(from.y, FALLS_BASE.y - 6.0, u * u)
			_px(_airfx, Vector2(x, y), 1, 1, C_LIGHT_A if j % 2 == 0 else C_FROST1)
	# 6. o fio de vapor frio que escapa da rachadura maior
	var vk := now - Cue.VAPOR
	if vk >= 0.0 and now < Cue.BURST:
		var base := _falls_px(VAPOR_AT)
		var n := 3 + int(vk * 60.0)
		for j in mini(n, 9):
			var sway := floorf(sin(float(j) * 1.3 + floorf(now * 15.0) * 0.9) * 1.6)
			if (j + int(now * 30.0)) % 3 != 0:
				_px(_airfx, base + Vector2((sway + float(j) * 0.5) * ART, -float(j) * 2.0 * ART), 1 if j > 4 else 2, 1, C_FROST1)
	# 7. o estouro: as lascas no ar
	_draw_shards(_airfx, true)
	# 8. o degelo: lascas de geada de 1 px se soltam do corpo e caem
	var tk := now - Cue.THAW.x
	if tk >= 0.0 and tk < 0.9 and _actor:
		var c: Vector2 = _actor.call("body_center")
		for j in 14:
			var born := _h(j, 41) * 0.5
			var age2 := tk - born
			if age2 < 0.0 or age2 > 0.4:
				continue
			var at4 := c + Vector2((_h(j, 42) - 0.5) * 70.0, (_h(j, 43) - 0.5) * 50.0 + age2 * age2 * 420.0)
			_px(_airfx, at4, 1, 1, C_LIGHT_A if age2 < 0.2 else C_FROST1)
	# 9. as asas abrem: lascas de gelo rasgando para os lados
	var sw := now - Cue.WINGS
	if sw >= 0.0 and sw < 0.3 and _actor:
		var c2: Vector2 = _actor.call("body_center")
		for j in 12:
			var side := -1.0 if j % 2 == 0 else 1.0
			var reach := floorf((24.0 + sw * 560.0 * (0.6 + _h(j, 51))) / ART) * ART
			var y2 := floorf((_h(j, 52) - 0.6) * 44.0 / ART) * ART
			if int(sw * 60.0 + float(j)) % 3 != 0:
				_px(_airfx, c2 + Vector2(side * reach, y2 + floorf(sw * 30.0 * _h(j, 53)) * ART), 2, 1, C_LIGHT_A if j % 3 == 0 else C_LIGHT_B)
	# 10. a cortina de neve do voo: flocos soltos do rastro, 0,6 s de vida
	if now >= Cue.TAKEOFF and now < Cue.HOVER + 0.6:
		for j in 30:
			var age3 := float(j) * 0.02 + fmod(now, 0.02)
			var born2 := now - age3
			if born2 < Cue.TAKEOFF or born2 > Cue.HOVER:
				continue
			var slot := int(floorf(born2 / 0.02))
			var p := lap_at(born2)
			var at5 := Vector2(p.x, p.y - p.z) + Vector2((_h(slot, 61) - 0.5) * 60.0, (_h(slot, 62) - 0.5) * 24.0 + age3 * (40.0 + 90.0 * _h(slot, 63)))
			if age3 > 0.4 and slot % 2 == 0:
				continue
			_px(_airfx, at5, 1, 1, C_SNOW if slot % 3 != 0 else C_FROST1)
			if slot % 4 == 0 and age3 < 0.3:
				_px(_airfx, at5 + Vector2(ART, 0), 1, 1, C_FROST1)


## Uma gota do pingente `spot` com `age` s de vida: cai (1 × 2 px) e estoura em 3 px no chão.
func _drop(spot: Vector3, age: float) -> void:
	if age < 0.0 or age >= Cue.DRIP_FALL + 0.14:
		return
	if age < Cue.DRIP_FALL:
		var u := age / Cue.DRIP_FALL
		_px(_airfx, Vector2(spot.x, lerpf(spot.y, spot.z, u * u)), 1, 2, C_FROST1)
		return
	_px(_airfx, Vector2(spot.x - ART * 2.0, spot.z), 1, 1, C_FROST1)
	_px(_airfx, Vector2(spot.x + ART * 2.0, spot.z), 1, 1, C_FROST1)
	_px(_airfx, Vector2(spot.x, spot.z - ART * 2.0), 1, 1, C_LIGHT_A)
