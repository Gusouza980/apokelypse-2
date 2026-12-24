extends GymIntro

## Entrada do Zapdos como chefe final da Usina, "O coração da rede" (roteiro em
## docs/plans/2026-12-23-zapdos-usina-entrada.md, S1f). Entra no lugar do cartão dos líderes só nos finais `legend` cuja
## mecânica é `plant` (GymBattle._start_intro carrega scripts/intro_<mecânica>.gd); mesma API do cartão: `play`, `skip`,
## `playing` e o sinal `finished`. Nada da cena da fenda (zapdos_intro.gd) é usado.
## A árvore está parada (GymBattle), então nada fere: a mecânica não tica. A cena é função de `_t`; pular cai no fim.
## Batidas: as luzes caem; a câmera sobe ao ninho; os quatro alimentadores respondem (aceso = gerador religado na run) e o
## rodapé conta; os olhos abrem; as asas abrem e a placa do nome bate; a regra é mostrada uma vez (cabo em aviso, choque,
## pilar carregado); o Zapdos voa para o poleiro e a câmera volta ao jogador.
## Pixel art: câmera no zoom da partida, em px inteiros; clarões e faixas em degraus; nada de brilho suave.
## No fim devolve câmera, escuridão, piso e pilares como estavam. O Zapdos da cena fica no poleiro até o de verdade
## nascer (GymBattle.member_spawned, 0,6 s depois) e então sai.

const Cam := preload("res://scripts/camera_follow.gd")
const AUDIO := "res://assets/audio/zapdos/%s.wav"
const END := 9.4
const T_PAN := 0.7
const T_GEN := 1.9 ## o primeiro alimentador; os outros a cada GEN_GAP
const GEN_GAP := 0.4
const GEN_RUN := 0.55 ## s do pulso, da beira da tela ao ninho
const T_TALLY := 3.6
const T_EYES := 4.1
const T_WAKE := 4.8
const T_RULE := 6.3
const T_SHOCK := 7.2
const T_PILLAR := 7.7
const T_FLY := 8.3
const T_BACK := 8.5
const DARK := 0.9
const BAR := 48.0
const NEST_SHOT := Vector2(0, 30) ## enquadramento do ninho, a partir do centro
const PATH_FROM := 640.0 ## px do centro em que o pulso entra (fora do quadro)
const PATH_DOTS := 56
const ORDER: Array[int] = [2, 3, 0, 1] ## geradores em volta: NO, NE, SE, SO
const DEX := 145
const ASLEEP_FRAME := 3 ## Idle, de frente, asas fechadas
const INK := Color("04060d")
const C_LIVE := Color("ffe04f")
const C_HOT := Color("fffbd2")
const C_DEAD := Color("8a1f16")
const C_OFF := Color("2a2f2c")
const C_SHADE := Color(0.06, 0.08, 0.13)
## (instante, som, dB, tom)
const SOUNDS: Array[Array] = [
	[0.02, "power_down", -6.0, 1.0], [T_TALLY, "emblem", -8.0, 1.0], [T_EYES, "static", -10.0, 1.0],
	[T_WAKE, "wing_snap", -2.0, 1.0], [T_WAKE + 0.1, "zapdos_cry", 0.0, 1.0], [T_RULE, "thread", -6.0, 1.0],
	[T_SHOCK, "arc_snap", -3.0, 1.0], [T_PILLAR, "lamp_on", -3.0, 0.8], [T_FLY, "flyby", -5.0, 1.0],
]

var _battle: GymBattle
var _arena: GymArena
var _mech: Node
var _art: PlantArenaArt
var _player: Node2D
var _camera: Camera2D
var _air: Node
var _air_mode := Node.PROCESS_MODE_INHERIT
var _cam_mode := Node.PROCESS_MODE_INHERIT
var _actor: Node2D
var _sprite: PmdSprite
var _fx: Node2D
var _cable := -1
var _pillar := -1
var _dark_lit := 0.3
var _cut := 0.06
var _bank := Kit.Bank.new(AUDIO)
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _hum: AudioStreamPlayer
var _shown := PackedByteArray([0, 0, 0, 0])
var _awake := false
var _feet := Vector2.ZERO
var _lift := 0.0


func play(g: Gyms.Gym) -> void:
	gym = g
	_battle = get_tree().get_first_node_in_group("gym_fight") as GymBattle
	_arena = _battle.arena
	_mech = _arena.mechanic
	_art = _mech.get("art") as PlantArenaArt
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_dark_lit = float(g.arena_cfg.get("dark", 0.3))
	_cut = float(g.arena_cfg.get("energy_cut", 0.06))
	_air = get_tree().get_first_node_in_group("atmosphere")
	if _air != null:
		_air_mode = _air.process_mode
		_air.process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = _player.get_node_or_null("Camera") as Camera2D
	if _camera != null:
		_cam_mode = _camera.process_mode
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_camera.top_level = true
	# A canaleta de baixo do quadrado de dentro (entre os pilares dos geradores 0 e 1) mostra a regra, ao lado do jogador.
	_pillar = _art.inner[1]
	var ca: PackedInt32Array = _mech.get("cable_a")
	var cb: PackedInt32Array = _mech.get("cable_b")
	for e in ca.size():
		if (ca[e] == _art.inner[0] and cb[e] == _pillar) or (cb[e] == _art.inner[0] and ca[e] == _pillar):
			_cable = e
	for i in 8:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_hum = Kit.sfx_player(self, "Hum")
	_hum.stream = _bank.looped("hum")
	_hum.volume_db = -14.0
	_make_actor()
	_battle.member_spawned.connect(_on_boss_in)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t = 0.0
	_len = END
	_on = true
	visible = true
	_fit()
	_apply(-1.0, 0.0)
	queue_redraw()


func skip() -> void:
	if _on:
		_t = maxf(_t, END)


func _process(delta: float) -> void:
	if _actor != null and is_instance_valid(_actor) and _awake:
		_sprite.advance(delta)
	if not _on:
		return
	_fit()
	var prev := _t
	_t += delta
	if _t >= END:
		_finish()
		return
	_apply(prev, _t)
	queue_redraw()


# ---------------------------------------------------------------- relógio

## Instante em que o alimentador do gerador `g` responde.
func _gen_t(g: int) -> float:
	return T_GEN + GEN_GAP * float(ORDER.find(g))


func _apply(prev: float, now: float) -> void:
	for cue in SOUNDS:
		if prev < float(cue[0]) and now >= float(cue[0]):
			_play(str(cue[1]), float(cue[2]), float(cue[3]))
	if prev < T_PAN and now >= T_PAN:
		_hum.play()
	# Luz: breu até a câmera voltar.
	if _air != null:
		_air.set("dark_goal", DARK if now < T_BACK else _dark_lit)
	# Alimentadores: o piso acende o que já chegou ao ninho.
	var arrived := 0
	for k in 4:
		var g := ORDER[k]
		var at := T_GEN + GEN_GAP * float(k)
		var lit := _art.gen_lit[g] == 1
		if prev < at and now >= at:
			if lit:
				_play("lamp_on", -5.0, 1.0 + 0.1 * float(k))
				_play("charge_run", -8.0, 1.0 + 0.12 * float(k))
			else:
				_play("alarm_buzz", -16.0, 0.7)
		_shown[g] = 1 if lit and now >= at + GEN_RUN else 0
		arrived += _shown[g]
	var nest := float(arrived) / 4.0
	if now >= T_WAKE:
		nest = 1.0
	elif now >= T_EYES:
		nest = maxf(nest, 0.5)
	_art.show_grid(_shown, nest)
	_art.nest_light(230.0 if now >= T_WAKE else 70.0 + 36.0 * float(arrived) + (30.0 if now >= T_EYES else 0.0))
	# A regra, com o desenho de golpes da própria mecânica.
	if _cable >= 0:
		if now >= T_RULE and now < T_SHOCK:
			_mech.call("show_cable", _cable, T_SHOCK - now, 0.0)
		elif now >= T_SHOCK and now < T_PILLAR:
			_mech.call("show_cable", _cable, 0.0, T_PILLAR - now)
		else:
			_mech.call("show_cable", _cable, 0.0, 0.0)
		_mech.call("show_pillar", _pillar, now >= T_PILLAR and now < T_BACK)
	if prev < T_WAKE and now >= T_WAKE:
		_awake = true
		_sprite.loop("Idle", 1.0)
		_sprite.set_pose(Vector2.ZERO, Vector2.ONE)
	if prev < T_FLY and now >= T_FLY:
		_sprite.loop("Walk", 1.0)
	_drive_actor(now)
	_drive_camera(now)
	_fx.queue_redraw()


func _drive_camera(now: float) -> void:
	if _camera == null:
		return
	var home := _player.global_position
	var nest := _arena.center + NEST_SHOT
	var u := Kit.smooth((now - T_PAN) / 1.1) if now < T_BACK else 1.0 - Kit.smooth((now - T_BACK) / (END - T_BACK - 0.1))
	_camera.global_position = home.lerp(nest, u).round()
	# Tranco das asas: 4 px que somem em três degraus.
	var k := floorf(clampf(1.0 - (now - T_WAKE) / 0.3, 0.0, 1.0) * 3.0) / 3.0 if now >= T_WAKE else 0.0
	_camera.offset = Vector2(4.0 if int(now * 30.0) % 2 == 0 else -4.0, 2.0) * k


# ---------------------------------------------------------------- o Zapdos da cena

func _make_actor() -> void:
	_actor = Node2D.new()
	_actor.name = "IntroZapdos"
	_actor.z_as_relative = false
	_actor.z_index = 6 # acima da escuridão: a cena controla o que se vê dele
	_actor.process_mode = Node.PROCESS_MODE_ALWAYS
	_arena.add_child(_actor)
	_fx = Node2D.new()
	_fx.name = "IntroFx"
	_fx.z_as_relative = false
	_fx.z_index = 5
	_fx.draw.connect(_draw_fx)
	_arena.add_child(_fx)
	_sprite = PmdSprite.new()
	_sprite.name = "Sprite"
	_actor.add_child(_sprite)
	var book: Dictionary = (_battle.get("_books") as Dictionary).get(DEX, {})
	_sprite.use_line(DEX, book)
	_sprite.art_mul = gym.team[0].scale
	_sprite.loop("Idle", 1.0)
	_sprite.set("_frame", ASLEEP_FRAME)
	_sprite.call("_apply_frame")
	_sprite.set_pose(Vector2.ZERO, Vector2(1.0, 0.92)) # encolhido no ninho
	var eyes := Node2D.new()
	eyes.name = "Eyes"
	eyes.draw.connect(_draw_eyes.bind(eyes))
	_actor.add_child(eyes)


func _drive_actor(now: float) -> void:
	var nest := _arena.center + Vector2(0, 38)
	var perch := _arena.center + Vector2(gym.enter * GymBattle.TILE)
	_feet = nest
	_lift = 0.0
	if now >= T_WAKE:
		_lift = floorf(Kit.ease_out((now - T_WAKE) / 0.5) * 23.0) * 2.0
	if now >= T_FLY:
		var u := Kit.smooth((now - T_FLY) / 0.6)
		_feet = nest.lerp(perch, u)
		_lift = floorf(46.0 * (1.0 - u) + sin(u * PI) * 30.0)
	_actor.global_position = (_feet - Vector2(0, _lift)).round()
	# Vulto no breu; cada alimentador que chega clareia um degrau; cor inteira ao abrir as asas.
	var shown := float(_shown.count(1))
	var tone := C_SHADE.lerp(Color(0.32, 0.27, 0.12), shown / 4.0)
	if now >= T_EYES:
		tone = tone.lerp(Color(0.5, 0.42, 0.16), 0.5)
	if now >= T_WAKE:
		tone = Color.WHITE if now >= T_WAKE + 0.1 else C_HOT
	_sprite.modulate = tone
	_actor.get_node("Eyes").queue_redraw()


## Os olhos no escuro: fenda de 1 px e depois abertos (posição dos olhos no quadro de frente do sprite).
func _draw_eyes(on: Node2D) -> void:
	if _t < T_EYES or _t >= T_WAKE:
		return
	var px := 2.0 * gym.team[0].scale
	var open := _t >= T_EYES + 0.18 and not (_t > T_EYES + 0.42 and _t < T_EYES + 0.5)
	for x: float in [-1.5, 3.5]:
		var at := Vector2(x * px, -26.5 * px * 0.92)
		on.draw_rect(Rect2(at + Vector2(-px, -px if open else 0.0), Vector2(px * 2.0, px * 2.0 if open else px * 0.5)), C_HOT)
		if open:
			on.draw_rect(Rect2(at + Vector2(-px, px), Vector2(px * 2.0, px * 0.5)), C_LIVE)


func _on_boss_in(_index: int, _body: Node2D) -> void:
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null


# ---------------------------------------------------------------- por cima do breu, no mundo

## A corrente de cada gerador religado correndo para o ninho (pontos de 4 px ao longo do feixe e do fio solto), o estalo
## vermelho dos desligados, a sombra do Zapdos e as faíscas dele.
func _draw_fx() -> void:
	if not _on:
		return
	var o := _fx.global_position
	var beat := int(_t * 12.0)
	if _t < T_BACK:
		for g in 4:
			var at := _gen_t(g)
			if _t < at:
				continue
			if _art.gen_lit[g] == 0:
				if _t < at + 0.34 and int((_t - at) * 12.0) % 2 == 0:
					var p: Vector2 = (_mech.get("pillar_at") as PackedVector2Array)[_art.inner[g]]
					_fx.draw_rect(Rect2(p - o + Vector2(14, 14), Vector2(8, 8)), C_DEAD)
					_fx.draw_rect(Rect2(p - o + Vector2(16, 16), Vector2(4, 4)), Color("ff5a3a"))
				continue
			var u := clampf((_t - at) / GEN_RUN, 0.0, 1.0)
			var head := int(u * float(PATH_DOTS))
			for k in head + 1:
				if k < head - 5 and (k + beat) % 3 != 0:
					continue # atrás da cabeça fica um tracejado que corre
				var q := _art.path_point(g, float(k) / float(PATH_DOTS), PATH_FROM) - o
				var big := k >= head - 1 and u < 1.0
				_fx.draw_rect(Rect2(q - (Vector2(4, 4) if big else Vector2(2, 2)), Vector2(8, 8) if big else Vector2(4, 4)), C_HOT if k >= head - 2 else C_LIVE)
	# Sombra em degraus sob o Zapdos que voa.
	if _lift > 0.0:
		var c := _feet - o
		for row in 3:
			var w := 44.0 - float(row) * 12.0 - floorf(_lift / 12.0) * 2.0
			_fx.draw_rect(Rect2(c + Vector2(-w, -6.0 + float(row) * 4.0 - (8.0 if row == 2 else 0.0)), Vector2(w * 2.0, 4.0)), Color(0.0, 0.0, 0.02, 0.55))
	# Faíscas que sobem pelas penas quando os olhos abrem (zigue-zague de pixel, um desenho por passo).
	if _t >= T_EYES and _t < T_WAKE + 0.5:
		for k in 5:
			var sx := float(PmdHash.unit(k, beat, 77) * 120.0 - 60.0)
			var base := _feet - o + Vector2(roundf(sx / 2.0) * 2.0, -20.0 - floorf(PmdHash.unit(k, beat, 78) * 50.0) * 2.0)
			for s in 4:
				_fx.draw_rect(Rect2(base + Vector2(4.0 if s % 2 == 0 else 0.0, -float(s) * 4.0), Vector2(4, 4)), C_HOT if s < 2 else C_LIVE)


# ---------------------------------------------------------------- sons

func _play(sound: String, db: float, pitch: float) -> void:
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = _bank.get_stream(sound)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# ---------------------------------------------------------------- fim

func _finish() -> void:
	_on = false
	visible = false
	_t = END
	if _cable >= 0:
		_mech.call("show_cable", _cable, 0.0, 0.0)
		_mech.call("show_pillar", _pillar, false)
	_art.show_grid(_art.gen_lit.duplicate(), 1.0)
	_art.nest_light(120.0)
	if _air != null:
		_air.set("dark_goal", _dark_lit)
		_air.process_mode = _air_mode
	if _camera != null:
		_camera.offset = Vector2.ZERO
		_camera.top_level = false
		_camera.position = Vector2.ZERO
		_camera.process_mode = _cam_mode
	_hum.stop()
	for p in _sfx:
		if p.playing and p.stream != _bank.get_stream("zapdos_cry"):
			p.stop()
	if _fx != null:
		_fx.queue_free()
		_fx = null
	# O Zapdos da cena espera no poleiro, já desperto, até o de verdade nascer.
	if _actor != null and is_instance_valid(_actor):
		_awake = true
		_sprite.loop("Idle", 1.0)
		_sprite.set_pose(Vector2.ZERO, Vector2.ONE)
		_sprite.modulate = Color.WHITE
		_actor.global_position = _arena.center + Vector2(gym.enter * GymBattle.TILE)
		_actor.z_index = 1
	finished.emit()


# ---------------------------------------------------------------- por cima da tela

func _draw() -> void:
	if gym == null or not _on:
		return
	var view := size
	var k := maxf(1.0, floorf(minf(view.x / STAGE.x, view.y / STAGE.y)))
	# Faixas de cinema, em degraus.
	var open := 1.0 - floorf(Kit.ease_out(_t / 0.5) * 6.0) / 6.0 if _t < T_BACK else floorf(clampf((_t - T_BACK) / 0.6, 0.0, 1.0) * 6.0) / 6.0
	var bar := BAR * k * (1.0 - open)
	draw_rect(Rect2(0, 0, view.x, bar), INK)
	draw_rect(Rect2(0, view.y - bar, view.x, bar), INK)
	draw_rect(Rect2(0, bar, view.x, 2.0 * k), C_LIVE.darkened(0.6))
	draw_rect(Rect2(0, view.y - bar - 2.0 * k, view.x, 2.0 * k), C_LIVE.darkened(0.6))
	# Clarão das asas: dois quadros cheios e três degraus.
	if _t >= T_WAKE and _t < T_WAKE + 0.24:
		var f := int((_t - T_WAKE) * 30.0)
		draw_rect(Rect2(Vector2.ZERO, view), Color(C_HOT, [1.0, 1.0, 0.7, 0.45, 0.3, 0.18, 0.08][mini(f, 6)]))
	var font: Font = UiStyle.bold
	var mid := Vector2(view.x * 0.5, view.y - bar * 0.5)
	if _t >= T_GEN - 0.2 and _t < T_RULE:
		_draw_tally(font, mid, k)
	elif _t >= T_RULE and _t < T_BACK + 0.3:
		var parts := gym.arena_text.split(". ")
		var line := gym.rule.text if _t < T_PILLAR else parts[parts.size() - 1]
		line = line.trim_suffix(".").to_upper()
		var lit := _t >= T_SHOCK and _t < T_PILLAR
		_center(font, mid + Vector2(0, 6.0 * k), line, int(16 * k), C_HOT if lit or (_t >= T_PILLAR and int(_t * 8.0) % 2 == 0) else C_LIVE)
	if _t >= T_WAKE + 0.1 and _t < T_RULE:
		_draw_plate(font, view, bar, k)
	if _t > Kit.SKIP_AFTER and _t < T_BACK:
		Kit.text(self, Kit.SKIP_HINT, Vector2(view.x - 110.0 * k, bar * 0.5 + 5.0 * k), int(13 * k), Color(UiStyle.TEXT, 0.6))


## Rodapé: quatro lâmpadas na ordem em que os alimentadores respondem e, fechada a conta, o que ela vale.
func _draw_tally(font: Font, mid: Vector2, k: float) -> void:
	var n := _art.lit_count()
	var done := _t >= T_TALLY
	var text := "GERADORES"
	var tail := ""
	if done:
		tail = "%d/4 · ZAPDOS −%d%% DE VIDA" % [n, roundi(_cut * 100.0 * float(n))] if n > 0 else "0/4 · ZAPDOS INTEIRO"
	var fs := int(16 * k)
	var w0 := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w1 := font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var lamps := 4.0 * 22.0 * k
	var x := roundf(mid.x - (w0 + lamps + w1 + 28.0 * k) * 0.5)
	var y := roundf(mid.y + 6.0 * k)
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.MUTED)
	x += w0 + 14.0 * k
	for i in 4:
		var g := ORDER[i]
		var box := Rect2(x + float(i) * 22.0 * k, y - 13.0 * k, 14.0 * k, 14.0 * k)
		var col := C_OFF
		if _t >= _gen_t(g):
			col = C_LIVE if _art.gen_lit[g] == 1 else C_DEAD
		draw_rect(box.grow(2.0 * k), INK)
		draw_rect(box.grow(2.0 * k), UiStyle.MUTED.darkened(0.5), false, 2.0 * k)
		draw_rect(box, col)
		if col == C_LIVE:
			draw_rect(Rect2(box.position + Vector2(2, 2) * k, Vector2(6, 4) * k), C_HOT)
	x += lamps + 14.0 * k
	if done:
		draw_string(font, Vector2(x, y), tail, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_HOT if _t < T_TALLY + 0.12 else C_LIVE)


## Placa de aviso aparafusada com o nome: cai em três degraus, com faixa de perigo em cima e embaixo.
func _draw_plate(font: Font, view: Vector2, bar: float, k: float) -> void:
	var since := _t - (T_WAKE + 0.1)
	var drop := (3.0 - minf(3.0, floorf(since * 30.0))) * -10.0 * k
	var out := maxf(0.0, floorf((_t - (T_RULE - 0.15)) * 30.0)) * 14.0 * k
	var w := 500.0 * k
	var h := 118.0 * k
	var at := Vector2(roundf((view.x - w) * 0.5), roundf(view.y - bar - h - 26.0 * k + drop + out))
	draw_rect(Rect2(at + Vector2(6, 6) * k, Vector2(w, h)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at, Vector2(w, h)), Color("0d1416"))
	draw_rect(Rect2(at, Vector2(w, h)), INK, false, 4.0 * k)
	for edge in 2:
		var y := at.y + (6.0 * k if edge == 0 else h - 18.0 * k)
		var n := int(w / (16.0 * k)) - 1
		for i in n:
			if i % 2 == 0:
				draw_rect(Rect2(at.x + 8.0 * k + float(i) * 16.0 * k, y, 16.0 * k, 12.0 * k), C_LIVE.darkened(0.15))
	for c: Vector2 in [Vector2(12, 26), Vector2(w / k - 16.0, 26), Vector2(12, h / k - 30.0), Vector2(w / k - 16.0, h / k - 30.0)]:
		draw_rect(Rect2(at + c * k, Vector2(4, 4) * k), UiStyle.MUTED)
	var name := gym.leader.to_upper()
	var fs := int(64 * k)
	_center(font, Vector2(view.x * 0.5 + 4.0 * k, at.y + 74.0 * k), name, fs, INK)
	_center(font, Vector2(view.x * 0.5, at.y + 70.0 * k), name, fs, C_HOT if since < 0.1 else C_LIVE)
	_center(font, Vector2(view.x * 0.5, at.y + 94.0 * k), gym.title.to_upper(), int(16 * k), UiStyle.TEXT)


func _center(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(roundf(at.x - w * 0.5), roundf(at.y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
