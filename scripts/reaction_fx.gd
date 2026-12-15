extends Node2D

## Desenho das reações e do golpe combinado (plano 2026-12-14-reacoes-implementacao). Filho do Reactions, que chama as
## funções abaixo. Ids de reação = ordem de `reactions` em data/reactions.json; formas = ordem de `combo.shapes`;
## tipos = índice em Mastery.TYPES. Posições em px de mundo.
##
## Método do atlas de motivos (2026-12-12-elite-quatro-ataques §17): cada reação tem um desenho próprio em pixel art,
## animado quadro a quadro (assets/vfx/reaction_fx_atlas.png, gerado por tools/make_reaction_fx_atlas.py), mais
## satélites pequenos que mostram a área. O golpe combinado monta as 4 formas com peças na paleta do tipo do jogador e
## carimba o motivo do tipo de cada companheiro na área.
## Em lote (CLAUDE.md 1.2): dois MultiMesh (chão, sob quem anda; e ar), capacidade fixa, swap-remove. Cada carimbo é
## escrito UMA vez no buffer (posição, velocidade, célula, paleta); por quadro o laço só soma a idade — o movimento e
## o quadro da animação saem do shader (shaders/reaction_fx.gdshader). Sem nó por efeito e sem alocação por quadro.
## Com o lote do ar acima de LOAD_SOFT a reação solta menos satélites; acima de LOAD_HARD, só o desenho principal.
## Aleatoriedade só visual: RNG próprio.

const SHADER := preload("res://shaders/reaction_fx.gdshader")
const ATLAS := preload("res://assets/vfx/reaction_fx_atlas.png")
const PALETTE := preload("res://assets/vfx/reaction_fx_palette.png")

const PX := 2.0 ## 1 px de arte = 2 px de mundo
const FLOATS := 16 ## Transform2D (8) + cor (4) + custom (4) por instância
const CAP_AIR := 768
const CAP_GROUND := 448
const Z_AIR := 4
const Z_GROUND := -1 ## entre o chão e quem anda (como o HazardSystem)
const LOAD_SOFT := 0.4
const LOAD_HARD := 0.75
const WIDE := 1.5 ## quad dos carimbos girados (igual ao do shader)

# Ordem do atlas (tools/make_reaction_fx_atlas.py --consts).
const BIG_ROWS := 11
enum { BIG_CONDUCAO, BIG_VAPOR, BIG_BROTACAO, BIG_ESTILHACO, BIG_NEVOA, BIG_SOBRECARGA, BIG_CURTO, BIG_COLAPSO,
	BIG_PESADELO, BIG_INCENDIO, BIG_FRATURA, BIG_PRAGA, BIG_SOTERRAMENTO, BIG_COLHEITA, BIG_EXECUCAO, BIG_IMPACTO,
	BIG_BLADE, BIG_WAVE, BIG_BURST, BIG_BEAM, BIG_BEAMCAP }
enum { SM_ZAP, SM_BOLT, SM_RIPPLE, SM_PUFF, SM_SPROUT, SM_LEAF, SM_SHARD, SM_GLINT, SM_WISP, SM_STAR, SM_CRACK,
	SM_GHOSTFIRE, SM_FLAME, SM_CHIP, SM_BUBBLE, SM_SPORE, SM_ROCK, SM_ORB, SM_PLUS, SM_CUT, SM_FOAM, SM_RAY, SM_FALL,
	SM_LAND, SM_TYPE }
const TYPE_PAL := 16 ## as paletas dos tipos vêm depois das 16 das reações
const TYPES := 18

## Movimento do carimbo (resolvido no shader).
enum { LINEAR, DECEL, HOP, FALL }
enum { CONDUCAO, VAPOR, BROTACAO, ESTILHACO, NEVOA, SOBRECARGA, CURTO, COLAPSO, PESADELO, INCENDIO, FRATURA, PRAGA,
	SOTERRAMENTO, COLHEITA, EXECUCAO, IMPACTO }
enum { WAVE, RAIN, BURST, BEAM }

## Quanto o desenho principal sobe em relação ao ponto da reação (px de mundo): o chão de cada desenho na célula.
const MAIN_LIFT: Array[float] = [24.0, 36.0, 42.0, 14.0, 6.0, 4.0, 28.0, 28.0, 10.0, 40.0, 6.0, 6.0, 40.0,
	14.0, 4.0, 2.0]
const MAIN_LIFE: Array[float] = [0.55, 0.7, 0.75, 0.55, 0.8, 0.5, 0.6, 0.7, 0.7, 0.7, 0.55, 0.7, 0.7, 0.6,
	0.5, 0.42]
## Subida (px/s) do motivo de cada tipo na camada do companheiro (fogo, voador, fantasma e fada sobem).
const TYPE_RISE: Array[float] = [0.0, 26.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 30.0, 0.0, 0.0, 0.0, 34.0, 0.0,
	0.0, 0.0, 22.0]
const BEAM_HALF := 104.0 ## meia-largura desenhada do Feixe (a de dano fica em data/reactions.json: 110)
const COMBO_CLEAR := 56.0 ## raio em volta do jogador que a camada dos companheiros não cobre

var _air: Layer
var _ground: Layer
var _rng := RandomNumberGenerator.new()
var _types := PackedInt32Array()


class Layer:
	var cap := 0
	var count := 0
	var age := PackedFloat32Array()
	var life := PackedFloat32Array()
	var buffer := PackedFloat32Array()
	var mm: MultiMesh
	var dirty := false

	func _init(c: int) -> void:
		cap = c
		age.resize(c)
		life.resize(c)
		buffer.resize(c * 16)

	## Soma a idade e tira os que acabaram (troca com o último, levando os 16 campos).
	func step(delta: float) -> void:
		var i := count - 1
		while i >= 0:
			var a := age[i] + delta
			if a >= life[i]:
				var last := count - 1
				if i != last:
					var dst := i * 16
					var src := last * 16
					for z in 16:
						buffer[dst + z] = buffer[src + z]
					age[i] = age[last]
					life[i] = life[last]
				count = last
			else:
				age[i] = a
				buffer[i * 16 + 13] = a
			i -= 1


func _ready() -> void:
	_rng.seed = 11
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	_ground = _make_layer(CAP_GROUND, Z_GROUND, quad)
	_air = _make_layer(CAP_AIR, Z_AIR, quad)


func _make_layer(cap: int, z: int, quad: QuadMesh) -> Layer:
	var l := Layer.new(cap)
	l.mm = MultiMesh.new()
	l.mm.transform_format = MultiMesh.TRANSFORM_2D
	l.mm.use_colors = true
	l.mm.use_custom_data = true
	l.mm.mesh = quad
	l.mm.instance_count = cap
	l.mm.visible_instance_count = 0
	# O AABB não segue as instâncias quando o buffer vem por fora (mesmo achado da horda).
	l.mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
	var node := MultiMeshInstance2D.new()
	node.multimesh = l.mm
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("atlas", ATLAS)
	mat.set_shader_parameter("pal", PALETTE)
	node.material = mat
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.z_index = z
	node.z_as_relative = false
	add_child(node)
	return l


func _process(delta: float) -> void:
	_flush(_ground, delta)
	_flush(_air, delta)


func _flush(l: Layer, delta: float) -> void:
	if l.count == 0 and l.mm.visible_instance_count == 0:
		return
	l.step(delta)
	RenderingServer.multimesh_set_buffer(l.mm.get_rid(), l.buffer)
	l.mm.visible_instance_count = l.count


## Carimbos vivos (ar + chão), para os checks e o painel DEV.
func alive() -> int:
	return _air.count + _ground.count


# ---------------------------------------------------------------- carimbo

static func _big(k: int) -> int:
	return (k >> 1) * 64 + (k & 1) * 16


static func _small(k: int) -> int:
	return (BIG_ROWS * 2 + (k >> 2)) * 32 + (k & 3) * 8


## Um carimbo: animação `cell` (de _big/_small) na paleta `pal`, em `at`, vivendo `life` s depois de `delay` s.
## `vel` px/s e `mode` dão o movimento; `angle` ≠ 0 gira o desenho (que aponta para +x); `loops` repete a animação.
## Sem vaga no lote, não sai.
func _put(l: Layer, cell: int, big: bool, pal: int, at: Vector2, life: float, delay: float = 0.0,
		vel: Vector2 = Vector2.ZERO, mode: int = LINEAR, angle: float = 0.0, loops: int = 0, flip: bool = false) -> void:
	if l.count >= l.cap:
		return
	var i := l.count
	l.count += 1
	l.age[i] = -delay
	l.life[i] = life
	var size := (64.0 if big else 32.0) * PX * (WIDE if angle != 0.0 else 1.0)
	var o := i * FLOATS
	l.buffer[o] = size
	l.buffer[o + 1] = 0.0
	l.buffer[o + 2] = 0.0
	l.buffer[o + 3] = roundf(at.x / PX) * PX
	l.buffer[o + 4] = 0.0
	l.buffer[o + 5] = size
	l.buffer[o + 6] = 0.0
	l.buffer[o + 7] = roundf(at.y / PX) * PX
	l.buffer[o + 8] = vel.x
	l.buffer[o + 9] = vel.y
	l.buffer[o + 10] = angle
	l.buffer[o + 11] = float(pal + 64 * loops)
	l.buffer[o + 12] = float(cell)
	l.buffer[o + 13] = -delay
	l.buffer[o + 14] = life
	l.buffer[o + 15] = float(8 + 32 * mode + (256 if big else 0) + (512 if flip else 0))


## 0 = solta tudo; 1 = menos satélites; 2 = só o desenho principal.
func _level() -> int:
	var full := float(_air.count) / float(CAP_AIR)
	return 0 if full < LOAD_SOFT else (1 if full < LOAD_HARD else 2)


func _count(n: int, level: int) -> int:
	return n if level == 0 else (0 if level == 2 else ceili(float(n) / 3.0))


## `n` satélites espalhados no disco de raio `r` (longe do centro primeiro), nascendo de dentro para fora em `spread` s.
func _scatter(l: Layer, cell: int, pal: int, at: Vector2, n: int, r: float, life: float, spread: float,
		vel: Vector2 = Vector2.ZERO, mode: int = LINEAR, lift: float = 0.0, loops: int = 0) -> void:
	var a0 := _rng.randf() * TAU
	for k in n:
		var a := a0 + TAU * float(k) / float(n) + _rng.randf_range(-0.3, 0.3)
		var d := r * sqrt(_rng.randf_range(0.2, 1.0))
		var p := at + Vector2(cos(a), sin(a)) * d
		p.y -= lift
		_put(l, cell, false, pal, p, life * _rng.randf_range(0.85, 1.15), spread * d / r, vel, mode, 0.0, loops)


## `n` satélites em roda, saindo de `r0` até `r1` (freando) em `life` s. `face` gira o desenho para fora.
func _ring(l: Layer, cell: int, pal: int, at: Vector2, n: int, r0: float, r1: float, life: float, mode: int = DECEL,
		face: bool = false, delay: float = 0.0, big: bool = false, loops: int = 0) -> void:
	var a0 := _rng.randf() * TAU
	for k in n:
		var a := a0 + TAU * float(k) / float(n)
		var dir := Vector2(cos(a), sin(a))
		# Ângulo 0 é "sem giro" no shader: um nada a mais mantém o quad largo dos girados.
		var ang := (a if absf(a) > 0.001 else 0.001) if face else 0.0
		_put(l, cell, big, pal, at + dir * r0, life, delay, dir * (r1 - r0) / life, mode, ang, loops)


# ---------------------------------------------------------------- reações

## Reação `id` em `at`, com a área de efeito `radius`.
func reaction(id: int, at: Vector2, radius: float) -> void:
	if id < 0 or id > IMPACTO:
		return
	var lv := _level()
	_put(_air, _big(id), true, id, at - Vector2(0.0, MAIN_LIFT[id]), MAIN_LIFE[id])
	if lv == 2:
		return
	var r := radius
	match id:
		CONDUCAO:
			_put(_ground, _small(SM_RIPPLE), false, id, at, 0.5)
			_put(_ground, _small(SM_RIPPLE), false, id, at, 0.5, 0.15)
			_scatter(_air, _small(SM_ZAP), id, at, _count(6, lv), r * 0.85, 0.32, 0.25)
		VAPOR:
			_scatter(_air, _small(SM_PUFF), id, at, _count(7, lv), r * 0.9, 0.6, 0.22, Vector2(0.0, -46.0), LINEAR, 8.0)
		BROTACAO:
			_scatter(_ground, _small(SM_SPROUT), id, at, _count(8, lv), r * 0.95, 0.75, 0.3, Vector2.ZERO, LINEAR, 20.0)
			_ring(_air, _small(SM_LEAF), id, at - Vector2(0.0, 20.0), _count(4, lv), 10.0, r * 0.7, 0.55, HOP, false, 0.1, false, 1)
		ESTILHACO:
			_ring(_air, _small(SM_SHARD), id, at - Vector2(0.0, 8.0), _count(9, lv), r * 0.25, r, 0.45, DECEL, true, 0.08)
			_scatter(_air, _small(SM_GLINT), id, at, _count(5, lv), r * 0.9, 0.3, 0.35)
		NEVOA:
			_scatter(_ground, _small(SM_WISP), id, at, _count(4, lv), r * 0.9, 0.85, 0.2, Vector2(26.0, 0.0))
			_scatter(_air, _small(SM_WISP), id, at, _count(4, lv), r * 0.9, 0.85, 0.2, Vector2(-26.0, 0.0), LINEAR, 10.0)
		SOBRECARGA:
			_ring(_air, _small(SM_PUFF), id, at, _count(8, lv), r * 0.35, r, 0.45, DECEL, false, 0.06)
			_scatter(_air, _small(SM_ZAP), id, at, _count(4, lv), r * 0.8, 0.3, 0.2)
		CURTO:
			_scatter(_air, _small(SM_ZAP), id, at, _count(6, lv), r * 0.95, 0.32, 0.3)
		COLAPSO:
			_scatter(_ground, _small(SM_CRACK), id, at, _count(4, lv), r * 0.8, 0.6, 0.15)
			_ring(_air, _small(SM_STAR), id, at - Vector2(0.0, 12.0), _count(6, lv), r * 0.3, r * 0.95, 0.5, HOP, false, 0.08)
		PESADELO:
			_scatter(_air, _small(SM_GHOSTFIRE), id, at, _count(6, lv), r * 0.9, 0.6, 0.25, Vector2(0.0, -28.0), LINEAR, 10.0)
		INCENDIO:
			_scatter(_air, _small(SM_FLAME), id, at, _count(9, lv), r * 0.95, 0.55, 0.35, Vector2.ZERO, LINEAR, 20.0)
		FRATURA:
			_scatter(_ground, _small(SM_CRACK), id, at, _count(3, lv), r * 0.7, 0.55, 0.1)
			_ring(_air, _small(SM_CHIP), id, at - Vector2(0.0, 6.0), _count(6, lv), 8.0, r, 0.45, HOP, false, 0.1)
		PRAGA:
			_scatter(_air, _small(SM_BUBBLE), id, at, _count(7, lv), r * 0.9, 0.55, 0.3, Vector2(0.0, -30.0))
		SOTERRAMENTO:
			_scatter(_air, _small(SM_ROCK), id, at, _count(6, lv), r * 0.95, 0.6, 0.3, Vector2.ZERO, LINEAR, 18.0)
		COLHEITA:
			_scatter(_air, _small(SM_ORB), id, at, _count(6, lv), r * 0.9, 0.6, 0.25, Vector2(0.0, -64.0))
			_ring(_air, _small(SM_LEAF), id, at - Vector2(0.0, 10.0), _count(4, lv), 8.0, r * 0.8, 0.5, HOP, false, 0.15, false, 1)
		EXECUCAO:
			_scatter(_air, _small(SM_CUT), id, at, _count(5, lv), r * 0.9, 0.35, 0.3)
			_scatter(_air, _small(SM_GLINT), id, at, _count(3, lv), r * 0.9, 0.3, 0.4)
		IMPACTO:
			_ring(_air, _small(SM_STAR), id, at, _count(5, lv), r * 0.3, r, 0.4, HOP)


## Condução: um salto de choque de `from` a `to`.
func chain(from: Vector2, to: Vector2) -> void:
	var d := to - from
	var dist := d.length()
	if dist < 4.0:
		return
	var lv := _level()
	var n := clampi(ceili(dist / 64.0), 1, 4 if lv == 0 else 2)
	var step := d / float(n)
	var a := d.angle()
	if absf(a) < 0.001:
		a = 0.001
	for k in n:
		_put(_air, _small(SM_BOLT), false, CONDUCAO, from + step * (float(k) + 0.5), 0.3, 0.02 * float(k), Vector2.ZERO, LINEAR, a)
	if lv < 2:
		_put(_air, _small(SM_ZAP), false, CONDUCAO, to, 0.3, 0.02 * float(n))


## Curto-circuito: um pulso extra da reação `id`.
func pulse(id: int, at: Vector2, radius: float) -> void:
	if id < 0 or id > IMPACTO:
		return
	var lv := _level()
	_put(_air, _big(id), true, id, at - Vector2(0.0, MAIN_LIFT[id]), 0.34)
	if lv < 2:
		_scatter(_air, _small(SM_ZAP), id, at, _count(5, lv), radius * 0.95, 0.3, 0.12)


## Praga: o alvo morreu e contaminou em volta.
func plague(at: Vector2, radius: float) -> void:
	var lv := _level()
	_put(_air, _big(BIG_PRAGA), true, PRAGA, at - Vector2(0.0, MAIN_LIFT[PRAGA]), 0.5)
	if lv == 2:
		return
	_ring(_air, _small(SM_SPORE), PRAGA, at, _count(10, lv), radius * 0.15, radius, 0.5, DECEL, true, 0.05, false, 1)
	_scatter(_air, _small(SM_BUBBLE), PRAGA, at, _count(5, lv), radius * 0.8, 0.5, 0.3, Vector2(0.0, -30.0))


## Execução: um inimigo foi eliminado em `at`.
func execute(at: Vector2) -> void:
	_put(_air, _big(BIG_BLADE), true, EXECUCAO, at - Vector2(0.0, 36.0), 0.5)


## Colheita: o jogador em `at` se curou.
func heal(at: Vector2) -> void:
	_put(_air, _small(SM_PLUS), false, COLHEITA, at + Vector2(-16.0, -34.0), 0.6, 0.0, Vector2(0.0, -44.0))
	_put(_air, _small(SM_PLUS), false, COLHEITA, at + Vector2(14.0, -46.0), 0.6, 0.1, Vector2(0.0, -44.0))
	_put(_air, _small(SM_PLUS), false, COLHEITA, at + Vector2(0.0, -22.0), 0.6, 0.2, Vector2(0.0, -44.0))
	_ring(_ground, _small(SM_ORB), COLHEITA, at, 6, 58.0, 12.0, 0.45, DECEL)


# ---------------------------------------------------------------- golpe combinado

func _type_pal(type_i: int) -> int:
	return TYPE_PAL + clampi(type_i, 0, TYPES - 1)


func _type_cell(type_i: int) -> int:
	return _small(SM_TYPE + clampi(type_i, 0, TYPES - 1))


## Golpe combinado: forma `shape` em `at`, mirando `aim` (rad), com `size` px (raio; no Feixe, comprimento).
## `types` = [tipo do jogador, do companheiro 1, do companheiro 2 (se houver)].
func combo(shape: int, at: Vector2, aim: float, size: float, types: PackedInt32Array) -> void:
	var t0 := types[0] if types.size() > 0 else 0
	var pal := _type_pal(t0)
	var motif := _type_cell(t0)
	var rise := Vector2(0.0, -TYPE_RISE[clampi(t0, 0, TYPES - 1)])
	match shape:
		WAVE:
			# Duas cristas em anel que correm para fora (no chão, sob quem anda), espuma por cima e o motivo do tipo.
			_put(_ground, _big(BIG_BURST), true, pal, at, 0.4)
			_ring(_ground, _big(BIG_WAVE), pal, at, 26, 36.0, size - 20.0, 0.62, DECEL, true, 0.0, true)
			_ring(_ground, _big(BIG_WAVE), pal, at, 18, 30.0, size * 0.62, 0.6, DECEL, true, 0.14, true)
			_ring(_air, _small(SM_FOAM), pal, at, 18, 60.0, size, 0.6, DECEL, false, 0.06)
			_ring(_air, motif, pal, at, 9, size * 0.3, size * 0.55, 0.5, DECEL, false, 0.16)
		RAIN:
			# Três levas (uma por acerto): cada projétil cai na diagonal e abre um impacto no chão.
			var fall := Vector2(-0.34, 0.94)
			var fall_secs := 0.24
			var a := fall.angle()
			_put(_ground, _big(BIG_BURST), true, pal, at, 0.4)
			for k in 45:
				var wave := k % 3
				var ang := _rng.randf() * TAU
				var p := at + Vector2(cos(ang), sin(ang)) * size * sqrt(_rng.randf_range(0.03, 1.0))
				var delay := maxf(0.0, 0.16 * float(wave) + _rng.randf_range(-0.03, 0.08))
				_put(_air, _small(SM_FALL), false, pal, p - fall * 280.0, fall_secs, delay, fall * 280.0 / fall_secs, LINEAR, a, 1)
				_put(_ground, _small(SM_LAND), false, pal, p, 0.36, delay + fall_secs)
				if k % 4 == 0:
					_put(_air, motif, false, pal, p - Vector2(0.0, 10.0), 0.5, delay + fall_secs, rise)
		BURST:
			# Miolo no chão, duas coroas de explosões e raios para fora.
			_put(_ground, _big(BIG_BURST), true, pal, at, 0.5)
			_ring(_ground, _big(BIG_BURST), pal, at, 8, size * 0.2, size * 0.4, 0.46, DECEL, false, 0.07, true)
			_ring(_ground, _big(BIG_BURST), pal, at, 14, size * 0.5, size * 0.8, 0.46, DECEL, false, 0.15, true)
			_ring(_air, _small(SM_RAY), pal, at, 22, 50.0, size, 0.42, DECEL, true, 0.04)
			_ring(_air, _small(SM_RAY), pal, at, 14, 40.0, size * 0.7, 0.42, DECEL, true, 0.16)
			_ring(_air, motif, pal, at, 9, size * 0.35, size * 0.6, 0.5, DECEL, false, 0.14)
		BEAM:
			# Duas metades espelhadas por trecho de 128 px, ao longo da mira; riscos e o motivo do tipo por cima.
			var dir := Vector2.from_angle(aim)
			var perp := Vector2(-dir.y, dir.x)
			var a := aim if absf(aim) > 0.001 else 0.001
			var n := ceili(size / 126.0)
			_put(_ground, _big(BIG_BURST), true, pal, at + dir * 24.0, 0.4)
			for k in n:
				var c := at + dir * (64.0 + 126.0 * float(k))
				var delay := 0.012 * float(k)
				var cell := _big(BIG_BEAMCAP if k == 0 else BIG_BEAM) # o primeiro trecho nasce em ponta
				_put(_ground, cell, true, pal, c - perp * 64.0, 0.58, delay, Vector2.ZERO, LINEAR, a)
				_put(_ground, cell, true, pal, c + perp * 64.0, 0.58, delay, Vector2.ZERO, LINEAR, a, 0, true)
			for k in 16:
				var along := _rng.randf_range(0.0, size * 0.6)
				var side := _rng.randf_range(-BEAM_HALF, BEAM_HALF) * 0.9
				_put(_air, _small(SM_RAY), false, pal, at + dir * along + perp * side, 0.34, _rng.randf_range(0.0, 0.3),
					dir * size * 0.4 / 0.34, LINEAR, a)
			for k in 6:
				var p := at + dir * size * (0.18 + 0.14 * float(k)) + perp * _rng.randf_range(-40.0, 40.0)
				_put(_air, motif, false, pal, p, 0.5, 0.06 + 0.04 * float(k), rise)


## A camada do companheiro `layer` (1 ou 2), do tipo `type_i`, sobre a área da forma.
func combo_layer(layer: int, type_i: int, shape: int, at: Vector2, aim: float, size: float) -> void:
	var pal := _type_pal(type_i)
	var motif := _type_cell(type_i)
	var rise := Vector2(0.0, -TYPE_RISE[clampi(type_i, 0, TYPES - 1)])
	var n := 26
	var dir := Vector2.from_angle(aim)
	var perp := Vector2(-dir.y, dir.x)
	# Cada companheiro tem a sua volta: as duas camadas não caem nos mesmos pontos.
	var a0 := 1.3 * float(layer)
	for k in n:
		var p: Vector2
		var far: float
		if shape == BEAM:
			far = (float(k) + _rng.randf()) / float(n)
			p = at + dir * (COMBO_CLEAR + (size - COMBO_CLEAR) * far) + perp * _rng.randf_range(-BEAM_HALF, BEAM_HALF) * 0.85
		else:
			# Espiral de ouro: cobre o disco por igual, de dentro para fora.
			far = sqrt((float(k) + 0.5) / float(n))
			var ang := a0 + 2.39996 * float(k)
			var d := COMBO_CLEAR + (size * 0.94 - COMBO_CLEAR) * far + _rng.randf_range(-10.0, 10.0)
			p = at + Vector2(cos(ang), sin(ang)) * d
		_put(_air, motif, false, pal, p, 0.52, 0.2 * far, rise)
		if k % 3 == 0:
			_put(_air, _small(SM_GLINT), false, pal, p + Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-30.0, 6.0)),
				0.3, 0.2 * far + 0.25)
