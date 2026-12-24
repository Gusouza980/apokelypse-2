class_name PlantArenaArt
extends Node2D

## Desenho EM REPOUSO da arena do Zapdos, final da Usina (plano docs/plans/2026-12-23-zapdos-usina-entrada.md, S1f). Filho
## da GymArena, criado pela mecânica (arena_plant.gd), que continua dona do estado e do desenho dos GOLPES (`_draw_floor`
## dela: aviso e choque dos cabos, Polaridade, Descarga Total e a seta). Aqui fica o que não fere:
## - o piso pintado (assets/arena/plant/floor.png, de tools/paint_plant_arena.gd) e os uniforms dele: geradores religados
##   (feixe, fio solto, terminal e quarto do coletor acesos), brasa do ninho;
## - o estado dos pilares: o quadro da ArenaBlock (livre, carregado em dois quadros, queimado em dois), as 12 lâmpadas do
##   colar correndo em volta do carregado e a fuligem no piso do queimado;
## - o que se vê por cima da escuridão do Apagão (z 5): lâmpada-piloto de cada pilar, tachas de cobre ao longo das
##   canaletas e a brasa do ninho. O aviso do golpe é desenhado depois e é bem mais forte.
## Nada aqui tem colisão nem lê entrada. Só lê `pillar_state`, `pillar_at`, `cable_*` e `dark` da mecânica.
## Animação em passos (STEPS por segundo); redesenha só quando o passo ou um estado muda.

const FLOOR := preload("res://assets/arena/plant/floor.png")
const PYLON := preload("res://assets/arena/plant/pylon.png")
const ART := 2.0 ## 1 px de arte = 2 px de mundo
const STEPS := 8.0
const FREE := 0
const CHARGED := 1
const BURNT := 2
const COLLAR := 29.0 * ART ## raio do colar pintado no piso
const RING_R := 34.0 * ART ## raio das 12 lâmpadas em volta do colar
const NEST_R := 46.0 * ART ## onde os fios soltos entram no ninho
const STUD_GAP := 44.0 ## px de mundo entre as tachas das canaletas
const SCORCH := Rect2(0, 80, 64, 48)
const C_LIVE := Color("ffe04f")
const C_HOT := Color("fffbd2")
const C_FREE := Color("6fd58a")
const C_STUD := Color("ad5c28")
const C_EMBER := Color("d99a1a")
## Diagonal de cada gerador, vista da chegada do mapa: 0 SE, 1 SO, 2 NO, 3 NE (igual a tools/paint_plant_arena.gd).
const DIAG: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]


## Luz da escuridão (grupo site_light) do ninho.
class Lamp extends Node2D:
	var light_r := 0.0
	var light_tone := 1.0


var mech: Node
var arena: GymArena
## Geradores que o jogador religou na run (1 = ligado), lidos uma vez na montagem.
var gen_lit := PackedByteArray([0, 0, 0, 0])
## Geradores acesos no piso agora (a entrada apaga todos e acende um a um; depois volta a ser `gen_lit`).
var gen_shown := PackedByteArray([0, 0, 0, 0])
## Brasa do ninho, 0..1 (a entrada sobe; na luta fica em 1).
var nest := 1.0
var inner := PackedInt32Array([0, 0, 0, 0]) ## pilar de dentro de cada gerador
var _blocks: Array[ArenaBlock] = []
var _state := PackedInt32Array()
var _studs := PackedVector2Array()
var _floor_fx: Node2D
var _dark_fx: Node2D
var _nest_lamp: Lamp
var _clock := 0.0
var _beat := 0
var _dark := false


func setup(mechanic: Node, a: GymArena) -> void:
	mech = mechanic
	arena = a
	name = "PlantArenaArt"
	process_mode = Node.PROCESS_MODE_ALWAYS # a entrada roda com a árvore parada
	var grid := get_tree().get_first_node_in_group("power_grid")
	var gens: Array = grid.get("generators") if grid != null else []
	for i in mini(4, gens.size()):
		gen_lit[i] = 1 if bool((gens[i] as Node).get("lit")) else 0
	gen_shown = gen_lit.duplicate()
	var at: PackedVector2Array = mech.get("pillar_at")
	for g in 4:
		for i in at.size():
			if (at[i] - a.center).normalized().dot(DIAG[g]) > (at[inner[g]] - a.center).normalized().dot(DIAG[g]):
				inner[g] = i
	# Cada pilar e a ArenaBlock dele (o pé do bloco é o meio da borda de baixo dos 2 × 2 tiles).
	_state.resize(at.size())
	_state.fill(-1)
	for i in at.size():
		var found: ArenaBlock = null
		for b in a.blocks:
			if b.style == "pylon" and b.position.distance_squared_to(at[i] + Vector2(0, 32)) < 16.0:
				found = b
		_blocks.append(found)
	var ca: PackedInt32Array = mech.get("cable_a")
	var cb: PackedInt32Array = mech.get("cable_b")
	for e in ca.size():
		var p0 := at[ca[e]]
		var p1 := at[cb[e]]
		var d := (p1 - p0).normalized()
		var s := COLLAR + STUD_GAP * 0.5
		var total := p0.distance_to(p1) - COLLAR
		while s < total:
			_studs.append(((p0 + d * s) / ART).round() * ART)
			s += STUD_GAP
	_floor_fx = _layer("FloorFx", -2, _draw_floor_fx)
	_dark_fx = _layer("DarkFx", 5, _draw_dark_fx)
	_nest_lamp = Lamp.new()
	_nest_lamp.light_r = 120.0
	a.add_child(_nest_lamp)
	_nest_lamp.global_position = a.center
	_nest_lamp.add_to_group("site_light")
	a.floor_material().set_shader_parameter("art", FLOOR)
	_push()


func _layer(node_name: String, z: int, draw_fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.z_as_relative = false
	n.z_index = z
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.draw.connect(draw_fn)
	add_child(n)
	return n


## A entrada escolhe o que o piso mostra aceso (e devolve com `gen_lit` e 1.0 no fim).
func show_grid(shown: PackedByteArray, nest_level: float) -> void:
	gen_shown = shown
	nest = nest_level
	_push()


func nest_light(r: float) -> void:
	_nest_lamp.light_r = r


func lit_count() -> int:
	return gen_lit.count(1)


func _push() -> void:
	var mat := arena.floor_material()
	mat.set_shader_parameter("gen_on", Vector4(gen_shown[0], gen_shown[1], gen_shown[2], gen_shown[3]))
	mat.set_shader_parameter("nest", nest)
	_dark_fx.queue_redraw()


## Ponto do caminho da corrente do gerador `g`, de fora para o ninho: `u` 0..1 (0 = `from` px do centro, na diagonal;
## 1 = o ninho). Segue o feixe até o pilar de dentro e depois o fio solto de cobre (mesma curva de
## tools/paint_plant_arena.gd, _nest_wires, k = 0).
func path_point(g: int, u: float, from: float) -> Vector2:
	var at: PackedVector2Array = mech.get("pillar_at")
	var pillar := at[inner[g]] - arena.center
	var dir := pillar.normalized()
	var r_p := pillar.length()
	var total := r_p - COLLAR - NEST_R
	var len := (from - r_p) + total
	var d := clampf(u, 0.0, 1.0) * len
	if d < from - r_p:
		return arena.center + dir * (from - d)
	var s := (d - (from - r_p)) / ART # px de arte ao longo do fio
	var all := total / ART
	var taper := minf(1.0, minf(s, all - s) / 30.0)
	var off := (9.0 * sin(s / 23.0 + g * 1.7) + 5.0 * sin(s / 9.0 + g)) * taper - 3.0 * taper
	var back := -dir
	return arena.center + pillar + (back * (COLLAR / ART + s) + Vector2(-back.y, back.x) * off).round() * ART


func _process(delta: float) -> void:
	if mech == null:
		return
	_clock += delta
	var beat := int(_clock * STEPS)
	var st: PackedInt32Array = mech.get("pillar_state")
	var changed := false
	var busy := false
	for i in st.size():
		if st[i] != _state[i]:
			_state[i] = st[i]
			changed = true
		busy = busy or st[i] != FREE
		var b := _blocks[i]
		if b != null:
			b.set_frame(0 if st[i] == FREE else ((1 + (beat & 1)) if st[i] == CHARGED else (3 + ((beat >> 1) & 1))))
	var dark := bool(mech.get("dark"))
	if dark != _dark:
		_dark = dark
		changed = true
	if changed or (beat != _beat and busy):
		_floor_fx.queue_redraw()
	if changed or (beat != _beat and (_dark or busy)):
		_dark_fx.queue_redraw()
	_beat = beat


## Embaixo de quem anda: fuligem do pilar queimado e as lâmpadas do colar do carregado, três acesas correndo em volta.
func _draw_floor_fx() -> void:
	var at: PackedVector2Array = mech.get("pillar_at")
	for i in at.size():
		if _state[i] == BURNT:
			_floor_fx.draw_texture_rect_region(PYLON, Rect2(at[i] + Vector2(-64, -40), Vector2(128, 96)), SCORCH)
		elif _state[i] == CHARGED:
			_ring(_floor_fx, at[i], false)


## Por cima da escuridão: no Apagão, as tachas das canaletas, a lâmpada-piloto de cada pilar e a brasa do ninho; com luz, só
## as lâmpadas do colar do pilar carregado (que também se veem de longe, fora do facho).
func _draw_dark_fx() -> void:
	var at: PackedVector2Array = mech.get("pillar_at")
	for i in at.size():
		if _state[i] == CHARGED:
			_ring(_dark_fx, at[i], true)
	if not _dark:
		return
	for p in _studs:
		_dark_fx.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), C_STUD)
	for i in at.size():
		if _state[i] == BURNT:
			continue
		# A lâmpada-piloto fica na frente do bloco (px 23..26, 71..74 do quadro).
		var lamp := at[i] + Vector2(-32 + 48, 32 - 16)
		_dark_fx.draw_rect(Rect2(lamp, Vector2(4, 4)), C_FREE if _state[i] == FREE else (C_HOT if (_beat & 1) == 0 else C_LIVE))
	for k in 8:
		var p := (Vector2.from_angle(TAU * k / 8.0 + 0.3) * (26.0 if (k & 1) == 0 else 18.0) / ART).round() * ART
		if (k + _beat / 2) % 4 != 0:
			_dark_fx.draw_rect(Rect2(arena.center + p, Vector2(2, 2)), C_EMBER)
	for g in 4:
		if gen_shown[g] == 1:
			var q := (DIAG[g] * 14.0 / ART).round() * ART
			_dark_fx.draw_rect(Rect2(arena.center + q - Vector2(2, 2), Vector2(4, 4)), C_LIVE)


func _ring(on: Node2D, at: Vector2, above: bool) -> void:
	for k in 12:
		var m := (k + 12 - _beat % 12) % 4
		if m > (0 if above else 1):
			continue
		var q := (Vector2.from_angle(TAU * (k + 0.5) / 12.0) * RING_R / ART).round() * ART
		on.draw_rect(Rect2(at + q, Vector2(4, 4)), C_HOT if m == 0 else C_LIVE)
