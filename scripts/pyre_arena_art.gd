class_name PyreArenaArt
extends Node2D

## Desenho da arena do Moltres, final da Estrada Vitória: o Relógio do Cume (plano docs/plans/2026-12-22-kanto-mapas-secretos.md,
## "Arena e entrada (S4f)"). Filho da GymArena, criado pela mecânica (arena_pyre.gd), que continua dona das regras e do
## desenho PROVISÓRIO dos golpes. Daqui sai tudo o que é lugar:
## - o piso pintado (assets/arena/pyre/floor.png, de tools/paint_pyre_arena.py) e o estado dele: uma textura de SIDE x SIDE
##   com fogo, cinza e aviso de cada célula de 64 px (`fire`, `ash` e `warn` da mecânica), reenviada só quando muda. O fogo
##   acende e apaga em degraus de altura; a cinza some em três degraus pontilhados nos últimos FADE_S s;
## - as colunas de lava (ArenaBlock "lavacol") e o chão de cada encaixe: o tampão que racha no aviso, o chão quente em volta
##   da coluna de pé (até onde encostar queima), frio durante o Sol Descendente (ela não queima), e a crosta que fica;
## - a fase da luta: a arena se consome de dentro para fora (`burn`), em passos; na vitória a montanha esfria e as penas dele
##   caem; na derrota o chão inteiro acende pelas juntas;
## - o Incêndio (as juntas acendem e a cinza fica branca), a onda dele, a luz do Sol Descendente e a sombra das colunas, que
##   é o retângulo da regra (`shelter_of`);
## - a brasa do renascimento: o corpo dele some e fica o monte de brasas, que encolhe conforme apanha, pisca a cada golpe e
##   tem em volta doze penas que acendem uma a uma: quando a roda fecha, ele renasce;
## - o ar: fagulhas e cinza que sobem em passos (z 5).
## Nada aqui tem colisão nem lê entrada. Anima em passos (STEPS por segundo).

const Kit := preload("res://scripts/cine_kit.gd")
const FLOOR := preload("res://assets/arena/pyre/floor.png")
const FLAMES := preload("res://assets/arena/pyre/flames.png")
const SOCKET := preload("res://assets/arena/pyre/socket.png")
const EMBER := preload("res://assets/arena/pyre/ember.png")
const BITS := preload("res://assets/arena/pyre/bits.png")
const BRAZIER := preload("res://assets/maps/victory.png")
const AUDIO := "res://assets/audio/moltres/%s.wav"
const ART := 2.0 ## 1 px de arte = 2 px de mundo
const STEPS := 12.0
const FADE_S := 3.0
const SOCK := 80.0 ## lado de cada quadro de socket.png, em px de arte
const EMB := 64.0
const BIT := 32.0
const PLUG_S := 6.0 ## s que a crosta fica na boca depois que a coluna desce
const BURN_BY_PHASE: Array[float] = [0.0, 0.0, 0.5, 0.9]
const TICKS := 12
const TICK_R := Vector2(60, 38)
const MOTES := 48
const MOTE_BOX := Vector2(1280, 720)
const PLUMES := 12
const PRINTS := 40
const PRINT_GAP := 18.0
const C_PRINT := Color("54505a")
const C_PRINT_RIM := Color("d6d3d4")
const C_MOTE := Color("9e3015")
const C_MOTE_HI := Color("ed7324")
const C_FLAKE := Color("8a868c")
const C_MARK := Color("fff4ce")
## O que a entrada manda mostrar de um encaixe (`col_show`).
const AUTO := -1
const SHUT := 0
const WARN_A := 1
const WARN_B := 2
const WARN_C := 3
const UP := 4
const PLUG := 5
## Os dois braseiros apagados do portão da via (px de arte a partir do centro, pé da peça): acendem na vitória.
const GATE_FIRES: Array[Vector2] = [Vector2(-93, 436), Vector2(92, 436)]

var mech: Node
var arena: GymArena
var col_show := PackedInt32Array()
## A entrada segura a arena inteira (fase 1) e esconde a brasa.
var hold := false
var burn := 0.0
var _side := 0
var _bytes := PackedByteArray()
var _img: Image
var _state: ImageTexture
var _blocks: Array[ArenaBlock] = []
var _col_key := PackedInt32Array()
var _col_up := PackedFloat32Array()
var _plug := PackedFloat32Array()
var _was_up := PackedByteArray()
var _floor_fx: Node2D
var _ember_fx: Node2D
var _over_fx: Node2D
var _clock := 0.0
var _beat := -1
var _burn_sent := -1.0
var _cool := 0.0
var _cool_sent := -1.0
var _inf_total := 1.0
var _inf_sent := -1.0
var _sun_total := 1.0
var _sun_sent := -1.0
var _infernos := 0
var _suns := 0
var _blast_t := -1.0
var _blast_at := Vector2.ZERO
var _scorch_t := -1.0
var _ember_on := false
var _ember_hp := 0.0
var _ember_flash := 0.0
var _reborn_t := -1.0
var _reborn_at := Vector2.ZERO
var _body: Node2D
var _battle: Node
var _run: Node
var _player: Node2D
var _motes := PackedVector2Array()
var _end := 0 ## 0 luta, 1 vitória, 2 derrota
var _end_t := 0.0
var _plume_to := PackedVector2Array()
var _bank := Kit.Bank.new(AUDIO)
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _lit := 0
var _ticks_lit := 0
var _prints := PackedVector2Array()
var _print_dir := PackedVector2Array()
var _print_n := 0
var _print_at := 0
var _last_print := Vector2.INF


func setup(mechanic: Node, a: GymArena) -> void:
	mech = mechanic
	arena = a
	name = "PyreArenaArt"
	add_to_group(&"pyre_arena") # BodyHalo: o destaque do protagonista fica ligado na arena de fogo
	process_mode = Node.PROCESS_MODE_ALWAYS # a entrada roda com a árvore parada
	_side = int(mech.get("side"))
	_bytes.resize(_side * _side * 4)
	_img = Image.create_from_data(_side, _side, false, Image.FORMAT_RGBA8, _bytes)
	_state = ImageTexture.create_from_image(_img)
	var letters: Array = mech.get("columns")
	var boxes: Array = mech.get("col_box")
	var at := PackedVector2Array()
	var out := PackedVector2Array()
	for i in letters.size():
		var found: ArenaBlock = null
		for b in a.blocks:
			if b.gate and b.letter == letters[i]:
				found = b
		_blocks.append(found)
		at.append(((boxes[i] as Rect2).get_center() - a.center) / ART)
		out.append(((boxes[i] as Rect2).get_center() - a.center).normalized())
	var n := letters.size()
	col_show.resize(n)
	col_show.fill(AUTO)
	_col_key.resize(n)
	_col_key.fill(-1)
	_col_up.resize(8)
	_plug.resize(n)
	_was_up.resize(n)
	_motes.resize(MOTES)
	for k in MOTES:
		_motes[k] = Vector2(PmdHash.unit(k, 3, 941), PmdHash.unit(k, 7, 942)) * MOTE_BOX
	_plume_to.resize(PLUMES)
	_prints.resize(PRINTS)
	_print_dir.resize(PRINTS)
	_floor_fx = _layer("FloorFx", -2, _draw_floor_fx)
	_ember_fx = _layer("EmberFx", 1, _draw_ember_fx)
	_over_fx = _layer("OverFx", 5, _draw_over_fx)
	for i in 4:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	a.own_warn = true
	var mat := a.floor_material()
	mat.set_shader_parameter("art", FLOOR)
	mat.set_shader_parameter("flames", FLAMES)
	mat.set_shader_parameter("state", _state)
	mat.set_shader_parameter("col_at", at)
	mat.set_shader_parameter("col_out", out)
	mat.set_shader_parameter("col_up", _col_up)
	mat.set_shader_parameter("sh_w", float(mech.get("_shadow_w")) * 0.5 / ART)
	mat.set_shader_parameter("sh_l", (32.0 + float(mech.get("_shadow_len"))) / ART)
	_sync()
	_columns(0.0)


func _layer(node_name: String, z: int, draw_fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.z_as_relative = false
	n.z_index = z
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.draw.connect(draw_fn)
	add_child(n)
	return n


func _process(delta: float) -> void:
	if mech == null:
		return
	_clock += delta
	var beat := int(_clock * STEPS)
	if beat == _beat:
		return
	_beat = beat
	var step := 1.0 / STEPS
	_sync()
	_columns(step)
	_weather(step)
	_big_moves(step)
	_ember(step)
	_tread()
	_over_fx.queue_redraw()


## Fogo, cinza e aviso de cada célula na textura de estado, em degraus. O alfa marca as células com algo nelas ou em
## volta (o piso só olha a vizinhança dessas).
func _sync() -> void:
	var fire: PackedFloat32Array = mech.get("fire")
	var ash: PackedFloat32Array = mech.get("ash")
	var warn: PackedFloat32Array = mech.get("warn")
	var burn_s := float(mech.get("_burn_s"))
	var ash_s := float(mech.get("_ash_s"))
	var dirty := false
	var lit := 0
	for j in fire.size():
		var r := 0
		var g := 0
		var b := 0
		var left := fire[j]
		if left > 0.0:
			lit += 1
			var age := burn_s - left
			r = 64 if age < 0.1 or left < 0.14 else (128 if age < 0.2 or left < 0.3 else 255)
		elif warn[j] > 0.0:
			b = 85 if warn[j] > 0.6 else (170 if warn[j] > 0.25 else 255)
		left = ash[j]
		if left >= FADE_S:
			# recém-caída: ainda com brasas morrendo
			g = 224 if ash_s - left < 0.7 else (240 if ash_s - left < 1.6 else 255)
		elif left > 0.0:
			g = 64 * (1 + int(left / FADE_S * 3.0))
		var k := j * 4
		if _bytes[k] != r or _bytes[k + 1] != g or _bytes[k + 2] != b:
			_bytes[k] = r
			_bytes[k + 1] = g
			_bytes[k + 2] = b
			dirty = true
	if dirty:
		for j in fire.size():
			_bytes[j * 4 + 3] = 0
		for j in fire.size():
			var k := j * 4
			if _bytes[k] == 0 and _bytes[k + 1] == 0 and _bytes[k + 2] == 0:
				continue
			var x := j % _side
			var y := j / _side
			for yy in range(maxi(0, y - 1), mini(_side, y + 2)):
				for xx in range(maxi(0, x - 1), mini(_side, x + 2)):
					_bytes[(yy * _side + xx) * 4 + 3] = 255
		_img.set_data(_side, _side, false, Image.FORMAT_RGBA8, _bytes)
		_state.update(_img)
		if _print_n > 0 and _floor_fx != null:
			_floor_fx.queue_redraw() # pegada em cinza que sumiu sai junto
	if lit > 0 and _lit == 0 and not hold:
		_play("flame_catch", -9.0, 1.0)
	_lit = lit


## Encaixes e colunas: o quadro do chão de cada um, o quadro da coluna e a sombra dela para o piso.
func _columns(step: float) -> void:
	var left: PackedFloat32Array = mech.get("col_left")
	var warn: PackedFloat32Array = mech.get("col_warn")
	var sunny := float(mech.get("sun_t")) > 0.0
	var redraw := false
	var shade := false
	for i in _blocks.size():
		var show := col_show[i]
		var key := SHUT
		if show != AUTO:
			key = show
		elif left[i] > 0.0:
			key = UP
		elif warn[i] > 0.0:
			key = WARN_A if warn[i] > 0.66 else (WARN_B if warn[i] > 0.33 else WARN_C)
		var up := key == UP
		if show == AUTO:
			if _was_up[i] == 1 and not up:
				_plug[i] = PLUG_S
				redraw = true
			elif up or key != SHUT:
				_plug[i] = 0.0
			elif _plug[i] > 0.0:
				var was := _plug[i]
				_plug[i] -= step
				redraw = redraw or (was > PLUG_S - 1.2) != (_plug[i] > PLUG_S - 1.2) or _plug[i] <= 0.0
		_was_up[i] = 1 if up else 0
		var cold := up and sunny
		var b := _blocks[i]
		if b != null:
			# perto do fim ela pisca entre quente e fria: vai descer
			b.set_frame(1 if cold or (up and show == AUTO and left[i] < 2.0 and (_beat & 3) < 2) else 0)
		var full := key * 4 + (1 if cold else 0)
		if full != _col_key[i]:
			_col_key[i] = full
			redraw = true
		var v := 1.0 if up else (0.5 if sunny and warn[i] > 0.0 else 0.0)
		if v != _col_up[i]:
			_col_up[i] = v
			shade = true
	if shade:
		arena.floor_material().set_shader_parameter("col_up", _col_up)
	if redraw:
		_floor_fx.queue_redraw()


## Pegadas: uma a cada PRINT_GAP px andados em cima da cinza (anel fixo; a mais velha sai). Só aparecem enquanto a
## cinza daquele ponto existe.
func _tread() -> void:
	if _player == null or not is_instance_valid(_player) or hold:
		return
	var p := _player.global_position
	if _last_print == Vector2.INF:
		_last_print = p
		return
	var moved := p - _last_print
	if moved.length_squared() < PRINT_GAP * PRINT_GAP:
		return
	if moved.length_squared() < 200.0 * 200.0 and bool(mech.call("ashen", p)):
		_prints[_print_at] = (p / ART).round() * ART
		_print_dir[_print_at] = moved.normalized()
		_print_at = (_print_at + 1) % PRINTS
		_print_n = mini(_print_n + 1, PRINTS)
		_floor_fx.queue_redraw()
	_last_print = p


## Limpa o que a entrada deixou nos encaixes.
func reset_columns() -> void:
	col_show.fill(AUTO)
	_plug.fill(0.0)
	_was_up.fill(0)
	_col_key.fill(-1)
	_columns(0.0)
	_floor_fx.queue_redraw()


## A arena se consome com a fase; no fim, esfria (vitória) ou acende inteira (derrota).
func _weather(step: float) -> void:
	if _battle == null or not is_instance_valid(_battle):
		_battle = get_tree().get_first_node_in_group("gym_fight")
	if _run == null:
		_run = get_tree().get_first_node_in_group("run")
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var brain: Variant = _battle.get("brain") if _battle != null else null
	var phase := int(brain.get("phase")) if brain != null and is_instance_valid(brain) else 0
	if _end == 0 and not hold:
		if _run != null and bool(_run.get("won")):
			_end = 1
			_start_victory()
		elif _player != null and bool(_player.get("down")) and _run != null and str(_run.get("state")) == "over":
			_end = 2
			_play("eruption", -8.0, 0.8)
	if _end != 0:
		_end_t += step
	var goal := burn if phase == 0 else maxf(burn, BURN_BY_PHASE[clampi(phase, 0, 3)])
	if hold:
		goal = 0.0
		burn = 0.0
	burn = move_toward(burn, goal, 0.025)
	var mat := arena.floor_material()
	if burn != _burn_sent:
		_burn_sent = burn
		mat.set_shader_parameter("burn", burn)
	if _end == 1:
		_cool = minf(1.0, _cool + step * 2.6)
	if _cool != _cool_sent:
		_cool_sent = _cool
		mat.set_shader_parameter("cool", floorf(_cool * 6.0) / 6.0)


func _start_victory() -> void:
	_play("ash_sweep", -6.0, 0.9)
	var at := _reborn_at if _reborn_at != Vector2.ZERO else arena.center
	if _body != null and is_instance_valid(_body):
		at = _body.global_position
	for k in PLUMES:
		_plume_to[k] = Vector2.from_angle(TAU * float(k) / float(PLUMES) + 0.26) * (150.0 + 70.0 * float(k % 3))
	_reborn_at = at


## Incêndio e Sol Descendente: aviso em degraus, a onda do impacto e a brasa que fica.
func _big_moves(step: float) -> void:
	var mat := arena.floor_material()
	var inf := float(mech.get("inferno_t"))
	var v := 0.0
	if inf > 0.0:
		if _inf_sent <= 0.0:
			_inf_total = inf
			_play("erupt_pulse", -8.0, 0.9)
		_inf_total = maxf(_inf_total, inf)
		v = clampf(ceilf((1.0 - inf / _inf_total) * 10.0) / 10.0, 0.1, 1.0)
	elif _end == 2:
		v = minf(0.7, floorf(_end_t * 2.0) / 10.0 + 0.1)
	if v != _inf_sent:
		_inf_sent = v
		mat.set_shader_parameter("inferno", v)
	var sun := float(mech.get("sun_t"))
	v = 0.0
	if sun > 0.0:
		if _sun_sent <= 0.0:
			_sun_total = sun
		_sun_total = maxf(_sun_total, sun)
		v = clampf(1.0 - sun / _sun_total, 0.02, 1.0)
	if v != _sun_sent:
		_sun_sent = v
		mat.set_shader_parameter("sun", v)
	var n := int(mech.get("infernos"))
	if n != _infernos:
		_infernos = n
		_blast_t = 0.0
		_body_now()
		_blast_at = ((_body.global_position if _body != null else arena.center) - arena.center) / ART
		_play("eruption", -5.0, 1.0)
	if _blast_t >= 0.0:
		_blast_t += step
		var grow := minf(1.0, _blast_t / 0.55)
		var after := clampf(1.0 - (_blast_t - 0.55) / 1.3, 0.0, 1.0)
		if _blast_t > 1.85:
			_blast_t = -1.0
			mat.set_shader_parameter("blast", Vector4(0, 0, -1, 0))
		else:
			mat.set_shader_parameter("blast", Vector4(_blast_at.x, _blast_at.y, 900.0 if grow >= 1.0 else ceilf(grow * 6.0) / 6.0 * 860.0, ceilf(after * 5.0) / 5.0))
	n = int(mech.get("suns"))
	if n != _suns:
		_suns = n
		_scorch_t = 0.0
	if _scorch_t >= 0.0:
		_scorch_t += step
		if _scorch_t > 0.5:
			_scorch_t = -1.0
			mat.set_shader_parameter("scorch", -1.0)
		else:
			mat.set_shader_parameter("scorch", ceilf(_scorch_t / 0.5 * 5.0) / 5.0 * 430.0)


func _body_now() -> void:
	if _body == null or not is_instance_valid(_body):
		_body = get_tree().get_first_node_in_group("gym_member") as Node2D


## Brasa do renascimento: esconde o corpo dele, mostra o monte e conta o tempo nas penas em volta.
func _ember(step: float) -> void:
	var left := float(mech.get("ember"))
	var on := left > 0.0 and not hold
	_body_now()
	var alive := _body != null and is_instance_valid(_body)
	if on and alive:
		var hp := float(_body.get("hp"))
		if not _ember_on:
			_ember_hp = hp
			_play("ember_drop", -4.0, 0.8)
		if hp < _ember_hp - 0.5:
			_ember_flash = 0.17
			_play("ember_pluck", -9.0, 0.9 + 0.5 * PmdHash.unit(_beat, 3, 943))
		_ember_hp = hp
		_reborn_at = _body.global_position
		_ember_fx.global_position = _reborn_at
		_sprite_shown(false)
		var lit := int((1.0 - left / maxf(0.1, float(mech.get("_ember_s")))) * float(TICKS))
		if lit != _ticks_lit:
			_ticks_lit = lit
			_play("ring_clink", -12.0, 0.8 + 0.05 * float(lit))
	elif _ember_on:
		_sprite_shown(true)
		if alive and float(_body.get("hp")) > 0.0 and _end == 0:
			_reborn_t = 0.0
			_play("relight", -3.0, 1.0)
			_play("wing_burst", -4.0, 1.0)
	_ember_on = on and alive
	_ember_flash = maxf(0.0, _ember_flash - step)
	if _reborn_t >= 0.0:
		_reborn_t += step
		if _reborn_t > 0.7:
			_reborn_t = -1.0
	_ember_fx.visible = _ember_on or _reborn_t >= 0.0
	if _ember_fx.visible:
		_ember_fx.queue_redraw()


func _sprite_shown(on: bool) -> void:
	if _body == null or not is_instance_valid(_body):
		return
	var sprite := _body.get_node_or_null("Sprite") as CanvasItem
	if sprite != null and sprite.visible != on:
		sprite.visible = on


func _play(sound: String, db: float, pitch: float) -> void:
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = _bank.get_stream(sound)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## Embaixo de quem anda: o chão de cada encaixe.
func _draw_floor_fx() -> void:
	var boxes: Array = mech.get("col_box")
	var size := Vector2.ONE * SOCK * ART
	for i in _blocks.size():
		var key := _col_key[i] >> 2
		var cold := (_col_key[i] & 1) == 1
		var frame := -1
		match key:
			WARN_A, WARN_B, WARN_C:
				frame = key - WARN_A
			UP:
				frame = 4 if cold else 3
			PLUG:
				frame = 5
			_:
				if _plug[i] > 0.0:
					frame = 5 if _plug[i] > PLUG_S - 1.2 else 6
		if frame >= 0:
			_floor_fx.draw_texture_rect_region(SOCKET, Rect2((boxes[i] as Rect2).get_center() - size * 0.5, size), Rect2(float(frame) * SOCK, 0, SOCK, SOCK))
	for n in _print_n:
		var i := (_print_at - 1 - n + PRINTS * 2) % PRINTS
		if not bool(mech.call("ashen", _prints[i])):
			continue
		var side := Vector2(-_print_dir[i].y, _print_dir[i].x) * (4.0 if (i & 1) == 0 else -4.0)
		var at := ((_prints[i] + side) / ART).round() * ART
		# o pó empurrado para trás (claro) e o buraco do pé (escuro)
		_floor_fx.draw_rect(Rect2(at - Vector2(2, 2) - (_print_dir[i] * 4.0).round(), Vector2(4, 4)), C_PRINT_RIM)
		_floor_fx.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), C_PRINT)
	if _end == 1:
		# os braseiros do portão da via acendem: o cume tem dono de novo
		var f := 4 + (_beat / 2) % 3
		for at in GATE_FIRES:
			_floor_fx.draw_texture_rect_region(BRAZIER, Rect2(arena.center + (at - Vector2(48, 58)) * ART, Vector2(96, 80) * ART), Rect2(float(f % 4) * 96.0, float(f / 4) * 80.0, 96, 80))


## A brasa: monte, penas do relógio, a mira de quem deve bater nela e o renascer.
func _draw_ember_fx() -> void:
	var o := Vector2(-EMB, -46.0 * ART)
	if _reborn_t >= 0.0:
		# as doze penas abrem em roda, em seis passos, e somem
		var k := int(_reborn_t / 0.7 * 6.0)
		for t in TICKS:
			if k >= 4 and (t + k) % 2 == 0:
				continue
			var q := (Vector2.from_angle(TAU * float(t) / float(TICKS) - PI * 0.5) * TICK_R * (1.0 + 0.55 * float(k)) / ART).round() * ART
			_ember_fx.draw_texture_rect_region(EMBER, Rect2(q + Vector2(-12, -24), Vector2(24, 32)), Rect2(12 + 12 * (k % 2), EMB * 3.0, 12, 16))
		return
	var max_hp := float(_body.get("max_hp")) * float(mech.get("_reborn_k")) if _body != null and is_instance_valid(_body) else 1.0
	var frac := clampf(_ember_hp / maxf(1.0, max_hp), 0.0, 1.0)
	var size := 0 if frac > 0.75 else (1 if frac > 0.5 else (2 if frac > 0.25 else 3))
	var row := 2 if _ember_flash > 0.0 else (_beat / 3) % 2
	_ember_fx.draw_texture_rect_region(EMBER, Rect2(o, Vector2.ONE * EMB * ART), Rect2(float(size) * EMB, float(row) * EMB, EMB, EMB))
	for t in TICKS:
		var q := (Vector2.from_angle(TAU * float(t) / float(TICKS) - PI * 0.5) * TICK_R / ART).round() * ART
		var lit := t < _ticks_lit
		var sx := 0 if not lit else 12 + 12 * ((_beat / 2 + t) % 2)
		_ember_fx.draw_texture_rect_region(EMBER, Rect2(q + Vector2(-12, -24), Vector2(24, 32)), Rect2(sx, EMB * 3.0, 12, 16))
	# mira: quatro cantos claros que fecham e abrem em passos (é para bater aqui)
	var gap := 4.0 * float((_beat / 3) % 2)
	var half := Vector2(34.0 + gap, 30.0 + gap)
	var mid := Vector2(0, -20)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var c := mid + half * Vector2(sx, sy)
			_ember_fx.draw_rect(Rect2(minf(c.x, c.x - sx * 10.0), c.y - 1.0, 10, 2), C_MARK)
			_ember_fx.draw_rect(Rect2(c.x - 1.0, minf(c.y, c.y - sy * 10.0), 2, 10), C_MARK)


## Por cima de tudo: fagulhas e cinza que sobem em passos, presas à vista; na vitória, as penas dele caindo.
func _draw_over_fx() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var top := cam.get_screen_center_position() - MOTE_BOX * 0.5
	var heat := maxf(burn, 0.7 if _end == 2 else 0.0)
	if _end == 1:
		heat *= 1.0 - _cool
	var n := 6 + int(float(MOTES - 6) * clampf(heat, 0.0, 1.0))
	var t := float(_beat)
	for k in n:
		var rise := Vector2(1.0 + float(k % 3), -(3.0 + float(k % 4)))
		var p := (_motes[k] + rise * t).posmodv(MOTE_BOX)
		var at := ((top + p) / ART).round() * ART
		if k % 3 == 0:
			_over_fx.draw_rect(Rect2(at, Vector2(2, 2)), C_FLAKE)
		else:
			_over_fx.draw_rect(Rect2(at, Vector2(2, 2) if k % 4 != 0 else Vector2(2, 4)), C_MOTE if (k + _beat / 4) % 3 != 0 else C_MOTE_HI)
	if _end == 1:
		# O desfecho cabe no primeiro meio segundo (a tela de fim cobre o resto): as penas dele estouram em roda de onde
		# ele caiu, em cinco degraus, e ficam no chão.
		var u := minf(1.0, ceilf(_end_t / 0.42 * 5.0) / 5.0)
		var out := 1.0 - (1.0 - u) * (1.0 - u)
		for k in PLUMES:
			var f := 4 if u >= 1.0 else (_beat + k) % 4
			var at := ((_reborn_at + _plume_to[k] * out - Vector2(0, 46.0 * sin(u * PI))) / ART).round() * ART
			_over_fx.draw_texture_rect_region(BITS, Rect2(at - Vector2.ONE * BIT, Vector2.ONE * BIT * ART), Rect2(float(f) * BIT, 0, BIT, BIT))
