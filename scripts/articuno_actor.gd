extends Node2D

## O Articuno da entrada (docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md). Uma peça única (não é
## massa). Só o sprite real (assets/pokemon/144: Idle, Walk, Charge), transformado por escala,
## achatamento, quadro e direção, com shaders/articuno_body.gdshader: a silhueta na cortina de neve e
## a cor que corre da cauda à crista. Nenhuma parte do corpo é desenhada: a cauda é a do quadro (o
## chamariz é um rastro de cristais, articuno_crystals.gd, que nunca forma cauda).
## O diretor (articuno_intro.gd) preenche os campos a cada quadro; aqui só se desenha:
## - Body: o quadro da folha (linha = direção, coluna = quadro);
## - Aura: brilho frio aditivo em volta do corpo.
## A posição do nó fica em zero; `feet` (local à arena, coordenadas de tela) é onde ficam os pés.

const ART := PmdSprite.ART
const DEX := 144
const GLOW_TEX := preload("res://assets/vfx/glow.png")
const BODY_SHADER := preload("res://shaders/articuno_body.gdshader")

## Onde estão a ponta da cauda e a crista nas poses em que a cor chega (texels do quadro, medidos na
## folha: ponta da cauda = pixel opaco mais baixo à esquerda). A cor corre de uma para a outra.
const POSES := {
	"Idle:3:3": [Vector2(21.5, 57.5), Vector2(51, 23)],
	"Charge:3:0": [Vector2(14.5, 59.5), Vector2(41, 22)],
}

var visible_body := false
var feet := Vector2.ZERO
var lift := 0.0
var size := 1.0
var squash := Vector2.ONE
var row := 0
var anim := "Idle"
var anim_t := 0.0
var frame_lock := -1 ## quadro fixo (pose); -1 segue a animação
var sil := 0.0
var spread := 1.0 ## a cor se espalha da ponta da cauda até a crista (0 … 1)
var rim := 0.0 ## luz de contorno fria da silhueta
var c_tail := 1.0 ## (cauda, peito, crista: só para o roteiro e o check; o shader usa `spread`)
var c_body := 1.0
var c_crest := 1.0
var veil := 0.0
var frost := 0.0
var reveal := 1.0
var fade := 1.0
var aura := 0.0
var clock := 0.0
var wind_t := 0.0

var _book: Dictionary = {}
var _tex: Dictionary = {}
var _body: Node2D
var _mat: ShaderMaterial
var _aura: Node2D


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if parsed is Dictionary:
		var row_: Variant = (parsed as Dictionary).get(str(DEX), {})
		if row_ is Dictionary:
			_book = row_
	_aura = Node2D.new()
	_aura.name = "Aura"
	_aura.material = FireVfx.add_blend()
	_aura.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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
	_mat.set_shader_parameter("sil", sil)
	_mat.set_shader_parameter("spread", spread)
	_mat.set_shader_parameter("rim", rim)
	_mat.set_shader_parameter("veil", veil)
	_mat.set_shader_parameter("frost", frost)
	_mat.set_shader_parameter("reveal", reveal)
	_mat.set_shader_parameter("fade", fade)
	_mat.set_shader_parameter("wind_t", wind_t)
	_body.queue_redraw()
	_aura.queue_redraw()


func _meta() -> Dictionary:
	var name_ := anim if _book.has(anim) else "Idle"
	return _book.get(name_, {})


func _sheet(anim_name: String) -> Texture2D:
	if not _tex.has(anim_name):
		_tex[anim_name] = load("res://assets/pokemon/%d/%s.png" % [DEX, anim_name]) as Texture2D
	return _tex[anim_name]


func frame() -> int:
	var meta := _meta()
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


func pose_key() -> String:
	return "%s:%d:%d" % [anim, row, frame()]


## Centro do corpo (local à arena): brilho, rajadas.
func body_center() -> Vector2:
	return feet - Vector2(0, lift + 34.0 * ART * size * 0.5)


func _draw_body() -> void:
	if not visible_body or fade <= 0.001:
		return
	var meta := _meta()
	if meta.is_empty():
		return
	var name_ := anim if _book.has(anim) else "Idle"
	var tex := _sheet(name_)
	if tex == null:
		return
	var w := float(meta.get("w", 88))
	var h := float(meta.get("h", 88))
	var ax := float(meta.get("ax", w * 0.5))
	var ay := float(meta.get("ay", h * 0.55))
	var r := mini(row, int(meta.get("r", 8)) - 1)
	var col := frame()
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	_mat.set_shader_parameter("frame_rect", Vector4(float(col) * w / tw, float(r) * h / th, w / tw, h / th))
	var pose: Variant = POSES.get(pose_key())
	if pose != null:
		var p := pose as Array
		_mat.set_shader_parameter("tail_tip", (p[0] as Vector2) / Vector2(w, h))
		_mat.set_shader_parameter("crest_c", (p[1] as Vector2) / Vector2(w, h))
	var sc := Vector2(ART, ART) * size * squash
	_body.draw_set_transform(feet - Vector2(0, lift), 0.0, sc)
	_body.draw_texture_rect_region(tex, Rect2(-ax, -ay, w, h), Rect2(float(col) * w, float(r) * h, w, h))
	_body.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_aura() -> void:
	if not visible_body or aura <= 0.01:
		return
	var c := body_center()
	var s := 260.0 * size * (0.92 + 0.08 * sin(clock * 3.0))
	_aura.draw_texture_rect(GLOW_TEX, Rect2(c - Vector2(s, s * 0.8) * 0.5, Vector2(s, s * 0.8)), false, Color(0.45, 0.7, 1.0, 0.22 * aura))
	var s2 := s * 0.45
	_aura.draw_texture_rect(GLOW_TEX, Rect2(c - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), false, Color(0.8, 0.92, 1.0, 0.14 * aura))
