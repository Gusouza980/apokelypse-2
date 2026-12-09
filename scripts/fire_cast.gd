extends Node

const Vfx := preload("res://scripts/fire_vfx.gd")
const Fx := preload("res://scripts/fire_fx.gd")
## Peças da fatia visual-agua-planta-fogo (T4): partículas em lote, tremor da câmera, poses do corpo.
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const POSE_LUNGE := 1 ## charmander.gd POSE_*
const POSE_RECOIL := 3
const EMBER_HOT := Color(1.0, 0.55, 0.15)
const DUST := Color(0.77, 0.73, 0.66)
const DEBRIS := Color(0.35, 0.27, 0.22)
const WISP := preload("res://scripts/fire_wisp.gd")
const OVERHEAT_FX := preload("res://scripts/overheat_fx.gd")
const ORBIT_SHADER := preload("res://shaders/fire_orbit.gdshader")
## Visual das regras especiais de evolução (plano 2026-12-04-ataques-erros-e-evolucao): só desenho; regras e
## números ficam como estavam.
const AURA_SHADER := preload("res://shaders/fire_aura.gdshader")
const HAZE_FADE := 0.12 ## s de sobreposição entre os trechos do ar em chamas (um trecho por tique)
const TORCH_ARC := 46.0 ## px que a tocha sobe no meio do voo (o sprite da horda vai junto, por `lift`)
const TORCH_BODY := 14.0 ## meio corpo do inimigo: o cometa envolve o sprite, não os pés
const TONGUE_CAP := 18 ## línguas de fogo por Superaquecimento evoluído
const LOOP_FLAMES := 24 ## colunas de chamas por laço fechado, no máximo
const NITRO_MAX := 5.0 ## desenho: Nitro cheio (o teto da regra vem de `nitro` no golpe, 5 no web)

## Ataques de fogo além de Brasa, Lança-chamas e Giro de Fogo.
## Números e papéis iguais aos do jogo antigo. Visual (docs/plans/2026-11-29-vfx-fogo-golpes.md):
## efeitos curtos em lote no FireFx; o Fogo-fátuo é um fantasma (fire_wisp.gd) que dispara brasas.

const IDS: Array[String] = [
	"heat-wave", "will-o-wisp", "flame-wheel", "flame-charge",
	"fire-punch", "eruption", "overheat",
]

## Candidatos do Combat (sem alocar por golpe).
static var _foes := PackedInt32Array()

## Roda de Fogo: roda de chamas em volta dos pés enquanto o golpe está equipado e o jogador anda.
const WHEEL_R := 20.0
const WHEEL_PAD := 30.0

var _cd: Dictionary = {}
var _patches: Array = []
var _meteors: Array = []
var _charge_left := 0.0
var _nitro := 0
var _nitro_t := 0.0
## Onda de Calor evoluída: zonas de ar em chamas {pos, r, t, life, next, id}.
var _hazes: Array = []
## Roda de Fogo evoluída: caminho das poças [{pos, t}] e a folga até o próximo laço.
var _path: Array = []
var _loop_wait := 0.0
var _clock := 0.0
## Soco de Fogo evoluído: inimigos em chamas no ar {ref, from, to, u, dmg}.
var _throws: Array = []
var _wheel_dir := Vector2.RIGHT
var _wisp_serial := 0
var _ghosts: Array[Node2D] = []
var _wheel: Sprite2D
var _wheel_mat: ShaderMaterial
var _wheel_k := 0.0
var _wheel_rot := 0.0
var _overheat: Node2D
## Chamas do Nitro em volta do jogador (Ataque de Chamas evoluído).
var _aura: Sprite2D
var _aura_mat: ShaderMaterial
var _aura_k := 0.0
var _aura_ember := 0.0


func _process(delta: float) -> void:
	var player := get_parent() as Node2D
	if player == null or bag_of(player) == null:
		return
	if bool(player.get("down")):
		return
	_tick_world(delta, player)
	var owned: Variant = bag_of(player).get("moves")
	if not (owned is Array):
		return
	_wheel_look(player, owned as Array, delta)
	_nitro_look(player, delta)
	if _charge_left > 0.0:
		_charge_left -= delta
		return
	for item in owned:
		if not (item is Dictionary):
			continue
		var move: Dictionary = item
		var id := str(move.get("id", ""))
		if not IDS.has(id):
			continue
		var left := float(_cd.get(id, 0.0)) - delta
		if left > 0.0:
			_cd[id] = left
			continue
		_cd[id] = float(move.get("cd", 1.0)) * float(player.get("cd_mul")) * _kind_factor(player, "kind_cd_mul", move)
		_cast(player, id, move)


func _cast(player: Node2D, id: String, move: Dictionary) -> void:
	Sfx.shot(move, player.global_position)
	var aim := float(player.get("aim"))
	var dmg := _dmg(player, move)
	match id:
		"heat-wave":
			var ring_r := float(move.get("radius", 95.0)) * Combat.reach_of(player, move)
			_ring(player, ring_r, dmg, int(move.get("stoke", 3)))
			if float(move.get("haze", 0.0)) > 0.0:
				_haze(player.global_position, ring_r, float(move["haze"]), id)
		"will-o-wisp":
			_wisp(player, aim, move)
		"flame-wheel":
			var vel: Vector2 = player.get("velocity")
			if vel.length() > 8.0:
				_wheel_dir = vel.normalized()
			var hot := 1.0 + float(move.get("rolling", 1.0)) * 0.35
			var patch_r := float(move.get("radius", 28.0)) * Combat.reach_of(player, move)
			_patches.append({
				"pos": player.global_position,
				"life": float(move.get("dur", 2.6)),
				"dmg": dmg * hot,
				"radius": patch_r,
				"tick": 0.0,
			})
			if int(move.get("loopBurst", 0)) > 0:
				_loop(player.global_position, dmg * hot * float(move["loopBurst"]))
			var side := patch_r * 2.6
			Fx.spawn(get_tree(), Fx.PATCH, player.global_position, Vector2(side, side), float(move.get("dur", 2.6)))
			Fx.spawn(get_tree(), Fx.L_GROUND, player.global_position, Vector2(side, side * 0.5) * 1.3, float(move.get("dur", 2.6)), Fx.LIGHT_HYPER)
		"flame-charge":
			_dash(player, aim, float(move.get("radius", 115.0)) * Combat.reach_of(player, move), float(move.get("width", 36.0)) * Combat.area_of(player, move), dmg, move)
		"fire-punch":
			_punch(player, aim, float(move.get("radius", 36.0)) * Combat.reach_of(player, move), dmg, move)
		"eruption":
			_erupt(player, move, dmg)
		"overheat":
			_charge_left = float(move.get("charge", 0.6))
			_cd[id] = float(move.get("cd", 3.2)) * float(player.get("cd_mul")) + _charge_left
			_overheat_fx(player).call("charge", _charge_left, aim)
			get_tree().create_timer(_charge_left).timeout.connect(func() -> void:
				if is_instance_valid(player):
					var shot_aim := float(player.get("aim"))
					var reach_ := float(move.get("radius", 170.0)) * Combat.reach_of(player, move)
					_overheat_fx(player).call("fire", shot_aim, reach_, float(move.get("width", 56.0)) * Combat.area_of(player, move))
					if float(move.get("combustAll", 0.0)) > 0.0:
						_combust_all(player.global_position, float(move["combustAll"]), float(move.get("combust", 1.0)))
					_cone(player, shot_aim, reach_, dmg, float(move.get("combust", 0.0)))
			)


func _tick_world(delta: float, player: Node2D) -> void:
	_clock += delta
	_loop_wait -= delta
	if _nitro > 0:
		_nitro_t -= delta
		if _nitro_t <= 0.0:
			_set_nitro(player, 0)
	_tick_hazes(delta)
	_tick_throws(delta)
	var next_p: Array = []
	for item in _patches:
		var patch: Dictionary = item
		patch["life"] = float(patch["life"]) - delta
		if float(patch["life"]) <= 0.0:
			continue
		patch["tick"] = float(patch["tick"]) - delta
		if float(patch["tick"]) <= 0.0:
			patch["tick"] = 0.35
			_hurt_radius(patch["pos"], float(patch["radius"]), float(patch["dmg"]) * 0.35, 1, "Roda de Fogo", Stats.PHYSICAL)
		next_p.append(patch)
	_patches = next_p
	var next_m: Array = []
	for item in _meteors:
		var rock: Dictionary = item
		rock["t"] = float(rock["t"]) - delta
		if float(rock["t"]) > 0.0:
			next_m.append(rock)
			continue
		var hit_r := float(rock["radius"])
		if rock.has("giant"):
			_giant_fx(rock["pos"], hit_r)
		Fx.spawn(get_tree(), Fx.BLAST, rock["pos"], Vector2.ONE * hit_r * 2.8, 0.7, 1.0)
		Fx.spawn(get_tree(), Fx.SCORCH, rock["pos"], Vector2.ONE * hit_r * 2.2, 4.0)
		# Queda da rocha (T4): tremor, luz no chão, detritos e brasas.
		var at: Vector2 = rock["pos"]
		Fx.spawn(get_tree(), Fx.L_GROUND, at, Vector2(hit_r * 3.0, hit_r * 1.4), 0.6, Fx.LIGHT_HYPER)
		Parts.burst(get_tree(), Parts.DEBRIS, at - Vector2(0, 6), 8, 200.0, -PI * 0.5, 2.2, DEBRIS, 3.0, 0.7, at.y + 4.0)
		Parts.burst(get_tree(), Parts.EMBER, at - Vector2(0, 10), 6, 70.0, -PI * 0.5, 2.0, EMBER_HOT, 2.0, 0.8)
		Cam.kick_in(get_tree(), 3.0)
		_hurt_radius(rock["pos"], hit_r, float(rock["dmg"]), 2, "Erupção", Stats.SPECIAL)
	_meteors = next_m


func _ring(player: Node2D, radius: float, dmg: float, stoke: int) -> void:
	Fx.spawn(get_tree(), Fx.WAVE, player.global_position + Vector2(0, -6), Vector2.ONE * radius * 2.2, 0.5)
	Fx.spawn(get_tree(), Fx.L_GROUND, player.global_position, Vector2(radius * 2.4, radius * 1.1), 0.55, Fx.LIGHT_HYPER)
	var n := Combat.each_in_circle(player.global_position, radius, _buffer())
	for k in n:
		var ref := _foes[k]
		if player.global_position.distance_to(Combat.pos(ref)) > radius:
			continue
		Combat.crit_hurt(ref, dmg, "Onda de Calor", Stats.SPECIAL)
		Combat.ignite(ref, stoke if Combat.burn_stacks(ref) > 0 else 1)


func _dash(player: Node2D, aim: float, reach: float, width: float, dmg: float, move: Dictionary) -> void:
	var dir := Vector2.from_angle(aim)
	var start := player.global_position
	var dest := start + dir * reach
	player.global_position = dest
	# Cópias fantasmas no caminho e poeira na largada (T4).
	if player.has_method("afterimage"):
		player.call("afterimage", start, dest, 3)
	Parts.burst(get_tree(), Parts.DUST, start, 3, 50.0, aim + PI, 1.4, DUST, 10.0, 0.5)
	Cam.kick_in(get_tree(), 2.0)
	# Rastro de chamas do início ao destino, um clarão na largada e uma explosão pequena na chegada.
	var lift := Vector2(0, -12)
	var span := reach + 30.0
	Fx.spawn(get_tree(), Fx.STREAK, start + dir * (reach * 0.5 - 6.0) + lift, Vector2(span, width * 1.7), 0.38, span / (width * 1.7), aim)
	Fx.spawn(get_tree(), Fx.FLARE, start + lift, Vector2.ONE * 48.0, 0.3)
	Fx.spawn(get_tree(), Fx.BLAST, dest + lift, Vector2.ONE * 72.0, 0.4, 0.4)
	var burning := _burning_along(start, dest, width) if float(move.get("combust", 0.0)) > 0.0 else PackedInt32Array()
	var hit := Combat.hit_capsule(start, dest, width, dmg * (1.0 + float(_nitro) * float(Balance.evo["nitro_dmg"])), "Ataque de Chamas", 1, Stats.PHYSICAL)
	for ref in burning:
		Combat.combust(ref, float(move["combust"]))
	if hit > 0:
		_nitro_t = float(Balance.evo["nitro_dur"])
		_set_nitro(player, mini(int(move.get("nitro", 5)), _nitro + hit))


## Quantos Nitros: o jogador anda 5% mais rápido por um (player.js nitroN); o companheiro não tem o campo.
func _set_nitro(player: Node2D, n: int) -> void:
	_nitro = n
	player.set("nitro_n", n)


## Quem já queimava na faixa da investida antes dela (a queimadura que ela mesma põe não conta).
func _burning_along(a: Vector2, b: Vector2, width: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := Combat.each_in_circle((a + b) * 0.5, a.distance_to(b) * 0.5 + width, _buffer())
	for k in n:
		var ref := _foes[k]
		if Combat.burn_stacks(ref) > 0 and ShotSystem._seg_dist2(a, b, Combat.pos(ref)) <= width * width:
			out.append(ref)
	return out


func _punch(player: Node2D, aim: float, radius: float, dmg: float, move: Dictionary) -> void:
	var stacks := int(move.get("burn", 2))
	var torch := float(move.get("torch", 3.0))
	var torch_r := float(move.get("torchR", 44.0)) * Combat.area_of(player, move)
	var at := player.global_position + Vector2(0, -14)
	Fx.spawn(get_tree(), Fx.SLASH, at, Vector2.ONE * (radius + 18.0) * 2.0, 0.24, 0.7, aim)
	Fx.spawn(get_tree(), Fx.FLARE, at + Vector2.from_angle(aim) * radius * 0.75, Vector2.ONE * 52.0, 0.28)
	# O corpo vai no soco; faíscas e luz no punho (T4).
	player.call("pose", POSE_LUNGE, Vector2.from_angle(aim) * 10.0, 0.22)
	var fist := at + Vector2.from_angle(aim) * radius * 0.75
	Parts.burst(get_tree(), Parts.SPARK, fist, 8, 160.0, aim, 1.6, EMBER_HOT, 2.0, 0.35, player.global_position.y)
	Fx.spawn(get_tree(), Fx.L_FLASH, fist, Vector2(70, 70), 0.2, Fx.LIGHT_HYPER)
	var n := Combat.each_in_circle(player.global_position, radius, _buffer())
	var struck := PackedInt32Array()
	for k in n:
		var ref := _foes[k]
		var rel := Combat.pos(ref) - player.global_position
		if rel.length() > radius + Combat.radius(ref):
			continue
		if absf(wrapf(rel.angle() - aim, -PI, PI)) > 0.7:
			continue
		Combat.crit_hurt(ref, dmg, "Soco de Fogo", Stats.PHYSICAL)
		Combat.ignite(ref, stacks)
		struck.append(ref)
	for ref in struck:
		_torch(ref, torch, torch_r)
	# Evoluído: só voam as tochas que sobrariam (as `torch_throws` últimas), para não procurar o grupo à toa.
	if int(move.get("torchThrow", 0)) > 0:
		var flying := 0
		for i in range(struck.size() - 1, -1, -1):
			if flying >= int(Balance.evo["torch_throws"]):
				break
			if Combat.is_alive(struck[i]) and not Combat.is_heavy(struck[i]):
				_throw(struck[i], dmg * float(Balance.evo["torch_blast_dmg"]))
				flying += 1


## A tocha segue o alvo pela ref do Combat; para se ele morrer.
func _torch(ref: int, seconds: float, radius: float) -> void:
	var ticks := int(seconds / 0.4)
	for i in ticks:
		get_tree().create_timer(0.4 * float(i + 1)).timeout.connect(func() -> void:
			if not Combat.is_alive(ref):
				return
			var at := Combat.pos(ref)
			Fx.spawn(get_tree(), Fx.FLARE, at + Vector2(0, -14), Vector2.ONE * 40.0, 0.4)
			_hurt_radius(at, radius, 6.0, 1, "Tocha", Stats.PHYSICAL)
		)


func _erupt(player: Node2D, move: Dictionary, dmg: float) -> void:
	var frac := 1.0
	var max_hp := float(player.get("max_hp"))
	if max_hp > 0.0:
		frac = clampf(float(player.get("hp")) / max_hp, 0.0, 1.0)
	# combat-fire.js eruption: a vida manda na quantidade de rochas e, em parte, no dano.
	var power := dmg * (float(Balance.evo["erupt_dmg_base"]) + float(Balance.evo["erupt_dmg_hp"]) * frac)
	var rain := _upgrade(player, "meteor_add")
	var count := maxi(1, int(round(float(move.get("count", 4)) * frac)) + rain)
	if int(move.get("giant", 0)) > 0 and frac >= float(Balance.evo["giant_hp"]):
		_giant(player, float(move.get("radius", 48.0)) * Combat.reach_of(player, move), power, float(move.get("fall", 0.7)) * (float(Balance.syn["meteor_fall"]) if rain > 0 else 1.0), count)
	var manual := _manual_aim(player)
	var near := 0 if manual else _nearest_few(player.global_position, float(Balance.evo["erupt_reach"]), int(Balance.evo["erupt_near"]))
	for i in count:
		var pos := _rock_spot(player, manual, near)
		var fall := float(move.get("fall", 0.7)) * (float(Balance.syn["meteor_fall"]) if rain > 0 else 1.0)
		var rock_r := float(move.get("radius", 48.0)) * Combat.reach_of(player, move)
		_meteors.append({
			"pos": pos,
			# combat-fire.js eruption: uma rocha a cada `erupt_gap` s.
			"t": fall + float(i) * float(Balance.evo["erupt_gap"]),
			"dmg": power,
			"radius": rock_r,
		})
		# Aviso no chão e a rocha em arco do Charmander até o alvo (web: drawLavaRock). O aviso aparece já no
		# lançamento e acende até o dano; a rocha `i` sai `i * erupt_gap` s depois e voa `fall` s, pousando junto
		# com o dano.
		var gap := float(i) * float(Balance.evo["erupt_gap"])
		Fx.spawn(get_tree(), Fx.MARK, pos, Vector2.ONE * rock_r * 2.0, fall + gap)
		Fx.spawn(get_tree(), Fx.ROCK, player.global_position + Vector2(0, -24), Vector2(72, 72), fall, 0.0, 0.0, pos, 150.0, gap)


## Erupção: os inimigos mais próximos (refs e distâncias ao quadrado, em ordem).
var _near_refs := PackedInt32Array()
var _near_d := PackedFloat32Array()


## Mira no mouse (o G.Settings 'aim' = manual do web); o companheiro não tem.
func _manual_aim(player: Node2D) -> bool:
	return player.get("aim_mouse") == true


## Deixa em `_near_refs` os até `want` inimigos mais próximos de `at` ao alcance e devolve quantos são.
func _nearest_few(at: Vector2, reach: float, want: int) -> int:
	if _near_refs.size() < want:
		_near_refs.resize(want)
		_near_d.resize(want)
	var n := Combat.each_in_circle(at, reach, _buffer())
	var got := 0
	for k in n:
		var ref := _foes[k]
		var d := at.distance_squared_to(Combat.pos(ref))
		if got == want and d >= _near_d[got - 1]:
			continue
		var j := mini(got, want - 1)
		while j > 0 and _near_d[j - 1] > d:
			_near_d[j] = _near_d[j - 1]
			_near_refs[j] = _near_refs[j - 1]
			j -= 1
		_near_d[j] = d
		_near_refs[j] = ref
		got = mini(got + 1, want)
	return got


## combat-fire.js eruption: onde cai uma rocha. Mira manual: à frente, na mira. Automática: num sorteado entre os mais
## próximos, com um pequeno desvio; sem ninguém ao alcance, em volta. Sorteios com a RNG da run.
func _rock_spot(player: Node2D, manual: bool, near: int) -> Vector2:
	var e: Dictionary = Balance.evo
	var origin := player.global_position
	if manual:
		var arc := float(e["erupt_manual_arc"])
		var a := float(player.get("aim")) + Rng.combat.randf_range(-arc, arc)
		var d := float(e["erupt_manual_dist"]) + Rng.combat.randf_range(-float(e["erupt_manual_near"]), float(e["erupt_manual_far"]))
		return origin + Vector2.from_angle(a) * d
	var spread: Array = e["erupt_jitter"] if near > 0 else e["erupt_spread"]
	var base := Combat.pos(_near_refs[Rng.combat.randi_range(0, near - 1)]) if near > 0 else origin
	return base + Vector2(Rng.combat.randf_range(-float(spread[0]), float(spread[0])), Rng.combat.randf_range(-float(spread[1]), float(spread[1])))


func _cone(player: Node2D, aim: float, reach: float, dmg: float, combust: float) -> void:
	var dir := Vector2.from_angle(aim)
	# Superaquecimento (T4): o Charmander recua, a câmera treme e a boca acende.
	player.call("pose", POSE_RECOIL, -dir * 8.0, 0.3)
	Cam.kick_in(get_tree(), 5.0)
	Fx.spawn(get_tree(), Fx.L_FLASH, player.global_position + Vector2(0, -14) + dir * 20.0, Vector2(110, 110), 0.3, Fx.LIGHT_WARM)
	var n := Combat.each_in_circle(player.global_position, reach, _buffer())
	for k in n:
		var ref := _foes[k]
		var rel := Combat.pos(ref) - player.global_position
		var along := rel.dot(dir)
		if along < 0.0 or along > reach:
			continue
		if absf(wrapf(rel.angle() - aim, -PI, PI)) > 0.45:
			continue
		var burning := Combat.burn_stacks(ref) > 0
		Combat.crit_hurt(ref, dmg, "Superaquecimento", Stats.SPECIAL)
		Combat.ignite(ref, 1)
		# Combustão em quem já queimava antes do raio.
		if burning and combust > 0.0:
			Combat.combust(ref, combust)


## Superaquecimento evoluído (combat-fire.js combustAll): estoura a queimadura de todos em volta antes do raio.
func _combust_all(at: Vector2, radius: float, k: float) -> void:
	var n := Combat.each_in_circle(at, radius, _buffer())
	var tongues := 0
	for i in n:
		# Desenho: língua de fogo do queimado até o jogador (lida antes da combustão zerar a queimadura).
		if tongues < TONGUE_CAP and Combat.burn_stacks(_foes[i]) > 0:
			_tongue(Combat.pos(_foes[i]), at, tongues)
			tongues += 1
		Combat.combust(_foes[i], k)
	if tongues > 0:
		Fx.spawn(get_tree(), Fx.L_FLASH, at - Vector2(0, 14), Vector2(130, 130), 0.4, Fx.LIGHT_WARM)
		Fx.spawn(get_tree(), Fx.FLARE, at - Vector2(0, 14), Vector2.ONE * 60.0, 0.45)


## Língua de fogo do queimado (`from`, pés) até o jogador (`to`): sai do meio do corpo e chega no peito.
func _tongue(from: Vector2, to: Vector2, k: int) -> void:
	var a := from - Vector2(0, 12)
	var b := to - Vector2(0, 16)
	var d := a.distance_to(b)
	if d < 8.0:
		return
	Fx.spawn(get_tree(), Fx.E_TONGUE, (a + b) * 0.5, Vector2(d, 22.0), 0.5, 0.0, (b - a).angle(), null, 0.0, 0.012 * float(k % 6))


## Onda de Calor evoluída (combat-fire.js hazeStart): o ar fica em chamas; outra onda quase no mesmo lugar só
## prolonga a zona, em vez de empilhar.
func _haze(at: Vector2, radius: float, seconds: float, id: String) -> void:
	var e: Dictionary = Balance.evo
	var life := float(e["haze_delay"]) + seconds
	var merge := float(e["haze_merge"])
	for item in _hazes:
		var zone: Dictionary = item
		var old: Vector2 = zone["pos"]
		if zone["id"] == id and absf(old.x - at.x) < merge and absf(old.y - at.y) < merge:
			zone["life"] = maxf(float(zone["life"]), float(zone["t"]) + life)
			zone["r"] = radius
			# Desenho: a zona reaviva (o trecho atual segue; o próximo tique desenha o resto).
			Parts.burst(get_tree(), Parts.EMBER, old - Vector2(0, 6), 6, 70.0, -PI * 0.5, 2.6, EMBER_HOT, 2.0, 0.8)
			return
	_hazes.append({"id": id, "pos": at, "r": radius, "t": 0.0, "life": life, "next": float(e["haze_first"])})
	# Desenho: o ar acende do centro para a borda durante `haze_delay` e fica até o primeiro tique.
	var first := minf(float(e["haze_first"]), life)
	_haze_fx(at, radius, first + HAZE_FADE, float(e["haze_delay"]) / (first + HAZE_FADE))


func _tick_hazes(delta: float) -> void:
	for i in range(_hazes.size() - 1, -1, -1):
		var zone: Dictionary = _hazes[i]
		zone["t"] = float(zone["t"]) + delta
		if float(zone["t"]) >= float(zone["next"]):
			zone["next"] = float(zone["next"]) + float(Balance.evo["haze_every"])
			var n := Combat.each_in_circle(zone["pos"], float(zone["r"]), _buffer())
			for k in n:
				if Combat.burn_stacks(_foes[k]) > 0:
					Combat.ignite(_foes[k], 1)
			# Desenho: um trecho por tique, que começa com o pulso, até o próximo tique (ou o fim da zona).
			var rest := float(zone["life"]) - float(zone["t"])
			if rest > 0.05:
				_haze_fx(zone["pos"], float(zone["r"]), minf(float(Balance.evo["haze_every"]), rest) + HAZE_FADE, 0.0)
		if float(zone["t"]) >= float(zone["life"]):
			_hazes.remove_at(i)


## Desenho do ar em chamas: um trecho de `seconds` (o shader faz o pulso no começo quando `ignite` = 0), luz e
## brasas subindo.
func _haze_fx(at: Vector2, radius: float, seconds: float, ignite: float) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.E_HAZE, at, Vector2.ONE * radius * 2.2, seconds, ignite)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(radius * 2.4, radius * 1.3), 0.5, Fx.LIGHT_HYPER)
	var embers := clampi(int(radius / 14.0), 4, 10)
	for k in embers:
		var p := at + Vector2.from_angle(float(k) * 2.39996) * radius * sqrt((float(k) + 0.5) / float(embers)) * 0.9
		Parts.burst(tree, Parts.EMBER, p, 1, 40.0, -PI * 0.5, 1.2, EMBER_HOT, 2.0, 0.9)


## Roda de Fogo evoluída (combat-fire.js rollLoop): voltar a menos de 30 px de uma poça de mais de 1 s, fechando um
## laço grande, estoura tudo o que está dentro (`dmg` e 3 queimaduras).
func _loop(at: Vector2, dmg: float) -> void:
	var e: Dictionary = Balance.evo
	_path.append({"pos": at, "t": _clock})
	while not _path.is_empty() and _clock - float((_path[0] as Dictionary)["t"]) > float(e["loop_keep"]):
		_path.pop_front()
	if _path.size() < 4 or _loop_wait > 0.0:
		return
	var from := -1
	var close := float(e["loop_close"])
	for i in _path.size() - 3:
		var point: Dictionary = _path[i]
		if _clock - float(point["t"]) > float(e["loop_min_age"]) and at.distance_squared_to(point["pos"]) < close * close:
			from = i
			break
	if from < 0:
		return
	var poly := PackedVector2Array()
	for i in range(from, _path.size()):
		poly.append((_path[i] as Dictionary)["pos"])
	var area := 0.0
	var center := Vector2.ZERO
	for i in poly.size():
		area += poly[i].cross(poly[(i + 1) % poly.size()])
		center += poly[i]
	center /= float(poly.size())
	if absf(area) * 0.5 < float(e["loop_area"]):
		return
	_loop_wait = float(e["loop_cd"])
	_path = [{"pos": at, "t": _clock}]
	var reach := 0.0
	for p in poly:
		reach = maxf(reach, p.distance_to(center))
	_loop_fx(poly, center, reach)
	var n := Combat.each_in_circle(center, reach + 20.0, _buffer())
	for k in n:
		var ref := _foes[k]
		if not Geometry2D.is_point_in_polygon(Combat.pos(ref), poly):
			continue
		Combat.crit_hurt(ref, dmg, "Roda de Fogo", Stats.PHYSICAL)
		Combat.ignite(ref, int(e["loop_burn"]))


## Desenho do laço fechado: colunas de chamas numa grade por dentro do polígono, acendendo do centro para a borda,
## com o chão queimado, luz e tremor.
func _loop_fx(poly: PackedVector2Array, center: Vector2, reach: float) -> void:
	var tree := get_tree()
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var step := maxf(26.0, sqrt(box.size.x * box.size.y / float(LOOP_FLAMES)))
	var placed := 0
	var y := box.position.y + step * 0.5
	var row := 0
	while y < box.end.y and placed < LOOP_FLAMES:
		var x := box.position.x + step * (0.25 if row % 2 == 0 else 0.75)
		while x < box.end.x and placed < LOOP_FLAMES:
			var p := Vector2(x, y)
			if Geometry2D.is_point_in_polygon(p, poly):
				var lag := clampf(p.distance_to(center) / maxf(reach, 1.0), 0.0, 1.0) * 0.22
				var tall := 52.0 + 24.0 * fmod(float(placed) * 0.618034, 1.0)
				Fx.spawn(tree, Fx.E_PILLAR, p - Vector2(0, tall * 0.5 - 4.0), Vector2(tall * 0.62, tall), 0.75, 0.0, 0.0, null, 0.0, lag)
				placed += 1
			x += step
		y += step * 0.87
		row += 1
	Fx.spawn(tree, Fx.SCORCH, center, Vector2.ONE * reach * 2.1, 3.0)
	Fx.spawn(tree, Fx.L_GROUND, center, Vector2(reach * 2.6, reach * 1.6), 0.9, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.EMBER, center - Vector2(0, 10), 10, 120.0, -PI * 0.5, 2.6, EMBER_HOT, 2.0, 1.0)
	Cam.kick_in(tree, 3.0)


## Soco de Fogo evoluído (combat-fire.js throwTorch): o inimigo em chamas voa para o meio do grupo mais denso por
## perto e explode ao cair. Os chefes ficam; no máximo duas tochas no ar (a mais velha cai onde está).
func _throw(ref: int, dmg: float) -> void:
	if not Combat.is_alive(ref) or Combat.is_heavy(ref):
		return
	var e: Dictionary = Balance.evo
	var from := Combat.pos(ref)
	var n := Combat.each_in_circle(from, float(e["torch_reach"]), _buffer())
	var to := Combat.densest_center(_foes, n, float(e["torch_group"]), ref)
	if to == Vector2.INF:
		return
	for item in _throws:
		if int((item as Dictionary)["ref"]) == ref:
			return
	_throws.append({"ref": ref, "from": from, "to": to, "u": 0.0, "dmg": dmg})
	while _throws.size() > int(e["torch_throws"]):
		# Desenho: a tocha que sai da fila cai onde está (o sprite volta ao chão).
		Combat.lift_to(int((_throws.pop_front() as Dictionary)["ref"]), 0.0)
	# Desenho: o inimigo vira um cometa em arco (o mesmo arco do `lift` do sprite) com a sombra no chão.
	var flight := float(e["torch_flight"])
	var body := Vector2(0, TORCH_BODY)
	Fx.spawn(get_tree(), Fx.E_COMET, from - body, Vector2(84, 52), flight, 0.0, 0.0, to - body, TORCH_ARC)
	Fx.spawn(get_tree(), Fx.E_SHADOW, from, Vector2(34, 14), flight, 0.0, 0.0, to)
	Parts.burst(get_tree(), Parts.DUST, from, 2, 40.0, -PI * 0.5, 2.0, DUST, 9.0, 0.45)


func _tick_throws(delta: float) -> void:
	for i in range(_throws.size() - 1, -1, -1):
		var item: Dictionary = _throws[i]
		var ref := int(item["ref"])
		if not Combat.is_alive(ref):
			_throws.remove_at(i)
			continue
		var u := minf(1.0, float(item["u"]) + delta / float(Balance.evo["torch_flight"]))
		item["u"] = u
		var at := (item["from"] as Vector2).lerp(item["to"], u)
		Combat.displace(ref, at - Combat.pos(ref))
		# Desenho: o sprite sobe no arco (4·h·u·(1−u), o mesmo do cometa no FireFx).
		var up := 4.0 * TORCH_ARC * u * (1.0 - u)
		Combat.lift_to(ref, up)
		if u < 1.0:
			if Engine.get_process_frames() % 3 == 0:
				Parts.burst(get_tree(), Parts.EMBER, at - Vector2(0, TORCH_BODY + up), 1, 30.0, 0.0, TAU, EMBER_HOT, 2.0, 0.4)
			continue
		_throws.remove_at(i)
		var r := float(Balance.evo["torch_blast"])
		Fx.spawn(get_tree(), Fx.BLAST, at, Vector2.ONE * r * 2.4, 0.4, 0.6)
		_torch_land_fx(at, r)
		Combat.hit_circle(at, r, float(item["dmg"]), "Soco de Fogo", 1, Stats.PHYSICAL)


## Desenho da queda da tocha: coluna de chamas, chão queimado, detritos, luz e um tranco.
func _torch_land_fx(at: Vector2, r: float) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.E_PILLAR, at - Vector2(0, 30), Vector2(46, 72), 0.6)
	Fx.spawn(tree, Fx.SCORCH, at, Vector2.ONE * r * 2.0, 3.0)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(r * 3.0, r * 1.5), 0.5, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 4), 5, 160.0, -PI * 0.5, 2.0, DEBRIS, 3.0, 0.6, at.y + 4.0)
	Parts.burst(tree, Parts.EMBER, at - Vector2(0, 10), 4, 80.0, -PI * 0.5, 2.0, EMBER_HOT, 2.0, 0.7)
	Cam.kick_in(tree, 1.5)


## Erupção evoluída (combat-fire.js eruption): com a vida quase cheia cai também uma rocha gigante no maior grupo,
## depois das outras.
func _giant(player: Node2D, radius: float, dmg: float, fall: float, count: int) -> void:
	var e: Dictionary = Balance.evo
	var wide := radius * float(e["giant_radius"])
	# Na mira manual a rocha gigante vai à frente, como no web.
	var n := 0 if _manual_aim(player) else Combat.each_in_circle(player.global_position, float(e["giant_sight"]), _buffer())
	var at := Combat.densest_center(_foes, n, wide)
	if at == Vector2.INF:
		var ahead: Array = e["giant_ahead"]
		var aim := float(player.get("aim"))
		at = player.global_position + Vector2(cos(aim) * float(ahead[0]), sin(aim) * float(ahead[1]))
	var wait := fall + float(count) * float(e["erupt_gap"]) + float(e["giant_wait"])
	# `giant` só muda o desenho da queda (_giant_fx); a regra é a das outras rochas.
	_meteors.append({"pos": at, "t": wait, "dmg": dmg * float(e["giant_dmg"]), "radius": wide, "giant": true})
	Fx.spawn(get_tree(), Fx.MARK, at, Vector2.ONE * wide * 2.0, wait)
	# Desenho: aviso próprio (sombra que cresce, runas, rachaduras), a rocha maior e mais alta, e a luz no chão.
	Fx.spawn(get_tree(), Fx.E_GIANT, at, Vector2.ONE * wide * 2.3, wait)
	Fx.spawn(get_tree(), Fx.L_GROUND, at, Vector2(wide * 2.6, wide * 1.4), wait, Fx.LIGHT_HYPER)
	# A rocha gigante sai depois da última rocha comum (`count * erupt_gap`) e pousa no instante do dano (`wait`).
	var depart := float(count) * float(e["erupt_gap"])
	Fx.spawn(get_tree(), Fx.ROCK, player.global_position + Vector2(0, -24), Vector2(220, 220), wait - depart, 0.0, 0.0, at, 280.0, depart)
	Cam.kick_in(get_tree(), 1.0)


## Queda da rocha gigante: explosão larga, colunas de chamas em volta, chão queimado por mais tempo, muitos
## detritos, clarão e tremor forte.
func _giant_fx(at: Vector2, hit_r: float) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.BLAST, at - Vector2(0, 10), Vector2.ONE * hit_r * 2.6, 0.9, 1.0)
	Fx.spawn(tree, Fx.E_COMBUST, at - Vector2(0, hit_r * 0.3), Vector2.ONE * hit_r * 2.4, 0.8)
	Fx.spawn(tree, Fx.SCORCH, at, Vector2.ONE * hit_r * 2.6, 8.0)
	Fx.spawn(tree, Fx.N_SHOCK, at, Vector2(hit_r * 3.4, hit_r * 1.9), 0.6)
	Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, 20), Vector2.ONE * hit_r * 3.4, 0.45, Fx.LIGHT_WARM)
	for k in 7:
		var p := at + Vector2.from_angle(float(k) * TAU / 7.0 + 0.3) * Vector2(hit_r * 0.75, hit_r * 0.45)
		Fx.spawn(tree, Fx.E_PILLAR, p - Vector2(0, 34), Vector2(44, 76), 0.9, 0.0, 0.0, null, 0.0, 0.04 * float(k))
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 8), 16, 280.0, -PI * 0.5, 2.6, DEBRIS, 4.0, 0.9, at.y + 4.0)
	Parts.burst(tree, Parts.EMBER, at - Vector2(0, 14), 12, 130.0, -PI * 0.5, 2.4, EMBER_HOT, 2.0, 1.1)
	Parts.burst(tree, Parts.DUST, at, 5, 90.0, -PI * 0.5, PI, DUST, 14.0, 0.8)
	Cam.kick_in(tree, 8.0)


func _wisp(player: Node2D, aim: float, move: Dictionary) -> void:
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		return
	var shot := _wisp_shot(player, move)
	var defs: Dictionary = bag_of(player).get("_defs")
	var ember_def: Dictionary = defs.get("ember", {})
	# Intervalo: o do Fogo-fátuo, com a recarga da Brasa (-25% no nível 4) e a do jogador.
	var ember_cd := float(shot.get("cd", 0.52)) / maxf(0.01, float(ember_def.get("cd", 0.52)))
	var interval := float(move.get("rate", 0.45)) * ember_cd * float(player.get("cd_mul"))
	# Web: mantém `count` fantasmas; os mais velhos somem.
	var keep: Array[Node2D] = []
	for ghost in _ghosts:
		if is_instance_valid(ghost) and not ghost.is_queued_for_deletion():
			keep.append(ghost)
	_ghosts = keep
	var count := maxi(1, int(move.get("count", 1)) + _upgrade(player, "turret_add"))
	for i in count:
		# Web (turret): nasce atrás do jogador, a 26 px, com ±0,6 rad de variação.
		var back := aim + PI + Rng.combat.randf_range(-0.6, 0.6)
		var ghost := Node2D.new()
		ghost.set_script(WISP)
		_wisp_serial += 1
		ghost.call("setup", move, shot, interval, fmod(float(_wisp_serial) * 0.618034, 1.0))
		world.add_child(ghost)
		ghost.global_position = player.global_position + Vector2(cos(back) * 26.0, sin(back) * 20.0)
		Fx.spawn(get_tree(), Fx.FLARE, ghost.global_position + Vector2(0, -20), Vector2.ONE * 44.0, 0.3)
		_ghosts.append(ghost)
	while _ghosts.size() > count:
		_ghosts.pop_front().call("dismiss")


## Stats da rajada do Fogo-fátuo: a Brasa do jogador como está agora (nível, melhorias, evolução;
## a base se ele não tiver a Brasa), mais a Saraivada (count_add), com o dano × wisp_ember_mul ×
## (dano do Fogo-fátuo / dano base dele), para as melhorias de dano do próprio golpe contarem.
func _wisp_shot(player: Node2D, move: Dictionary) -> Dictionary:
	var bag := bag_of(player)
	var defs: Dictionary = bag.get("_defs")
	var ember: Dictionary = bag.call("get_move", "ember")
	if ember.is_empty():
		ember = defs.get("ember", {})
	var shot := ember.duplicate(true)
	var wisp_base := maxf(1.0, float((defs.get("will-o-wisp", {}) as Dictionary).get("dmg", 14.0)))
	var own := float(move.get("dmg", wisp_base)) / wisp_base
	shot["dmg"] = float(ember.get("dmg", 18.0)) * Balance.wisp_ember_mul * own
	shot["count"] = int(ember.get("count", 1)) + int(player.get("count_add"))
	shot["label"] = "Fogo Fátuo"
	shot["palette"] = "wisp"
	return shot


func _overheat_fx(player: Node2D) -> Node2D:
	if not is_instance_valid(_overheat):
		_overheat = Node2D.new()
		_overheat.name = "OverheatFx"
		_overheat.set_script(OVERHEAT_FX)
		player.add_child(_overheat)
	return _overheat


## Roda de Fogo: roda de chamas girando nos pés enquanto o golpe está equipado e o jogador anda.
func _wheel_look(player: Node2D, owned: Array, delta: float) -> void:
	var has_wheel := false
	for item in owned:
		if item is Dictionary and str((item as Dictionary).get("id", "")) == "flame-wheel":
			has_wheel = true
			break
	var vel: Vector2 = player.get("velocity")
	var want := 1.0 if has_wheel and vel.length() > 8.0 else 0.0
	_wheel_k = move_toward(_wheel_k, want, delta * 4.0)
	if _wheel_k <= 0.0:
		if _wheel:
			_wheel.visible = false
		return
	if _wheel == null:
		_wheel_mat = Vfx.shader_material(ORBIT_SHADER)
		var side := (WHEEL_R + WHEEL_PAD) * 2.0
		_wheel_mat.set_shader_parameter("quad_px", side)
		_wheel_mat.set_shader_parameter("radius", WHEEL_R)
		_wheel_mat.set_shader_parameter("orbs", 4)
		# Achatada: a roda fica deitada no chão (vista de cima em 3/4).
		_wheel = Vfx.quad(_wheel_mat, Vector2(side, side * 0.6))
		_wheel.position = Vector2(0, -6)
		# Atrás do sprite (z −1, como a sombra): chamas no chão em volta dos pés.
		_wheel.z_index = -1
		player.add_child(_wheel)
	_wheel.visible = true
	_wheel_rot += delta * (6.0 + vel.length() * 0.04)
	_wheel_mat.set_shader_parameter("rot", _wheel_rot)
	_wheel_mat.set_shader_parameter("fade", _wheel_k)


## Ataque de Chamas evoluído: chamas em volta do corpo que crescem com o Nitro e somem quando ele acaba; brasas
## soltas na corrida. Um quad atrás do sprite (o jogador é um só, CLAUDE.md 1.1).
func _nitro_look(player: Node2D, delta: float) -> void:
	var want := clampf(float(_nitro) / NITRO_MAX, 0.0, 1.0)
	_aura_k = move_toward(_aura_k, want, delta * (3.0 if want > _aura_k else 1.2))
	if _aura_k <= 0.0:
		if _aura:
			_aura.visible = false
		return
	if _aura == null:
		_aura_mat = Vfx.shader_material(AURA_SHADER)
		_aura = Vfx.quad(_aura_mat, Vector2(72, 88))
		_aura.position = Vector2(0, -30)
		_aura.z_index = -1
		player.add_child(_aura)
	_aura.visible = true
	_aura_mat.set_shader_parameter("power", _aura_k)
	var vel: Vector2 = player.get("velocity")
	_aura_mat.set_shader_parameter("lean", clampf(-vel.x / 300.0, -1.0, 1.0))
	_aura_ember -= delta * (4.0 + 14.0 * _aura_k)
	if _aura_ember <= 0.0:
		_aura_ember = 1.0
		var p := player.global_position + Vector2(sin(_clock * 37.0) * 12.0, -8.0 - 10.0 * absf(sin(_clock * 23.0)))
		Parts.burst(get_tree(), Parts.EMBER, p, 1, 40.0 + 40.0 * _aura_k, -PI * 0.5 - vel.x * 0.002, 0.8, EMBER_HOT, 2.0, 0.6)


func _hurt_radius(at: Vector2, radius: float, dmg: float, stacks: int, nome: String, cat: int) -> void:
	Combat.hit_circle(at, radius, dmg, nome, stacks, cat)


func _buffer() -> PackedInt32Array:
	if _foes.is_empty():
		_foes.resize(Combat.MAX_REFS)
	return _foes


func _dmg(player: Node, move: Dictionary) -> float:
	return float(move.get("dmg", 10.0)) * Combat.attack_mul_of(player, Combat.cat_of(move), "fire") * _kind_factor(player, "kind_dmg_mul", move)


## Melhorias especiais do jogador pela forma do golpe (Embestida); o companheiro não tem.
func _kind_factor(player: Node, method: String, move: Dictionary) -> float:
	return float(player.call(method, move)) if player.has_method(method) else 1.0


func _upgrade(player: Node, prop: String) -> int:
	var v: Variant = player.get(prop)
	return int(v) if v != null else 0


func bag_of(player: Node) -> Node:
	return player.get_node_or_null("MoveBag")
