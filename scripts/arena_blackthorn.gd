extends Node

## Arena da Clair, final do Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12; números em data/legend_finales.json
## `arenas.blackthorn`). A nascente da toca: duas bacias em meia-lua, uma de lava e uma de água, que trocam como no mapa, e quatro
## estátuas que cospem o que a bacia do lado delas tem, mirando o Pokémon. Cada Pokémon veste um elemento (o selo acima dele): o jato
## do outro elemento corta o golpe e racha a armadura; no segundo ele fica Exposto. O jato igual ele bebe, e fica mais duro. Quem está
## dentro da bacia na hora da troca leva o choque: Exposto na hora, e vale para os dois lados. Dragonair e Kingdra trocam de elemento
## no meio da luta. Na fúria o Kingdra ocupa o meio com dois dragões de lava e de água que giram: três jatos certos o derrubam.
## Todos os golpes são daqui (`cast: "arena"`), em poucas formas em arrays; o desenho é do BlackthornMoves.

enum { NONE, CRUNCH, FINS, RAGE, FLARE, WHEEL, CLAWS, WRAP, PEARLS, COMET, TWISTER, CANNON, SCALES, TWINS }
const IDS: Array[String] = ["", "crunch", "fin-wave", "dragon-rage", "flame-dash", "fire-wheel", "sky-claws", "serpent-wrap", "dragon-pearls",
	"draco-meteor", "twister", "tide-cannon", "scale-cut", "twin-dragons"]
enum { JAW, PILLAR, CORE, PEARL, METEOR, GEYSER } ## pontos
enum { FIN, HEAD, CYCLONE, SCALE } ## o que voa
const Pools := preload("res://scripts/blackthorn_pools.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const PLAYER_R := 12.0
const POST := 336.0 ## estátuas: ± isto, em x e em y
## Bacias: anel entre POOL_IN e POOL_OUT, cortado pelo corredor de meia largura LANE (as mesmas contas em blackthorn_floor.gdshader).
const POOL_IN := 190.0
const POOL_OUT := 400.0
const LANE := 84.0
const WRAP_A := 176.0 ## meio comprimento e meia altura do oito do Laço
const WRAP_B := 92.0
const WRAP_N := 40
const TINT: Array[Color] = [Color("ff802e"), Color("8ae0d2")]

var arena: GymArena
var pools := BlackthornPools.new()
var statues := BlackthornStatues.new()
var rims: Array[PackedVector2Array] = []
# --- o elemento do Pokémon ---
var aura := 1
var aura_t := 0.0 ## s até trocar (só quem alterna)
var turns := false ## este troca de elemento?
var cracks := 0
var drunk := 0.0 ## s de armadura mais dura, por ter bebido o jato igual
var need := 0 ## jatos que faltam para derrubar os dois dragões
# --- golpe em curso ---
var what := NONE
var t := 0.0
var tele := 1.0
var act := 1.0
var beat := 0.0
var at := Vector2.ZERO
var spot := PackedVector2Array()
var spot_t := PackedFloat32Array()
var spot_r := PackedFloat32Array()
var spot_kind := PackedByteArray()
var spot_done := PackedByteArray()
var spot_a := PackedFloat32Array() ## rumo (pérola) ou elemento (gêiser)
var shot := PackedVector2Array()
var shot_v := PackedVector2Array()
var shot_t := PackedFloat32Array()
var shot_r := PackedFloat32Array()
var shot_kind := PackedByteArray()
var shot_run := PackedFloat32Array()
var cut := PackedVector2Array() ## garras: meio do risco
var cut_d := PackedVector2Array()
var cut_t := PackedFloat32Array()
var cut_done := PackedByteArray()
var cut_len := 180.0
var dash_from := Vector2.ZERO
var dash_dir := Vector2.RIGHT
var dash_len := 0.0
var dash_free := 0.0
var dash_t := 0.0
var dash_s := 0.3
var dash_left := 0
var width := 40.0
var size := 0.0
var spin := 0.0
# --- checks ---
var hits := 0
var opens := 0 ## Exposto por dois jatos certos
var soaks := 0 ## jatos bebidos
var bangs := 0 ## Exposto pela troca, dentro da bacia
var falls := 0 ## os dois dragões derrubados
var burns := 0
var casts := PackedInt32Array()

var _c: Dictionary = {}
var _dmg := 12.0
var _ty := -1
var _k_id := ""
var _hit_cd := 0.0
var _bang_cd := 0.0
var _stopped := false
var _tick := 0
var _member := -1
var _turn := 0.0
var _next := 0.0
var _r := 0.0
var _burning := 0.0
var _airborne := false
var _fireproof := false
var _done := PackedInt32Array() ## último jato que valeu, por estátua
var _hud: BlackthornHud


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_c = cfg
	casts.resize(IDS.size())
	pools.setup([0, 1], cfg["clock"])
	statues.setup(cfg["statue"])
	statues.mouth = 46.0
	for k in 4: # sudeste, sudoeste, noroeste, nordeste; o pé é a beira de baixo do bloco
		var s := Vector2(1.0 if k in [0, 3] else -1.0, 1.0 if k < 2 else -1.0)
		statues.add(a.center + s * POST, Vector2(-s.x, 0), 0 if s.x > 0.0 else 1, float(cfg["statue"]["len"]), Vector2(0, s.y * 100.0)) # a laje fica no passeio, longe da bacia
	_done.resize(4)
	rims = BlackthornLayout.rim(2, at_pool, Rect2(a.center - Vector2(440, 440), Vector2(880, 880)), 118.0)
	var mat := a.floor_material()
	mat.set_shader_parameter("art", preload("res://assets/arena/blackthorn/crest.png"))
	mat.set_shader_parameter("bt_house", BlackthornArt.HOUSE)
	mat.set_shader_parameter("bt_liquid", BlackthornArt.LIQUID)
	mat.set_shader_parameter("bt_state", pools.state)
	for n: Node2D in [BlackthornMarks.new(), BlackthornMoves.new()]:
		a.add_child(n)
		n.call("setup", self)
	_hud = BlackthornHud.new()
	_hud.name = "BlackthornHud"
	add_child(_hud)
	_hud.setup(self)


func set_rage(_on: bool) -> void:
	pass


func stop() -> void:
	_stopped = true
	pools.stop = true
	statues.quiet()
	_burning = 0.0
	clear_attack()


func battle() -> Node:
	var b := get_tree().get_first_node_in_group("gym_fight")
	return b if b != null and str(b.get("phase")) == "fight" and is_instance_valid(b.get("body")) else null


func playing() -> bool:
	return not _stopped and battle() != null


func at_pool(p: Vector2) -> int:
	var off := p - arena.center
	var r2 := off.length_squared()
	return (0 if off.x > 0.0 else 1) if absf(off.x) > LANE and r2 > POOL_IN * POOL_IN and r2 < POOL_OUT * POOL_OUT else -1


func near_pool(p: Vector2) -> int:
	return 0 if p.x > arena.center.x else 1


## Boca da estátua `s`, a partir do pé dela.
func mouth_at(s: int) -> Vector2:
	return Vector2(signf(-(statues.at[s].x - arena.center.x)) * 42.0, -66.0)


## O jato da estátua `s` seria o certo agora?
func wants(s: int) -> bool:
	return pools.live(statues.pool[s]) and int(pools.el[statues.pool[s]]) != aura


## Aviso do painel.
func tip() -> String:
	if twins():
		return "DOIS DRAGÕES: %s|faltam %d jatos do outro elemento" % ["ELE É FOGO, USE ÁGUA" if aura == 0 else "ELE É ÁGUA, USE LAVA", need]
	if cracks > 0:
		return "ARMADURA RACHADA|mais um jato certo e ele fica Exposto"
	if casts.count(0) == casts.size() or opens + bangs + falls > 0:
		return ""
	return "ELE É FOGO: CUSPA ÁGUA|pise na laje com as setas" if aura == 0 else "ELE É ÁGUA: CUSPA LAVA|pise na laje com as setas"


func twins() -> bool:
	return what == TWINS and t >= tele


func _physics_process(delta: float) -> void:
	SiteBoon.tick(delta)
	if _stopped:
		return
	_tick += 1
	var b := battle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or bool(player.get("down")):
		clear_attack()
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_bang_cd = maxf(0.0, _bang_cd - delta)
	var body := b.get("body") as Node2D if b != null else null
	_pool_tick(delta, player, body, b)
	if b == null:
		clear_attack()
		statues.quiet()
		cracks = 0
		return
	if int(b.get("index")) != _member:
		_enter(int(b.get("index")), player)
	_aura_tick(delta, body, b)
	_statue_tick(delta, player, body, b)
	if what != NONE:
		t += delta
		_attack_tick(delta, player, body, b)


## Entrou o próximo da equipe: que elemento veste, e se troca.
func _enter(i: int, player: Node2D) -> void:
	_member = i
	var a: Array = _c["aura"]["team"][i]
	aura = int(a[0])
	turns = bool(a[1])
	aura_t = float(_c["aura"]["every_s"])
	cracks = 0
	drunk = 0.0
	var types: Array = player.call("types_now")
	_airborne = MapFx.is_airborne(int(player.get("species")), types)
	_fireproof = types.has("fire") or types.has("dragon")


# ---------------------------------------------------------------- bacias

func _pool_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	pools.stop = twins() # os dois elementos ficam à mão
	var out := pools.tick(delta)
	if out & 0xff:
		Sfx.at(Sfx.TEMPLE_BELL, arena.center)
	var p := player.global_position
	var here := at_pool(p)
	for i in pools.count:
		if out & (1 << (Pools.SHOCKED + i)):
			Sfx.at(Sfx.BREAK, p)
			Cam.kick_in(get_tree(), 4.0)
			for k in range(0, rims[i].size(), 3):
				Parts.burst(get_tree(), Parts.DUST, rims[i][k].move_toward(arena.center, 50.0), 3, 90.0, -PI * 0.5, 1.2, Color("efeaf2"), 9.0, 0.7)
			if here == i and not _airborne:
				_burning = 0.0
				hits += 1
				player.call("hurt", float(_c["shock"]["dmg"]) * float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat), "Choque térmico", Stats.SPECIAL, Mastery.type_index("water"))
			if body != null and body.visible and at_pool(body.global_position) == i and not twins() and not bool((b.get("brain") as Node).call("exposed")):
				bangs += 1
				_expose(b, body, float(_c["shock"]["expose_s"]))
	if here >= 0 and not _airborne and pools.live(here):
		if pools.el[here] == Pools.LAVA:
			_burning = float(_c["lava"]["linger_s"])
		else:
			_burning = 0.0
			player.call("wade", float(_c["water"]["player_k"]), 0.12)
	if _burning > 0.0:
		_burning -= delta
		if _tick % 15 == 0:
			var hot := here >= 0 and pools.live(here) and pools.el[here] == Pools.LAVA
			burns += 1
			player.call("hurt_area", float(player.get("max_hp")) * float(_c["lava"]["player_k"]) * 0.25 * (1.0 if hot else 0.4) * (0.5 if _fireproof else 1.0), "Lava da toca")
	if _tick % 3 == 0:
		pools.publish()
		arena.floor_material().set_shader_parameter("bt_state", pools.state)


# ---------------------------------------------------------------- elemento e estátuas

func _aura_tick(delta: float, body: Node2D, b: Node) -> void:
	drunk = maxf(0.0, drunk - delta)
	if turns or twins():
		aura_t -= delta
		if aura_t <= 0.0:
			aura = 1 - aura
			aura_t = float(_c["twins"]["aura_s"]) if twins() else float(_c["aura"]["every_s"])
			drunk = 0.0
			Sfx.at(Sfx.RIFT, body.global_position)
			Parts.burst(get_tree(), Parts.SPARK, body.global_position + Vector2(0, -24), 12, 180.0, -PI * 0.5, TAU, TINT[aura], 4.0, 0.5)
	var brain := b.get("brain") as Node
	if not bool(brain.call("exposed")):
		_taken(brain, body, float(_c["twins"]["armor"]) if twins() else float(_c["aura"]["drunk_k"]) if drunk > 0.0 else 1.0)


## Está para trocar de elemento?
func shifting() -> bool:
	return (turns or twins()) and aura_t < 1.3


func _statue_tick(delta: float, player: Node2D, body: Node2D, b: Node) -> void:
	var i := statues.tick(delta, player.global_position, pools)
	if i >= 0: # mira o Pokémon e trava
		var d := (body.global_position - statues.at[i]).normalized()
		statues.dir[i] = d if d != Vector2.ZERO else Vector2(signf(arena.center.x - statues.at[i].x), 0)
		Sfx.at(Sfx.SURGE, statues.at[i])
	for s in 4:
		if statues.t[s] >= statues.inhale and statues.t[s] - delta < statues.inhale:
			Sfx.at(Sfx.BOSS, statues.at[s])
			Cam.kick_in(get_tree(), 3.0)
		if _done[s] != statues.serial[s] and body.visible and statues.covers(s, body.global_position, float(body.get("radius"))):
			_done[s] = statues.serial[s]
			_splash(int(statues.jet[s]), body, b)


## O jato pegou o Pokémon.
func _splash(el: int, body: Node2D, b: Node) -> void:
	var brain := b.get("brain") as Node
	Parts.burst(get_tree(), Parts.SPARK, body.global_position + Vector2(0, -20), 14, 260.0, -PI * 0.5, TAU, TINT[el], 4.0, 0.6)
	if bool(brain.call("exposed")):
		body.call("hurt_share", float(_c["aura"]["hit_k"]), "Sopro da estátua")
		return
	if el == aura:
		soaks += 1
		if not twins():
			drunk = float(_c["aura"]["drunk_s"])
		Sfx.ui(Sfx.HEAL)
		return
	drunk = 0.0
	body.call("hurt_share", float(_c["aura"]["hit_k"]), "Sopro da estátua")
	if twins():
		need -= 1
		Sfx.ui(Sfx.CONFIRM)
		Cam.kick_in(get_tree(), 5.0)
		if need <= 0:
			falls += 1
			_expose(b, body, float(_c["twins"]["expose_s"]))
		return
	cracks += 1
	if cracks >= 2:
		opens += 1
		_expose(b, body, float(_c["aura"]["expose_s"]))
	else: # corta o golpe
		_stagger(b, float(_c["aura"]["cut_s"]))


func _taken(brain: Node, body: Node2D, k: float) -> void:
	if float(brain.get("_taken_base")) != k:
		brain.set("_taken_base", k)
		body.set("taken_k", k)


func _stagger(b: Node, secs: float) -> void:
	clear_attack()
	var brain := b.get("brain") as Node
	brain.set("_taken_base", 1.0)
	brain.call("stagger", secs)
	Sfx.ui(Sfx.BREAK)


func _expose(b: Node, body: Node2D, secs: float) -> void:
	cracks = 0
	drunk = 0.0
	_stagger(b, secs)
	Cam.kick_in(get_tree(), 6.0)
	Parts.burst(get_tree(), Parts.DUST, body.global_position, 12, 150.0, -PI * 0.5, 2.4, Color("efeaf2"), 9.0, 0.8)


# ---------------------------------------------------------------- golpes

func cast_move(mv: Gyms.Move, body: Node2D, tele_s: float, dmg: float, ty: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if what != NONE or player == null:
		return -1.0
	var kind := IDS.find(mv.id)
	if kind <= NONE:
		return -1.0
	clear_attack()
	var rng := Rng.elite
	var p := player.global_position
	var o := body.global_position
	var to_p := (p - o).normalized() if p.distance_squared_to(o) > 4.0 else Vector2.DOWN
	var side := Vector2(-to_p.y, to_p.x)
	var n := maxi(1, mv.n)
	_dmg = dmg
	_ty = ty
	_k_id = mv.name
	tele = tele_s
	beat = mv.beat
	act = mv.act
	width = mv.width
	_r = mv.r
	_turn = (1.0 if rng.randf() < 0.5 else -1.0) * mv.spin
	match kind:
		CRUNCH: # uma mordida onde o jogador está, depois outra onde ele foi parar
			dash_left = n - 1
			_spot(_inside(p, 30.0), tele, mv.r, JAW, 0.0)
			_next = tele + 0.12
			act = beat * float(n - 1) + 0.35
		FINS: # barbatanas em fila atravessam a arena; a segunda fila vem pelos vãos da primeira
			for w in mv.waves:
				for k in n:
					var q := p + side * ((float(k) - float(n - 1) * 0.5) * mv.spread + (mv.spread * 0.5 if w % 2 == 1 else 0.0)) - to_p * mv.len * 0.5
					_shot(q, to_p * mv.speed, tele + beat * float(w), mv.r, FIN, mv.len)
			at = p
			act = beat * float(mv.waves - 1) + mv.len / mv.speed
		RAGE:
			for w in mv.waves: # dois braços de cabeças em espiral
				for k in n:
					var a := to_p.angle() + 0.35 + PI * float(w) + mv.spread * float(k) * signf(_turn)
					_shot(o + Vector2(0, -14), Vector2.from_angle(a) * mv.speed, tele + beat * float(k), mv.r, HEAD, mv.len)
			act = beat * float(n - 1) + mv.len / mv.speed
		FLARE:
			dash_left = n
			dash_len = mv.len
			dash_s = mv.len / mv.speed
			_aim_dash(o, to_p, tele)
			act = dash_s + (beat + dash_s) * float(n - 1)
		WHEEL: # a roda acende em volta do jogador; o miolo explode depois: sair pelo vão, já apagado
			at = _inside(p, 60.0)
			for k in n:
				_spot(at + Vector2.from_angle(TAU * float(k) / float(n)) * mv.r0, tele, mv.r, PILLAR, 0.0)
			_spot(at, tele + beat, mv.r1, CORE, 0.0)
			act = beat + 0.35
		CLAWS: # três riscos paralelos, depois outros três cruzados
			cut_len = mv.len
			for w in mv.waves:
				var d := to_p.rotated(PI * 0.25 + PI * 0.5 * float(w))
				var m := Vector2(-d.y, d.x)
				for k in n:
					cut.append(p + m * (float(k) - float(n - 1) * 0.5) * mv.spread)
					cut_d.append(d)
					cut_t.append(tele + beat * float(w))
					cut_done.append(0)
			act = beat * float(mv.waves - 1) + 0.3
		WRAP:
			at = _inside(p, 110.0)
			spin = to_p.angle()
		PEARLS: # cada pérola quica numa linha; o leque abre para longe
			for k in n:
				var a := to_p.angle() + (float(k) - float(n - 1) * 0.5) * mv.spread
				for h in mv.waves:
					var q := o + Vector2.from_angle(a) * mv.len * float(h + 1)
					if _free(q):
						_spot(q, tele + beat * float(h), mv.r, PEARL, a)
			at = o
			size = mv.len
			act = beat * float(mv.waves - 1) + 0.25
		COMET:
			for k in n:
				var q := p if k == 0 else p + Vector2.from_angle(float(k) * 2.4) * (70.0 + 30.0 * float(k))
				_spot(_inside(q, 34.0), tele + beat * float(k), mv.r, METEOR, 0.0)
			act = beat * float(n - 1) + 0.3
		TWISTER: # abrem em espiral a partir dele
			at = o
			size = mv.speed
			for k in n:
				_shot(o, Vector2.from_angle(to_p.angle() + 0.5 + TAU * float(k) / float(n)), tele, mv.r, CYCLONE, 1.0e6)
		CANNON:
			at = o
			dash_len = mv.len
			size = mv.spread
			spin = to_p.angle() - signf(_turn) * mv.spread * 0.55
		SCALES:
			at = o
			for w in mv.waves:
				for k in n:
					var a := to_p.angle() + TAU * (float(k) + 0.5 + 0.5 * float(w)) / float(n)
					_shot(o + Vector2.from_angle(a) * 70.0, Vector2.from_angle(a) * mv.speed, tele + beat * float(w), mv.r, SCALE, mv.len)
			act = beat * float(mv.waves - 1) + mv.len / mv.speed
		TWINS:
			at = o
			need = int(_c["twins"]["need"])
			_next = tele + 1.2
			spin = to_p.angle() + PI * 0.5
			aura_t = tele + float(_c["twins"]["aura_s"])
	what = kind
	t = 0.0
	casts[kind] += 1
	Sfx.ui(Sfx.SELECT)
	return tele + act


func clear_attack() -> void:
	if what == TWINS:
		aura_t = maxf(aura_t, 2.0)
	what = NONE
	t = 0.0
	need = 0
	spot.clear()
	spot_t.clear()
	spot_r.clear()
	spot_kind.clear()
	spot_done.clear()
	spot_a.clear()
	shot.clear()
	shot_v.clear()
	shot_t.clear()
	shot_r.clear()
	shot_kind.clear()
	shot_run.clear()
	cut.clear()
	cut_d.clear()
	cut_t.clear()
	cut_done.clear()
	dash_left = 0


func _spot(p: Vector2, when: float, r: float, kind: int, a: float) -> void:
	spot.append((p * 0.5).round() * 2.0)
	spot_t.append(when)
	spot_r.append(r)
	spot_kind.append(kind)
	spot_done.append(0)
	spot_a.append(a)


func _shot(p: Vector2, v: Vector2, when: float, r: float, kind: int, run: float) -> void:
	shot.append(p)
	shot_v.append(v)
	shot_t.append(when)
	shot_r.append(r)
	shot_kind.append(kind)
	shot_run.append(run)


func _aim_dash(o: Vector2, d: Vector2, when: float) -> void:
	dash_from = o
	dash_dir = d
	dash_t = when
	var free := 20.0
	while free < dash_len and (o + d * free).distance_to(arena.center) < arena.radius - 50.0 and not ArenaGrid.blocks(o + d * free, 16.0):
		free += 12.0
	dash_free = free


func _inside(p: Vector2, margin: float) -> Vector2:
	return arena.center + (p - arena.center).limit_length(arena.radius - ArenaGrid.RING - margin)


func _free(p: Vector2) -> bool:
	return p.distance_to(arena.center) < arena.radius - 50.0 and not ArenaGrid.blocks(p, 8.0)


## Altura do pé do que voa: cabeças e tufões passam no ar, barbatanas e escamas rente ao chão.
static func foot_of(kind: int) -> Vector2:
	return Vector2(0, 14) if kind == HEAD else Vector2.ZERO


func _attack_tick(delta: float, player: Node2D, body: Node2D, _b: Node) -> void:
	var p := player.global_position
	for i in spot.size():
		if spot_done[i] == 0 and t >= spot_t[i]:
			spot_done[i] = 1
			_land(i)
			if p.distance_squared_to(spot[i]) < pow(spot_r[i] + PLAYER_R * 0.6, 2.0):
				_hurt(player)
	for i in range(shot.size() - 1, -1, -1):
		if t < shot_t[i]:
			continue
		if shot_kind[i] == CYCLONE:
			shot[i] = cyclone(i, t - shot_t[i])
		else:
			var step := shot_v[i] * delta
			shot[i] += step
			shot_run[i] -= step.length()
		if shot_kind[i] == CYCLONE or shot_kind[i] == FIN or _free(shot[i]):
			if p.distance_squared_to(shot[i] + foot_of(shot_kind[i])) < pow(shot_r[i] + PLAYER_R * 0.6, 2.0):
				_hurt(player)
			if shot_run[i] > 0.0:
				continue
		_drop_shot(i)
	for i in cut.size():
		if cut_done[i] == 0 and t >= cut_t[i]:
			cut_done[i] = 1
			if i % 3 == 0:
				Sfx.at(Sfx.BREAK, cut[i])
				Cam.kick_in(get_tree(), 4.0)
			if _near_line(p, cut[i] - cut_d[i] * cut_len * 0.5, cut[i] + cut_d[i] * cut_len * 0.5, width * 0.5):
				_hurt(player)
	match what:
		CRUNCH:
			if dash_left > 0 and t >= _next:
				dash_left -= 1
				_spot(_inside(p, 30.0), _next + beat - 0.12, _r, JAW, 0.0)
				_next += beat
		FLARE:
			_dash_tick(player, body)
		WRAP:
			if t >= tele:
				for k in WRAP_N:
					if p.distance_squared_to(wrap_at(float(k) / float(WRAP_N))) < pow(width * 0.5 + PLAYER_R * 0.6, 2.0):
						_hurt(player)
						break
		CANNON:
			if t >= tele:
				spin += signf(_turn) * size * 1.1 * delta / act
				if _near_line(p, at + beam_dir() * 40.0, at + beam_dir() * dash_len, width * 0.5):
					_hurt(player)
		TWINS:
			_twins_tick(delta, player, body)
	if t >= tele + act:
		clear_attack()


## Lugar do tufão `i`, `u` s depois de sair: espiral que abre.
func cyclone(i: int, u: float) -> Vector2:
	return at + shot_v[i].rotated(_turn * u) * (54.0 + size * u)


func beam_dir() -> Vector2:
	return Vector2.from_angle(spin)


## Ponto do oito do Laço, 0 a 1.
func wrap_at(u: float) -> Vector2:
	var a := u * TAU
	return at + Vector2(cos(a) * WRAP_A, sin(a * 2.0) * WRAP_B).rotated(spin)


func _hurt(player: Node2D) -> void:
	if _hit_cd > 0.0:
		return
	_hit_cd = 0.6
	hits += 1
	player.call("hurt", _dmg, _k_id, Stats.SPECIAL, _ty)


func _near_line(p: Vector2, a: Vector2, b: Vector2, half: float) -> bool:
	return p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < pow(half + PLAYER_R * 0.6, 2.0)


func _land(i: int) -> void:
	var o := spot[i]
	match spot_kind[i]:
		PEARL, PILLAR:
			if i % 4 == 0:
				Sfx.at(Sfx.SHAKE, o)
			Parts.burst(get_tree(), Parts.SPARK, o, 3, 140.0, -PI * 0.5, 1.6, TINT[0] if spot_kind[i] == PILLAR else TINT[1], 3.0, 0.4)
		_:
			Sfx.at(Sfx.LAND, o)
			Cam.kick_in(get_tree(), 3.0)
			Parts.burst(get_tree(), Parts.DUST, o, 6, 150.0, -PI * 0.5, TAU, Color("dcd0c6"), 8.0, 0.5)
			Parts.burst(get_tree(), Parts.DEBRIS, o, 4, 190.0, -PI * 0.5, 2.6, Color("aea4aa"), 4.0, 0.6, o.y + 6.0)


func _drop_shot(i: int) -> void:
	Parts.burst(get_tree(), Parts.SPARK, shot[i], 3, 110.0, 0.0, TAU, Color("90e0f4"), 2.0, 0.3)
	shot.remove_at(i)
	shot_v.remove_at(i)
	shot_t.remove_at(i)
	shot_r.remove_at(i)
	shot_kind.remove_at(i)
	shot_run.remove_at(i)


func _dash_tick(player: Node2D, body: Node2D) -> void:
	if dash_left <= 0:
		return
	if t < dash_t:
		body.global_position = dash_from
		return
	var u := minf(1.0, (t - dash_t) / dash_s)
	var ran := minf(dash_free, dash_len * u)
	var was := body.global_position
	body.global_position = dash_from + dash_dir * ran
	if _near_line(player.global_position, was, body.global_position, width * 0.5):
		_hurt(player)
	if u >= 1.0 or ran >= dash_free:
		dash_left -= 1
		if dash_left > 0:
			var d := (player.global_position - body.global_position).normalized()
			_aim_dash(body.global_position, d if d != Vector2.ZERO else dash_dir, t + beat)


## Os dois dragões: o Kingdra no meio; dois corpos opostos giram e um gêiser nasce onde o jogador está.
func _twins_tick(delta: float, player: Node2D, body: Node2D) -> void:
	if t < tele:
		body.global_position = at.lerp(arena.center, smoothstep(0.2, 1.0, t / tele))
		return
	body.global_position = arena.center
	spin += _turn * delta
	var c: Dictionary = _c["twins"]
	var p := player.global_position
	for s in 2:
		var d := Vector2.from_angle(spin + PI * float(s))
		if _near_line(p, arena.center + d * float(c["r0"]), arena.center + d * float(c["r1"]), width * 0.5):
			_hurt(player)
	if t >= _next and t < tele + act - 1.2:
		_spot(_inside(p, 40.0), t + 0.95, _r, GEYSER, float(aura))
		_next = t + beat
