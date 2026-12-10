extends Node2D

## O Zapdos da entrada (roteiro "Zapdos — A Carga do Raio", plano docs/plans/2026-12-11-correcoes-2.md,
## item 4). Uma peça única (não é massa). Só o sprite real (assets/pokemon/145: Idle, Walk, Charge,
## Shoot), sempre na escala do jogo (1 px de arte = 2 px de mundo, sem esticar), com o shader
## zapdos_body.gdshader: contorno de raio → penas amarelas → cores do sprite, e o quadro branco do clarão.
## Nenhuma parte do corpo é desenhada à mão.
## O diretor (zapdos_intro.gd) preenche os campos a cada quadro; aqui só se desenha:
## - Ghosts: rastros (afterimages) do mergulho, quadros do próprio sprite chapados em amarelo e em xadrez;
## - Body: o quadro da folha (linha = direção, coluna = quadro).
## A posição do nó fica em zero; `feet` (local à arena, coordenadas de tela) é onde ficam os pés e `lift`
## a altura do voo. Tudo cai na grade de arte (2 px), para o sprite não borrar entre texels.

const ART := PmdSprite.ART
const DEX := 145
const BODY_SHADER := preload("res://shaders/zapdos_body.gdshader")
const MAX_GHOSTS := 4

var visible_body := false
var feet := Vector2.ZERO
var lift := 0.0
var row := 0
var anim := "Idle"
var anim_t := 0.0
var frame_lock := -1 ## quadro fixo (pose); -1 segue a animação
var mode := 0 ## 0 cores, 1 contorno de raio, 2 contorno + penas amarelas (zapdos_body.gdshader)
var fill := 0.0
var holes := 0.0
var seed_step := 0.0
var white := false
## Rastros: posição dos pés (com a altura já descontada), animação, quadro e linha. `ghost_n` em uso.
var ghost_at := PackedVector2Array()
var ghost_anim := PackedStringArray()
var ghost_frame := PackedInt32Array()
var ghost_row := PackedInt32Array()
var ghost_n := 0

var _book: Dictionary = {}
var _tex: Dictionary = {}
var _body: Node2D
var _mat: ShaderMaterial
var _ghosts: Node2D
var _ghost_mat: ShaderMaterial


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if parsed is Dictionary:
		var row_: Variant = (parsed as Dictionary).get(str(DEX), {})
		if row_ is Dictionary:
			_book = row_
	ghost_at.resize(MAX_GHOSTS)
	ghost_anim.resize(MAX_GHOSTS)
	ghost_frame.resize(MAX_GHOSTS)
	ghost_row.resize(MAX_GHOSTS)
	_ghosts = Node2D.new()
	_ghosts.name = "Ghosts"
	_ghosts.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ghost_mat = ShaderMaterial.new()
	_ghost_mat.shader = BODY_SHADER
	_ghost_mat.set_shader_parameter("mode", 3)
	_ghost_mat.set_shader_parameter("dither", 1.0)
	_ghosts.material = _ghost_mat
	_ghosts.draw.connect(_draw_ghosts)
	add_child(_ghosts)
	_body = Node2D.new()
	_body.name = "Body"
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = BODY_SHADER
	_body.material = _mat
	_body.draw.connect(_draw_body)
	add_child(_body)


func book() -> Dictionary:
	return _book


func refresh() -> void:
	_mat.set_shader_parameter("mode", mode)
	_mat.set_shader_parameter("fill", fill)
	_mat.set_shader_parameter("holes", holes)
	_mat.set_shader_parameter("seed_step", seed_step)
	_mat.set_shader_parameter("white", 1.0 if white else 0.0)
	_body.queue_redraw()
	_ghosts.queue_redraw()


## Põe um rastro na vaga `i`: pés (já com a altura descontada), animação, quadro e linha. O diretor
## recalcula os rastros a cada quadro (função do tempo) e acerta `ghost_n`.
func set_ghost(i: int, at: Vector2, anim_name: String, col: int, r: int) -> void:
	if i < 0 or i >= MAX_GHOSTS:
		return
	ghost_at[i] = at
	ghost_anim[i] = anim_name
	ghost_frame[i] = col
	ghost_row[i] = r


## Centro do corpo (local à arena): faíscas, arcos, luz.
func body_center() -> Vector2:
	var meta := _meta_of(anim)
	return feet - Vector2(0, lift + float(meta.get("ay", 51.5)) * ART * 0.3)


## Quadro em uso agora (checks e captura).
func frame_now() -> int:
	return _frame(_meta_of(anim))


func _meta_of(anim_name: String) -> Dictionary:
	var name_ := anim_name if _book.has(anim_name) else "Idle"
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


## Desenha o quadro (`anim`, coluna, linha) com os pés em `at`, na grade de arte.
func _blit(on: Node2D, mat: ShaderMaterial, anim_name: String, col: int, r: int, at: Vector2) -> void:
	var meta := _meta_of(anim_name)
	if meta.is_empty():
		return
	var name_ := anim_name if _book.has(anim_name) else "Idle"
	var tex := _sheet(name_)
	if tex == null:
		return
	var w := float(meta.get("w", 56))
	var h := float(meta.get("h", 96))
	var ax := floorf(float(meta.get("ax", w * 0.5)))
	var ay := floorf(float(meta.get("ay", h * 0.55)))
	var rr := mini(r, int(meta.get("r", 8)) - 1)
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	mat.set_shader_parameter("frame_rect", Vector4(float(col) * w / tw, float(rr) * h / th, w / tw, h / th))
	var origin := Vector2(floorf(at.x / ART) * ART, floorf(at.y / ART) * ART)
	on.draw_set_transform(origin, 0.0, Vector2(ART, ART))
	on.draw_texture_rect_region(tex, Rect2(-ax, -ay, w, h), Rect2(float(col) * w, float(rr) * h, w, h))
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_body() -> void:
	if not visible_body:
		return
	_blit(_body, _mat, anim, _frame(_meta_of(anim)), row, feet - Vector2(0, lift))


func _draw_ghosts() -> void:
	# todos os rastros usam o mesmo material (amarelo em xadrez): o frame_rect só serve ao contorno, que
	# o modo 3 não usa
	for i in ghost_n:
		_blit(_ghosts, _ghost_mat, ghost_anim[i], ghost_frame[i], ghost_row[i], ghost_at[i])
