class_name DamageNumbers
extends Node2D

## Números de dano em lote: um pool fixo desenhado num único _draw.
## Substitui o Label + Tween por acerto, que na linha de base custava ~13 ms por frame
## com 1000 inimigos (docs/plans/2026-11-28-horda-em-lote.md, seção 12.3).
## Visual igual ao do Label: sobe RISE px e some em LIFE s, linear.

const CAPACITY := 256
const LIFE := 0.45
const RISE := 40.0
const SHADOW_COLOR := Color(0, 0, 0, 0.85)
const SHADOW_OFFSET := Vector2(1, 1)
const Parts := preload("res://scripts/fx_particles.gd")

## Crítico (plano 2026-12-04-golpes-voador, T1): número maior com contorno escuro, um "pop" de escala
## que assenta e uma estrela curta de impacto atrás. Desvio intencional do web (lá só laranja e maior).
const CRIT_SIZE := 22
const CRIT_LIFE := 0.7
const CRIT_RISE := 30.0
const CRIT_COLOR := Color(1.0, 0.56, 0.12) ## laranja quente
const CRIT_FLASH := Color(1.0, 0.97, 0.8) ## início do pop: quase branco, esfria para o laranja
const CRIT_OUTLINE := Color(0.24, 0.04, 0.0, 0.95)
const CRIT_OUTLINE_PX := 5
const CRIT_POP := 0.12 ## s do pop: escala CRIT_POP_SCALE → 1
const CRIT_POP_SCALE := 1.7
const CRIT_STAR_LIFE := 0.18 ## s da estrela atrás do número
const CRIT_STAR_R := 24.0 ## pontas em pé da estrela; as deitadas passam isso das bordas do texto (px)
const CRIT_STAR_COLOR := Color(1.0, 0.85, 0.35)
## Faíscas no alvo: teto por quadro para uma rajada de críticos (vários alvos no mesmo tick) não encher o pool.
const CRIT_SPARKS := 6
const CRIT_FX_PER_FRAME := 3
const CRIT_SPARK_COLOR := Color(1.0, 0.78, 0.3)
const CRIT_BODY := Vector2(0, -18) ## dos pés ao meio do corpo do alvo

## Aviso das peças do mapa (plano 2026-12-08-altares-fontes-armadilhas, P3: "A fonte secou", "Pegajoso!"): maior, com
## contorno escuro, centrado no ponto dado, sobe pouco e fica NOTICE_LIFE s (só some no último terço), para dar tempo de
## ler. Mesmo pool dos números (marca 2 em `_shadow`).
const NOTICE_SIZE := 15
const NOTICE_LIFE := 1.4
const NOTICE_RISE := 18.0
const NOTICE_OUTLINE := Color(0.04, 0.03, 0.07, 0.92)
const NOTICE_OUTLINE_PX := 5

## Estilo HD-2D (plano 2026-12-09-hd2d-nivel-1): a camada nítida (acima do passe de tela, seguindo a câmera) entra neste
## grupo e passa a hospedar os números, para o tilt-shift não os desfocar. No Clássico o grupo fica vazio.
const HOST_GROUP := &"damage_numbers_host"

## A cena de estresse desliga para medir o custo sem os números.
static var enabled := true
static var _instance: DamageNumbers

# Pool em arrays paralelos. Vivos em [0, _count); remoção por swap-remove.
var _pos := PackedVector2Array()
var _age := PackedFloat32Array()
var _rise := PackedFloat32Array()
var _size := PackedInt32Array()
var _color := PackedColorArray()
var _shadow := PackedByteArray()
var _crit := PackedByteArray()
var _life := PackedFloat32Array()
## Meia largura do texto (centro do pop e da estrela), lida uma vez no add().
var _half := PackedFloat32Array()
# Estrela de 4 pontas: pontos reaproveitados a cada desenho (sem alocar no laço).
var _star := PackedVector2Array()
var _star_cols := PackedColorArray()
var _crit_fx_frame := 0
# Texto já moldado (shaping) uma vez no add(); draw_string remoldaria a cada frame.
var _lines: Array[TextLine] = []
var _count := 0
var _evict := 0
var _font: Font


## `world_pos` é o canto superior esquerdo do texto, como o `position` do Label antigo.
static func emit(tree: SceneTree, world_pos: Vector2, text: String, font_size: int, color: Color, shadow: bool, rise: float = RISE) -> void:
	if not enabled or tree == null:
		return
	var system := _find(tree)
	if system:
		system.add(world_pos, text, font_size, color, shadow, rise)


## Número de acerto crítico. `feet` é a posição do alvo (pés), para as faíscas de impacto.
static func emit_crit(tree: SceneTree, feet: Vector2, world_pos: Vector2, text: String) -> void:
	if not enabled or tree == null:
		return
	var system := _find(tree)
	if system:
		system.add(world_pos, text, CRIT_SIZE, CRIT_COLOR, true, CRIT_RISE, true)
		system._impact(feet)


## Aviso centrado em `world_pos` (meio da linha de cima do texto), na cor `color`.
static func emit_notice(tree: SceneTree, world_pos: Vector2, text: String, color: Color) -> void:
	if not enabled or tree == null:
		return
	var system := _find(tree)
	if system:
		var i := system.add(world_pos, text, NOTICE_SIZE, color, true, NOTICE_RISE)
		system._shadow[i] = 2
		system._life[i] = NOTICE_LIFE
		system._pos[i].x -= system._half[i]


static func _find(tree: SceneTree) -> DamageNumbers:
	if is_instance_valid(_instance) and _instance.is_inside_tree():
		return _instance
	# Só roda quando ainda não há sistema na cena: cria um na camada nítida do HD-2D, se houver, ou no mundo.
	var host: Node = tree.get_first_node_in_group(HOST_GROUP)
	if host == null:
		host = tree.get_first_node_in_group("world")
	if host == null:
		host = tree.current_scene
	if host == null:
		return null
	var system := DamageNumbers.new()
	system.name = "DamageNumbers"
	host.add_child(system)
	return system


## Troca o hospedeiro do sistema já criado (o estilo visual mudou no meio da run). Sem sistema, nada a fazer.
static func move_to(host: Node) -> void:
	if host != null and is_instance_valid(_instance) and _instance.get_parent() != host:
		_instance.reparent(host, false)


## Fim de run: os números somem com a HUD da partida (a cena nova cria outro sistema, visível).
static func hide_all() -> void:
	if is_instance_valid(_instance):
		_instance.visible = false


func _enter_tree() -> void:
	_instance = self


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func _ready() -> void:
	z_index = 30
	_font = ThemeDB.fallback_font
	_pos.resize(CAPACITY)
	_age.resize(CAPACITY)
	_rise.resize(CAPACITY)
	_size.resize(CAPACITY)
	_color.resize(CAPACITY)
	_shadow.resize(CAPACITY)
	_crit.resize(CAPACITY)
	_life.resize(CAPACITY)
	_half.resize(CAPACITY)
	_star.resize(8)
	_star_cols.resize(8)
	_lines.resize(CAPACITY)
	for i in CAPACITY:
		_lines[i] = TextLine.new()


## Devolve o slot usado (emit_notice ajusta o aviso nele).
func add(world_pos: Vector2, text: String, font_size: int, color: Color, shadow: bool, rise: float, crit: bool = false) -> int:
	var i := _count
	if _count < CAPACITY:
		_count += 1
	else:
		# Pool cheio: reaproveita um slot em rodízio (só acontece em rajadas extremas).
		i = _evict
		_evict = (_evict + 1) % CAPACITY
	_pos[i] = to_local(world_pos)
	_age[i] = 0.0
	_rise[i] = rise
	_size[i] = font_size
	_color[i] = color
	_shadow[i] = 1 if shadow else 0
	_crit[i] = 1 if crit else 0
	_life[i] = CRIT_LIFE if crit else LIFE
	var line := _lines[i]
	line.clear()
	line.add_string(text, _font, font_size)
	_half[i] = line.get_size().x * 0.5
	return i


func _impact(feet: Vector2) -> void:
	if _crit_fx_frame >= CRIT_FX_PER_FRAME:
		return
	_crit_fx_frame += 1
	Parts.burst(get_tree(), Parts.SPARK, feet + CRIT_BODY, CRIT_SPARKS, 260.0, -PI * 0.5, TAU, CRIT_SPARK_COLOR, 2.0, 0.22, feet.y)


func _process(delta: float) -> void:
	_crit_fx_frame = 0
	if _count == 0:
		return
	var i := 0
	while i < _count:
		var age := _age[i] + delta
		if age >= _life[i]:
			_remove(i)
			continue
		_age[i] = age
		i += 1
	queue_redraw()


func _remove(i: int) -> void:
	_count -= 1
	if i == _count:
		return
	_pos[i] = _pos[_count]
	_age[i] = _age[_count]
	_rise[i] = _rise[_count]
	_size[i] = _size[_count]
	_color[i] = _color[_count]
	_shadow[i] = _shadow[_count]
	_crit[i] = _crit[_count]
	_life[i] = _life[_count]
	_half[i] = _half[_count]
	# Troca os objetos (sem copiar texto) para o slot liberado ficar reutilizável.
	var line := _lines[i]
	_lines[i] = _lines[_count]
	_lines[_count] = line


func _draw() -> void:
	var canvas := get_canvas_item()
	for i in _count:
		if _crit[i] == 1:
			_draw_crit(canvas, i)
			continue
		var k := _age[i] / _life[i]
		var at := _pos[i] + Vector2(0.0, -_rise[i] * k)
		var fade := 1.0 - k
		var line := _lines[i]
		if _shadow[i] == 2:
			fade = 1.0 - clampf((k - 0.66) / 0.34, 0.0, 1.0)
			var edge := NOTICE_OUTLINE
			edge.a *= fade
			line.draw_outline(canvas, at, NOTICE_OUTLINE_PX, edge)
		elif _shadow[i] == 1:
			var shade := SHADOW_COLOR
			shade.a *= fade
			line.draw(canvas, at + SHADOW_OFFSET, shade)
		var col := _color[i]
		col.a *= fade
		line.draw(canvas, at, col)


## Crítico: sobe com freio (sai rápido e para), pop de escala no centro do texto, estrela atrás,
## contorno e cor que esfria do branco ao laranja. Some só no último terço da vida.
func _draw_crit(canvas: RID, i: int) -> void:
	var age := _age[i]
	var k := age / _life[i]
	var ease := 1.0 - (1.0 - k) * (1.0 - k)
	var fade := clampf((1.0 - k) * 3.0, 0.0, 1.0)
	var line := _lines[i]
	var h := float(_size[i]) * 0.5
	var center := _pos[i] + Vector2(_half[i], -_rise[i] * ease + h)
	var pop := clampf(age / CRIT_POP, 0.0, 1.0)
	# Passa um pouco de 1 e volta (back-out curto): o número "bate" na tela.
	var scale := lerpf(CRIT_POP_SCALE, 1.0, pop) + sin(pop * PI) * 0.12
	if age < CRIT_STAR_LIFE:
		_draw_star(center, _half[i], age / CRIT_STAR_LIFE)
	draw_set_transform(center, 0.0, Vector2(scale, scale))
	var at := Vector2(-_half[i], -h)
	var outline := CRIT_OUTLINE
	outline.a *= fade
	line.draw_outline(canvas, at + SHADOW_OFFSET * 2.0, CRIT_OUTLINE_PX, outline)
	line.draw_outline(canvas, at, CRIT_OUTLINE_PX, outline)
	var col := CRIT_FLASH.lerp(CRIT_COLOR, pop)
	col.a *= fade
	line.draw(canvas, at, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Estrela de 4 pontas atrás do número: as pontas deitadas passam das bordas do texto (`half` é a meia
## largura dele), as em pé são curtas. Cresce e some em CRIT_STAR_LIFE.
func _draw_star(center: Vector2, half: float, t: float) -> void:
	var grow := 0.7 + 0.5 * t
	var wide := (half + CRIT_STAR_R) * grow
	var tall := CRIT_STAR_R * grow
	var inner := CRIT_STAR_R * 0.3
	var a := 1.0 - t * t
	for p in 8:
		var ang := float(p) * PI * 0.25
		var len := inner
		if p % 4 == 0:
			len = wide
		elif p % 2 == 0:
			len = tall
		_star[p] = center + Vector2(cos(ang), sin(ang)) * len
		var c := CRIT_STAR_COLOR if p % 2 == 0 else CRIT_FLASH
		c.a = a * (0.75 if p % 2 == 0 else 1.0)
		_star_cols[p] = c
	draw_polygon(_star, _star_cols)
