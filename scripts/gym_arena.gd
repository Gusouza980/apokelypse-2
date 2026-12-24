class_name GymArena
extends Node2D

## Arena do ginásio (plano docs/plans/2026-12-09-kanto.md, fatia K3), parte genérica da moldura. Filho do mundo, montado
## pela GymBattle onde o jogador está quando a horda acaba:
## - abre o disco do mapa (ClearingMap.open_disc: dentro dele o terreno de baixo some, o anel é muro);
## - monta a ArenaGrid com o layout dos dados (pilares '#' e grupos de muro por letra) e uma ArenaBlock por peça;
## - desenha o chão de pedra do ginásio (shaders/gym_floor.gdshader, um Polygon2D) e o aviso dos muros que vão subir;
## - carrega a mecânica de tipo pelo id dos dados (scripts/arena_<id>.gd: a dos outros líderes entra sem mexer aqui).
## Contrato da mecânica (Node filho "Mechanic"): `setup(arena: GymArena, cfg: Dictionary, dmg_k: float)`,
## `set_rage(on: bool)` e `stop()`. Ela pede à arena: `set_group(letra, fechado)`, `warn_group(letra, 0..1)`,
## `rise_group(letra, 0..1)`, `random_floor_point(rng, margem)`, `floor_material()` (uniforms próprios do chão) e lê
## `center`/`radius`.
## O chão (fatia K5) é o shader de `floor.shader` nos dados (padrão: o de pedra); cada chave de `floor` que o shader
## declara vira uniform (lista de cores -> vec3[], cor -> vec3, número -> float), além das de sempre.
## Peças fixas (fatia K5b): '#' é a rocha de sempre; cada caractere de `arena.pieces` nos dados é uma peça própria da
## arena, com desenho (`style` da ArenaBlock) e altura dela. A mecânica acha as peças por `piece`.
## Peça baixa e chata (fatia K5c): `shots: false` deixa o tiro passar (ArenaGrid.low) e `flat: true` não monta ArenaBlock
## (o shader do chão desenha; o lago de Celadon). Marca de chão (fatia K5f): `mark: true` não bloqueia nem monta bloco.
## Grupo com desenho (fatia K5g, `dynamic: true`): abre e fecha pelo `set_group` como os muros; chato, não monta bloco (a
## terra solta de Viridian que desaba em fosso é desenhada pelo chão).
## Muro com desenho próprio (S3f): `gate_style` nos dados da arena troca a pedra em fiadas por um estilo da ArenaBlock (as
## muralhas "tidewall" do Articuno); a colisão e o `set_group` são os mesmos.

signal group_changed(letter: String, closed: bool)

const FLOOR_SHADER := preload("res://shaders/gym_floor.gdshader")
const TILE := 32
const FLOOR_HALF := 1800.0

var center := Vector2.ZERO
var radius := 416.0
var gym: Gyms.Gym
var mechanic: Node
var own_warn := false ## a mecânica desenha o aviso dos muros que sobem (Articuno): o comum fica apagado
var blocks: Array[ArenaBlock] = []
var _floor: Polygon2D
var _floor_mat: ShaderMaterial
var _decal: Node2D
## Aviso por grupo (letra -> 0..1) desenhado no chão.
var _warn: Dictionary = {}
var _pal := PackedColorArray()
var _ink := Color("1d1915")
var _warn_color := Color("ffb347")


## Monta tudo. `center_tile`: tile do centro do layout no mundo. `dmg_k`: dificuldade × ameaça para o dano da mecânica.
func build(g: Gyms.Gym, center_tile: Vector2i, dmg_k: float) -> void:
	gym = g
	radius = float((g.tiles if g.tiles > 0 else Gyms.arena_tiles) * TILE)
	ArenaGrid.build(center_tile, radius, g.layout, g.fixed_chars(), g.pass_chars(), g.mark_chars())
	center = ArenaGrid.center
	var map := get_tree().get_first_node_in_group("clearing_map")
	if g.league_stage >= 0 and map != null and map.has_method("hold_disc"):
		map.call("hold_disc", center, radius)
	elif map != null and map.has_method("open_disc"):
		map.call("open_disc", center, radius)
	var floor_cfg: Dictionary = g.arena_cfg.get("floor", {})
	_pal = _colors(floor_cfg.get("block", ["#4a4236", "#6b6252", "#8f846e", "#b3a88e"]))
	_ink = Color(str(floor_cfg.get("ink", "#1d1915")))
	_warn_color = Color(str(floor_cfg.get("warn", "#ffb347")))
	_make_floor(floor_cfg)
	_decal = Node2D.new()
	_decal.name = "Decal"
	_decal.z_as_relative = false
	_decal.z_index = -2
	_decal.draw.connect(_draw_decal)
	add_child(_decal)
	_make_blocks()
	var path := "res://scripts/arena_%s.gd" % g.mechanic
	if ResourceLoader.exists(path):
		mechanic = Node.new()
		mechanic.name = "Mechanic"
		mechanic.set_script(load(path))
		add_child(mechanic)
		mechanic.call("setup", self, g.arena_cfg, dmg_k)
	else:
		push_error("arena sem mecânica: %s" % path)


func _exit_tree() -> void:
	ArenaGrid.close()


func _colors(list: Variant) -> PackedColorArray:
	var out := PackedColorArray()
	for c: Variant in list:
		out.append(Color(str(c)))
	return out


func _make_floor(cfg: Dictionary) -> void:
	_floor = Polygon2D.new()
	_floor.name = "Floor"
	_floor.polygon = PackedVector2Array([Vector2(-FLOOR_HALF, -FLOOR_HALF), Vector2(FLOOR_HALF, -FLOOR_HALF),
		Vector2(FLOOR_HALF, FLOOR_HALF), Vector2(-FLOOR_HALF, FLOOR_HALF)])
	_floor.position = center
	_floor.z_as_relative = false
	_floor.z_index = -3 # acima do terreno (-5) e do mato (-4), abaixo do aviso (-2) e de tudo que anda
	_floor_mat = ShaderMaterial.new()
	var shader_path := str(cfg.get("shader", ""))
	_floor_mat.shader = load(shader_path) as Shader if shader_path != "" and ResourceLoader.exists(shader_path) else FLOOR_SHADER
	_floor_mat.set_shader_parameter("center", center)
	_floor_mat.set_shader_parameter("radius", radius)
	_floor_mat.set_shader_parameter("stone", _vec3s(cfg.get("stone", ["#4f493f", "#5f584c", "#6f675a", "#817868", "#958b79"])))
	_floor_mat.set_shader_parameter("joint", _vec3(str(cfg.get("joint", "#2a251f"))))
	_floor_mat.set_shader_parameter("line_col", _vec3(str(cfg.get("line", "#e6dcc2"))))
	_floor_mat.set_shader_parameter("rim", _vec3s(cfg.get("rim", ["#3b342b", "#5a5143", "#7a705d", "#9e937c"])))
	_floor_mat.set_shader_parameter("hall", _vec3(str(cfg.get("hall", "#2b2520"))))
	_floor_mat.set_shader_parameter("tuft", float(cfg.get("tuft", 0.0)))
	_floor_mat.set_shader_parameter("tuft_col", _vec3s(cfg.get("tuft_col", ["#2f5a2a", "#4c7d3a", "#77a552"])))
	# Chaves próprias do chão de cada arena: as que o shader declara viram uniform.
	var known := {}
	for u: Dictionary in _floor_mat.shader.get_shader_uniform_list():
		known[str(u["name"])] = true
	for key: String in cfg.keys():
		if not known.has(key) or key in ["stone", "joint", "rim", "hall", "tuft", "tuft_col"]:
			continue
		var v: Variant = cfg[key]
		if v is Array:
			_floor_mat.set_shader_parameter(key, _vec3s(v))
		elif v is String:
			_floor_mat.set_shader_parameter(key, _vec3(str(v)))
		elif v is float or v is int:
			_floor_mat.set_shader_parameter(key, float(v))
	_floor.material = _floor_mat
	add_child(_floor)


## Material do chão da arena (a mecânica põe nele os uniforms dela: maré, poças, faixas de correnteza).
func floor_material() -> ShaderMaterial:
	return _floor_mat


func _vec3(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r, c.g, c.b)


func _vec3s(list: Variant) -> PackedVector3Array:
	var out := PackedVector3Array()
	for c: Variant in list:
		out.append(_vec3(str(c)))
	return out


## Uma ArenaBlock por peça conexa de cada código e caractere (rocha fixa, cada peça própria e cada grupo de muro),
## retângulo a retângulo.
func _make_blocks() -> void:
	var world := get_tree().get_first_node_in_group("world")
	var host: Node = world if world != null else self
	var heights: Dictionary = gym.arena_cfg.get("height", {})
	var rock_h := float(heights.get("rock", 44))
	var gate_h := float(heights.get("gate", 34))
	var gate_look := str(gym.arena_cfg.get("gate_style", "")) # desenho próprio dos muros (o padrão é a pedra em fiadas)
	var seen := PackedByteArray()
	seen.resize(ArenaGrid.cols * ArenaGrid.rows)
	seen.fill(0)
	for y in ArenaGrid.rows:
		for x in ArenaGrid.cols:
			var i := y * ArenaGrid.cols + x
			var code := ArenaGrid.cell_group[i]
			var ch := ArenaGrid.cell_char[i]
			if code == 0 or seen[i] != 0:
				continue
			# Retângulo guloso: estende à direita e depois para baixo enquanto o código e o caractere são os mesmos.
			var w := 0
			while x + w < ArenaGrid.cols and _same(y * ArenaGrid.cols + x + w, code, ch) and seen[y * ArenaGrid.cols + x + w] == 0:
				w += 1
			var h := 1
			var grow := true
			while grow and y + h < ArenaGrid.rows:
				for k in w:
					var j := (y + h) * ArenaGrid.cols + x + k
					if not _same(j, code, ch) or seen[j] != 0:
						grow = false
						break
				if grow:
					h += 1
			for yy in h:
				for xx in w:
					seen[(y + yy) * ArenaGrid.cols + x + xx] = 1
			var gate := code >= 2
			var letter := ArenaGrid.groups[code - 2] if gate else ""
			var key := char(ch)
			var piece := gym.pieces.get(key) as Gyms.Piece
			if piece != null and piece.flat:
				continue
			var b := ArenaBlock.new()
			var look := piece.style if piece != null else (gate_look if gate else "")
			var tall := gate_h if gate else (piece.height if piece != null else rock_h)
			b.name = "Block_%s_%d_%d" % [letter if gate else (key if piece != null else "rock"), x, y]
			b.piece = "" if gate else key
			b.setup(Rect2i(ArenaGrid.origin + Vector2i(x, y), Vector2i(w, h)), gate, letter, tall, _pal, _ink, look)
			host.add_child(b)
			blocks.append(b)


func _same(j: int, code: int, ch: int) -> bool:
	return ArenaGrid.cell_group[j] == code and ArenaGrid.cell_char[j] == ch


## Fecha (sólido) ou abre o grupo de muro. Quem estava em cima é posto no chão livre mais perto (jogador, chefes,
## companheiros). O desenho da subida é da mecânica (rise_group); abrir derruba o muro na hora.
func set_group(letter: String, closed: bool) -> void:
	ArenaGrid.set_group(letter, closed)
	if closed:
		_evict()
	else:
		rise_group(letter, 0.0)
	group_changed.emit(letter, closed)


func rise_group(letter: String, v: float) -> void:
	for b in blocks:
		if b.gate and b.letter == letter:
			b.set_rise(v)


## Quanto do aviso do grupo `letter` já passou (0 = sem aviso); para a mecânica que desenha o próprio (`own_warn`).
func warn_of(letter: String) -> float:
	return float(_warn.get(letter, 0.0))


## Aviso no chão do muro que vai subir (0 = sem aviso).
func warn_group(letter: String, v: float) -> void:
	var old := float(_warn.get(letter, 0.0))
	if absf(old - v) < 0.001:
		return
	_warn[letter] = v
	_decal.queue_redraw()


func _evict() -> void:
	for group: StringName in [&"player", &"boss", &"ally"]:
		for node in get_tree().get_nodes_in_group(group):
			var body := node as Node2D
			if body == null:
				continue
			var r := float(body.get("radius")) if "radius" in body and float(body.get("radius")) > 0.0 else 12.0
			body.global_position = ArenaGrid.nearest_free(body.global_position, minf(r, 14.0))


## Ponto do chão livre do disco, a pelo menos `margin` px do anel e fora de pilar e muro (sorteio no `rng`).
func random_floor_point(rng: RandomNumberGenerator, margin: float) -> Vector2:
	var open := radius - ArenaGrid.RING - margin
	for _k in 12:
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * open
		var p := center + Vector2(cos(ang), sin(ang)) * r
		if not ArenaGrid.blocks(p, 20.0):
			return p
	return center


## Fúria do ás: o anel pulsa e a mecânica acelera.
func set_rage(on: bool) -> void:
	_floor_mat.set_shader_parameter("rage", 1.0 if on else 0.0)
	if mechanic != null and mechanic.has_method("set_rage"):
		mechanic.call("set_rage", on)


func stop() -> void:
	if mechanic != null and mechanic.has_method("stop"):
		mechanic.call("stop")


## Aviso dos muros: o contorno dos tiles do grupo pisca em âmbar e rachaduras atravessam o chão.
func _draw_decal() -> void:
	if own_warn:
		return
	for b in blocks:
		if not b.gate:
			continue
		var v := float(_warn.get(b.letter, 0.0))
		if v <= 0.0:
			continue
		var r := Rect2(Vector2(b.tiles.position * TILE), Vector2(b.tiles.size * TILE))
		var blink := 0.55 + 0.45 * sin(v * 18.0)
		var c := Color(_warn_color, 0.25 + 0.35 * blink * v)
		_decal.draw_rect(r, Color(_warn_color, 0.10 + 0.12 * v))
		_decal.draw_rect(r.grow(-2.0), c, false, 4.0)
		# Rachaduras: zigue-zague no meio do retângulo, crescendo com o aviso.
		var long := r.size.x >= r.size.y
		var n := int((r.size.x if long else r.size.y) / 16.0 * v)
		var prev := r.position + (Vector2(0, r.size.y * 0.5) if long else Vector2(r.size.x * 0.5, 0))
		for k in n:
			var step := Vector2(16, (8.0 if k % 2 == 0 else -8.0)) if long else Vector2((8.0 if k % 2 == 0 else -8.0), 16)
			var nxt := prev + step
			_decal.draw_line(prev, nxt, Color(_ink, 0.85), 4.0)
			prev = nxt
