class_name EliteOmen
extends Node2D

## Presságio do elite (plano 2026-12-08-elites, E3): no ponto de chegada, antes de o elite existir, o chão racha e brilha na
## cor do 1º afixo (quad no chão, sob os sprites), uma coluna de luz fina sobe dali, um aviso "!" pula em cima, a tela
## treme baixo e a vinheta bate nas bordas (EliteScreenFx). A seta de borda da HUD aponta para cá (grupo "elite_mark").
## O relógio que decide QUANDO o elite surge é o do EliteRun (passo fixo); este nó só desenha. `release()` (o elite surgiu)
## apaga o aviso e a coluna e deixa a rachadura esmaecer RELEASE_SECS s antes de sumir.
## Nada aqui pausa ou mexe em estado de jogo; aleatoriedade só visual (RNG próprio).

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const RELEASE_SECS := 1.1
const DEBRIS_EVERY := 0.11
const MARK_Y := -132.0 ## altura do aviso "!" acima do ponto
const INK := Color("1a0f08")

var affixes: Array[String] = [] ## lido pela seta de borda (como no elite)
var tint := Color.WHITE
var icon: Texture2D ## ícone do 1º afixo (seta de borda)
var secs := 1.2
var released := false
var _t := 0.0
var _rel_t := 0.0
var _crack: EliteFx.Quad
var _pillar: EliteFx.Quad
var _debris_t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(ids: Array[String], omen_secs: float) -> void:
	affixes = ids
	secs = omen_secs
	tint = Elite.color_of(ids[0]) if not ids.is_empty() else Color.WHITE
	icon = UiIcons.stat_icon("affix_" + (ids[0] if not ids.is_empty() else "furious"))


func _ready() -> void:
	add_to_group(EliteFx.MARK_GROUP)
	z_as_relative = false
	z_index = EliteFx.Z_LIGHT + 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = hash(global_position)
	_crack = EliteFx.quad(1, Vector2(96, 56), EliteFx.Z_GROUND, tint)
	_crack.name = "Crack"
	add_child(_crack)
	_pillar = EliteFx.quad(5, Vector2(18, 170), EliteFx.Z_LIGHT, tint)
	_pillar.name = "Pillar"
	add_child(_pillar)
	var k := EliteFx.shake_k(get_tree())
	Cam.rumble_in(get_tree(), Elite.en("omen_shake") * k, secs)
	var screen := EliteScreenFx.of(get_tree())
	if screen != null:
		screen.omen(tint, secs, Elite.en("vignette_omen"))


## O elite surgiu: some o aviso e a coluna, a rachadura esmaece e o nó sai sozinho.
func release() -> void:
	released = true
	_rel_t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	var p := clampf(_t / secs, 0.0, 1.0)
	_crack.mat.set_shader_parameter("t", _t)
	_crack.mat.set_shader_parameter("p", p)
	_pillar.mat.set_shader_parameter("t", _t)
	if released:
		_rel_t += delta
		var f := clampf(_rel_t / RELEASE_SECS, 0.0, 1.0)
		_crack.mat.set_shader_parameter("fade", f)
		_pillar.mat.set_shader_parameter("fade", clampf(_rel_t / 0.25, 0.0, 1.0))
		if _rel_t >= RELEASE_SECS:
			queue_free()
		return
	_pillar.mat.set_shader_parameter("p", p)
	# Pedrinhas e poeira saltam das rachaduras, cada vez mais.
	_debris_t -= delta
	if _debris_t <= 0.0:
		_debris_t = DEBRIS_EVERY * (1.2 - p * 0.6)
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(4.0, 20.0 + 50.0 * p)
		var at := global_position + Vector2(cos(a) * d, sin(a) * d * 0.55)
		Parts.burst(get_tree(), Parts.DEBRIS, at, 1 + int(p * 2.0), 120.0 + 80.0 * p, -PI * 0.5, 0.9, Color("5a4a3a"), 2.0, 0.5, at.y + 2.0)
		Parts.burst(get_tree(), Parts.DUST, at, 1, 30.0, -PI * 0.5, 1.2, Color(0.55, 0.48, 0.4, 0.7), 4.0, 0.7)
		if p > 0.4:
			Parts.burst(get_tree(), Parts.EMBER, at, 1, 60.0 + 60.0 * p, -PI * 0.5, 0.5, tint, 2.0, 0.5)
	queue_redraw()


## Aviso "!" em pixel art (2 px de mundo por px de arte) que pula e pisca sobre a coluna.
func _draw() -> void:
	if released:
		return
	var px := 2.0
	var bob := roundf(sin(_t * 9.0) * 2.0) * px
	var on := 0.75 + 0.25 * sin(_t * 14.0)
	var base := Vector2(0.0, MARK_Y + bob)
	var col := Color(tint.lerp(Color.WHITE, 0.25), on)
	# Placa em losango (contorno de tinta) com o "!" dentro.
	for row in 11:
		var half := float(5 - absi(row - 5))
		var y := base.y + float(row - 5) * px
		draw_rect(Rect2(base.x - (half + 1.0) * px, y, (half * 2.0 + 3.0) * px, px), Color(INK, 0.9 * on))
		if half >= 1.0:
			draw_rect(Rect2(base.x - half * px, y, (half * 2.0 + 1.0) * px, px), col)
	draw_rect(Rect2(base.x, base.y - 3.0 * px, px, 4.0 * px), Color(INK, on))
	draw_rect(Rect2(base.x, base.y + 2.0 * px, px, px), Color(INK, on))
