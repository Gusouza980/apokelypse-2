extends Node2D

## O ator da entrada do Mew (docs/plans/2026-12-04-mew-jogo-da-imitacao.md): a cópia do parceiro e,
## depois da cambalhota, o próprio Mew. Uma peça única (não é massa). Vive no y-sort do jardim; a
## posição do nó é só o ponto de ordenação, e o desenho usa `feet` (local ao jardim).
## O diretor (mew_intro.gd) preenche os campos a cada quadro; aqui só se desenha:
## - Back: a bolha (parte de trás);
## - Copy: o quadro da folha do parceiro, com o material e a cor do sprite dele (shiny incluído);
## - Mew: o quadro da folha do Mew;
## - Flash: a silhueta clara do mesmo quadro (shader mew_flash) para a transformação;
## - Front: brilho e reflexo da bolha; Glow: aura rosa aditiva.

const ART := PmdSprite.ART
const GLOW_TEX := preload("res://assets/vfx/glow.png")
const FLASH_SHADER := preload("res://shaders/mew_flash.gdshader")

const NONE := 0
const COPY := 1
const MEW := 2

const BUBBLE_TINT := Color(1.0, 0.62, 0.88)

var mode := NONE
var feet := Vector2.ZERO
var lift := 0.0
var spin := 0.0
var lean := 0.0
var squash := Vector2.ONE
var shrink := 1.0
var facing := 0
var anim := "Idle"
var anim_t := 0.0
var frame_lock := -1 ## quadro fixo (pose); -1 segue a animação
var flash := 0.0
var glow := 0.0
var bubble := 0.0
var bubble_at := Vector2.ZERO
var bubble_squash := Vector2.ONE
var clock := 0.0

var _copy_book: Dictionary = {}
var _copy_dex := 4
var _mew_book: Dictionary = {}
var _tex: Dictionary = {}
var _back: Node2D
var _copy: Node2D
var _mew: Node2D
var _flash: Node2D
var _flash_mat: ShaderMaterial
var _front: Node2D
var _glow: Node2D


func _ready() -> void:
	_back = _part("Back", _draw_back)
	_copy = _part("Copy", _draw_copy)
	_mew = _part("Mew", _draw_mew)
	_flash = _part("Flash", _draw_flash)
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = FLASH_SHADER
	_flash.material = _flash_mat
	_front = _part("Front", _draw_front)
	_glow = _part("Glow", _draw_glow)
	_glow.material = FireVfx.add_blend()
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## A cópia usa a folha, o material e a cor exatos do sprite do parceiro.
func setup(partner_sprite: Sprite2D, partner_dex: int, partner_book: Dictionary, mew_book: Dictionary) -> void:
	_copy_dex = partner_dex
	_copy_book = partner_book
	_mew_book = mew_book
	if partner_sprite:
		_copy.material = partner_sprite.material
		_copy.modulate = partner_sprite.modulate
		_copy.self_modulate = partner_sprite.self_modulate
		_copy.texture_filter = partner_sprite.texture_filter


## Textura da folha da cópia para uma animação (para os checks compararem com o parceiro).
func copy_texture(anim_name: String) -> Texture2D:
	return _sheet(_copy_dex, anim_name)


## Centro do corpo em coordenadas de mundo (faíscas da revelação).
func body_center() -> Vector2:
	return global_position - position + feet - Vector2(0, lift + _pivot())


func refresh() -> void:
	for part in [_back, _copy, _mew, _flash, _front, _glow]:
		(part as CanvasItem).queue_redraw()
	_flash_mat.set_shader_parameter("amount", flash)


func _part(part_name: String, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = part_name
	node.draw.connect(painter)
	add_child(node)
	return node


func _book() -> Dictionary:
	return _mew_book if mode == MEW else _copy_book


func _dex() -> int:
	return 151 if mode == MEW else _copy_dex


func _sheet(dex: int, anim_name: String) -> Texture2D:
	var key := "%d/%s" % [dex, anim_name]
	if not _tex.has(key):
		_tex[key] = load("res://assets/pokemon/%d/%s.png" % [dex, anim_name]) as Texture2D
	return _tex[key]


func _meta() -> Dictionary:
	var book := _book()
	var name_ := anim if book.has(anim) else "Idle"
	return book.get(name_, {})


func _pivot() -> float:
	var meta := _meta()
	return float(meta.get("ay", 24.0)) * ART * 0.42 * shrink


func _frame(meta: Dictionary) -> int:
	if frame_lock >= 0:
		return mini(frame_lock, int(meta.get("n", 1)) - 1)
	var durs: Array = meta.get("d", [])
	if durs.is_empty():
		return 0
	var total := 0.0
	for d in durs:
		total += float(d)
	var at := fmod(anim_t * 60.0, maxf(total, 1.0))
	for i in durs.size():
		at -= float(durs[i])
		if at < 0.0:
			return i
	return 0


func _body_xform() -> Transform2D:
	var base := feet - position - Vector2(0, lift)
	var p := _pivot()
	var t := Transform2D(0.0, base)
	t = t * Transform2D(0.0, Vector2(0, -p))
	t = t * Transform2D(spin, Vector2.ZERO)
	t = t * Transform2D(0.0, Vector2(0, p))
	t = t * Transform2D(lean, Vector2.ZERO)
	t = t * Transform2D(0.0, Vector2(ART, ART) * squash * shrink, 0.0, Vector2.ZERO)
	return t


func _draw_body(on: CanvasItem, tint: Color) -> void:
	var meta := _meta()
	if meta.is_empty():
		return
	var name_ := anim if _book().has(anim) else "Idle"
	var tex := _sheet(_dex(), name_)
	if tex == null:
		return
	var w := float(meta.get("w", 32))
	var h := float(meta.get("h", 32))
	var row := mini(facing, int(meta.get("r", 8)) - 1)
	var col := _frame(meta)
	on.draw_set_transform_matrix(_body_xform())
	on.draw_texture_rect_region(tex, Rect2(-float(meta.get("ax", w * 0.5)), -float(meta.get("ay", h * 0.6)), w, h), Rect2(float(col) * w, float(row) * h, w, h), tint)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_copy() -> void:
	if mode == COPY:
		_draw_body(_copy, Color.WHITE)


func _draw_mew() -> void:
	if mode == MEW:
		_draw_body(_mew, Color.WHITE)


func _draw_flash() -> void:
	if mode != NONE and flash > 0.01:
		_draw_body(_flash, Color.WHITE)


# ---------------------------------------------------------------- bolha

func _draw_back() -> void:
	if bubble > 0.01:
		var c := bubble_at - position
		var r := 26.0 * bubble
		_back.draw_set_transform(c, 0.0, bubble_squash)
		_back.draw_circle(Vector2.ZERO, r, Color(BUBBLE_TINT.r, BUBBLE_TINT.g, BUBBLE_TINT.b, 0.16))
		_back.draw_circle(Vector2(0, r * 0.25), r * 0.75, Color(1.0, 0.75, 0.92, 0.1))
		_back.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_front() -> void:
	if bubble <= 0.01:
		return
	var c := bubble_at - position
	var r := 26.0 * bubble
	_front.draw_set_transform(c, 0.0, bubble_squash)
	_front.draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(1.0, 0.8, 0.95, 0.55), 1.6, true)
	_front.draw_arc(Vector2.ZERO, r - 1.5, PI * 0.15, PI * 0.85, 16, Color(0.75, 0.85, 1.0, 0.4), 1.5, true)
	_front.draw_arc(Vector2.ZERO, r - 2.0, PI * 1.1, PI * 1.45, 12, Color(1, 1, 1, 0.85), 2.2, true)
	_front.draw_circle(Vector2(-r * 0.42, -r * 0.42), r * 0.1, Color(1, 1, 1, 0.9))
	_front.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_glow() -> void:
	if glow <= 0.01 or mode == NONE:
		return
	var c := feet - position - Vector2(0, lift + _pivot())
	var s := 120.0 * (0.8 + 0.2 * sin(clock * 3.0))
	_glow.draw_texture_rect(GLOW_TEX, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1.0, 0.45, 0.8, 0.28 * glow))
	var s2 := s * 0.45
	_glow.draw_texture_rect(GLOW_TEX, Rect2(c - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), false, Color(1.0, 0.85, 0.95, 0.14 * glow))
