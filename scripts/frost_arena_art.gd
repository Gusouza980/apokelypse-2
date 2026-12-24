class_name FrostArenaArt
extends Node2D

## Desenho da arena do Articuno, final das Ilhas Espuma: o Sorvedouro (plano docs/plans/2026-12-22-kanto-mapas-secretos.md,
## "Arena e entrada (S3f)"). Filho da GymArena, criado pela mecânica (arena_frost.gd), que continua dona das regras e do
## desenho PROVISÓRIO dos golpes. Daqui sai tudo o que é lugar:
## - o piso pintado (assets/arena/frost/floor.png, de tools/paint_frost_arena.py) e o estado dele: uma textura de
##   SIDE x SIDE com o gelo de cada célula de 64 px (`ice` da mecânica), reenviada só quando muda. O gelo cobre colunas de
##   basalto inteiras, então a borda desenhada segue as juntas, a meia coluna da célula de verdade. Gelo com prazo derrete
##   em três degraus pontilhados nos últimos MELT_S s; gelo novo fecha em três passos;
## - os canais do mapa: `chan` (aberto = a zona dele é gelo e o fio d'água congela; represado = leito seco, sem gelo);
## - as muralhas (ArenaBlock "tidewall"): inteira, rachada nos últimos CRACK_S s e os cacos que ficam no chão RUBBLE_S s; com
##   ela de pé, o chão em volta ganha geada, lajes de basalto levantadas e a sombra de contato;
## - a fase da luta: neve que acumula no alto das colunas (fase 2) e cobre a areia (fase 3), em passos;
## - por cima da nevasca (z 5): a água aberta de cada poça, escura e pontilhada (cheia e com contorno durante o aviso do
##   Zero Absoluto), as pegadas do jogador e os flocos. A nevasca é névoa cinza-azulada (FOG), não um clarão.
## Nada aqui tem colisão nem lê entrada. Anima em passos (STEPS por segundo).

const FLOOR := preload("res://assets/arena/frost/floor.png")
const RUBBLE := preload("res://assets/arena/frost/rubble.png")
const POOLS := preload("res://assets/arena/frost/pools.png")
const POOL_PX := 144.0 ## lado de cada poça em pools.png, em px de arte
const ART := 2.0 ## 1 px de arte = 2 px de mundo
const CELL := 64.0 ## a célula da mecânica
const STEPS := 12.0
const MELT_S := 3.0
const CRACK_S := 5.0
const RUBBLE_S := 9.0
const FOG := Color("7f97ab") ## cor da nevasca (arena_frost.gd): cinza-azulado médio, para a tela não virar um clarão
const SNOW_BY_PHASE: Array[float] = [0.0, 0.0, 0.32, 0.56]
const C_PRINT := Color("2f4354")
const C_FLAKE := Color("f2fbff")
const C_FLAKE_DIM := Color("c3d6e2")
const PRINTS := 72
const PRINT_GAP := 20.0
const FLAKES := 96
const FLAKE_BOX := Vector2(1216, 704)
const LYING := Rect2(0, 0, 176, 60) ## rubble.png: chão da muralha deitada; quadros lado a lado (de pé, quebrada, derretendo)
const STANDING := Rect2(0, 60, 60, 176)
## O que a entrada manda mostrar de uma muralha (`wall_show`).
const AUTO := -1
const NONE := 0
const WHOLE := 1
const CRACKED := 2
const BROKEN := 3

var mech: Node
var arena: GymArena
## A entrada: zona de cada canal ainda em água rasa (1) ou já gelo (0), e se a água anda.
var tide := Vector3.ZERO
var flow := 1.0
var wall_show := PackedInt32Array()
var snow := 0.0
var _side := 0
var _bytes := PackedByteArray()
var _img: Image
var _state: ImageTexture
var _shown := PackedByteArray()
var _blocks: Array[ArenaBlock] = []
var _up := PackedByteArray()
var _rubble := PackedFloat32Array()
var _floor_fx: Node2D
var _over_fx: Node2D
var _clock := 0.0
var _beat := -1
var _snow_sent := -1.0
var _prints := PackedVector2Array()
var _print_dir := PackedVector2Array()
var _print_n := 0
var _print_at := 0
var _last_print := Vector2.INF
var _flakes := PackedVector2Array()
var _player: Node2D
var _battle: Node


func setup(mechanic: Node, a: GymArena) -> void:
	mech = mechanic
	arena = a
	name = "FrostArenaArt"
	process_mode = Node.PROCESS_MODE_ALWAYS # a entrada roda com a árvore parada
	_side = int(mech.get("side"))
	_bytes.resize(_side * _side * 4)
	_shown.resize(_side * _side)
	var zone: PackedByteArray = mech.get("zone_cell")
	for j in _side * _side:
		_bytes[j * 4 + 1] = zone[j] * 32
		_bytes[j * 4 + 3] = 255
	_img = Image.create_from_data(_side, _side, false, Image.FORMAT_RGBA8, _bytes)
	_state = ImageTexture.create_from_image(_img)
	var walls: Array = mech.get("walls")
	for letter: String in walls:
		var found: ArenaBlock = null
		for b in a.blocks:
			if b.gate and b.letter == letter:
				found = b
		_blocks.append(found)
	_up.resize(walls.size())
	_rubble.resize(walls.size())
	wall_show.resize(walls.size())
	wall_show.fill(AUTO)
	_prints.resize(PRINTS)
	_print_dir.resize(PRINTS)
	_flakes.resize(FLAKES)
	for k in FLAKES:
		_flakes[k] = Vector2(PmdHash.unit(k, 3, 911), PmdHash.unit(k, 7, 912)) * FLAKE_BOX
	_floor_fx = _layer("FloorFx", -2, _draw_floor_fx)
	_over_fx = _layer("OverFx", 5, _draw_over_fx)
	var mat := a.floor_material()
	mat.set_shader_parameter("art", FLOOR)
	mat.set_shader_parameter("state", _state)
	var on: PackedByteArray = mech.get("zone_on")
	mat.set_shader_parameter("chan", Vector3(on[0], on[1], on[2]))
	_sync(true)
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


## A entrada escolhe o que o piso mostra dos canais (e devolve com zero e 1.0 no fim).
func show_tide(zones: Vector3, moving: float) -> void:
	tide = zones
	flow = moving
	_push()


func _push() -> void:
	var mat := arena.floor_material()
	mat.set_shader_parameter("tide", tide)
	mat.set_shader_parameter("flow", flow)


func _process(delta: float) -> void:
	if mech == null:
		return
	_clock += delta
	var beat := int(_clock * STEPS)
	if beat != _beat:
		_beat = beat
		_sync(false)
		_walls(1.0 / STEPS)
		_weather()
	if snow > 0.0 or bool(mech.get("white")):
		_tread()
		_over_fx.queue_redraw()


## Gelo de cada célula na textura de estado: inteiro, derretendo (3 degraus) ou fechando (3 passos).
func _sync(now: bool) -> void:
	var ice: PackedFloat32Array = mech.get("ice")
	var dirty := now
	for j in ice.size():
		var left := ice[j]
		var want := 0
		if left >= MELT_S:
			want = 255
		elif left > 0.0:
			want = 64 * (1 + int(left / MELT_S * 3.0))
		var have := int(_shown[j])
		if want > have and not now:
			want = mini(want, have + 96)
		if want != have:
			_shown[j] = want
			_bytes[j * 4] = want
			dirty = true
	if dirty:
		_img.set_data(_side, _side, false, Image.FORMAT_RGBA8, _bytes)
		_state.update(_img)


func _walls(step: float) -> void:
	var left: PackedFloat32Array = mech.get("wall_left")
	var redraw := false
	for i in _blocks.size():
		var b := _blocks[i]
		var show := wall_show[i]
		var up := left[i] > 0.0 if show == AUTO else (show == WHOLE or show == CRACKED)
		var cracked := left[i] < CRACK_S if show == AUTO else show == CRACKED
		if b != null:
			b.set_frame(1 if cracked else 0)
		if show == BROKEN:
			if _rubble[i] <= 0.0:
				_rubble[i] = RUBBLE_S
				redraw = true
		elif _up[i] == 1 and not up:
			_rubble[i] = RUBBLE_S
			redraw = true
		elif up and _rubble[i] > 0.0:
			_rubble[i] = 0.0
			redraw = true
		elif _rubble[i] > 0.0 and show == AUTO:
			var was := _rubble[i]
			_rubble[i] -= step
			redraw = redraw or (was > RUBBLE_S * 0.35) != (_rubble[i] > RUBBLE_S * 0.35) or _rubble[i] <= 0.0
		redraw = redraw or (_up[i] == 1) != up
		_up[i] = 1 if up else 0
	if redraw:
		_floor_fx.queue_redraw()


## Limpa o que a entrada deixou (cacos e quadro das muralhas).
func reset_walls() -> void:
	wall_show.fill(AUTO)
	_rubble.fill(0.0)
	_up.fill(0)
	_floor_fx.queue_redraw()


## Neve da fase e geada do Zero Absoluto, em passos.
func _weather() -> void:
	if _battle == null or not is_instance_valid(_battle):
		_battle = get_tree().get_first_node_in_group("gym_fight")
	var brain: Variant = _battle.get("brain") if _battle != null else null
	var phase := int(brain.get("phase")) if brain != null and is_instance_valid(brain) else 1
	var goal := SNOW_BY_PHASE[clampi(phase, 0, 3)]
	if bool(mech.get("white")):
		goal = maxf(goal, SNOW_BY_PHASE[3])
	snow = move_toward(snow, goal, 0.02)
	if snow != _snow_sent:
		_snow_sent = snow
		arena.floor_material().set_shader_parameter("snow", snow)


## Pegadas: uma a cada PRINT_GAP px andados na neve da fase 3 (anel fixo; a mais velha sai).
func _tread() -> void:
	if snow < 0.5:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	var p := _player.global_position
	if _last_print == Vector2.INF:
		_last_print = p
		return
	var moved := p - _last_print
	if moved.length_squared() < PRINT_GAP * PRINT_GAP:
		return
	if moved.length_squared() < 200.0 * 200.0 and not bool(mech.call("wet", p)):
		_prints[_print_at] = (p / ART).round() * ART
		_print_dir[_print_at] = moved.normalized()
		_print_at = (_print_at + 1) % PRINTS
		_print_n = mini(_print_n + 1, PRINTS)
	_last_print = p


## Embaixo de quem anda: o chão de cada muralha. De pé: geada, lajes levantadas e sombra de contato; caída: os cacos, que
## derretem no fim.
func _draw_floor_fx() -> void:
	var boxes: Array = mech.get("wall_box")
	for i in _rubble.size():
		if _rubble[i] <= 0.0 and _up[i] == 0:
			continue
		var box: Rect2 = boxes[i]
		var lying := box.size.x > box.size.y
		var src := LYING if lying else STANDING
		if _up[i] == 0:
			src.position.x += src.size.x * (2.0 if _rubble[i] <= RUBBLE_S * 0.35 else 1.0)
		_floor_fx.draw_texture_rect_region(RUBBLE, Rect2(box.get_center() - src.size * ART * 0.5, src.size * ART), src)


## Por cima da nevasca: água aberta, pegadas e flocos.
func _draw_over_fx() -> void:
	var white := bool(mech.get("white"))
	if white:
		# A água aberta é o que se vê de longe na neve: pontilhada; cheia e contornada no aviso do Zero Absoluto.
		var alarm := bool(mech.call("busy"))
		var mids: PackedVector2Array = mech.get("pool_at")
		for k in mids.size():
			if bool(mech.call("pool_open", k)):
				_over_fx.draw_texture_rect_region(POOLS, Rect2(mids[k] - Vector2.ONE * POOL_PX, Vector2.ONE * POOL_PX * ART),
					Rect2(float(k) * POOL_PX, POOL_PX if alarm else 0.0, POOL_PX, POOL_PX))
		for n in _print_n:
			var i := (_print_at - 1 - n + PRINTS * 2) % PRINTS
			var side := Vector2(-_print_dir[i].y, _print_dir[i].x) * (4.0 if (i & 1) == 0 else -4.0)
			var at := ((_prints[i] + side) / ART).round() * ART
			# Buraco escuro com a neve empurrada para trás: lê tanto na neve quanto no basalto. As velhas só deixam o buraco.
			if n < PRINTS / 2:
				_over_fx.draw_rect(Rect2(at - Vector2(4, 4) - (_print_dir[i] * 2.0).round(), Vector2(8, 8)), C_FLAKE_DIM)
			_over_fx.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), C_PRINT)
	if snow <= 0.0:
		return
	# Flocos presos à vista, que andam em passos; mais e mais deitados quanto mais neve.
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var top := cam.get_screen_center_position() - FLAKE_BOX * 0.5
	var t := float(_beat)
	var n := int(float(FLAKES) * clampf(snow / SNOW_BY_PHASE[3], 0.0, 1.0))
	var wind := Vector2(-9.0, 5.0) if white else Vector2(-3.0, 4.0)
	for k in n:
		var p := (_flakes[k] + wind * t * (0.7 + 0.6 * float(k % 5) / 4.0)).posmodv(FLAKE_BOX)
		var at := ((top + p) / ART).round() * ART
		if white and k % 3 == 0:
			_over_fx.draw_rect(Rect2(at, Vector2(6, 2)), C_FLAKE)
			_over_fx.draw_rect(Rect2(at + Vector2(6, -2), Vector2(4, 2)), C_FLAKE_DIM)
		else:
			_over_fx.draw_rect(Rect2(at, Vector2(2, 2) if k % 2 == 0 else Vector2(4, 4)), C_FLAKE if k % 4 != 0 else C_FLAKE_DIM)
