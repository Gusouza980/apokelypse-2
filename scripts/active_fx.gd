extends Node2D

## Efeito de uso dos itens ativos (plano 2026-12-08-itens, A4). VFX único: um nó curto por uso (poucos por run, CLAUDE.md
## 1.1) que se apaga sozinho. A luz é a do special_glow.gdshader (SpecialArt.glow_mat, luz somada em pixel art com
## pontilhado), o miúdo vem do FxParticles em lote, e o nome do item sobe como texto flutuante (DamageNumbers):
## - todo item: anel que se abre no chão e um clarão curto no jogador, na cor da raridade (data/actives.json);
## - Bomba de Clarão: além disso, a onda de WAVE_R px que corre pela tela (o flash branco de tela cheia é da HUD,
##   hud_actives.gd, sem BackBufferCopy);
## - objetos equipáveis (B5, play_held): o mesmo anel e clarão, brasas na cor da raridade e faíscas douradas no lendário;
## - extras por item: motes verdes que voltam ao jogador (Superpoção), faíscas amarelas (X Velocidade), brasas douradas
##   subindo (Isca), brilho azul (Escudo; o aro que fica é o shield_bubble.gd), estrelas roxas (Doce Raro).

const FxParticles := preload("res://scripts/fx_particles.gd")
const WAVE_R := 520.0 ## raio da onda da Bomba de Clarão (px de mundo)
const WAVE_LIFE := 0.55
const RING_R := 46.0 ## anel do uso
const FLASH_R := 30.0
const FLAT := 0.55 ## achatado do chão (o mesmo do special_burst.gd)
const LIFE := 0.6
const GROUND_Y := 11.0 ## dos pés (power_ring.gd)
const AIR_Z := 3
const GROUND_Z := -2
const NAME_AT := Vector2(-34.0, -60.0) ## canto do nome flutuante em relação ao jogador
const NAME_FONT := 14
const HEAL := Color("5fe08a")
const WAVE_TINT := Color("fff4d0") ## a onda do clarão é branca, não da raridade

var _t := 0.0
var _life := LIFE
var _color := Color.WHITE
var _layers: Array[Node2D] = []
var _rects: Array[Rect2] = []
var _spans := PackedFloat32Array() ## vida de cada camada (s)
var _tints := PackedColorArray()


## Efeito do item `item` no jogador `player` (chamado pela HUD ao ouvir ActiveBag.used).
static func play(tree: SceneTree, item: int, player: Node2D) -> void:
	var host := tree.get_first_node_in_group("world")
	if host == null or player == null or item < 0 or item >= ActiveItems.ids.size():
		return
	var col := ActiveItems.color_of(item)
	var id := ActiveItems.ids[item]
	var fx := Node2D.new()
	fx.set_script(load("res://scripts/active_fx.gd"))
	fx.name = "ActiveFx"
	host.add_child(fx)
	fx.global_position = player.global_position
	fx.call("setup", id, col)
	DamageNumbers.emit(tree, player.global_position + NAME_AT, ActiveItems.names[item], NAME_FONT, col.lightened(0.35), true)


## Efeito de equipar o objeto `item` (HeldItems; plano 2026-12-08-itens, B5), chamado pela HUD dos objetos: o mesmo anel e
## clarão na cor da raridade, brasas subindo e o nome; o lendário ganha faíscas douradas.
static func play_held(tree: SceneTree, item: int, player: Node2D) -> void:
	var host := tree.get_first_node_in_group("world")
	if host == null or player == null or item < 0 or item >= HeldItems.ids.size():
		return
	var col := HeldItems.color_of(item)
	var fx := Node2D.new()
	fx.set_script(load("res://scripts/active_fx.gd"))
	fx.name = "HeldFx"
	host.add_child(fx)
	fx.global_position = player.global_position
	fx.call("setup", "held_legend" if HeldItems.rarities[item] == 3 else "held", col)
	DamageNumbers.emit(tree, player.global_position + NAME_AT + Vector2(0.0, -18.0), HeldItems.names[item], NAME_FONT, col.lightened(0.35), true)


func setup(id: String, col: Color) -> void:
	_color = col
	add_to_group("active_fx")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tint := col.lightened(0.15)
	_layer(GROUND_Z, Rect2(-RING_R, GROUND_Y - RING_R * FLAT, RING_R * 2.0, RING_R * 2.0 * FLAT), SpecialArt.glow_mat(4), LIFE, tint)
	_layer(AIR_Z, Rect2(-FLASH_R, -FLASH_R - 6.0, FLASH_R * 2.0, FLASH_R * 2.0), SpecialArt.glow_mat(2), LIFE * 0.7, tint)
	if id == "flash":
		_layer(AIR_Z + 1, Rect2(-WAVE_R, -WAVE_R, WAVE_R * 2.0, WAVE_R * 2.0), SpecialArt.glow_mat(4), WAVE_LIFE, WAVE_TINT)
	_life = 0.0
	for s in _spans:
		_life = maxf(_life, s)
	_particles(id)


func _layer(z: int, rect: Rect2, mat: Material, span: float, tint: Color) -> void:
	var n := Node2D.new()
	n.z_index = z
	n.material = mat
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(n)
	n.draw.connect(_draw_layer.bind(_layers.size()))
	_layers.append(n)
	_rects.append(rect)
	_spans.append(span)
	_tints.append(tint)


func _particles(id: String) -> void:
	var tree := get_tree()
	var at := global_position
	var lite := _color.lightened(0.35)
	FxParticles.burst(tree, FxParticles.SPARK, at - Vector2(0, 6), 12, 200.0, -PI * 0.5, TAU, lite, 2.0, 0.45, at.y + GROUND_Y)
	match id:
		"potion":
			FxParticles.burst(tree, FxParticles.MOTE, at - Vector2(0, 4), 14, 170.0, -PI * 0.5, TAU, HEAL, 2.0, 0.9)
		"xspeed":
			FxParticles.burst(tree, FxParticles.SPARK, at - Vector2(0, 8), 18, 320.0, -PI * 0.5, TAU, Color("ffe14a"), 2.0, 0.4, at.y + GROUND_Y)
		"lure":
			FxParticles.burst(tree, FxParticles.EMBER, at - Vector2(0, 6), 16, 80.0, -PI * 0.5, PI * 1.2, Color("ffd23f"), 2.0, 1.2)
		"shield":
			FxParticles.burst(tree, FxParticles.EMBER, at - Vector2(0, 10), 12, 90.0, -PI * 0.5, TAU, Color("8fe0ff"), 2.0, 0.8)
		"rarecandy":
			FxParticles.burst(tree, FxParticles.EMBER, at - Vector2(0, 10), 16, 100.0, -PI * 0.5, PI * 1.4, Color("c47bff"), 2.0, 1.1)
			FxParticles.burst(tree, FxParticles.SPARK, at - Vector2(0, 16), 10, 160.0, -PI * 0.5, PI, Color("6fb8ff"), 2.0, 0.5, at.y + GROUND_Y)
		"vacuum":
			FxParticles.burst(tree, FxParticles.DUST, at, 10, 120.0, -PI * 0.5, TAU, Color(lite, 0.6), 4.0, 0.7)
		"flash":
			FxParticles.burst(tree, FxParticles.SPARK, at - Vector2(0, 10), 30, 420.0, -PI * 0.5, TAU, Color.WHITE, 2.0, 0.5, at.y + GROUND_Y)
		"held", "held_legend":
			FxParticles.burst(tree, FxParticles.EMBER, at - Vector2(0, 8), 14, 90.0, -PI * 0.5, PI * 1.2, lite, 2.0, 1.0)
			if id == "held_legend":
				FxParticles.burst(tree, FxParticles.SPARK, at - Vector2(0, 14), 22, 300.0, -PI * 0.5, TAU, Color("ffd23f"), 2.0, 0.6, at.y + GROUND_Y)


func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		queue_free()
		return
	for n in _layers:
		n.queue_redraw()


func _draw_layer(i: int) -> void:
	var u := _t / _spans[i]
	if u >= 1.0:
		return
	_layers[i].draw_texture_rect(SpecialArt.white(), _rects[i], false, Color(_tints[i], clampf(u, 0.0, 0.999)))
