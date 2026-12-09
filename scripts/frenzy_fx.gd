class_name FrenzyFx
extends Node2D

## Visual do Frenesi no jogador (melhoria syn_frenzy, plano 2026-12-04-ataques-erros-e-evolucao, T2): enquanto
## `frenzy_n` > 0, um losango roxo de Dragão por acúmulo num arco acima da cabeça (pulsando) e brasas roxas subindo
## do corpo, mais rápidas com mais acúmulos. Nos últimos BLINK s os losangos piscam (vai acabar).
## Peça única do jogador (CLAUDE.md 1.1): lê `frenzy_n` e `frenzy_t` do dono a cada quadro, as brasas vivem num
## array fixo e nada é alocado por quadro. Sem acúmulo, não redesenha.

const PX := 2.0 ## 1 px de arte = 2 px de mundo (CLAUDE.md 2.2)
const MAX_STACKS := 5 ## balance.json syn.frenzy_max (só para o arco; quem limita é o jogador)
const HEAD := 32.0 ## altura do corpo acima dos pés (charmander.gd VEIN_HEAD)
const ARC_R := 26.0 ## raio do arco dos losangos
const ARC_SPAN := 1.8 ## abertura do arco em rad, com MAX_STACKS losangos
const BLINK := 0.75 ## s finais em que os losangos piscam
const EMBERS := 10
const EMBER_LIFE := 0.6
const EMBER_RISE := 26.0
const VIOLET := Color("a07cff") ## tipo Dragão (data/type_color.json)
const VIOLET_HI := Color("e0d0ff")
const VIOLET_LO := Color("4a2a90")
const INK := Color("1b1528")

var _host: Node
var _n := 0
var _left := 0.0
var _clock := 0.0
var _spawn_t := 0.0
var _ember_age := PackedFloat32Array()
var _ember_x := PackedFloat32Array()
var _ember_y := PackedFloat32Array()
var _ember_next := 0
var _drawn := false ## o último quadro desenhou algo (para limpar uma vez ao apagar)


func _ready() -> void:
	z_index = 2 ## a BuffAura fica atrás do jogador (-1); o Frenesi vai na frente
	_host = get_parent().get_parent() if get_parent() else null
	_ember_age.resize(EMBERS)
	_ember_x.resize(EMBERS)
	_ember_y.resize(EMBERS)
	_ember_age.fill(EMBER_LIFE)


func stacks() -> int:
	return _n


func _process(delta: float) -> void:
	var n := 0
	var left := 0.0
	if is_instance_valid(_host):
		var nv: Variant = _host.get("frenzy_n")
		n = int(nv) if nv != null else 0
		var tv: Variant = _host.get("frenzy_t")
		left = float(tv) if tv != null else 0.0
	var was := _n
	_n = n
	_left = left
	if n <= 0 and was <= 0 and _embers_done():
		if _drawn:
			_drawn = false
			queue_redraw()
		return
	_drawn = true
	_clock += delta
	for i in EMBERS:
		_ember_age[i] += delta
	if n > 0:
		_spawn_t -= delta
		if _spawn_t <= 0.0:
			# Mais acúmulos, mais brasas: de 1 a cada 0,22 s (×1) a 1 a cada 0,07 s (×5).
			_spawn_t = lerpf(0.22, 0.07, float(n - 1) / float(MAX_STACKS - 1))
			var k := _ember_next % EMBERS
			_ember_next += 1
			_ember_age[k] = 0.0
			# Posição pseudoaleatória e determinística (sem RNG da run: é só visual).
			var h := sin(float(_ember_next) * 12.9898) * 43758.5453
			var u := h - floorf(h)
			_ember_x[k] = (u - 0.5) * 22.0
			_ember_y[k] = -4.0 - u * HEAD * 0.6
	queue_redraw()


func _embers_done() -> bool:
	for i in EMBERS:
		if _ember_age[i] < EMBER_LIFE:
			return false
	return true


func _draw() -> void:
	# Brasas: quadrados de 1 px de arte que sobem e apagam.
	for i in EMBERS:
		var age := _ember_age[i]
		if age >= EMBER_LIFE:
			continue
		var u := age / EMBER_LIFE
		var at := Vector2(snappedf(_ember_x[i], PX), snappedf(_ember_y[i] - EMBER_RISE * u, PX))
		draw_rect(Rect2(at, Vector2(PX, PX)), Color(VIOLET_HI if u < 0.4 else VIOLET, 1.0 - u))
	if _n <= 0:
		return
	var level := float(_n) / float(MAX_STACKS)
	var pulse := 0.5 + 0.5 * sin(_clock * (5.0 + 2.0 * level))
	# Losangos acima da cabeça, um por acúmulo, centrados no arco.
	var blink := _left < BLINK and fmod(_clock, 0.16) < 0.08
	if blink:
		return
	var step := ARC_SPAN / float(MAX_STACKS - 1)
	var start := -PI * 0.5 - step * float(_n - 1) * 0.5
	for k in _n:
		var ang := start + step * float(k)
		var c := Vector2(cos(ang) * ARC_R, -HEAD + 6.0 + sin(ang) * ARC_R * 0.5)
		c = Vector2(snappedf(c.x, PX), snappedf(c.y - pulse * PX, PX))
		_diamond(c, k == _n - 1)


## Losango de 5 × 5 px de arte com contorno escuro e miolo claro (o mais novo brilha mais).
func _diamond(c: Vector2, fresh: bool) -> void:
	var p := PX
	draw_rect(Rect2(c + Vector2(-p * 0.5, -p * 2.5), Vector2(p, p * 5.0)), INK)
	draw_rect(Rect2(c + Vector2(-p * 1.5, -p * 1.5), Vector2(p * 3.0, p * 3.0)), INK)
	draw_rect(Rect2(c + Vector2(-p * 2.5, -p * 0.5), Vector2(p * 5.0, p)), INK)
	draw_rect(Rect2(c + Vector2(-p * 0.5, -p * 1.5), Vector2(p, p * 3.0)), VIOLET)
	draw_rect(Rect2(c + Vector2(-p * 1.5, -p * 0.5), Vector2(p * 3.0, p)), VIOLET)
	draw_rect(Rect2(c + Vector2(-p * 0.5, -p * 0.5), Vector2(p, p)), VIOLET_HI if fresh else Color(VIOLET_HI, 0.7))
