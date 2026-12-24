class_name AlphWords
extends SiteEvent

## Palavras das Ruínas de Alph (plano docs/plans/2026-12-24-johto.md, J3; números em data/site_themes.json events.alph_words;
## terreno em AlphLayout). Dura a run toda, fora do calendário comum. O jogador pisa nas letras do dial na ordem da palavra pedida
## (ou começa outra pela primeira letra) e a regra das câmaras muda por alguns segundos: LUZ (as tochas crescem e a horda fica
## ofuscada, lenta), PESO (nada anda depressa e os golpes batem mais), ECO (cada golpe repete parte do dano). A horda que passa
## pelas lajes enterra as letras na areia; o jogador as varre com os pés. Uma palavra escrita numa câmara de canto abre o cofre
## dela. Virada: Unown saem das paredes e escrevem contra o jogador, que desfaz a palavra pisando numa letra dela.

enum { LUZ, PESO, ECO }
enum { FIM, DOR, NAO }
const GROUP := "alph_words"
const WORDS: Array[String] = ["LUZ", "PESO", "ECO"]
const CURSES: Array[String] = ["FIM", "DOR", "NAO"]
const CURSE_SHOWN: Array[String] = ["FIM", "DOR", "NÃO"]
const TELLS: Array[String] = ["a horda fica ofuscada e lenta", "tudo fica lento, seus golpes pesam", "cada golpe seu se repete"]
const CURSE_TELLS: Array[String] = ["o teto desaba", "a horda enfurece", "as letras se calam"]
const ChestScript := preload("res://scripts/chest.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const DUST := Color(0.86, 0.70, 0.44, 0.75)
const GLOW := Color("8fdcff")
const EMBER := Color("ff6a50")
const ECHO_CAP := 512
const WEAR_PHASES := 6 ## cada inimigo é testado contra as lajes a cada 6 passos
const PLAYER_R := 12.0
const CLEAR := 0.4 ## areia com que a letra enterrada volta a aparecer

## × na velocidade do jogador (PESO), lido por charmander.gd.
static var heavy := 1.0
## ECO: ligado, Combat.strike anota cada acerto e ele se repete `_echo_s` depois.
static var echo_on := false
static var _echo_ref := PackedInt32Array()
static var _echo_dmg := PackedFloat32Array()
static var _echo_at := PackedFloat32Array()
static var _echo_head := 0
static var _echo_n := 0
static var _echo_clock := 0.0
static var _echo_k := 0.4
static var _echo_s := 0.3

var asked := LUZ ## a palavra pedida (a que as letras acesas escrevem)
var typed := 0 ## letras dela já pisadas
var dial := 0 ## o dial em uso (o mais perto)
var spoken := -1 ## palavra valendo
var left := 0.0
var rest := 0.0 ## s até as letras acordarem
var sand := PackedFloat32Array() ## por laje (dial × 8): 0 limpa, 1 enterrada
var pressed := -1 ## laje sob o jogador
var turned := false
## Maldição em curso: a palavra, onde fica cada letra e quantas já estão escritas.
var curse := -1
var curse_at := PackedVector2Array()
var curse_from := PackedVector2Array()
var curse_n := 0
var curse_t := 0.0
var fury := 0.0 ## DOR valendo
var hush := 0.0 ## NÃO valendo
## Pedras do FIM: onde e quanto falta.
var rock_at := PackedVector2Array()
var rock_t := PackedFloat32Array()
var doors: Array[AlphDoor] = []
var chests: Array[Node2D] = []
var marks: AlphMarks
## Checks.
var written := PackedInt32Array([0, 0, 0])
var cursed := PackedInt32Array([0, 0, 0])
var undone := 0
var buried_n := 0
var swept := 0
var echoes := 0

var _sleep := 8.0
var _wear := 0.5
var _heal := 0.25
var _sweep := 0.8
var _hold := 0.0
var _secs3 := PackedFloat32Array([25, 25, 25])
var _luz: Dictionary = {}
var _peso: Dictionary = {}
var _twist: Dictionary = {}
var _dmg_k := 1.0
var _crowd := PackedInt32Array()
var _calm := PackedFloat32Array()
var _under := PackedByteArray() ## 1: enterrada; sai varrida ou quando o vento baixa a areia até CLEAR
var _covered := false ## a laje sob o jogador estava enterrada: falta varrer
var _tick := 0
var _next_curse := 0.0
var _last_curse := -1
var _shot_speed := -1.0
var _stopped := false
var _word_at := Vector2.ZERO
var _run_px := 0.0
var _hud: AlphHud


func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["first", "every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	_sleep = float(c["rest_s"])
	_wear = float(c["sand"]["wear"])
	_heal = float(c["sand"]["heal"])
	_sweep = float(c["sand"]["sweep_s"])
	_luz = c["luz"]
	_peso = c["peso"]
	_twist = c["twist"]
	_secs3 = PackedFloat32Array([float(_luz["secs"]), float(_peso["secs"]), float(c["eco"]["secs"])])
	echo_reset()
	_echo_k = float(c["eco"]["k"])
	_echo_s = float(c["eco"]["delay_s"])
	heavy = 1.0
	_dmg_k = float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat)
	_next_curse = float(_twist["first"])
	var n := AlphLayout.DIALS.size() * AlphLayout.SLABS
	sand.resize(n)
	_crowd.resize(n)
	_calm.resize(n)
	_under.resize(n)
	_hud = AlphHud.new()
	_hud.name = "AlphHud"
	add_child(_hud)
	_hud.setup(self)
	_build.call_deferred()


func _build() -> void:
	var host := get_tree().get_first_node_in_group("world")
	if host == null or _stopped:
		return
	marks = AlphMarks.new()
	marks.name = "AlphMarks"
	host.add_child(marks)
	marks.setup(self)
	for v in AlphLayout.VAULTS.size():
		var door := AlphDoor.new()
		door.name = "AlphDoor%d" % v
		host.add_child(door)
		door.setup(v)
		doors.append(door)
		var chest := Node2D.new()
		chest.set_script(ChestScript)
		host.add_child(chest)
		var vault := AlphLayout.VAULTS[v]
		chest.call("setup", ChestScript.BIG, vault.position + vault.size / 2)
		chests.append(chest)


## O final começou (GymBattle): as regras voltam ao normal e tudo que era das câmaras sai do mapa.
func stop() -> void:
	if _stopped:
		return
	_end_word()
	_stopped = true
	typed = 0
	_clear_curse()
	fury = 0.0
	hush = 0.0
	rock_at.clear()
	rock_t.clear()
	_floor("set_tower", [&"alph_eyes", 0.0])
	_set_dark(-1.0, 0.0)
	for door in doors:
		door.queue_free()
	doors.clear()
	for c in chests:
		if is_instance_valid(c):
			c.queue_free()
	chests.clear()
	if marks != null:
		marks.queue_free()
		marks = null
	_hud.visible = false


func _exit_tree() -> void:
	heavy = 1.0
	echo_reset()


func playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" and get_tree().get_first_node_in_group("rift_hold") == null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _stopped or marks == null:
		return
	var player := _player()
	if not playing() or player == null or bool(player.get("down")):
		return
	_tick += 1
	var time := float(_run.get("time"))
	if not turned and time >= float(_twist["at"]) and (not _any_boss() or time >= float(_twist["at"]) + float(_twist["wait_s"])):
		turn()
	echo_tick(delta)
	echoes = _echo_total
	_word_tick(delta, player)
	_slab_tick(delta, player)
	_curse_tick(delta, player)
	_rock_tick(delta, player)


func _any_boss() -> bool:
	return Combat.boss_alive(&"milestone") or Combat.boss_alive(&"boss") or Combat.boss_alive(&"legend")


# ---------------------------------------------------------------- letras

## Próxima letra pedida (posição dela em AlphLayout.LETTERS), ou −1 com as letras dormindo.
func next_slab() -> int:
	return -1 if asleep() else AlphLayout.LETTERS.find(WORDS[asked][typed])


func asleep() -> bool:
	return spoken >= 0 or rest > 0.0 or hush > 0.0


func buried(d: int, k: int) -> bool:
	return _under[d * AlphLayout.SLABS + k] == 1


func is_lit(d: int, k: int) -> bool:
	if d != dial:
		return false
	var word := WORDS[spoken] if spoken >= 0 else WORDS[asked].left(typed)
	return word.contains(AlphLayout.LETTERS[k])


func _slab_tick(delta: float, player: Node2D) -> void:
	var p := player.global_position + Vector2(0, 6)
	var near := 0
	for d in range(1, AlphLayout.DIALS.size()):
		if p.distance_squared_to(AlphLayout.DIALS[d]) < p.distance_squared_to(AlphLayout.DIALS[near]):
			near = d
	if near != dial:
		dial = near
		typed = 0 if spoken < 0 else typed
	_sand_tick(delta)
	var on := -1
	for k in AlphLayout.SLABS:
		if AlphGlyphs.on_slab(p, AlphLayout.slab(dial, k)):
			on = k
	if on != pressed:
		pressed = on
		_hold = 0.0
		_covered = on >= 0 and buried(dial, on)
		if on >= 0 and not _covered:
			step(on)
	elif on >= 0 and (_covered or buried(dial, on)): # varre a areia com os pés
		_covered = true
		_hold += delta
		if _tick % 8 == 0:
			Parts.burst(get_tree(), Parts.DUST, AlphLayout.slab(dial, on), 3, 90.0, -PI * 0.5, TAU, DUST, 6.0, 0.4)
		if _hold >= _sweep:
			_hold = 0.0
			_covered = false
			swept += 1
			_under[dial * AlphLayout.SLABS + on] = 0
			sand[dial * AlphLayout.SLABS + on] = 0.0
			_calm[dial * AlphLayout.SLABS + on] = 1.0
			Parts.burst(get_tree(), Parts.DUST, AlphLayout.slab(dial, on), 10, 160.0, -PI * 0.5, TAU, DUST, 8.0, 0.55)
			step(on)


## Quanto da letra sob o jogador já foi varrido (0 a 1), para o desenho.
func sweeping() -> float:
	return _hold / _sweep


## A horda sobre uma laje do dial em uso joga areia nela; sem ninguém em cima, o vento a limpa. Letra já acesa não apaga.
func _sand_tick(delta: float) -> void:
	var horde := _horde()
	var from := dial * AlphLayout.SLABS
	if horde != null:
		var c := AlphLayout.DIALS[dial]
		var ax := AlphLayout.AXES[dial]
		var hx := ax.x + 60.0
		var hy := ax.y + 60.0
		for i in range(_tick % WEAR_PHASES, horde.count, WEAR_PHASES):
			var q := horde.pos[i] - c
			if absf(q.x) > hx or absf(q.y) > hy or (horde.flags[i] & (HordeSystem.FLAG_DEAD | HordeSystem.FLAG_HOVERS | HordeSystem.FLAG_AIRBORNE)) != 0:
				continue
			var a := atan2(q.y / ax.y, q.x / ax.x) + PI * 0.5
			var k := posmod(roundi(a / TAU * 8.0) - dial * 3, 8)
			if AlphGlyphs.on_slab(horde.pos[i], AlphLayout.slab(dial, k)):
				_crowd[from + k] += 1
	if _tick % WEAR_PHASES != 0:
		return
	var step_s := delta * WEAR_PHASES
	for j in sand.size():
		var n := _crowd[j]
		_crowd[j] = 0
		_calm[j] = maxf(0.0, _calm[j] - step_s)
		if n > 0 and _calm[j] <= 0.0:
			if asleep() or is_lit(dial, j - from):
				continue
			sand[j] = minf(1.0, sand[j] + minf(float(n), 4.0) * _wear * step_s)
			if _under[j] == 0 and sand[j] >= 1.0:
				_under[j] = 1
				buried_n += 1
		elif n == 0:
			sand[j] = maxf(0.0, sand[j] - _heal * step_s)
			if sand[j] <= CLEAR:
				_under[j] = 0


## O jogador pisou na letra `k` do dial em uso.
func step(k: int) -> void:
	if asleep():
		return
	var letter := AlphLayout.LETTERS[k]
	if letter != WORDS[asked][typed]:
		if typed > 1:
			return
		for w in WORDS.size(): # no começo dá para trocar de palavra pela primeira letra de outra
			if w != asked and WORDS[w].begins_with(letter):
				asked = w
				typed = 0
				break
		if letter != WORDS[asked][0] or typed != 0:
			return
	typed += 1
	var at := AlphLayout.slab(dial, k)
	Sfx.ui(Sfx.CONFIRM)
	Parts.burst(get_tree(), Parts.SPARK, at, 14, 210.0, -PI * 0.5, TAU, GLOW, 2.0, 0.45)
	Cam.kick_in(get_tree(), 1.0)
	if typed >= WORDS[asked].length():
		write(asked)


## A palavra `w` passa a valer.
func write(w: int) -> void:
	spoken = w
	left = _secs3[w]
	written[w] += 1
	typed = 0
	_word_at = _player().global_position
	_run_px = 0.0
	Sfx.ui(Sfx.LEVELUP)
	Cam.rumble_in(get_tree(), 4.0 if w == PESO else 2.0, 0.5)
	_announce("%s! %s" % [WORDS[w], TELLS[w]], 2.6, "tide")
	_floor("set_tower", [&"alph_word", w + 1])
	_floor("set_tower", [&"alph_at", (_word_at * 0.5).round()])
	match w:
		LUZ:
			SiteBoon.grant("", 0.0, float(_luz["boon"]), left, "LUZ")
			_set_dark(0.0, float(_luz["light_r"]))
		PESO:
			SiteBoon.grant("", 0.0, float(_peso["boon"]), left, "PESO")
			heavy = float(_peso["player"])
			_slow_shots(float(_peso["shots"]))
		ECO:
			SiteBoon.grant("", 0.0, 0.0, left, "ECO")
			echo_on = true
	if dial > 0 and AlphLayout.opened[dial - 1] == 0:
		_open_vault(dial - 1)


func _word_tick(delta: float, player: Node2D) -> void:
	rest = maxf(0.0, rest - delta)
	hush = maxf(0.0, hush - delta)
	if spoken < 0:
		return
	left -= delta
	_run_px += delta * 620.0
	_floor("set_tower", [&"alph_run", _run_px])
	_floor("set_tower", [&"alph_k", clampf(ceilf(left * 4.0) / 6.0, 0.0, 1.0)])
	if spoken != ECO and _tick % 6 == 0:
		_slow_horde(player.global_position, float(_luz["slow"] if spoken == LUZ else _peso["slow"]))
	if left <= 0.0:
		_end_word()
		rest = _sleep


func _slow_horde(from: Vector2, k: float) -> void:
	var horde := _horde()
	if horde == null:
		return
	for i in horde.count:
		if horde.pos[i].distance_squared_to(from) < 1000.0 * 1000.0:
			horde.slow_add(i, k, 0.3)


## Os tiros inimigos perdem velocidade; `_end_word` devolve.
func _slow_shots(k: float) -> void:
	var horde := _horde()
	if horde == null or horde.shots == null:
		return
	_shot_speed = horde.shots.shot_speed
	horde.shots.shot_speed *= k
	for i in horde.shots.count:
		horde.shots.vel[i] *= k


func _end_word() -> void:
	if spoken < 0:
		return
	if spoken == LUZ:
		_set_dark(float(_twist["dark"]) if turned else -1.0, float(_twist["light_r"]) if turned else 0.0)
	if SiteBoon.label == WORDS[spoken]:
		SiteBoon.reset()
	heavy = 1.0
	echo_on = false
	if _shot_speed > 0.0:
		var horde := _horde()
		if horde != null and horde.shots != null:
			horde.shots.shot_speed = _shot_speed
		_shot_speed = -1.0
	_floor("set_tower", [&"alph_word", 0])
	asked = (spoken + 1) % WORDS.size()
	spoken = -1
	left = 0.0


func _open_vault(v: int) -> void:
	doors[v].open()
	AlphLayout.opened[v] = 1
	_floor("retile", [AlphLayout.DOORS[v]])
	_announce("O mural do canto se abriu", 2.4, "tide")


# ---------------------------------------------------------------- ECO

static var _echo_total := 0


static func echo_reset() -> void:
	echo_on = false
	_echo_ref.resize(ECHO_CAP)
	_echo_dmg.resize(ECHO_CAP)
	_echo_at.resize(ECHO_CAP)
	_echo_head = 0
	_echo_n = 0
	_echo_clock = 0.0
	_echo_total = 0


## Um golpe do jogador acertou (Combat.strike): repete depois. Fila cheia: o acerto não ecoa.
static func note(ref: int, dmg: float) -> void:
	if _echo_n >= ECHO_CAP:
		return
	var j := (_echo_head + _echo_n) % ECHO_CAP
	_echo_ref[j] = ref
	_echo_dmg[j] = dmg * _echo_k
	_echo_at[j] = _echo_clock + _echo_s
	_echo_n += 1


## Solta os ecos vencidos. O eco fere direto (Combat.hurt), sem crítico, estado nem eco do eco.
static func echo_tick(delta: float) -> void:
	_echo_clock += delta
	while _echo_n > 0 and _echo_at[_echo_head] <= _echo_clock:
		var ref := _echo_ref[_echo_head]
		var dmg := _echo_dmg[_echo_head]
		_echo_head = (_echo_head + 1) % ECHO_CAP
		_echo_n -= 1
		if Combat.is_alive(ref):
			_echo_total += 1
			Combat.hurt(ref, dmg, "Eco")


# ---------------------------------------------------------------- virada

## Os Unown acordam nas paredes.
func turn() -> void:
	turned = true
	_announce("OS UNOWN ACORDARAM! Pise numa letra vermelha para desfazer a palavra", 4.2, "boss")
	Sfx.ui(Sfx.RIFT)
	Cam.rumble_in(get_tree(), 5.0, 1.2)
	_floor("set_tower", [&"alph_eyes", 1.0])
	if spoken != LUZ:
		_set_dark(float(_twist["dark"]), float(_twist["light_r"]))
	_next_curse = 3.0


func _curse_tick(delta: float, player: Node2D) -> void:
	fury = maxf(0.0, fury - delta)
	if fury > 0.0 and _tick % 6 == 0:
		_haste(player.global_position)
	if not turned:
		return
	if curse < 0:
		_next_curse -= delta
		if _next_curse <= 0.0:
			_next_curse = 2.0
			if float(_run.get("run_s")) - float(_run.get("time")) > 14.0:
				begin_curse(_pick_curse())
		return
	curse_t += delta
	var each := float(_twist["letter_s"])
	if curse_n < CURSES[curse].length() and curse_t >= each * float(curse_n + 1):
		curse_n += 1
		var at := curse_at[curse_n - 1]
		Sfx.at(Sfx.LAND, at)
		Cam.kick_in(get_tree(), 1.5)
		Parts.burst(get_tree(), Parts.SPARK, at, 12, 180.0, -PI * 0.5, TAU, EMBER, 2.0, 0.4)
	var p := player.global_position + Vector2(0, 6)
	for k in curse_n:
		if AlphGlyphs.on_slab(p, curse_at[k]):
			_undo(p)
			return
	if curse_t >= each * float(CURSES[curse].length()) + float(_twist["grace_s"]):
		_fire_curse(player)


func _pick_curse() -> int:
	var c := Rng.elite.randi() % CURSES.size()
	if c == _last_curse:
		c = (c + 1 + Rng.elite.randi() % 2) % CURSES.size()
	_last_curse = c
	return c


## Três lajes livres em linha perto do jogador, acima ou abaixo dele. false: não coube (tenta de novo logo).
func begin_curse(c: int) -> bool:
	var p := _player().global_position
	var first := 1.0 if Rng.elite.randf() < 0.5 else -1.0
	for try_ in 72: # alternando os lados, cada vez mais longe; em cada altura, desliza para o lado
		var slide := try_ / 2 % 6
		var dy := first * (1.0 if try_ % 2 == 0 else -1.0) * (130.0 + 28.0 * float(try_ / 12))
		var row := (p + Vector2(float((slide + 1) / 2) * (48.0 if slide % 2 == 0 else -48.0), dy)).snapped(Vector2(4, 4))
		if not (_free(row) and _free(row + Vector2(-128, 0)) and _free(row + Vector2(128, 0))):
			continue
		curse = c
		curse_n = 0
		curse_t = 0.0
		curse_at = PackedVector2Array([row + Vector2(-128, 0), row, row + Vector2(128, 0)])
		curse_from.clear()
		for k in 3: # cada um sai de um lado da vista
			curse_from.append(p + Vector2(-720.0 + 720.0 * k, -430.0 if k == 1 else -200.0))
		Sfx.ui(Sfx.SURGE)
		_announce("Os Unown escrevem %s: %s. Pise numa letra!" % [CURSE_SHOWN[c], CURSE_TELLS[c]], 3.0, "boss")
		return true
	return false


func _free(at: Vector2) -> bool:
	for off in [Vector2.ZERO, Vector2(-44, -40), Vector2(44, -40), Vector2(-44, 40), Vector2(44, 40)] as Array[Vector2]:
		if not AlphLayout.inside(at + off):
			return false
	if Obstacles.blocks(at, 44.0):
		return false
	for k in AlphLayout.SLABS:
		if at.distance_squared_to(AlphLayout.slab(dial, k)) < 84.0 * 84.0:
			return false
	return true


func _clear_curse() -> void:
	curse = -1
	curse_n = 0
	curse_at.clear()
	curse_from.clear()
	_next_curse = float(_twist["every_s"])


## O jogador pisou numa letra escrita: a palavra se desfaz e o estouro atordoa quem está perto.
func _undo(at: Vector2) -> void:
	undone += 1
	for spot in curse_at.slice(0, curse_n):
		Parts.burst(get_tree(), Parts.DEBRIS, spot, 10, 220.0, -PI * 0.5, 2.8, Color("d8b27a"), 5.0, 0.7, spot.y + 16.0)
	Parts.burst(get_tree(), Parts.SPARK, at, 20, 320.0, -PI * 0.5, TAU, GLOW, 3.0, 0.5)
	Sfx.ui(Sfx.BREAK)
	Cam.kick_in(get_tree(), 3.0)
	_announce("Palavra desfeita!", 1.8, "tide")
	var horde := _horde()
	if horde != null:
		var r := float(_twist["burst_r"])
		for i in horde.count:
			if horde.pos[i].distance_squared_to(at) < r * r:
				horde.slow_add(i, 0.7, float(_twist["burst_s"]))
	_clear_curse()


func _fire_curse(player: Node2D) -> void:
	var c := curse
	cursed[c] += 1
	_clear_curse()
	Sfx.ui(Sfx.RIFT)
	match c:
		FIM:
			_announce("FIM! O teto desaba: saia das sombras", 2.4, "boss")
			var p := player.global_position
			var tell := float(_twist["rock_tell_s"])
			for k in int(_twist["rocks"]):
				var at := p
				if k > 0:
					at = p + Vector2.from_angle(TAU * float(k) / float(int(_twist["rocks"]) - 1) + Rng.elite.randf_range(-0.3, 0.3)) * Rng.elite.randf_range(120.0, 260.0)
				if AlphLayout.inside(at):
					rock_at.append(at)
					rock_t.append(tell + 0.16 * float(k))
		DOR:
			fury = float(_twist["fury_s"])
			_announce("DOR! A horda enfurece", 2.4, "boss")
		NAO:
			_end_word()
			rest = 0.0
			typed = 0
			hush = float(_twist["hush_s"])
			_announce("NÃO! As letras se calam", 2.4, "boss")


## DOR: quem está perto anda mais (passo extra rumo ao jogador, a cada 6 passos).
func _haste(p: Vector2) -> void:
	var horde := _horde()
	if horde == null:
		return
	var extra := float(_twist["fury_px"]) * 6.0 / 60.0
	var body := Balance.horde_radius
	for i in horde.count:
		if (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		var off := p - horde.pos[i]
		var d2 := off.length_squared()
		if d2 > 520.0 * 520.0 or d2 < 40.0 * 40.0:
			continue
		var to := horde.pos[i] + off * (extra / sqrt(d2))
		if AlphLayout.inside(to) and not Obstacles.blocks(to, body):
			horde.pos[i] = to


func _rock_tick(delta: float, player: Node2D) -> void:
	var r := float(_twist["rock_r"])
	for i in range(rock_at.size() - 1, -1, -1):
		rock_t[i] -= delta
		if rock_t[i] > 0.0:
			continue
		var at := rock_at[i]
		rock_at.remove_at(i)
		rock_t.remove_at(i)
		Sfx.at(Sfx.QUAKE, at)
		Cam.kick_in(get_tree(), 3.0)
		Parts.burst(get_tree(), Parts.DEBRIS, at, 14, 240.0, -PI * 0.5, 2.8, Color("b98c5a"), 6.0, 0.7, at.y + 10.0)
		Parts.burst(get_tree(), Parts.DUST, at, 10, 150.0, -PI * 0.5, TAU, DUST, 9.0, 0.6)
		if player.global_position.distance_squared_to(at) < (r + PLAYER_R) * (r + PLAYER_R):
			player.call("hurt", float(_twist["rock_dmg"]) * _dmg_k, "Pedra do teto", Stats.PHYSICAL)
		var horde := _horde()
		if horde != null:
			for k in range(horde.count - 1, -1, -1):
				if horde.pos[k].distance_squared_to(at) < r * r and (horde.flags[k] & HordeSystem.FLAG_DEAD) == 0:
					horde.hurt(k, horde.max_hp[k] * float(_twist["rock_foe_k"]), "Pedra do teto")


# ---------------------------------------------------------------- piso e luz

func _floor(method: String, args: Array) -> void:
	if not is_inside_tree():
		return
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null and map.has_method(method):
		map.callv(method, args)


func _set_dark(goal: float, light: float) -> void:
	var air := get_tree().get_first_node_in_group("atmosphere") if is_inside_tree() else null
	if air != null:
		air.set("dark_goal", goal)
		air.set("player_light", light)


func letter_s() -> float:
	return float(_twist["letter_s"])


# ---------------------------------------------------------------- painel (AlphHud)

func word_total() -> float:
	return _secs3[maxi(0, spoken)]


## Onde está a letra pedida.
func mark_at() -> Vector2:
	var k := next_slab()
	return AlphLayout.slab(dial, k) if k >= 0 else Vector2.INF


func curse_word() -> String:
	return CURSES[curse]


func curse_mark() -> Vector2:
	return curse_at[curse_n - 1] if curse_n > 0 else Vector2.INF
