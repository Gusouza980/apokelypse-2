class_name EliteFx
extends Node2D

## Visual permanente do elite (plano 2026-12-08-elites, E3). Filho "Fx" do nó elite (WildEnemy), criado em Elite.spawn. Só
## desenho: lê os campos públicos de EliteAffix (poças, Salto, Escudo, Espelho, Furioso) e nunca muda estado de jogo.
## - Aura no chão na cor do 1º afixo (sob os sprites, z absoluto Z_GROUND), que respira; clareia no degrau do Furioso e
##   acende faíscas com o Escudo de Raios.
## - Poças do Trampeiro (aviso branco nos primeiros `trap_warn` s, depois gosma na cor do afixo, esmaece no fim da vida) e o
##   sigilo do ponto do Salto enquanto `blink_left` > 0: quads no mundo (top_level), sob os sprites. A zona de dano do
##   Salto é do HazardSystem.
## - Barra de vida grande sobre a cabeça, com os ícones dos afixos, a barra amarela do Escudo e a plaquinha do tipo que o
##   Espelho resiste. A placa com o nome fica na HUD (hud_elites.gd).
## - Degrau do Furioso: clarão no corpo, anel de luz e brasas.
## Elite é peça única (≤ 2 vivos): nó, com um punhado de quads pré-criados (nada é criado depois do nascimento).

const SHADER := preload("res://shaders/elite_fx.gdshader")
const Parts := preload("res://scripts/fx_particles.gd")
const MARK_GROUP := &"elite_mark" ## elites e presságios: a HUD aponta para eles da borda da tela
const Z_GROUND := -1 ## absoluto: acima do chão do mapa, abaixo de todo sprite (como as zonas de perigo)
const Z_LIGHT := 6 ## absoluto: luz sobre os sprites
const BAR_W := 60.0
const BAR_Y := -52.0
const BAR_H := 10.0
const SHIELD_H := 6.0
const ICON := 12.0
const HP_FILL := Color("ff5a4a")
const SHIELD_FILL := Color("ffe14d")
const RAGE_SECS := 0.45

var body: Node2D
var affix: EliteAffix
var tint := Color.WHITE
var icon: Texture2D ## ícone do 1º afixo (seta de borda)
## Brilho do corpo pedido pela entrada (0..1); a entrada escreve, este nó aplica (um só dono do self_modulate).
var scream_glow := 0.0
## Degraus do Furioso que já piscaram (checks).
var rage_seen := 0
var rage_flash := 0.0
var _t := 0.0
var _aura: Quad
var _ground: Node2D
var _pools: Array[Quad] = []
var _blink: Quad
var _burst: Quad
var _bar: Node2D
var _sprite: Node2D
var _icons: Array[Texture2D] = []
var _mirror_icon: Texture2D
var _mirror_seen := -2
var _hp_seen := -1.0
var _sprite_y := 0.0
var _shield_seen := -1.0
var _frac := 1.0
var _trail := 1.0
var _hold := 0.0
var _trap_warn := 0.6
var _trap_life := 9.0
var _blink_warn := 0.8
var _rng := RandomNumberGenerator.new() ## só visual


## Quad com o shader do elite: um retângulo de meio-lado `extent` centrado no nó.
class Quad:
	extends Node2D

	var extent := Vector2(32, 32)
	var mat: ShaderMaterial

	func _draw() -> void:
		draw_rect(Rect2(-extent, extent * 2.0), Color.WHITE)


static func quad(mode: int, extent: Vector2, z: int, col: Color) -> Quad:
	var q := Quad.new()
	q.extent = extent
	q.z_as_relative = false
	q.z_index = z
	q.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	q.mat = ShaderMaterial.new()
	q.mat.shader = SHADER
	q.mat.set_shader_parameter("mode", mode)
	q.mat.set_shader_parameter("extent", extent)
	q.mat.set_shader_parameter("tint", Vector3(col.r, col.g, col.b))
	q.material = q.mat
	return q


## Fator do tremor e do clarão da entrada: 1 com "Tremor forte" ligado (padrão), menor desligado (acessibilidade).
static func shake_k(tree: SceneTree) -> float:
	var s := tree.root.get_node_or_null("GameSettings") if tree != null else null
	return 1.0 if s == null or bool(s.call("get_value", "strong_shake")) else Elite.en("reduced_shake_k")


static func flash_k(tree: SceneTree) -> float:
	var s := tree.root.get_node_or_null("GameSettings") if tree != null else null
	return 1.0 if s == null or bool(s.call("get_value", "strong_shake")) else Elite.en("reduced_flash_k")


func _ready() -> void:
	body = get_parent() as Node2D
	affix = body.get_node_or_null("Affix") as EliteAffix
	add_to_group(MARK_GROUP)
	var ids: Array[String] = body.get("affixes")
	tint = Elite.color_of(ids[0]) if not ids.is_empty() else Color.WHITE
	_rng.seed = hash(body.get_instance_id())
	_trap_warn = Elite.p("trap_warn")
	_trap_life = Elite.p("trap_life")
	_blink_warn = Elite.p("blink_warn")
	var r := Elite.en("aura_r")
	_aura = quad(0, Vector2(r * 1.25, r * 0.7), Z_GROUND, tint)
	_aura.name = "Aura"
	_aura.mat.set_shader_parameter("radius", r)
	_aura.mat.set_shader_parameter("shield", 1.0 if ids.has("rayshield") else 0.0)
	add_child(_aura)
	_ground = Node2D.new()
	_ground.name = "Ground"
	_ground.top_level = true
	add_child(_ground)
	if ids.has("trapper"):
		var pr := Elite.p("trap_r")
		var pc := Elite.color_of("trapper")
		for i in int(Elite.p("trap_max")):
			var pq := quad(2, Vector2(pr + 8.0, pr + 8.0), Z_GROUND, pc)
			pq.name = "Pool%d" % i
			pq.mat.set_shader_parameter("radius", pr)
			pq.mat.set_shader_parameter("warn", _trap_warn)
			pq.mat.set_shader_parameter("life", _trap_life)
			pq.visible = false
			_ground.add_child(pq)
			_pools.append(pq)
	if ids.has("blink"):
		_blink = quad(3, Vector2(52, 34), Z_GROUND, Elite.color_of("blink"))
		_blink.name = "BlinkMark"
		_blink.visible = false
		_ground.add_child(_blink)
	if ids.has("furious"):
		_burst = quad(4, Vector2(84, 84), Z_LIGHT, Elite.color_of("furious"))
		_burst.name = "RageBurst"
		_burst.position = Vector2(0, -14)
		_burst.mat.set_shader_parameter("radius", 76.0)
		_burst.mat.set_shader_parameter("travel", RAGE_SECS)
		_burst.visible = false
		add_child(_burst)
	for id in ids:
		_icons.append(UiIcons.stat_icon("affix_" + id))
	icon = _icons[0] if not _icons.is_empty() else UiIcons.stat_icon("affix_furious")
	_bar = Node2D.new()
	_bar.name = "Bar"
	_bar.z_index = 3
	_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_sprite = body.get_node_or_null("Sprite") as Node2D


func _process(delta: float) -> void:
	_t += delta
	_aura.mat.set_shader_parameter("t", _t)
	if affix != null:
		_tick_affixes(delta)
	if rage_flash > 0.0:
		rage_flash = maxf(0.0, rage_flash - delta / RAGE_SECS)
	_aura.mat.set_shader_parameter("pulse", rage_flash)
	var glow := maxf(scream_glow, rage_flash)
	if _sprite != null:
		var c := Color(1.0 + tint.r * glow * 1.3, 1.0 + tint.g * glow * 1.3, 1.0 + tint.b * glow * 1.3)
		if _sprite.self_modulate != c:
			_sprite.self_modulate = c
	_tick_bar(delta)


func _tick_affixes(delta: float) -> void:
	var n := affix.pool_pos.size()
	for i in _pools.size():
		var q := _pools[i]
		if i < n:
			q.visible = true
			q.global_position = affix.pool_pos[i]
			q.mat.set_shader_parameter("age", affix.pool_age[i])
			q.mat.set_shader_parameter("t", _t)
		elif q.visible:
			q.visible = false
	if _blink != null:
		var on := affix.blink_left > 0.0
		_blink.visible = on
		if on:
			_blink.global_position = affix.blink_at
			_blink.mat.set_shader_parameter("p", 1.0 - affix.blink_left / _blink_warn)
			_blink.mat.set_shader_parameter("t", _t)
	if affix.rage > rage_seen:
		rage_seen = affix.rage
		rage_flash = 1.0
		if _burst != null:
			_burst.visible = true
		Parts.burst(get_tree(), Parts.EMBER, body.global_position + Vector2(0, -18), 10, 150.0, -PI * 0.5, 1.6, Elite.color_of("furious"), 2.0, 0.6)
	if _burst != null and _burst.visible:
		var age := (1.0 - rage_flash) * RAGE_SECS
		_burst.mat.set_shader_parameter("ages", Vector3(age, -1.0, -1.0))
		_burst.mat.set_shader_parameter("t", _t)
		if rage_flash <= 0.0:
			_burst.visible = false


## Barra: só redesenha quando a vida, o escudo ou o tipo do Espelho mudam, ou enquanto o dano recente escoa.
func _tick_bar(delta: float) -> void:
	var hp := float(body.get("hp"))
	var dirty := false
	if hp != _hp_seen:
		var frac := clampf(hp / maxf(1.0, float(body.get("max_hp"))), 0.0, 1.0)
		if _hp_seen >= 0.0 and frac < _frac:
			_trail = maxf(_trail, _frac)
			_hold = 0.3
		_frac = frac
		_hp_seen = hp
		dirty = true
	if _trail > _frac:
		if _hold > 0.0:
			_hold -= delta
		else:
			_trail = maxf(_frac, _trail - 0.7 * delta)
		dirty = true
	if affix != null:
		if affix.shield != _shield_seen:
			_shield_seen = affix.shield
			dirty = true
		if affix.mirror_type != _mirror_seen:
			_mirror_seen = affix.mirror_type
			_mirror_icon = UiIcons.type_tag(str(Journal.types[_mirror_seen])) if _mirror_seen >= 0 else null
			dirty = true
	if _sprite != null and _sprite.position.y != _sprite_y:
		_sprite_y = _sprite.position.y
		dirty = true
	if dirty:
		_bar.queue_redraw()


func _draw_bar() -> void:
	var x0 := -BAR_W * 0.5
	# Acima da cabeça: o topo do quadro da folha (o PmdSprite põe o canto em -âncora × escala), com teto e piso.
	var y := BAR_Y
	if _sprite != null:
		y = clampf(roundf((_sprite.position.y + 14.0) / HudKit.PX) * HudKit.PX, -96.0, BAR_Y)
	var bar_y := y
	var r := Rect2(x0, bar_y, BAR_W, BAR_H)
	HudKit.bar(_bar, r, _frac, _trail, HP_FILL)
	if affix != null and affix.shield_max > 0.0:
		var sr := Rect2(x0 + HudKit.PX * 2.0, y - SHIELD_H + HudKit.PX, BAR_W - HudKit.PX * 4.0, SHIELD_H)
		HudKit.bar(_bar, sr, affix.shield / affix.shield_max, affix.shield / affix.shield_max, SHIELD_FILL)
		y -= SHIELD_H - HudKit.PX
	var n := _icons.size()
	var ix := -(float(n) * (ICON + HudKit.PX) - HudKit.PX) * 0.5
	for i in n:
		_bar.draw_texture_rect(_icons[i], Rect2(ix + float(i) * (ICON + HudKit.PX), y - ICON - HudKit.PX, ICON, ICON), false)
	if _mirror_icon != null:
		_bar.draw_texture_rect(_mirror_icon, Rect2(r.end.x + HudKit.PX, bar_y - 1.0, ICON, ICON), false)
