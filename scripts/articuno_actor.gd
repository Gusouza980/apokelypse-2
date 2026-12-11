extends Node2D

## O Articuno da entrada (roteiro "Articuno — O Gelo que Respira", plano
## docs/plans/2026-12-11-articuno-pixel-art.md). Uma peça única (não é massa). Só o sprite real
## (assets/pokemon/144: Idle, Walk, Charge), sempre na escala do jogo (1 px de arte = 2 px de mundo, sem
## esticar), com o shader articuno_body.gdshader: sombra azul dentro do gelo → congelado (4 tons de gelo,
## geada em xadrez, contorno branco) → degelo do peito para fora → cores do sprite, e o quadro branco do
## clarão. Nenhuma parte do corpo é desenhada à mão.
## O diretor (articuno_intro.gd) preenche os campos a cada quadro; aqui só se desenha o quadro da folha
## (linha = direção, coluna = quadro). A posição do nó fica em zero; `feet` (local à arena, coordenadas de
## tela) é onde ficam os pés e `lift` a altura do voo. Tudo cai na grade de arte (2 px).

const ART := PmdSprite.ART
const DEX := 144
const BODY_SHADER := preload("res://shaders/articuno_body.gdshader")

## Poses conferidas nas folhas (data/sprites_meta.json, linha 0 = de frente):
## - dormindo/congelado: Idle, quadro 3 (asas fechadas, caídas ao lado do corpo; o quadro 0 que o roteiro
##   sugeria tem as asas abertas);
## - asas abertas: Charge (a troca acontece no quadro branco do WINGS);
## - voo: Walk na linha da direção; pairando: Idle.
const SLEEP_ANIM := "Idle"
const SLEEP_FRAME := 3
## O olho esquerdo no quadro dormindo (texels do quadro; o direito fica 4 texels à direita).
const SLEEP_EYE := Vector2(42, 30)
## O peito no quadro dormindo (de onde a cor volta) e a distância até a ponta mais longe do corpo.
const SLEEP_CHEST := Vector2(44, 40)
const SLEEP_REACH := 30.0

const MODE_COLOR := 0
const MODE_FROZEN := 1
const MODE_THAW := 2
const MODE_SHADOW := 3

var visible_body := false
var feet := Vector2.ZERO
var lift := 0.0
var row := 0
var anim := "Idle"
var anim_t := 0.0
var frame_lock := -1 ## quadro fixo (pose); -1 segue a animação
var mode := MODE_COLOR
var thaw := 0.0
var white := false
var tint := Color.WHITE

var _book: Dictionary = {}
var _tex: Dictionary = {}
var _body: Node2D
var _mat: ShaderMaterial


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if parsed is Dictionary:
		var row_: Variant = (parsed as Dictionary).get(str(DEX), {})
		if row_ is Dictionary:
			_book = row_
	_body = Node2D.new()
	_body.name = "Body"
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = BODY_SHADER
	_mat.set_shader_parameter("chest", SLEEP_CHEST)
	_mat.set_shader_parameter("reach", SLEEP_REACH)
	_body.material = _mat
	_body.draw.connect(_draw_body)
	add_child(_body)


func refresh() -> void:
	_mat.set_shader_parameter("mode", mode)
	_mat.set_shader_parameter("thaw", thaw)
	_mat.set_shader_parameter("white", 1.0 if white else 0.0)
	_mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	_body.queue_redraw()


## Centro do corpo (local à arena): lascas de geada, anel das asas.
func body_center() -> Vector2:
	return feet - Vector2(0, lift + 14.0 * ART)


## Onde fica o olho esquerdo do quadro dormindo (local à arena, canto do texel).
func sleep_eye() -> Vector2:
	var meta := _meta_of(SLEEP_ANIM)
	var anchor := Vector2(floorf(float(meta.get("ax", 43.5))), floorf(float(meta.get("ay", 47.5))))
	return _snap(feet - Vector2(0, lift)) + (SLEEP_EYE - anchor) * ART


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


func _snap(at: Vector2) -> Vector2:
	return Vector2(floorf(at.x / ART) * ART, floorf(at.y / ART) * ART)


func _draw_body() -> void:
	if not visible_body:
		return
	var meta := _meta_of(anim)
	if meta.is_empty():
		return
	var name_ := anim if _book.has(anim) else "Idle"
	var tex := _sheet(name_)
	if tex == null:
		return
	var col := _frame(meta)
	var w := float(meta.get("w", 88))
	var h := float(meta.get("h", 88))
	var ax := floorf(float(meta.get("ax", w * 0.5)))
	var ay := floorf(float(meta.get("ay", h * 0.55)))
	var rr := mini(row, int(meta.get("r", 8)) - 1)
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	_mat.set_shader_parameter("frame_rect", Vector4(float(col) * w / tw, float(rr) * h / th, w / tw, h / th))
	_body.draw_set_transform(_snap(feet - Vector2(0, lift)), 0.0, Vector2(ART, ART))
	_body.draw_texture_rect_region(tex, Rect2(-ax, -ay, w, h), Rect2(float(col) * w, float(rr) * h, w, h))
	_body.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
