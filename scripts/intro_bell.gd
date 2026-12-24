extends GymIntro

## Entrada do Ho-Oh no alto da Torre Sino, "O arco-íris volta à torre" (roteiro em docs/plans/2026-12-24-johto.md, "J13 (entrada e
## arena)"). Entra no lugar do cartão dos líderes (GymBattle._start_intro carrega scripts/intro_<mecânica>.gd); mesma API: `play`,
## `skip`, `playing` e o sinal `finished`. É uma aparição, não um ataque: nada escurece, nada queima, nada treme.
## Planos:
## 1. O terraço, a pedra ainda sem cor. Os seis sinos tocam sozinhos, um depois do outro, em roda.
## 2. A câmera sobe até a beira norte: os três Grandes Sinos da torre. Os que o jogador acordou no mapa (BellSong.woken) respondem, um
##    a um; os outros ficam parados e cinzentos. Longe, a Torre Queimada sai das nuvens: de trás dela sobe um risco de ouro, que cruza
##    o céu deixando um fio das sete cores; nas janelas da ruína três luzes acordam, e as três bestas saem correndo sobre as nuvens.
## 3. A câmera desce. A Asa Arco-Íris cai, balançando, no sol de bronze do meio; onde ela toca o arco-íris nasce no piso, um anel de
##    cada vez, do vermelho ao violeta, uma nota de sino para cada cor.
## 4. Ele desce no lugar dele quando o violeta chega à beira, as folhas se abrem em roda e um arco das sete cores sobe atrás dele. Placa.
## A árvore está parada (GymBattle): nada fere. A cena é função de `_t`; pular cai no fim. Pixel art: câmera no zoom da partida, em px
## inteiros; nenhum sprite muda de tamanho; nada pisca nem clareia a tela. No fim devolve câmera, painel e tiros, tira o que é da cena
## e assenta o piso no estado da luta (`BellArenaArt.settle`). O ator fica no lugar até o Ho-Oh de verdade nascer (member_spawned).

const TOP := preload("res://assets/arena/bell/top.png")
## Carregados com o script (BellArenaArt.warm o segura desde a abertura do mapa): nenhum som é lido do disco no meio da cena.
const SOUNDS := {
	"sfx/temple_bell_0": preload("res://assets/audio/sfx/temple_bell_0.wav"), "sfx/shiny_0": preload("res://assets/audio/sfx/shiny_0.wav"),
	"sfx/legend_0": preload("res://assets/audio/sfx/legend_0.wav"), "weather/bell_far": preload("res://assets/audio/weather/bell_far.wav"),
	"mew/wind_leaves": preload("res://assets/audio/mew/wind_leaves.wav"), "mew/fall": preload("res://assets/audio/mew/fall.wav"),
	"mew/reveal": preload("res://assets/audio/mew/reveal.wav"), "moltres/flyby": preload("res://assets/audio/moltres/flyby.wav"),
	"moltres/wing_burst": preload("res://assets/audio/moltres/wing_burst.wav"), "moltres/leaves": preload("res://assets/audio/moltres/leaves.wav"),
	"articuno/eye_glint": preload("res://assets/audio/articuno/eye_glint.wav"),
}
const END := 12.2
const BAR := 20.0
const INK := Color("120c12")
const PAPER := Color("fff8e2")
const GOLD := Color("f0cb62")
const DEX := 250
const SHOT_MID := Vector2(0, -40) ## plano 1, a partir do centro
const SHOT_NORTH := Vector2(-90, -700) ## plano 2
const SHOT_WING := Vector2(0, -120) ## plano 3
const SHOT_HIM := Vector2(0, -290) ## plano 4 ## planos 3 e 4
const T_BELLS := 0.6
const BELL_GAP := 0.24
const T_NORTH := 2.0
const T_GREAT := 3.2
const GREAT_GAP := 0.5
const T_BIRD := 3.5
const BIRD_S := 1.8
const T_BEASTS := 4.1
const BEAST_RUN := 4.5
const BEAST_S := 2.4
const T_SOUTH := 5.3
const T_WING := 6.3
const T_BLOOM := 7.3
const RING_GAP := 0.26
const T_DESCEND := 8.3
const T_LAND := 9.5
const T_PLATE := 9.7
const PLATE_S := 1.5
const T_BACK := 10.7
const FALL_FROM := 420.0 ## px acima do poleiro de onde ele vem
const WING_FROM := 340.0
const ARCH_R := 196.0
const NOTES: Array[float] = [1.0, 1.122, 1.26, 1.335, 1.498, 1.682, 1.888]
const BEAST_TINT: Array[Color] = [Color("fff2a0"), Color("ff8a5a"), Color("a8e4ff")]

var beats := PackedStringArray() ## o que já aconteceu (checks)
var tolls := 0 ## Grandes Sinos que responderam

var _battle: GymBattle
var _arena: GymArena
var _mech: Node
var _art: BellArenaArt
var _player: Node2D
var _camera: Camera2D
var _cam_mode := Node.PROCESS_MODE_INHERIT
var _perch := Vector2.ZERO
var _actor: Node2D
var _sprite: PmdSprite
var _lift := 0.0
var _sky: Node2D ## sobre o piso, atrás das peças
var _ground: Node2D ## sombra dele
var _back: Node2D ## o arco, no chão atrás dele e dos sinos
var _fx: Node2D ## por cima de quem anda
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _shots: CanvasItem
var _hud: CanvasLayer ## o painel dos sinos: escondido durante a cena
var _shots_seen := true
var _warm: LegendHazardArt ## aquecimento dos perigos do chefe; solto no fim


func play(g: Gyms.Gym) -> void:
	gym = g
	_battle = get_tree().get_first_node_in_group("gym_fight") as GymBattle
	_arena = _battle.arena
	_mech = _arena.mechanic
	_art = _mech.get("art") as BellArenaArt
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_perch = _arena.center + Vector2(gym.enter * GymBattle.TILE)
	_art.stage()
	var run := get_tree().get_first_node_in_group("run")
	_shots = run.get_parent().get_node_or_null("ShotSystem") as CanvasItem if run != null and run.get_parent() != null else null
	if _shots != null:
		_shots_seen = _shots.visible
		_shots.visible = false
	_hud = _mech.get_node_or_null("BellHud") as CanvasLayer
	if _hud != null:
		_hud.visible = false
	_camera = _player.get_node_or_null("Camera") as Camera2D
	if _camera != null:
		_cam_mode = _camera.process_mode
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_camera.top_level = true
	for i in 8:
		_sfx.append(Kit.sfx_player(self, "Sfx%d" % i))
	_sky = _layer("IntroSky", -2, _draw_sky)
	_ground = _layer("IntroGround", -1, _draw_ground)
	_back = _layer("IntroArch", -1, _draw_arch)
	_fx = _layer("IntroFx", 4, _draw_fx)
	_actor = Node2D.new()
	_actor.name = "IntroBird"
	_actor.z_as_relative = false
	_actor.z_index = 3
	_actor.process_mode = Node.PROCESS_MODE_ALWAYS
	_actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite = PmdSprite.new()
	_sprite.name = "Sprite"
	_actor.add_child(_sprite)
	_sprite.use_line(DEX, SiteEvent.book(DEX))
	_sprite.art_mul = gym.team[0].scale
	_sprite.facing = 0
	_sprite.loop("Walk", 1.0)
	_actor.visible = false
	_arena.add_child(_actor)
	_battle.member_spawned.connect(_on_boss_in)
	# O Ho-Oh nasce com os perigos comuns do GymMon (GymHazards), que compilam as famílias de shader deles no 1º desenho: ~180 ms de
	# quadro travado no nascimento. Aqui, com o jogo parado e no corte para a cena, as mesmas famílias são aquecidas antes (como o
	# cartão da Liga faz em GymBattle._start_intro).
	_warm = LegendHazardArt.new()
	_warm.set_elite_stage(0)
	_warm.prewarm(self, GymMon.kit_families(gym.team[0], GymMon.leader_stage(gym.team[0])))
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
		_t = maxf(_t, _len)


func _process(delta: float) -> void:
	if _actor != null and is_instance_valid(_actor):
		_sprite.advance(delta)
	if not _on:
		return
	_fit()
	var prev := _t
	_t += delta
	if _t >= _len:
		_finish()
		return
	_apply(prev, _t)
	queue_redraw()


# ---------------------------------------------------------------- relógio

func _cue(prev: float, now: float, at: float, beat := "") -> bool:
	if prev < at and now >= at:
		if beat != "":
			beats.append(beat)
		return true
	return false


func _apply(prev: float, now: float) -> void:
	# Plano 1: os seis sinos tocam sozinhos, em roda.
	for i in 6:
		if _cue(prev, now, T_BELLS + BELL_GAP * float(i), "bells" if i == 5 else ""):
			_art.self_ring(i, 1.1)
			_play("sfx/temple_bell_0", -11.0, [1.0, 1.26, 1.498, 2.0, 1.682, 1.335][i])
	if _cue(prev, now, T_NORTH, "north"):
		_play("mew/wind_leaves", -10.0, 0.9)
	_art.wind = 1.0 if now >= T_NORTH and now < T_NORTH + 1.6 else (1.0 if now >= T_LAND and now < T_LAND + 1.2 else 0.0)
	# Plano 2: os Grandes Sinos acordados respondem; os outros ficam calados.
	for i in 3:
		if _cue(prev, now, T_GREAT + GREAT_GAP * float(i), "great" if i == 0 else ""):
			if _art.toll(i, 1.5):
				tolls += 1
				_play("weather/bell_far", -3.0, 0.9 - 0.12 * float(i))
				_play("sfx/temple_bell_0", -9.0, 0.5 - 0.06 * float(i))
	if _cue(prev, now, T_BIRD, "bird"):
		_play("moltres/flyby", -14.0, 1.5)
		_play("articuno/eye_glint", -9.0, 1.0)
	for i in 3:
		if _cue(prev, now, T_BEASTS + 0.2 * float(i), "beasts" if i == 2 else ""):
			_play("sfx/shiny_0", -16.0, 0.8 + 0.2 * float(i))
	# Plano 3: a Asa cai no sol de bronze e o arco-íris nasce, anel por anel.
	if _cue(prev, now, T_WING, "wing"):
		_play("mew/fall", -12.0, 1.3)
	if _cue(prev, now, T_BLOOM):
		_play("mew/reveal", -9.0, 1.0)
	var born := 0
	for i in 7:
		if _cue(prev, now, T_BLOOM + RING_GAP * float(i), "bloom" if i == 6 else ""):
			_play("sfx/temple_bell_0", -8.0, NOTES[i])
		if now >= T_BLOOM + RING_GAP * float(i):
			born = i + 1
	_art.param("calm", 1.0 - float(born) / 7.0)
	_art.param("lit", float(born) if now < T_BACK else 0.0)
	_art.medal_lit = now >= T_BLOOM and now < T_BACK
	# Plano 4: ele desce.
	if _cue(prev, now, T_DESCEND, "descend"):
		_play("moltres/wing_burst", -9.0, 0.7)
	_actor.visible = now >= T_DESCEND
	_lift = FALL_FROM * (1.0 - Kit.ease_out((now - T_DESCEND) / (T_LAND - T_DESCEND)))
	_lift = floorf(_lift * 0.5) * 2.0
	_actor.global_position = _perch.round() - Vector2(0, _lift)
	if _cue(prev, now, T_LAND, "land"):
		_sprite.play("Shoot", 1.0)
		_play("sfx/legend_0", -5.0, 1.0)
		_play("moltres/leaves", -8.0, 1.0)
		for i in 3:
			if _art.toll(i, 1.6):
				_play("weather/bell_far", -6.0, 0.9 - 0.12 * float(i))
	_frame(now)
	_sky.queue_redraw()
	_ground.queue_redraw()
	_back.queue_redraw()
	_fx.queue_redraw()


## Câmera: do jogador ao terraço, sobe ao norte, desce até ele e volta. Em px inteiros, sem tranco.
func _frame(now: float) -> void:
	if _camera == null:
		return
	var home := _player.global_position
	var c := _arena.center
	var at := home.lerp(c + SHOT_MID, Kit.smooth((now - 0.3) / 1.1))
	at = at.lerp(c + SHOT_NORTH, Kit.smooth((now - T_NORTH) / 1.3))
	at = at.lerp(c + SHOT_WING, Kit.smooth((now - T_SOUTH) / 1.2))
	at = at.lerp(c + SHOT_HIM, Kit.smooth((now - T_BLOOM - 0.5) / 1.1))
	at = at.lerp(home, Kit.smooth((now - T_BACK) / (_len - T_BACK - 0.15)))
	_camera.global_position = at.round()
	_camera.offset = Vector2.ZERO


func _layer(node_name: String, z: int, draw_fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.z_as_relative = false
	n.z_index = z
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.draw.connect(draw_fn)
	_arena.add_child(n)
	return n


func _on_boss_in(_index: int, _body: Node2D) -> void:
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null


# ---------------------------------------------------------------- desenho no mundo

static func _snap(p: Vector2) -> Vector2:
	return (p * 0.5).round() * 2.0


func _cell(on: CanvasItem, r: Rect2, frame: int, at: Vector2, tint := Color.WHITE) -> void:
	on.draw_texture_rect_region(TOP, Rect2(_snap(at) - r.size, r.size * 2.0), Rect2(r.position + Vector2(float(frame) * r.size.x, 0), r.size), tint)


## Onde o risco de ouro está no céu, `u` de 0 a 1: sai de trás da Torre Queimada e cruza para o leste.
func _bird_at(u: float) -> Vector2:
	return _arena.center + Vector2(lerpf(-424.0, 780.0, u), -896.0 - 76.0 * sin(u * PI))


## O céu do plano 2: o fio das sete cores, o risco de ouro, as janelas da ruína e as bestas sobre as nuvens.
func _draw_sky() -> void:
	if not _on or _t < T_BIRD - 0.1 or _t > T_SOUTH + 1.6:
		return
	var o := _sky.global_position
	var step := int(_t * 12.0)
	var u := clampf((_t - T_BIRD) / BIRD_S, 0.0, 1.0)
	var fade := floorf(clampf((_t - T_BIRD - BIRD_S) / 0.9, 0.0, 1.0) * 4.0) # o fio some em quatro degraus pontilhados
	var n := int(u * 64.0)
	for k in n:
		if fade > 0.0 and (k * 7 + step) % 4 < int(fade):
			continue
		var p := _snap(_bird_at(float(k) / 64.0) - o)
		for band in 7:
			_sky.draw_rect(Rect2(p + Vector2(0, float(band) * 2.0 - 6.0), Vector2(20, 2)), Color(BellArenaArt.SEVEN[band], 0.9))
	if u < 1.0 and _t >= T_BIRD:
		_cell(_sky, BellArenaArt.R_BIRD, (step / 2) % 2, _bird_at(u) - o)
		for k in 3: # o brilho dele, três pontos que ficam para trás
			if (step + k) % 3 != 0:
				_cell(_sky, BellArenaArt.R_SPARK, 2 - k, _bird_at(maxf(0.0, u - 0.02 * float(k + 1))) + Vector2(-10.0 * float(k), 14.0 - 8.0 * float(k)) - o)
	var far := _arena.center + BellArenaArt.FAR_AT
	for i in 3:
		var since := _t - (T_BEASTS + 0.2 * float(i))
		if since < 0.0:
			continue
		# A janela acende em dois degraus e fica.
		var w := far + BellArenaArt.FAR_WINDOWS[i] * 2.0 - o
		_sky.draw_rect(Rect2(w, Vector2(6, 8)), BEAST_TINT[i] if since > 0.12 else Color(BEAST_TINT[i], 0.5))
		if since < 0.5 and step % 2 == 0:
			_cell(_sky, BellArenaArt.R_SPARK, 1 + int(since * 4.0), w + Vector2(4, 4))
		# A besta corre sobre as nuvens, por trás dos Grandes Sinos.
		var run := (_t - BEAST_RUN - 0.22 * float(i)) / BEAST_S
		if run >= 0.0 and run <= 1.0:
			var a := deg_to_rad(lerpf(238.0, 318.0, run))
			var p := _arena.center + Vector2.from_angle(a) * (912.0 + 16.0 * float(i)) + Vector2(0, -4.0 * absf(sin(run * 40.0))) - o
			for k in 3: # o rastro, em pontilhado
				if (step + k) % 2 == 0:
					_sky.draw_rect(Rect2(_snap(p) + Vector2(-22.0 - 10.0 * float(k), 2.0), Vector2(6, 2)), Color(BEAST_TINT[i], 0.8 - 0.2 * float(k)))
			_cell(_sky, BellArenaArt.R_BEAST, i * 2 + (step / 2) % 2, p)


## A sombra dele: pequena lá no alto, inteira quando pousa. Em degraus.
func _draw_ground() -> void:
	if not _on or _actor == null or not _actor.visible:
		return
	var at := _perch.round() - _ground.global_position
	var w := 62.0 - floorf(_lift / 105.0) * 12.0
	for k in 3:
		var half := w * (1.0 - 0.3 * float(k))
		_ground.draw_rect(Rect2(at.x - half, at.y - 6.0 + float(k) * 4.0, half * 2.0, 4.0), Color(INK, 0.4))
		_ground.draw_rect(Rect2(at.x - half, at.y - 6.0 - float(k + 1) * 2.0, half * 2.0, 2.0), Color(INK, 0.4))


func _draw_fx() -> void:
	if not _on:
		return
	var o := _fx.global_position
	var step := int(_t * 12.0)
	var chime: BellChime = _mech.get("chime")
	# Cada sino que toca sozinho solta um brilho no alto e folhas.
	for i in 6:
		var since := _t - (T_BELLS + BELL_GAP * float(i))
		if since >= 0.0 and since < 0.9:
			var top := chime.foot[i] - o + Vector2(0, -118)
			if since < 0.5:
				_cell(_fx, BellArenaArt.R_SPARK, 3 - int(since * 6.0), top)
			for k in 4:
				var q := top + Vector2(-40.0 + 26.0 * float(k), 40.0 + floorf(since * 12.0) * (5.0 + float(k % 2) * 3.0))
				_cell(_fx, BellArenaArt.R_LEAF, (step / 2 + k) % 4 + (4 if (k + i) % 2 == 0 else 0), q)
	# Os Grandes Sinos que respondem.
	for i in 3:
		var since := _t - (T_GREAT + GREAT_GAP * float(i))
		if i < _art.greats and since >= 0.0 and since < 0.75:
			var top := _art.great_at(i) - o + Vector2(0, -124)
			for k in 3:
				if (step + k) % 3 != 0:
					_cell(_fx, BellArenaArt.R_SPARK, 3 - int(since * 4.0), top + Vector2(-56.0 + 56.0 * float(k), -8.0 - 6.0 * float(k % 2)) + Vector2(0, -floorf(since * 12.0) * 2.0))
	# A Asa Arco-Íris cai balançando até o sol de bronze.
	var fall := (_t - T_WING) / (T_BLOOM - T_WING)
	if fall >= 0.0 and fall < 1.0:
		var sway := sin(fall * PI * 3.0) * (1.0 - fall)
		var p := _arena.center + Vector2(sway * 54.0, -WING_FROM * (1.0 - fall) * (1.0 - fall * 0.35) - 8.0)
		_cell(_fx, BellArenaArt.R_WING, clampi(int(roundf(1.5 + cos(fall * PI * 3.0) * (1.0 - fall) * 1.8)), 0, 3), p - o)
		if step % 3 == 0:
			_cell(_fx, BellArenaArt.R_SPARK, 1, p - o + Vector2(-sway * 20.0, -30.0))
	elif _t >= T_BLOOM and _t < T_BLOOM + 0.36: # pousa, e some em três degraus
		_cell(_fx, BellArenaArt.R_WING, 1, _arena.center - o + Vector2(0, -8), Color(1, 1, 1, 1.0 - floorf((_t - T_BLOOM) / 0.12) / 3.0))
		_cell(_fx, BellArenaArt.R_SPARK, 3 - int((_t - T_BLOOM) / 0.12), _arena.center - o + Vector2(0, -8))
	# Cada anel que nasce: contas da cor dele correm pela beira de fora, um instante.
	for i in 7:
		var since := _t - (T_BLOOM + RING_GAP * float(i))
		if since >= 0.0 and since < 0.3:
			var r := 64.0 + 96.0 * float(i + 1)
			for k in 28:
				if (k + step) % 3 == 0:
					continue
				var p := _arena.center + Vector2.from_angle(TAU * (float(k) + since * 3.0) / 28.0) * r - o
				_fx.draw_rect(Rect2(_snap(p) - Vector2(2, 2), Vector2(4, 4)), BellArenaArt.SEVEN[i])
	# Ele pousa: as folhas abrem em roda e o arco das sete cores sobe atrás dele.
	var land := _t - T_LAND
	if land >= 0.0 and land < 0.8:
		var r := 60.0 + floorf(land * 12.0) * 22.0
		for k in 18:
			if (k + step) % 4 == 0:
				continue
			_cell(_fx, BellArenaArt.R_LEAF, (step + k) % 4 + (4 if k % 3 == 0 else 0), _perch + Vector2.from_angle(TAU * float(k) / 18.0) * Vector2(r, r * 0.6) - o)


## O arco atrás dele, desenhado antes do ator (no chão do céu): sete faixas de 4 px, em degraus, da esquerda para a direita.
func _draw_arch() -> void:
	var land := _t - T_LAND
	if not _on or land < 0.0:
		return
	var on := _back
	var o := _back.global_position
	var out := floorf(clampf((_t - T_BACK) / 0.6, 0.0, 1.0) * 4.0)
	var n := int(clampf(land / 0.6, 0.0, 1.0) * 56.0)
	var step := int(_t * 12.0)
	for k in n:
		if out > 0.0 and (k * 5 + step) % 4 < int(out):
			continue
		var a := PI + PI * (float(k) + 0.5) / 56.0
		for band in 7:
			var p := _perch + Vector2(0, -10) + Vector2.from_angle(a) * (ARCH_R + 36.0 - float(band) * 6.0) - o
			on.draw_rect(Rect2(_snap(p) - Vector2(6, 4), Vector2(12, 8)), Color(BellArenaArt.SEVEN[band], 0.9))


# ---------------------------------------------------------------- sons

func _play(sound: String, db: float, pitch: float) -> void:
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = SOUNDS[sound]
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# ---------------------------------------------------------------- fim

func _finish() -> void:
	_on = false
	visible = false
	_t = _len
	beats.append("end")
	_warm = null
	_art.settle()
	if _camera != null:
		_camera.offset = Vector2.ZERO
		_camera.top_level = false
		_camera.position = Vector2.ZERO
		_camera.process_mode = _cam_mode
	if _shots != null and is_instance_valid(_shots):
		_shots.visible = _shots_seen
	if _hud != null and is_instance_valid(_hud):
		_hud.visible = true
	for n: Node in [_sky, _ground, _back, _fx]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_sky = null
	_ground = null
	_back = null
	_fx = null
	# O ator espera no lugar dele até o Ho-Oh de verdade nascer.
	if _actor != null and is_instance_valid(_actor):
		_sprite.facing = 0
		_sprite.loop("Idle", 1.0)
		_actor.visible = true
		_actor.global_position = _perch.round()
		_actor.z_index = 1
	finished.emit()


# ---------------------------------------------------------------- por cima da tela

func _draw() -> void:
	if gym == null or not _on:
		return
	var view := size
	var k := maxf(1.0, floorf(minf(view.x / STAGE.x, view.y / STAGE.y)))
	var back := _len - 1.7
	var open := 1.0 - floorf(Kit.ease_out(_t / 0.5) * 6.0) / 6.0 if _t < back + 0.6 else floorf(clampf((_t - back - 0.6) / 0.6, 0.0, 1.0) * 6.0) / 6.0
	var bar := BAR * k * (1.0 - open)
	draw_rect(Rect2(0, 0, view.x, bar), INK)
	draw_rect(Rect2(0, view.y - bar, view.x, bar), INK)
	for band in 7: # o fio das sete cores na beira das faixas
		var w := view.x / 7.0
		draw_rect(Rect2(w * float(band), bar, w + 1.0, 2.0 * k), BellArenaArt.SEVEN[band].darkened(0.25))
		draw_rect(Rect2(w * float(6 - band), view.y - bar - 2.0 * k, w + 1.0, 2.0 * k), BellArenaArt.SEVEN[band].darkened(0.25))
	if _t >= T_PLATE and _t < T_PLATE + PLATE_S + 0.2:
		_draw_plate(view, bar, k)
	if _t > Kit.SKIP_AFTER and _t < back:
		Kit.text(self, Kit.SKIP_HINT, Vector2(view.x - 110.0 * k, bar * 0.5 + 5.0 * k), int(13 * k), Color(UiStyle.TEXT, 0.6))


## Placa do nome: tábua de laca vermelha com filete de ouro, as sete contas e os três Grandes Sinos (dourados os que o jogador acordou).
## Sobe em três degraus e sai do mesmo jeito.
func _draw_plate(view: Vector2, bar: float, k: float) -> void:
	var since := _t - T_PLATE
	var rise := (3.0 - minf(3.0, floorf(since * 30.0))) * 10.0 * k
	var out := maxf(0.0, floorf((since - PLATE_S) * 30.0)) * 14.0 * k
	var w := 640.0 * k
	var h := 136.0 * k
	var at := Vector2(roundf((view.x - w) * 0.5), roundf(view.y - bar - h - 26.0 * k + rise + out))
	draw_rect(Rect2(at + Vector2(6, 6) * k, Vector2(w, h)), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(at, Vector2(w, h)), Color("5f1c18"))
	draw_rect(Rect2(at + Vector2(0, h * 0.5), Vector2(w, h * 0.5)), Color("4a1516"))
	draw_rect(Rect2(at, Vector2(w, h)), INK, false, 4.0 * k)
	draw_rect(Rect2(at + Vector2(6, 6) * k, Vector2(w - 12.0 * k, h - 12.0 * k)), Color("a37226"), false, 2.0 * k)
	for c: Vector2 in [Vector2(4, 4), Vector2(w / k - 14.0, 4), Vector2(4, h / k - 14.0), Vector2(w / k - 14.0, h / k - 14.0)]:
		draw_rect(Rect2(at + c * k, Vector2(10, 10) * k), GOLD) # cantoneiras
		draw_rect(Rect2(at + (c + Vector2(4, 4)) * k, Vector2(6, 6) * k), Color("a37226"))
	for i in 7: # as sete contas
		var c := at + Vector2(w / k * 0.5 - 66.0 + 22.0 * float(i), 26.0) * k
		draw_rect(Rect2(c - Vector2(5, 5) * k, Vector2(10, 10) * k), INK)
		draw_rect(Rect2(c - Vector2(3, 3) * k, Vector2(6, 6) * k), BellArenaArt.SEVEN[i])
		draw_rect(Rect2(c - Vector2(3, 3) * k, Vector2(2, 2) * k), PAPER)
	var font: Font = UiStyle.bold
	var title := gym.leader.to_upper()
	var mid := at.x + w * 0.5
	_center(font, Vector2(mid + 4.0 * k, at.y + 92.0 * k), title, int(64 * k), INK)
	_center(font, Vector2(mid, at.y + 88.0 * k), title, int(64 * k), GOLD)
	_center(font, Vector2(mid, at.y + 116.0 * k), gym.title.to_upper(), int(17 * k), PAPER)
	for i in 3: # os Grandes Sinos
		_bell_icon(at + Vector2(w / k - 40.0, 36.0 + 32.0 * float(i)) * k, k, i < _art.greats)


func _bell_icon(c: Vector2, k: float, awake: bool) -> void:
	var col := GOLD if awake else Color("6a5a5a")
	draw_rect(Rect2(c + Vector2(-9, -11) * k, Vector2(18, 24) * k), INK)
	draw_rect(Rect2(c + Vector2(-3, -9) * k, Vector2(6, 4) * k), col)
	draw_rect(Rect2(c + Vector2(-5, -5) * k, Vector2(10, 8) * k), col)
	draw_rect(Rect2(c + Vector2(-7, 3) * k, Vector2(14, 4) * k), col)
	draw_rect(Rect2(c + Vector2(-2, 7) * k, Vector2(4, 4) * k), col.darkened(0.3))
	if awake:
		draw_rect(Rect2(c + Vector2(-5, -5) * k, Vector2(2, 8) * k), PAPER)


func _center(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(roundf(at.x - w * 0.5), roundf(at.y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
