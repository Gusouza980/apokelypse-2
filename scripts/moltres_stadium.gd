extends Node2D

## Estádio das Cinzas: a arena do Moltres na fenda (docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md).
## Substitui o rift_arena.gd só para o dex 146 (mesmo nome de nó "RiftArena": a limpeza do
## rift_system._finish vale igual). Mesmo raio de movimento da arena genérica (rift_system._keep);
## nada aqui tem colisão.
##
## Pixel art no padrão do jogo (revisão de 2026-12-11, no fim do plano): 1 px de arte = 2 px de mundo em
## tudo (arte, chamas, luzes, partículas, sombras); cores de paleta curta; brilho em degraus com
## pontilhado Bayer (shaders/moltres_light.gdshader), nunca por textura borrada; fogo no padrão dos
## golpes de Fogo (shaders/fire_pixel.gdshaderinc); partículas de 1–2 px de arte ou lufadas de folha
## (puff.png). O roteiro, os tempos e a geometria são os de antes.
##
## A arte estática sai de tools/gen_moltres_art.py (seed 146): piso, pista, três degraus de
## arquibancada, parapeito, escadaria norte, estrado, entrada sul e penhasco (stadium.png), o mosaico
## de Moltres em voo (mosaic.png), a pira, a tocha, o mastro, a bandeirola, as folhas e as lufadas
## (1 texel = 2 px em todas). Os números de geometria abaixo são os mesmos do gerador.
##
## Camadas (o nó fica em z −1, como as outras arenas; o que precisa ficar acima do jogador usa z
## absoluto — nada disso fica ao alcance do jogador, que para em 9,6 tiles do centro):
## - Sky: o vale lá embaixo, com paralaxe (shaders/moltres_sky.gdshader);
## - Stadium e Mosaic (shaders/moltres_mosaic.gdshader: cinza, varredura e fosco da luta);
## - GroundFx: sombra do Moltres e marcas de queimado (blocos de arte);
## - Torch: a tocha deitada no primeiro degrau, o ponto vermelho, a chama que reacende;
## - GroundLight: luz da brasa, da pira e da tocha no chão e a onda da batida (moltres_light.gdshader);
## - Poles e Pennants: um MultiMesh cada (10 mastros), as bandeirolas tremulam por shader;
## - PiraBack → PiraFlame → MoltresActor → PiraFront → StairFire (cauda) → TopLight → Bombs → Ember →
##   Fx (partículas).
## Tudo o que se mexe na cena é função do tempo `t` (moltres_cue.gd): pular cai no estado certo.
## Também é dona da música do Moltres (bus Music) e do crepitar da tocha.

const Cue := preload("res://scripts/moltres_cue.gd")
const Kit := preload("res://scripts/cine_kit.gd")
const ActorScript := preload("res://scripts/moltres_actor.gd")
const SKY_SHADER := preload("res://shaders/moltres_sky.gdshader")
const MOSAIC_SHADER := preload("res://shaders/moltres_mosaic.gdshader")
const PENNANT_SHADER := preload("res://shaders/moltres_pennant.gdshader")
const FLAME_SHADER := preload("res://shaders/moltres_flame.gdshader")
const STAIRFIRE_SHADER := preload("res://shaders/moltres_stairfire.gdshader")
const ATLAS_SHADER := preload("res://shaders/mew_atlas.gdshader")
const ART_DIR := "res://assets/arena/moltres/%s.png"
const LIGHT_SHADER := preload("res://shaders/moltres_light.gdshader")
const THEME_PATH := "res://assets/audio/moltres/moltres_theme.wav"
const THEME_META := "res://assets/audio/moltres/moltres_theme.json"
const CRACKLE := "res://assets/audio/moltres/torch_crackle.wav"

## 1 px de arte = 2 px de mundo (PmdSprite.ART, PX do web).
const ART := PmdSprite.ART
const TILE := 32.0
const RADIUS := 11.0 * TILE
## Geometria (px de mundo, local à arena; "tela" = y − altura). Igual a tools/gen_moltres_art.py.
const FIELD_R := 288.0
const TRACK_R := 352.0
const LANE_R := 304.0 ## a raia de dentro, onde a brasa corre
const STADIUM_HALF := 720.0
const STEP_H: Array[float] = [14.0, 28.0, 42.0]
const WALL_H := 56.0
const STAIR_Y := Vector2(-356.0, -440.0) ## pé e topo da escadaria (y de mundo)
const STAIR_N := 8
const DAIS_H := 56.0
const POLE_R := 499.0
const POLE_ANGLES: Array[float] = [0.0, 30.0, 60.0, 120.0, 150.0, 180.0, 210.0, 240.0, 300.0, 330.0]
const POLE_H := 118.0
## A pira: centro da base (tela) e a elipse da borda.
const PIRA_BASE := Vector2(0.0, -551.0)
const PIRA_RIM := Vector2(0.0, -659.0)
const RIM_HALF := Vector2(76.0, 22.0)
const PIRA_ANCHOR := Vector2(45.0, 78.0) ## centro da base na imagem (texels)
## A tocha de revezamento deitada no primeiro degrau, junto à entrada sul (tela), e a ponta do pavio.
## Deitada no piso do primeiro degrau (a 70° do centro, r 383, altura 14), inteira a leste da
## entrada, com o eixo na tangente do degrau (a arte já vem nessa orientação: TORCH_POLAR em
## tools/gen_moltres_art.py). A taça aponta para a entrada; o pavio fica dentro da boca da taça.
const TORCH_AT := Vector2(131.0, 346.0)
const TORCH_AXIS := Vector2(-0.94, 0.342) ## do cabo para a taça
const TORCH_TIP := TORCH_AT + TORCH_AXIS * 34.0 - Vector2(0, 7.0)
const TORCH_LEAN := 0.32 ## o vento leva a chama para leste
## Onde o parceiro para: no peito da ave do mosaico.
const PARTNER_AT := Vector2(0.0, 62.0)

## Volta da brasa: ângulos na raia (rad; 0 leste, π/2 sul), de onde ela cai até onde sai da pista.
const LAP_A0 := deg_to_rad(76.0)
const LAP_A1 := deg_to_rad(-300.0)
const STAIR_FOOT := Vector2(-12.0, -360.0)
const N_LEAVES := 26
const LEAF_PX := 20.0 ## lado da folha (10 texels de leaves.png × ART)
const SEED := 146

## Paleta do fogo (a de shaders/fire_pixel.gdshaderinc) e os tons de cinza, fuligem e queimado.
const C_PALE := Color(1.0, 0.96, 0.74)
const C_YEL := Color(1.0, 0.8, 0.24)
const C_ORG := Color(1.0, 0.47, 0.08)
const C_RED := Color(0.84, 0.17, 0.04)
const C_DEEP := Color(0.46, 0.07, 0.04)
const C_SOOT0 := Color(0.23, 0.15, 0.15)
const C_SOOT1 := Color(0.33, 0.24, 0.22)
const C_ASH0 := Color("#c7bfb6")
const C_ASH1 := Color("#b2aaa2")
const C_ASH2 := Color("#9a928c")
const C_BURNT := Color("#2f2026") ## queimado e sombra: o tom mais escuro da pedra (PAL_STONE do gerador)
## Luz somada (tinta do moltres_light.gdshader)
const L_FIRE := Color(1.0, 0.5, 0.15)
const L_HOT := Color(1.0, 0.7, 0.2)
const L_WAVE := Color(1.0, 0.82, 0.55)

var t := -1.0
var _cine := false

var _sky: Node2D
var _sky_mat: ShaderMaterial
var _mosaic: Node2D
var _mosaic_mat: ShaderMaterial
var _ground: Node2D
var _torch: Node2D
var _torch_flame: Node2D
var _torch_flame_mat: ShaderMaterial
var _poles: MultiMeshInstance2D
var _pennants: MultiMeshInstance2D
var _pira_back: Node2D
var _pira_flame: Node2D
var _pira_flame_mat: ShaderMaterial
var _ground_light: Node2D ## luz no chão (somada, em degraus)
var _top_light: Node2D ## luz acima do cenário: borda da pira, escadaria, onda no ar, brasa, bombas
var _front_flame: Node2D ## línguas de fogo na frente da silhueta
var _front_flame_mat: ShaderMaterial
var _pira_front: Node2D
var _actor: Node2D
var _stair_fire: Node2D ## o fogo líquido da escadaria (um quad com shader)
var _stair_mat: ShaderMaterial
var _overflow: Array[Node2D] = [] ## a chama que transborda a taça, dos dois lados
var _bomb_node: Node2D
var _ember: Node2D
var _leaves: MultiMeshInstance2D
var _fx: Node2D
var _music: AudioStreamPlayer
var _crackle: AudioStreamPlayer2D
var _atmosphere: CanvasItem ## o ar da clareira (pólen, folhas, fachos): some enquanto o estádio existe

var _tex: Dictionary = {}
var _shadow_tex: Array[Texture2D] = [] ## sombra do Moltres em xadrez: perto do chão, a meia altura, no alto
var _scorch_tex: Array[Texture2D] = [] ## marca de queimado: pequena e grande
var _puff_mat: CanvasItemMaterial ## toca a folha da lufada uma vez na vida da partícula
var _quad_pts := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_col := PackedColorArray([Color.WHITE])

# estado por quadro (função de t)
var _ember_pos := Vector2.ZERO
var _ember_ground := Vector2.ZERO
var _ember_on := false
var _ember_hot := 1.0
var _flag_pass := PackedFloat32Array() ## quando a brasa passa por cada mastro
var _flag_lift := PackedFloat32Array()
var _pira_power := 0.0
var _erupt := 0.0 ## força da erupção (0 … 1 no auge); o diretor usa para tremor, luz e som
var _stair_flow := 0.0
var _stair_fade := 0.0
var _torch_lit := 0.0
var _sweep := -1.0
var _matte := 0.0

# bombas incandescentes da erupção (struct-of-arrays, seed): partida, duração, de onde, onde caem,
# altura do arco, tamanho; o resto é função do tempo (pular a cena cai no estado certo)
const N_BOMBS := 15
const SCORCH_COOL := 2.6 ## s até a marca do impacto esfriar
var _bomb_t0 := PackedFloat32Array()
var _bomb_dur := PackedFloat32Array()
var _bomb_from := PackedVector2Array()
var _bomb_to := PackedVector2Array()
var _bomb_h := PackedFloat32Array()
var _bomb_size := PackedFloat32Array()

# folhas da rajada (struct-of-arrays, seed)
var _leaf_from := PackedVector2Array()
var _leaf_vel := PackedVector2Array()
var _leaf_spin := PackedFloat32Array()
var _leaf_delay := PackedFloat32Array()
var _leaf_kind := PackedInt32Array()

## Sombra do Moltres no chão: (x, y) e altura; alfa 0 esconde. O diretor preenche.
var actor_shadow := Vector3.ZERO
var actor_shadow_a := 0.0
## Onda de calor da batida de asas (0..1 do raio), preenchida aqui a partir de t.
var _beat_ring := -1.0

# partículas
var _sparks: GPUParticles2D
var _ash_l: GPUParticles2D
var _ash_r: GPUParticles2D
var _chunks: GPUParticles2D
var _side_jets: Array[GPUParticles2D] = []
var _impacts: Array[GPUParticles2D] = []
var _impact_next := 0
var _stair_embers: GPUParticles2D
var _jet: GPUParticles2D ## lufadas de fogo cuspidas pelo jorro
var _smoke: GPUParticles2D
var _suck: GPUParticles2D
var _burst_l: GPUParticles2D
var _burst_r: GPUParticles2D
var _drift: GPUParticles2D
var _pira_embers: GPUParticles2D
var _trail: GPUParticles2D
var _torch_sparks: GPUParticles2D
var _relight: GPUParticles2D
var _drop: GPUParticles2D


func _ready() -> void:
	z_index = -1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_shadow_tex = [_dither_ellipse(36, 11, 0.5, 0.0), _dither_ellipse(30, 9, 0.5, 0.0), _dither_ellipse(24, 7, 0.25, 0.0)]
	_scorch_tex = [_dither_ellipse(9, 5, 0.5, 0.45), _dither_ellipse(13, 7, 0.5, 0.45)]
	_build_leaves()
	_build_bombs()
	_flag_pass.resize(POLE_ANGLES.size())
	_flag_lift.resize(POLE_ANGLES.size())
	for i in POLE_ANGLES.size():
		_flag_pass[i] = _pass_time(deg_to_rad(POLE_ANGLES[i]))
	# o vale lá embaixo
	# o vale fica por cima do resto do mapa (árvores da clareira) e só aparece onde a arte do
	# estádio é transparente (além do penhasco): a máscara é o alfa de stadium.png
	_sky = _layer("Sky", func() -> void: _sky.draw_rect(Rect2(-2800, -2800, 5600, 5600), Color.WHITE))
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_mat.set_shader_parameter("mask", _art("stadium"))
	_sky_mat.set_shader_parameter("mask_half", STADIUM_HALF)
	_sky.material = _sky_mat
	_abs_z(_sky, 1)
	var stadium := _layer("Stadium", func() -> void: _sprite_at(get_node("Stadium"), "stadium", Vector2.ZERO, 2.0))
	stadium.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mosaic = _layer("Mosaic", func() -> void: _mosaic.draw_texture_rect(_art("mosaic"), Rect2(-FIELD_R, -FIELD_R, FIELD_R * 2.0, FIELD_R * 2.0), false))
	_mosaic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mosaic_mat = ShaderMaterial.new()
	_mosaic_mat.shader = MOSAIC_SHADER
	_mosaic_mat.set_shader_parameter("half_size", FIELD_R)
	_mosaic.material = _mosaic_mat
	_ground = _layer("GroundFx", _draw_ground)
	_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# a tocha (no primeiro degrau) com a chama que reacende
	_torch = _layer("Torch", _draw_torch)
	_torch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_torch_flame = _flame_node("TorchFlame", Vector2(30, 50))
	_torch_flame_mat = _torch_flame.material as ShaderMaterial
	_torch_flame_mat.set_shader_parameter("seed", 0.37)
	_torch_flame_mat.set_shader_parameter("lean", TORCH_LEAN)
	_torch_flame_mat.set_shader_parameter("turb", 0.25)
	# a chama nasce de dentro da taça (a base fica escondida na boca)
	_torch_flame.position = TORCH_TIP + Vector2(0, 5)
	_torch.add_child(_torch_flame)
	_ground_light = _layer("GroundLight", _draw_ground_light)
	_ground_light.material = FireVfx.shader_material(LIGHT_SHADER)
	# mastros e bandeirolas: um lote cada. O quad da bandeirola nasce no ponto de amarração e tem folga
	# para ela cair pendurada (o shader desloca as colunas da arte em px inteiros)
	_poles = _quads("Poles", _art("pole"), Rect2(-12, -POLE_H, 24, 120), POLE_ANGLES.size(), false, false)
	_pennants = _quads("Pennants", _art("pennant"), Rect2(0, -20, 60, 72), POLE_ANGLES.size(), false, true)
	_pennants.material = FireVfx.shader_material(PENNANT_SHADER)
	for i in POLE_ANGLES.size():
		var base := _pole_base(i)
		_poles.multimesh.set_instance_transform_2d(i, Transform2D(0.0, base))
		_pennants.multimesh.set_instance_transform_2d(i, Transform2D(0.0, base + Vector2(2, -POLE_H + 10)))
	_abs_z(_poles, 1)
	_abs_z(_pennants, 1)
	add_child(_poles)
	add_child(_pennants)
	# a pira: fundo da taça, chama, (o Moltres), borda da frente
	_pira_back = _layer("PiraBack", func() -> void: _sprite_at(_pira_back, "pira_back", PIRA_BASE, 2.0, PIRA_ANCHOR))
	_pira_back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_abs_z(_pira_back, 2)
	_pira_flame = _flame_node("PiraFlame", Vector2(150, 150))
	_pira_flame_mat = _pira_flame.material as ShaderMaterial
	_pira_flame.position = PIRA_RIM + Vector2(0, 6)
	add_child(_pira_flame)
	_abs_z(_pira_flame, 2)
	_actor = Node2D.new()
	_actor.name = "MoltresActor"
	_actor.set_script(ActorScript)
	add_child(_actor)
	_actor.process_mode = Node.PROCESS_MODE_ALWAYS
	_abs_z(_actor, 2)
	_pira_front = _layer("PiraFront", func() -> void: _sprite_at(_pira_front, "pira_front", PIRA_BASE, 2.0, PIRA_ANCHOR))
	_pira_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_abs_z(_pira_front, 3)
	# a chama transborda a taça dos dois lados (inclinada para fora)
	for side in [-1.0, 1.0]:
		var o := _flame_node("Overflow%d" % (0 if side < 0.0 else 1), Vector2(120, 130))
		var om := o.material as ShaderMaterial
		om.set_shader_parameter("lean", 0.55 * side)
		om.set_shader_parameter("seed", 0.3 + 0.4 * side)
		om.set_shader_parameter("turb", 1.0)
		o.position = PIRA_RIM + Vector2(64.0 * side, 16)
		o.visible = false
		add_child(o)
		_abs_z(o, 3)
		_overflow.append(o)
	_front_flame = _flame_node("PiraFrontFlame", Vector2(150, 150))
	_front_flame_mat = _front_flame.material as ShaderMaterial
	_front_flame_mat.set_shader_parameter("seed", 0.61)
	_front_flame.position = PIRA_RIM + Vector2(0, 10)
	add_child(_front_flame)
	_abs_z(_front_flame, 3)
	# o fogo líquido da escadaria: um quad do topo dos degraus até a pista
	_stair_fire = Node2D.new()
	_stair_fire.name = "StairFire"
	_stair_mat = ShaderMaterial.new()
	_stair_mat.shader = STAIRFIRE_SHADER
	var top := STAIR_Y.y - DAIS_H - 10.0
	var span := Vector2(280, 240)
	_stair_mat.set_shader_parameter("size", span)
	_stair_mat.set_shader_parameter("foot", (STAIR_Y.x - top) / span.y)
	_stair_mat.set_shader_parameter("steps", float(STAIR_N))
	_stair_fire.material = _stair_mat
	_stair_fire.draw.connect(func() -> void: _stair_fire.draw_texture_rect(FireVfx.white(), Rect2(Vector2(-span.x * 0.5, top), span), false))
	_stair_fire.visible = false
	_abs_z(_stair_fire, 3)
	add_child(_stair_fire)
	_top_light = _layer("TopLight", _draw_top_light)
	_top_light.material = FireVfx.shader_material(LIGHT_SHADER)
	_abs_z(_top_light, 3)
	# bombas incandescentes (um _draw para todas) e a brasa
	_bomb_node = _layer("Bombs", _draw_bombs)
	_abs_z(_bomb_node, 4)
	_ember = _layer("Ember", _draw_ember)
	_abs_z(_ember, 4)
	_leaves = _quads("Leaves", _art("leaves"), Rect2(-0.5, -0.5, 1.0, 1.0), N_LEAVES, true, true)
	_leaves.material = FireVfx.shader_material(ATLAS_SHADER)
	for i in N_LEAVES:
		_leaves.multimesh.set_instance_custom_data(i, Color(float(_leaf_kind[i]) / 3.0, 0.0, 1.0 / 3.0, 1.0))
		_leaves.multimesh.set_instance_color(i, Color(1, 1, 1, 0))
	_abs_z(_leaves, 4)
	add_child(_leaves)
	_fx = Node2D.new()
	_fx.name = "Fx"
	add_child(_fx)
	_abs_z(_fx, 4)
	_make_fx()
	set_time(0.0, 0.0)


## Peças que dependem do mundo (música, crepitar). Chamar depois de o nó estar no mundo.
func mount() -> void:
	if _music != null:
		return
	_music = AudioStreamPlayer.new()
	_music.name = "MoltresMusic"
	_music.bus = &"Music"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	_crackle = AudioStreamPlayer2D.new()
	_crackle.name = "MoltresTorch"
	_crackle.bus = &"Sfx"
	_crackle.process_mode = Node.PROCESS_MODE_ALWAYS
	_crackle.position = TORCH_TIP
	_crackle.max_distance = 1400.0
	_crackle.attenuation = 1.4
	add_child(_crackle)
	# o estádio fica no alto de uma montanha: o pólen, as folhas e os fachos de sol da clareira não
	# pertencem a ele (e apareceriam sobre o vale)
	var world := get_parent()
	_atmosphere = world.get_node_or_null("Atmosphere") as CanvasItem if world else null
	if _atmosphere:
		_atmosphere.visible = false


func _exit_tree() -> void:
	if _atmosphere and is_instance_valid(_atmosphere):
		_atmosphere.visible = true
	if _music:
		_music.stop()
		_music.stream = null
	if _crackle:
		_crackle.stop()
		_crackle.stream = null


func actor() -> Node2D:
	return _actor


func begin_cine() -> void:
	_cine = true
	t = 0.0


func end_cine() -> void:
	_cine = false
	# a luta: mosaico fosco, tocha acesa, bandeiras ao vento
	set_time(maxf(t, Cue.END), Cue.END)


func ember_at() -> Vector2:
	return _ember_pos


func ember_on() -> bool:
	return _ember_on


func pole_base(i: int) -> Vector2:
	return _pole_base(i)


func flag_pass(i: int) -> float:
	return _flag_pass[i]


# ---------------------------------------------------------------- tempo

func _process(delta: float) -> void:
	Kit.tick_music(_music, get_tree(), delta)
	var cam := get_viewport().get_camera_2d()
	if cam:
		_sky_mat.set_shader_parameter("cam", cam.get_screen_center_position() - global_position)
	if _cine or get_tree().paused:
		return
	# na luta só restam as folhas e a onda terminando; o resto é shader
	if t < Cue.END + 2.0:
		var prev := t
		t += delta
		set_time(t, prev)


## Põe tudo no instante `now` do roteiro. `prev` dispara as partículas que nascem num marco (só
## quando o passo é pequeno: pular a cena não solta faísca).
func set_time(now: float, prev: float) -> void:
	t = now
	var stepped := now - prev < 0.25 and now > prev
	_update_ember(now)
	_update_flags(now)
	_update_leaves(now)
	_update_fire(now, prev, stepped)
	_sweep = now - Cue.BEAT if now >= Cue.BEAT else -1.0
	_matte = Kit.smooth((now - Cue.LEAP) / 1.6)
	_mosaic_mat.set_shader_parameter("sweep", _sweep)
	_mosaic_mat.set_shader_parameter("matte", _matte)
	_beat_ring = (now - Cue.BEAT) / 0.55 if now >= Cue.BEAT and now < Cue.BEAT + 0.55 else -1.0
	_update_fx(now, prev, stepped)
	_ground.queue_redraw()
	_ground_light.queue_redraw()
	_ember.queue_redraw()
	_torch.queue_redraw()
	_top_light.queue_redraw()


## Ângulo da brasa na raia em `now` (rad); ela acelera no começo e depois corre igual.
func _lap_angle(now: float) -> float:
	var u := clampf((now - Cue.RUN0) / (Cue.LAP1 - Cue.RUN0), 0.0, 1.0)
	# acelera nos primeiros 15 % (u²), depois velocidade constante (contínua em 0,15)
	var s := u * u / 0.3 if u < 0.15 else u - 0.075
	return lerpf(LAP_A0, LAP_A1, s / 0.925)


func _lane(a: float, r := LANE_R) -> Vector2:
	return Vector2(cos(a), sin(a)) * r


## Quando a brasa passa pelo ângulo `a` (para as bandeirolas se erguerem em sequência).
func _pass_time(a: float) -> float:
	var target := a
	while target > LAP_A0:
		target -= TAU
	while target < LAP_A1:
		target += TAU
	var at := Cue.RUN0
	while at <= Cue.LAP1:
		if _lap_angle(at) <= target:
			return at
		at += 1.0 / 120.0
	return Cue.LAP1


func _update_ember(now: float) -> void:
	_ember_on = true
	_ember_hot = 1.0
	var z := 0.0
	var at := TORCH_TIP
	var ground := TORCH_TIP + Vector2(0, 4)
	if now < Cue.PLUCK:
		# ainda há um ponto vermelho na ponta da tocha
		_ember_hot = 0.35 + 0.1 * sin(now * 5.0)
		_ember_pos = at
		_ember_ground = ground
		return
	if now < Cue.DROP:
		# a rajada arranca a brasa: um arco para dentro do estádio
		var u := (now - Cue.PLUCK) / (Cue.DROP - Cue.PLUCK)
		var land := _lane(LAP_A0)
		ground = TORCH_TIP.lerp(land, u)
		z = 26.0 * sin(PI * u) + 4.0 * (1.0 - u)
		at = ground - Vector2(0, z)
	elif now < Cue.BOUNCE:
		# quica uma vez
		var u := (now - Cue.DROP) / (Cue.BOUNCE - Cue.DROP)
		ground = _lane(LAP_A0).lerp(_lane(_lap_angle(Cue.BOUNCE + 0.01)), u)
		z = 12.0 * sin(PI * u)
		at = ground - Vector2(0, z)
	elif now < Cue.LAP1:
		ground = _lane(_lap_angle(now))
		at = ground - Vector2(0, 1.5 + 1.2 * absf(sin(now * 23.0)))
	elif now < Cue.CROSS1:
		# abandona a pista e cruza o campo em diagonal
		var u := (now - Cue.LAP1) / (Cue.CROSS1 - Cue.LAP1)
		var from := _lane(LAP_A1)
		var mid := Vector2(110, -60)
		var e := u
		ground = from.lerp(mid, e).lerp(mid.lerp(STAIR_FOOT, e), e)
		at = ground - Vector2(0, 2.0 + 3.0 * absf(sin(u * 18.0)))
	elif now < Cue.STAIRS1:
		# de degrau em degrau
		var u := (now - Cue.CROSS1) / (Cue.STAIRS1 - Cue.CROSS1) * float(Cue.HOPS)
		var k := mini(int(u), Cue.HOPS - 1)
		var f := u - float(k)
		var y0 := lerpf(STAIR_Y.x, STAIR_Y.y, float(k) / float(Cue.HOPS))
		var y1 := lerpf(STAIR_Y.x, STAIR_Y.y, float(k + 1) / float(Cue.HOPS))
		var wy := lerpf(y0, y1, f)
		var h := _stair_height(wy)
		ground = Vector2(lerpf(STAIR_FOOT.x, 0.0, (float(k) + f) / float(Cue.HOPS)), wy - h)
		z = 16.0 * sin(PI * f)
		at = ground - Vector2(0, z)
	elif now < Cue.INTO:
		# o último salto cai dentro da pira
		var u := (now - Cue.STAIRS1) / (Cue.INTO - Cue.STAIRS1)
		var from := Vector2(0, STAIR_Y.y - DAIS_H)
		var into := PIRA_RIM + Vector2(0, 4)
		ground = from.lerp(into, u)
		z = 46.0 * sin(PI * u)
		at = ground - Vector2(0, z)
	else:
		_ember_on = false
	_ember_pos = at
	_ember_ground = ground


func _stair_height(wy: float) -> float:
	var u := clampf((STAIR_Y.x - wy) / (STAIR_Y.x - STAIR_Y.y), 0.0, 1.0)
	return DAIS_H * ceilf(u * float(STAIR_N) - 0.001) / float(STAIR_N)


func _update_flags(now: float) -> void:
	var mm := _pennants.multimesh
	for i in POLE_ANGLES.size():
		# a rajada do começo faz todas estalarem; depois cada uma se ergue quando a brasa passa
		var gust := exp(-maxf(now - Cue.GUST, 0.0) * 2.2) * (1.0 if now >= Cue.GUST else 0.0)
		var up := Kit.ease_out((now - _flag_pass[i]) / 0.35) if now >= _flag_pass[i] else 0.0
		# quando a brasa cai na pira, relaxam; a batida de asas as estica de novo; na luta, vento firme
		up *= 1.0 - 0.45 * Kit.smooth((now - Cue.INTO) / 1.2)
		var beat := exp(-maxf(now - Cue.BEAT - 0.25, 0.0) * 1.4) if now >= Cue.BEAT + 0.1 else 0.0
		var lift := clampf(0.12 + 0.75 * gust + up + beat * 0.6, 0.0, 1.0)
		var force := clampf(0.3 + gust + up * 0.7 + beat, 0.0, 1.4)
		if now >= Cue.END:
			lift = maxf(lift, 0.62)
			force = maxf(force, 0.55)
		_flag_lift[i] = lift
		mm.set_instance_custom_data(i, Color(lift, float(i) * 1.37, force, 0.0))


func _update_leaves(now: float) -> void:
	var mm := _leaves.multimesh
	for i in N_LEAVES:
		var age := now - Cue.LEAVES - _leaf_delay[i]
		if age < 0.0 or age > 2.6:
			mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2.ZERO, 0.0, Vector2(-9999, -9999)))
			mm.set_instance_color(i, Color(1, 1, 1, 0))
			continue
		# folha de pixel art: na grade de arte, girando de 90° em 90° e virando de lado (o verso é mais
		# escuro); some inteira ao sair, sem esmaecer
		var v := _leaf_vel[i]
		var drift := v * age + Vector2(0, -60.0 * sin(minf(age, 1.2) * 2.6)) + Vector2(18.0 * sin(age * 6.0 + float(i)), 0)
		var at := ((_leaf_from[i] + drift) / ART).floor() * ART
		var face := cos(age * 7.0 + float(i) * 1.3) > 0.0
		var turns := float(int(floorf(_leaf_spin[i] * age + float(i))) & 3)
		mm.set_instance_transform_2d(i, Transform2D(turns * PI * 0.5, Vector2(LEAF_PX if face else -LEAF_PX, LEAF_PX), 0.0, at))
		var tint := 1.0 if face else 0.82
		mm.set_instance_color(i, Color(tint, tint, tint, 1.0))


## Força da erupção em `now`: pega pequena, cresce até o auge, é sugada para dentro na antecipação,
## prende o fôlego e, depois da batida de asas, sobram brasas.
func erupt_at(now: float) -> float:
	if now < Cue.CATCH:
		return 0.0
	if now < Cue.ERUPT0:
		return 0.18 * Kit.ease_out((now - Cue.CATCH) / (Cue.ERUPT0 - Cue.CATCH))
	if now < Cue.SUCK:
		var u := clampf((now - Cue.ERUPT0) / (Cue.ERUPT_PEAK - Cue.ERUPT0), 0.0, 1.0)
		return 0.18 + 0.7 * pow(u, 1.5) + pulse_at(now) + 0.04 * sin(now * 11.0) * u
	if now < Cue.BEAT:
		return lerpf(1.0, 0.1, Kit.ease_out((now - Cue.SUCK) / (Cue.HUSH - Cue.SUCK)))
	return 0.3 * exp(-(now - Cue.BEAT) * 1.4) + 0.12 * (1.0 - Kit.smooth((now - Cue.LEAP) / 0.5))


## Os pulsos em estágios: cada explosão sobe rápido e decai em ~0,4 s.
func pulse_at(now: float) -> float:
	var k := 0.0
	for i in Cue.PULSES.size():
		var p := Cue.PULSES[i]
		if now >= p - 0.06:
			var a := 0.22 + 0.04 * float(i)
			k += a * (Kit.smooth((now - p + 0.06) / 0.06) if now < p else exp(-(now - p) / 0.38))
	return k


func erupt() -> float:
	return _erupt


func _update_fire(now: float, prev: float, stepped: bool) -> void:
	# a chama da pira vira erupção: jorro alto e largo, línguas na frente da silhueta
	var e := erupt_at(now)
	_erupt = e
	var p := 0.0
	if now >= Cue.CATCH:
		p = clampf(0.3 + e, 0.0, 1.0)
	_pira_power = p
	_pira_flame_mat.set_shader_parameter("power", p)
	var suck := Kit.smooth((now - Cue.SUCK) / (Cue.HUSH - Cue.SUCK)) * (1.0 - Kit.smooth((now - Cue.BEAT) / 0.05))
	var wob := 1.0 + 0.04 * sin(now * 23.0) * e
	_pira_flame.scale = Vector2((0.55 + 1.75 * e) * (1.0 - 0.6 * suck) * wob, 0.5 + 2.15 * e) if now >= Cue.CATCH else Vector2.ONE
	_pira_flame_mat.set_shader_parameter("turb", clampf(e * 1.3, 0.0, 1.0))
	_front_flame_mat.set_shader_parameter("turb", clampf(e * 1.3, 0.0, 1.0))
	for o in _overflow:
		var om := o.material as ShaderMaterial
		var over := clampf((e - 0.35) * 1.3, 0.0, 0.9) if now < Cue.SUCK + 0.15 else 0.0
		om.set_shader_parameter("power", over)
		o.scale = Vector2(0.7 + 0.6 * e, 0.6 + 0.9 * e)
		o.visible = over > 0.0
	# línguas na frente: ora cobrem a silhueta, ora a deixam ver (a força oscila)
	var lick := 0.75 + 0.25 * sin(now * 5.3) * sin(now * 3.1 + 1.0)
	var front := clampf((e - 0.25) * 1.0, 0.0, 0.55) * lick if now < Cue.BEAT else 0.0
	_front_flame_mat.set_shader_parameter("power", front)
	_front_flame.scale = Vector2(0.6 + 1.3 * e, 0.45 + 1.5 * e)
	_front_flame.visible = front > 0.0
	# a cauda: líquido em chamas que escorre degrau a degrau, se espalha no pé e apaga de cima para
	# baixo quando ele salta, deixando o queimado
	var flow := Kit.ease_out((now - Cue.TAIL0) / (Cue.TAIL1 - Cue.TAIL0)) if now >= Cue.TAIL0 else 0.0
	_stair_flow = flow
	_stair_fade = Kit.smooth((now - Cue.LEAP) / 1.1)
	_stair_mat.set_shader_parameter("flow", flow)
	_stair_mat.set_shader_parameter("fade", _stair_fade)
	_stair_mat.set_shader_parameter("scorch", 1.0 if now >= Cue.TAIL0 else 0.0)
	_stair_fire.visible = now >= Cue.TAIL0
	# a tocha: o pavio volta a acender quando a ponta da asa passa
	_torch_lit = Kit.ease_out((now - Cue.TORCH) / 0.3) if now >= Cue.TORCH else 0.0
	_torch_flame_mat.set_shader_parameter("power", _torch_lit * (0.85 + 0.15 * sin(floorf(now * 12.0) / 12.0 * 7.0)))
	_torch_flame.visible = _torch_lit > 0.0
	if _crackle:
		var want := _torch_lit > 0.0
		if want and not _crackle.playing and FileAccess.file_exists(CRACKLE):
			var s := load(CRACKLE) as AudioStreamWAV
			if s:
				var copy := s.duplicate() as AudioStreamWAV
				copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
				copy.loop_end = int(copy.get_length() * float(copy.mix_rate))
				_crackle.stream = copy
				_crackle.volume_db = -11.0
				_crackle.play()
		elif not want and _crackle.playing:
			_crackle.stop()


func _update_fx(now: float, prev: float, stepped: bool) -> void:
	_sparks.global_position = global_position + _ember_pos
	_sparks.emitting = stepped and _ember_on and now >= Cue.PLUCK
	# frentes de cinza da batida de asas
	var sweeping := _sweep >= 0.0 and _sweep < (Cue.SWEEP1 - Cue.BEAT)
	var front := -300.0 + 760.0 * maxf(_sweep, 0.0)
	_ash_l.position = Vector2(-150, front)
	_ash_r.position = Vector2(150, front)
	_ash_l.emitting = sweeping and stepped
	_ash_r.emitting = sweeping and stepped
	# erupção: pedaços incandescentes em arco, fumaça escura, cinza empurrada no campo
	var e := _erupt
	var erupting := now >= Cue.ERUPT0 and now < Cue.SUCK
	_chunks.emitting = erupting and e > 0.35 and stepped
	_jet.emitting = erupting and e > 0.3 and stepped
	_jet.amount_ratio = clampf(e, 0.3, 1.0)
	_chunks.amount_ratio = clampf(e, 0.3, 1.0)
	_smoke.emitting = erupting and e > 0.25 and stepped
	_smoke.position = PIRA_RIM + Vector2(0, -120.0 - 160.0 * e)
	_drift.emitting = erupting and e > 0.5 and stepped
	# cada pulso cospe jorros laterais
	if stepped:
		for p in Cue.PULSES:
			if prev < p and now >= p:
				# os lados se alternam (um jorro mais forte que o outro a cada pulso)
				var k := Cue.PULSES.find(p)
				for side in _side_jets.size():
					var j := _side_jets[side]
					j.amount_ratio = 1.0 if (k + side) % 2 == 0 else 0.45
					j.restart()
		# bombas que caem: faíscas e poeira no ponto do impacto
		for i in N_BOMBS:
			var land := _bomb_t0[i] + _bomb_dur[i]
			if prev < land and now >= land:
				var hit := _impacts[_impact_next]
				_impact_next = (_impact_next + 1) % _impacts.size()
				hit.position = _bomb_to[i]
				hit.restart()
	_bomb_node.queue_redraw()
	var burning := _stair_flow > 0.05 and _stair_fade < 0.8
	_stair_embers.emitting = burning and stepped
	_stair_embers.amount_ratio = clampf(_stair_flow * (1.0 - _stair_fade), 0.2, 1.0)
	if stepped and prev < Cue.SUCK and now >= Cue.SUCK:
		_suck.position = PIRA_RIM + Vector2(0, -130)
		_suck.restart()
	if stepped and prev < Cue.BEAT and now >= Cue.BEAT:
		for b in [_burst_l, _burst_r]:
			(b as GPUParticles2D).position = PIRA_RIM + Vector2(0, -130)
			(b as GPUParticles2D).restart()
	if stepped and prev < Cue.INTO and now >= Cue.INTO:
		_drop.position = PIRA_RIM + Vector2(0, 4)
		_drop.restart()
	_pira_embers.emitting = _pira_power > 0.05
	_pira_embers.amount_ratio = clampf(_pira_power, 0.2, 1.0)
	if stepped and prev < Cue.TORCH and now >= Cue.TORCH:
		_relight.position = TORCH_TIP
		_relight.restart()
	_torch_sparks.emitting = _torch_lit > 0.5


## Rastro de fogo do Moltres em voo (mundo).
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
	_music.volume_db = -3.0
	_music.play()


func music_playing() -> bool:
	return _music != null and _music.playing


func torch_lit() -> bool:
	return _torch_lit > 0.5


func mosaic_matte() -> float:
	return _matte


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


## Desenha uma imagem da arte (texels × escala) com a âncora (em texels) em `at`.
func _sprite_at(on: CanvasItem, art_name: String, at: Vector2, scale_: float, anchor := Vector2.INF) -> void:
	var tex := _art(art_name)
	if tex == null:
		return
	var size := Vector2(tex.get_width(), tex.get_height()) * scale_
	var a := anchor * scale_ if anchor != Vector2.INF else size * 0.5
	on.draw_texture_rect(tex, Rect2(at - a, size), false)


## Um bloco de `w` × `h` px de arte com o canto em `at` (px de mundo), na grade de arte.
func _px(on: CanvasItem, at: Vector2, w: float, h: float, c: Color) -> void:
	on.draw_rect(Rect2(floorf(at.x / ART) * ART, floorf(at.y / ART) * ART, w * ART, h * ART), c)


## Uma textura de arte (1 texel = 1 px de arte) centrada em `c`, na grade de arte.
func _stamp(on: CanvasItem, tex: Texture2D, c: Vector2) -> void:
	var size := Vector2(tex.get_width(), tex.get_height()) * ART
	var at := ((c - size * 0.5) / ART).floor() * ART
	on.draw_texture_rect(tex, Rect2(at, size), false)


## Um quad do moltres_light.gdshader: `u0` escolhe a forma (0 luz, 2 anel, 4 meio anel).
func _light_quad(on: CanvasItem, c: Vector2, half: Vector2, col: Color, u0: float) -> void:
	_quad_pts[0] = c - half
	_quad_pts[1] = c + Vector2(half.x, -half.y)
	_quad_pts[2] = c + half
	_quad_pts[3] = c + Vector2(-half.x, half.y)
	_quad_uvs[0] = Vector2(u0, 0.0)
	_quad_uvs[1] = Vector2(u0 + 1.0, 0.0)
	_quad_uvs[2] = Vector2(u0 + 1.0, 1.0)
	_quad_uvs[3] = Vector2(u0, 1.0)
	_quad_col[0] = col
	on.draw_primitive(_quad_pts, _quad_col, _quad_uvs)


## Luz redonda somada, em degraus: cai do centro para a borda da elipse de meio-tamanho `half`.
func _light(on: CanvasItem, c: Vector2, half: Vector2, col: Color, strength: float) -> void:
	if strength > 0.02:
		_light_quad(on, c, half, Color(col.r, col.g, col.b, minf(strength, 1.0)), 0.0)


## Onda de choque: anel de raio `radius` com fio de `thick` px e rastro pontilhado para dentro; `level`
## (0..1) é a luz da onda, que o chamador já dá em degraus.
func _ring(on: CanvasItem, c: Vector2, radius: float, thick: float, col: Color, level: float, lower_half: bool) -> void:
	if level > 0.02 and radius > 2.0:
		_light_quad(on, c, Vector2(radius, radius), Color(col.r * level, col.g * level, col.b * level, clampf(thick / radius, 0.01, 1.0)), 4.0 if lower_half else 2.0)


## Quanto o impacto da bomba `i` ainda brilha (1 recém-caída … 0 fria), em 4 degraus; −1 se ainda não caiu.
func _scorch_hot(i: int) -> float:
	var age := t - (_bomb_t0[i] + _bomb_dur[i])
	if age < 0.0:
		return -1.0
	return ceilf((1.0 - Kit.smooth(age / SCORCH_COOL)) * 4.0) / 4.0


func _draw_ground() -> void:
	# marcas dos impactos: queimado em xadrez, com o miolo em brasa que esfria em degraus (ficam na luta)
	for i in N_BOMBS:
		var hot := _scorch_hot(i)
		if hot < 0.0:
			continue
		var c := _bomb_to[i]
		_stamp(_ground, _scorch_tex[1 if _bomb_size[i] > 1.1 else 0], c)
		if hot > 0.0:
			_px(_ground, c - Vector2(ART, ART), 2.0, 2.0, C_YEL if hot > 0.75 else (C_ORG if hot > 0.5 else (C_RED if hot > 0.25 else C_DEEP)))
	# sombra do Moltres: elipse em xadrez, menor e mais rala com a altura
	if actor_shadow_a > 0.01:
		var k := 0 if actor_shadow.z < 60.0 else (1 if actor_shadow.z < 130.0 else 2)
		_stamp(_ground, _shadow_tex[k], Vector2(actor_shadow.x, actor_shadow.y))


func _draw_torch() -> void:
	_sprite_at(_torch, "torch", TORCH_AT, 2.0)
	if t < Cue.PLUCK:
		# o ponto vermelho dentro da boca da taça (o resto da chama)
		_px(_torch, TORCH_TIP - Vector2(ART, ART), 2.0, 2.0, C_DEEP)
		_px(_torch, TORCH_TIP - Vector2(ART, ART), 1.0, 1.0, C_ORG if _ember_hot > 0.4 else C_RED)


func _draw_ground_light() -> void:
	var step := floorf(t * 12.0)
	for i in N_BOMBS:
		var hot := _scorch_hot(i)
		if hot > 0.0:
			var r := 13.0 * _bomb_size[i]
			_light(_ground_light, _bomb_to[i], Vector2(r * 2.2, r * 1.3), L_FIRE, 0.8 * hot)
	# luz da brasa no chão (no ar ela fica mais fraca e larga)
	if _ember_on:
		var h := _ember_ground.distance_to(_ember_pos)
		var r2 := 46.0 + h * 0.5
		_light(_ground_light, _ember_ground, Vector2(r2, r2 * 0.6), L_FIRE, 0.6 * _ember_hot)
	if t < Cue.PLUCK:
		_light(_ground_light, TORCH_TIP + Vector2(0, 4), Vector2(16, 10), L_FIRE, 0.5 * _ember_hot)
	if _torch_lit > 0.01:
		# luz quente projetada no degrau (achatada no piso), mais forte do lado do vento
		var flick := 0.86 + 0.14 * (1.0 if int(step) % 3 != 0 else 0.0)
		_light(_ground_light, TORCH_TIP + Vector2(9, 10), Vector2(76, 30), L_FIRE, 0.62 * _torch_lit * flick)
		_light(_ground_light, TORCH_TIP + Vector2(4, -8), Vector2(30, 24), L_HOT, 0.5 * _torch_lit * flick)
	# onda de calor da batida, rente ao chão
	if _beat_ring >= 0.0:
		var level := ceilf((1.0 - _beat_ring) * 3.0) / 3.0
		_ring(_ground_light, PIRA_BASE + Vector2(0, 40), lerpf(40.0, 420.0, Kit.ease_out(_beat_ring)), 10.0 * (1.0 - _beat_ring) + 4.0, L_WAVE, 0.6 * level, true)
	# luz da pira acesa no estrado
	if _pira_power > 0.01:
		var r3 := 120.0 + 60.0 * _pira_power
		_light(_ground_light, PIRA_BASE + Vector2(0, 10), Vector2(r3, r3 * 0.5), L_FIRE, 0.45 * _pira_power)


func _draw_top_light() -> void:
	# o fogo da escadaria acende os degraus em volta
	var burn := _stair_flow * (1.0 - _stair_fade)
	if burn > 0.01:
		var mid := Vector2(0, STAIR_Y.x - 40.0 - 120.0 * (1.0 - _stair_flow) * 0.5)
		_light(_top_light, mid, Vector2(150, 110), L_FIRE, 0.5 * burn)
	# a chama acende a borda de bronze
	if _pira_power > 0.01:
		_light(_top_light, PIRA_RIM, Vector2(110, 54), L_HOT, 0.5 * _pira_power + 0.25 * _erupt)
		_light(_top_light, PIRA_RIM - Vector2(0, 30), Vector2(150, 130), L_FIRE, 0.3 * _pira_power)
	if _beat_ring >= 0.0:
		# onda de choque em volta do Moltres no ar: dois anéis
		var k := Kit.ease_out(_beat_ring)
		var level := ceilf((1.0 - _beat_ring) * 3.0) / 3.0
		var c := PIRA_RIM + Vector2(0, -170)
		_ring(_top_light, c, lerpf(40.0, 620.0, k), 22.0 * (1.0 - _beat_ring) + 4.0, L_WAVE, level, false)
		_ring(_top_light, c, lerpf(30.0, 520.0, k), 10.0 * (1.0 - _beat_ring) + 4.0, L_FIRE, 0.75 * level, false)
	# o halo da brasa e o das bombas no ar
	if _ember_on:
		var pulse := 1.0 if int(floorf(t * 12.0)) % 2 == 0 else 0.8
		_light(_top_light, _ember_pos, Vector2(30, 30), L_HOT, 0.85 * _ember_hot * pulse)
	for i in N_BOMBS:
		var u := (t - _bomb_t0[i]) / _bomb_dur[i]
		if u > 0.0 and u < 1.0:
			_light(_top_light, _bomb_pos(i, u), Vector2(18, 18) * _bomb_size[i], L_FIRE, 0.75)


func _draw_ember() -> void:
	if not _ember_on or t < Cue.PLUCK:
		return
	# o único ponto de amarelo vivo do cenário: miolo claro de 2 × 2 px de arte com borda laranja, que
	# troca de cruz para quadrado a cada pose
	var c := _ember_pos - Vector2(ART, ART)
	if int(floorf(t * 12.0)) % 2 == 0:
		_px(_ember, c + Vector2(-ART, 0), 4.0, 2.0, C_ORG)
		_px(_ember, c + Vector2(0, -ART), 2.0, 4.0, C_ORG)
		_px(_ember, c, 2.0, 2.0, C_YEL)
		_px(_ember, c, 1.0, 1.0, C_PALE)
	else:
		_px(_ember, c + Vector2(-ART, -ART), 4.0, 4.0, C_ORG)
		_px(_ember, c, 2.0, 2.0, C_PALE)


## Um quad de textura por instância num MultiMesh (mastros, bandeirolas, folhas).
func _quads(batch_name: String, tex: Texture2D, rect: Rect2, count: int, colors: bool, custom: bool) -> MultiMeshInstance2D:
	var quad := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var a := rect.position
	var b := rect.end
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = quad
	mm.instance_count = count
	var node := MultiMeshInstance2D.new()
	node.name = batch_name
	node.multimesh = mm
	node.texture = tex
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return node


## Uma chama procedural (base no ponto do nó).
func _flame_node(node_name: String, size: Vector2) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	var mat := FireVfx.shader_material(FLAME_SHADER)
	mat.set_shader_parameter("power", 0.0)
	node.material = mat
	node.draw.connect(func() -> void: node.draw_texture_rect(FireVfx.white(), Rect2(-size.x * 0.5, -size.y, size.x, size.y), false))
	return node


## Pé do mastro `i` (tela), na grade de arte.
func _pole_base(i: int) -> Vector2:
	var a := deg_to_rad(POLE_ANGLES[i])
	return ((Vector2(cos(a), sin(a)) * POLE_R - Vector2(0, WALL_H)) / ART).round() * ART


# ---------------------------------------------------------------- partículas

## Todas em pixel art: pontos de 1–3 px de arte (FireVfx.px_dot) ou lufadas de folha (puff.png, 6
## quadros tocados uma vez na vida), sem filtro, sem giro, em mistura normal e com rampa em degraus.
func _make_fx() -> void:
	_puff_mat = CanvasItemMaterial.new()
	_puff_mat.particles_animation = true
	_puff_mat.particles_anim_h_frames = 6
	_puff_mat.particles_anim_v_frames = 1
	_puff_mat.particles_anim_loop = false
	var spark := FireVfx.px_spark_material().color_ramp as GradientTexture1D
	var fire := FireVfx.px_ramp(PackedColorArray([C_PALE, C_YEL, C_ORG, C_RED, C_DEEP, Color(C_DEEP, 0.0)]), PackedFloat32Array([0.0, 0.18, 0.42, 0.68, 0.86, 0.96]))
	var ash := FireVfx.px_ramp(PackedColorArray([C_ASH0, C_ASH1, C_ASH2, Color(C_ASH2, 0.0)]), PackedFloat32Array([0.0, 0.35, 0.7, 0.95]))
	# duas ou três fagulhas atrás da brasa, que apagam quase de imediato
	_sparks = _dots(7, 0.2, spark, 1.0, 1.0)
	var sm := _sparks.process_material as ParticleProcessMaterial
	sm.spread = 180.0
	sm.initial_velocity_min = 8.0
	sm.initial_velocity_max = 30.0
	sm.gravity = Vector3(0, -40, 0)
	# as frentes de cinza (uma de cada lado do parceiro)
	for side in [-1.0, 1.0]:
		var e := _puffs(70, 0.9, "puff", ash)
		var m := e.process_material as ParticleProcessMaterial
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(130, 8, 0)
		m.direction = Vector3(side * 0.35, 1, 0)
		m.spread = 35.0
		m.initial_velocity_min = 90.0
		m.initial_velocity_max = 260.0
		m.damping_min = 120.0
		m.damping_max = 220.0
		m.gravity = Vector3(0, -24, 0)
		e.z_as_relative = false
		e.z_index = -1
		if side < 0.0:
			_ash_l = e
		else:
			_ash_r = e
		# a cinza fica no chão (sob o jogador)
		_fx.remove_child(e)
		add_child(e)
	# pedaços incandescentes lançados em arco pela erupção (caem no estádio)
	_chunks = _dots(90, 1.8, FireVfx.px_ramp(PackedColorArray([C_PALE, C_YEL, C_ORG, C_RED, Color(C_RED, 0.0)]), PackedFloat32Array([0.0, 0.15, 0.45, 0.8, 0.97])), 2.0, 3.0)
	var km := _chunks.process_material as ParticleProcessMaterial
	km.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	km.emission_box_extents = Vector3(40, 10, 0)
	km.direction = Vector3(0, -1, 0)
	km.spread = 38.0
	km.initial_velocity_min = 260.0
	km.initial_velocity_max = 520.0
	km.gravity = Vector3(0, 520, 0)
	_chunks.position = PIRA_RIM + Vector2(0, -30)
	# o jorro: lufadas de fogo que sobem rolando e se abrem no alto
	_jet = _puffs(90, 0.9, "puff", fire)
	var jm := _jet.process_material as ParticleProcessMaterial
	jm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	jm.emission_box_extents = Vector3(46, 8, 0)
	jm.direction = Vector3(0, -1, 0)
	jm.spread = 34.0
	jm.initial_velocity_min = 520.0
	jm.initial_velocity_max = 980.0
	jm.damping_min = 380.0
	jm.damping_max = 620.0
	_jet.position = PIRA_RIM + Vector2(0, -6)
	_abs_z(_jet, 2)
	# jorros laterais dos pulsos (um de cada lado da taça)
	for side in [-1.0, 1.0]:
		var sj := _puffs(70, 0.65, "puff", fire)
		sj.one_shot = true
		sj.explosiveness = 0.8
		var sjm := sj.process_material as ParticleProcessMaterial
		sjm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		sjm.emission_box_extents = Vector3(14, 6, 0)
		sjm.direction = Vector3(0.75 * side, -1, 0)
		sjm.spread = 9.0
		sjm.initial_velocity_min = 520.0
		sjm.initial_velocity_max = 980.0
		sjm.damping_min = 420.0
		sjm.damping_max = 700.0
		sjm.gravity = Vector3(0, 120, 0)
		sj.position = PIRA_RIM + Vector2(56.0 * side, -6)
		_side_jets.append(sj)
	# impactos das bombas (reaproveitados)
	for i in 6:
		var hit := _dots(22, 0.6, spark, 1.0, 2.0)
		hit.one_shot = true
		hit.explosiveness = 1.0
		var hm := hit.process_material as ParticleProcessMaterial
		hm.direction = Vector3(0, -1, 0)
		hm.spread = 75.0
		hm.initial_velocity_min = 60.0
		hm.initial_velocity_max = 190.0
		hm.gravity = Vector3(0, 380, 0)
		_impacts.append(hit)
	# brasas soltas do fogo da escadaria
	_stair_embers = _dots(36, 1.1, spark, 1.0, 2.0)
	var se := _stair_embers.process_material as ParticleProcessMaterial
	se.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	se.emission_box_extents = Vector3(52, 70, 0)
	se.direction = Vector3(0.15, -1, 0)
	se.spread = 30.0
	se.initial_velocity_min = 25.0
	se.initial_velocity_max = 80.0
	se.gravity = Vector3(8, -40, 0)
	_stair_embers.position = Vector2(0, (STAIR_Y.x + STAIR_Y.y - DAIS_H) * 0.5)
	# o fogo sugado para dentro: um anel que converge para o corpo
	_suck = _puffs(90, 0.42, "puff", fire)
	_suck.one_shot = true
	_suck.explosiveness = 0.85
	var um := _suck.process_material as ParticleProcessMaterial
	um.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	um.emission_ring_axis = Vector3(0, 0, 1)
	um.emission_ring_radius = 190.0
	um.emission_ring_inner_radius = 120.0
	um.emission_ring_height = 0.0
	um.radial_accel_min = -900.0
	um.radial_accel_max = -700.0
	# a batida: o fogo rasgado para os lados em duas frentes
	for side in [-1.0, 1.0]:
		var b := _puffs(170, 0.8, "puff", fire)
		b.one_shot = true
		b.explosiveness = 0.92
		var bm := b.process_material as ParticleProcessMaterial
		bm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		bm.emission_box_extents = Vector3(16, 80, 0)
		bm.direction = Vector3(side, -0.08, 0)
		bm.spread = 14.0
		bm.initial_velocity_min = 500.0
		bm.initial_velocity_max = 1250.0
		bm.damping_min = 900.0
		bm.damping_max = 1400.0
		bm.gravity = Vector3(0, -60, 0)
		if side < 0.0:
			_burst_l = b
		else:
			_burst_r = b
	# a cinza do campo empurrada pelo vento quente da erupção
	_drift = _dots(40, 1.6, ash, 1.0, 2.0)
	var am := _drift.process_material as ParticleProcessMaterial
	am.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	am.emission_box_extents = Vector3(240, 30, 0)
	am.direction = Vector3(0, 1, 0)
	am.spread = 30.0
	am.initial_velocity_min = 40.0
	am.initial_velocity_max = 110.0
	_drift.position = Vector2(0, -250)
	_drift.z_as_relative = false
	_drift.z_index = -1
	# a brasa cai na taça
	_drop = _dots(20, 0.45, spark, 1.0, 2.0)
	_drop.one_shot = true
	_drop.explosiveness = 1.0
	var dm := _drop.process_material as ParticleProcessMaterial
	dm.direction = Vector3(0, -1, 0)
	dm.spread = 55.0
	dm.initial_velocity_min = 30.0
	dm.initial_velocity_max = 90.0
	dm.gravity = Vector3(0, 140, 0)
	# brasas subindo da pira acesa
	_pira_embers = _dots(40, 1.6, spark, 1.0, 2.0)
	var pm := _pira_embers.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(52, 6, 0)
	pm.direction = Vector3(0.2, -1, 0)
	pm.spread = 20.0
	pm.initial_velocity_min = 40.0
	pm.initial_velocity_max = 110.0
	pm.gravity = Vector3(10, -30, 0)
	_pira_embers.position = PIRA_RIM
	# rastro de fogo do Moltres em voo
	_trail = _puffs(90, 0.55, "puff", fire)
	var tm := _trail.process_material as ParticleProcessMaterial
	tm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	tm.emission_sphere_radius = 16.0
	tm.spread = 180.0
	tm.initial_velocity_min = 4.0
	tm.initial_velocity_max = 22.0
	tm.gravity = Vector3(0, -30, 0)
	# a tocha reacende e segue acesa
	_relight = _dots(30, 0.5, spark, 1.0, 2.0)
	_relight.one_shot = true
	_relight.explosiveness = 0.9
	var rm := _relight.process_material as ParticleProcessMaterial
	rm.spread = 180.0
	rm.initial_velocity_min = 40.0
	rm.initial_velocity_max = 120.0
	rm.damping_min = 60.0
	rm.damping_max = 120.0
	_torch_sparks = _dots(8, 1.1, spark, 1.0, 1.0)
	var ts := _torch_sparks.process_material as ParticleProcessMaterial
	ts.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ts.emission_sphere_radius = 5.0
	ts.direction = Vector3(0.3, -1, 0)
	ts.spread = 25.0
	ts.initial_velocity_min = 20.0
	ts.initial_velocity_max = 50.0
	ts.gravity = Vector3(12, -20, 0)
	_torch_sparks.position = TORCH_TIP + Vector2(0, -12)
	# fumaça escura da erupção, atrás da pira (a barriga acesa pelo fogo logo ao sair)
	_smoke = _puffs(110, 3.8, "puff_big", FireVfx.px_ramp(PackedColorArray([C_DEEP, C_SOOT1, C_SOOT0, Color(C_SOOT0, 0.0)]), PackedFloat32Array([0.0, 0.1, 0.5, 0.96])))
	var sm0 := _smoke.process_material as ParticleProcessMaterial
	sm0.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sm0.emission_box_extents = Vector3(90, 40, 0)
	sm0.direction = Vector3(0.2, -1, 0)
	sm0.spread = 26.0
	sm0.initial_velocity_min = 70.0
	sm0.initial_velocity_max = 170.0
	sm0.gravity = Vector3(22, -24, 0)
	_fx.remove_child(_smoke)
	add_child(_smoke)
	move_child(_smoke, _pira_back.get_index())
	_abs_z(_smoke, 2)


func _emitter(amount: int, life: float, tex: Texture2D, ramp: GradientTexture1D, scale_min: float, scale_max: float) -> GPUParticles2D:
	var e := GPUParticles2D.new()
	e.amount = amount
	e.lifetime = life
	e.texture = tex
	e.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	e.local_coords = false
	e.emitting = false
	e.visibility_rect = Rect2(-1600, -1600, 3200, 3200)
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.gravity = Vector3.ZERO
	m.color_ramp = ramp
	m.scale_min = scale_min
	m.scale_max = scale_max
	e.process_material = m
	_fx.add_child(e)
	return e


## Pontos quadrados de `scale_min`..`scale_max` px de arte.
func _dots(amount: int, life: float, ramp: GradientTexture1D, scale_min: float, scale_max: float) -> GPUParticles2D:
	return _emitter(amount, life, FireVfx.px_dot(), ramp, scale_min, scale_max)


## Lufadas: a folha `sheet` (puff ou puff_big), 1 texel = 1 px de arte, tocada uma vez na vida.
func _puffs(amount: int, life: float, sheet: String, ramp: GradientTexture1D) -> GPUParticles2D:
	var e := _emitter(amount, life, _art(sheet), ramp, ART, ART)
	e.material = _puff_mat
	var m := e.process_material as ParticleProcessMaterial
	m.anim_speed_min = 1.0
	m.anim_speed_max = 1.0
	# vidas desiguais: as lufadas de um mesmo jorro não trocam de tom todas juntas
	m.lifetime_randomness = 0.45
	return e


# ---------------------------------------------------------------- montagem (uma vez, com seed)

func _build_leaves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for i in N_LEAVES:
		var a := deg_to_rad(rng.randf_range(-5.0, 45.0))
		var r := rng.randf_range(318.0, 350.0)
		var from := Vector2(cos(a), sin(a)) * r
		var out := Vector2(cos(a), sin(a))
		_leaf_from.append(from)
		_leaf_vel.append(out * rng.randf_range(150.0, 260.0) + Vector2(rng.randf_range(40.0, 90.0), rng.randf_range(-60.0, -10.0)))
		_leaf_spin.append(rng.randf_range(-7.0, 7.0))
		_leaf_delay.append(rng.randf_range(0.0, 0.45))
		_leaf_kind.append(rng.randi() % 3)


func _build_bombs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 7
	for i in N_BOMBS:
		var pulse := Cue.PULSES[i % Cue.PULSES.size()]
		_bomb_t0.append(pulse + rng.randf_range(0.0, 0.12))
		_bomb_dur.append(rng.randf_range(1.05, 1.6))
		_bomb_from.append(PIRA_RIM + Vector2(rng.randf_range(-40.0, 40.0), -30.0))
		# caem na arquibancada, no parapeito, na pista e no platô (metade norte, em volta da pira)
		var a := deg_to_rad(rng.randf_range(-172.0, -8.0))
		var r := rng.randf_range(310.0, 560.0)
		var h := 0.0
		for k in STEP_H.size():
			if r > 360.0 + 44.0 * float(k):
				h = STEP_H[k]
		if r > 492.0 and r < 506.0:
			h = WALL_H
		_bomb_to.append(Vector2(cos(a) * r, sin(a) * r - h))
		_bomb_h.append(rng.randf_range(170.0, 340.0))
		_bomb_size.append(rng.randf_range(0.8, 1.4))


func _bomb_pos(i: int, u: float) -> Vector2:
	return _bomb_from[i].lerp(_bomb_to[i], u) - Vector2(0, _bomb_h[i] * 4.0 * u * (1.0 - u))


## Bombas incandescentes em blocos de arte: miolo claro com borda laranja e o rastro do arco em blocos
## cada vez menores e mais frios.
func _draw_bombs() -> void:
	for i in N_BOMBS:
		var u := (t - _bomb_t0[i]) / _bomb_dur[i]
		if u <= 0.0 or u >= 1.0:
			continue
		for k in 6:
			var back := u - 0.03 * float(k + 1)
			if back <= 0.0:
				break
			var side := 2.0 if k < 2 else 1.0
			_px(_bomb_node, _bomb_pos(i, back) - Vector2(side, side), side, side, C_YEL if k == 0 else (C_ORG if k < 3 else (C_RED if k < 5 else C_DEEP)))
		var big := _bomb_size[i] > 1.1
		var c := _bomb_pos(i, u)
		var half := 2.0 if big else 1.0
		_px(_bomb_node, c - Vector2(half + 1.0, half + 1.0) * ART, half * 2.0 + 2.0, half * 2.0 + 2.0, C_ORG)
		_px(_bomb_node, c - Vector2(half, half) * ART, half * 2.0, half * 2.0, C_YEL)
		_px(_bomb_node, c - Vector2(half, half) * ART, half, half, C_PALE)


## Elipse de pixel art (texels de arte, meio-eixos `w` × `h`) no tom do queimado: o miolo (até `core`
## do raio) cheio e o resto em pontilhado de cobertura `cover` (0,5 = xadrez). Sombra e marcas no chão.
func _dither_ellipse(w: int, h: int, cover: float, core: float) -> Texture2D:
	var img := Image.create(w * 2, h * 2, false, Image.FORMAT_RGBA8)
	for y in h * 2:
		for x in w * 2:
			var e := Vector2((float(x) + 0.5 - float(w)) / float(w), (float(y) + 0.5 - float(h)) / float(h)).length()
			if e > 1.0:
				continue
			var on := (x + y) % 2 == 0 if cover >= 0.5 else (x % 2 == 0 and (y + x / 2) % 2 == 0)
			if e <= core or on:
				img.set_pixel(x, y, C_BURNT)
	return ImageTexture.create_from_image(img)
