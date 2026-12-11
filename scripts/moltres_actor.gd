extends Node2D

## O Moltres da entrada (docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md). Uma peça única (não
## é massa). Só o sprite real (assets/pokemon/146: Idle, Walk, Charge, Shoot), sempre em escala 1 e na
## grade de arte (pixel art: sem esticar, achatar nem girar o quadro), com o shader
## moltres_body.gdshader: o quadro é a máscara da silhueta que aparece dentro da erupção (dissolve de
## dentro para fora, borda em brasa, penacho e olhos primeiro) e ganha as cores do sprite texel a
## texel. Nenhuma parte do corpo é desenhada: a cauda, as asas e o penacho são os do quadro.
## O diretor (moltres_intro.gd) preenche os campos a cada quadro; aqui só se desenha:
## - Aura: luz de fogo em degraus em volta do corpo (moltres_light.gdshader);
## - Body: o quadro da folha (linha = direção, coluna = quadro).
## A posição do nó fica em zero; `feet` (local à arena, coordenadas de tela) é onde ficam os pés.

const ART := PmdSprite.ART
const DEX := 146
const BODY_SHADER := preload("res://shaders/moltres_body.gdshader")
const LIGHT_SHADER := preload("res://shaders/moltres_light.gdshader")
const AURA_HALF := Vector2(84.0, 68.0)
const AURA_FIRE := Color(1.0, 0.5, 0.15)

var visible_body := false
var feet := Vector2.ZERO
var lift := 0.0
var row := 0
var anim := "Idle"
var anim_t := 0.0
var frame_lock := -1 ## quadro fixo (pose); -1 segue a animação
var reveal := 1.0 ## 0 escondido … 1 inteiro (dissolve por ruído)
var sil := 0.0 ## 1 silhueta incandescente … 0 cores do sprite
var crest := 0.0 ## o alto do corpo (penacho, olhos) acende antes
var cracks := 0.0 ## rachaduras de brasa que se espalham do peito
var burn := 0.0
var heat := 0.0
var white := false ## quadro branco (esconde a troca de pose na batida de asas)
var aura := 0.0
var clock := 0.0

var _book: Dictionary = {}
var _tex: Dictionary = {}
var _body: Node2D
var _mat: ShaderMaterial
var _aura: Node2D
var _quad_pts := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
var _quad_col := PackedColorArray([Color.WHITE])


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if parsed is Dictionary:
		var row_: Variant = (parsed as Dictionary).get(str(DEX), {})
		if row_ is Dictionary:
			_book = row_
	_aura = Node2D.new()
	_aura.name = "Aura"
	_aura.material = FireVfx.shader_material(LIGHT_SHADER)
	_aura.draw.connect(_draw_aura)
	add_child(_aura)
	_body = Node2D.new()
	_body.name = "Body"
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = BODY_SHADER
	_body.material = _mat
	_body.draw.connect(_draw_body)
	add_child(_body)


func refresh() -> void:
	_mat.set_shader_parameter("reveal", reveal)
	_mat.set_shader_parameter("sil", sil)
	_mat.set_shader_parameter("crest", crest)
	_mat.set_shader_parameter("cracks", cracks)
	_mat.set_shader_parameter("burn", burn)
	_mat.set_shader_parameter("heat", heat)
	_mat.set_shader_parameter("white", 1.0 if white else 0.0)
	_body.queue_redraw()
	_aura.queue_redraw()


## Centro do corpo (local à arena): rastro, luz.
func body_center() -> Vector2:
	var meta := _meta()
	return feet - Vector2(0, lift + float(meta.get("ay", 51.5)) * ART * 0.35)


func _meta() -> Dictionary:
	var name_ := anim if _book.has(anim) else "Idle"
	return _book.get(name_, {})


func _sheet(anim_name: String) -> Texture2D:
	if not _tex.has(anim_name):
		_tex[anim_name] = load("res://assets/pokemon/%d/%s.png" % [DEX, anim_name]) as Texture2D
	return _tex[anim_name]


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


func _draw_body() -> void:
	if not visible_body:
		return
	var meta := _meta()
	if meta.is_empty():
		return
	var name_ := anim if _book.has(anim) else "Idle"
	var tex := _sheet(name_)
	if tex == null:
		return
	var w := float(meta.get("w", 80))
	var h := float(meta.get("h", 96))
	var ax := floorf(float(meta.get("ax", w * 0.5)))
	var ay := floorf(float(meta.get("ay", h * 0.55)))
	var r := mini(row, int(meta.get("r", 8)) - 1)
	var col := _frame(meta)
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	_mat.set_shader_parameter("frame_rect", Vector4(float(col) * w / tw, float(r) * h / th, w / tw, h / th))
	# na grade de arte: 1 texel do sprite = 1 px de arte, sempre
	var at := feet - Vector2(0, lift)
	var origin := Vector2(floorf(at.x / ART) * ART, floorf(at.y / ART) * ART)
	_body.draw_set_transform(origin, 0.0, Vector2(ART, ART))
	_body.draw_texture_rect_region(tex, Rect2(-ax, -ay, w, h), Rect2(float(col) * w, float(r) * h, w, h))
	_body.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_aura() -> void:
	if not visible_body or aura <= 0.01:
		return
	var c := body_center()
	var flick := 1.0 if int(floorf(clock * 12.0)) % 3 != 0 else 0.9
	_light(c, AURA_HALF * flick, AURA_FIRE, 0.34 * aura)


## Luz redonda somada, em degraus (o mesmo quad de MoltresStadium._light).
func _light(c: Vector2, half: Vector2, col: Color, strength: float) -> void:
	_quad_pts[0] = c - half
	_quad_pts[1] = c + Vector2(half.x, -half.y)
	_quad_pts[2] = c + half
	_quad_pts[3] = c + Vector2(-half.x, half.y)
	_quad_col[0] = Color(col.r, col.g, col.b, minf(strength, 1.0))
	_aura.draw_primitive(_quad_pts, _quad_col, _quad_uvs)
