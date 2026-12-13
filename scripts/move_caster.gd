class_name MoveCaster
extends Node

## Lançador de golpes e potenciadores de uma unidade (plano companheiros-captura, T2): o jogador e cada companheiro
## usam o mesmo. Fica como filho do `host`, que expõe o que o lançamento lê: `aim`, `bag`, `cd_mul`, `count_add`,
## `hp`/`max_hp`, `grit`, `pinch_type`, `mono_fire`, `buffs`, `aura`, e opcionalmente `single_type()`,
## `pay_buff_cost(move)`, `attack_factor(cat, type)` (companheiro) e o `_hurt_cd`. Sai do `charmander.gd` sem mudar o
## que o jogador faz: ele só entrega a recarga e o dano para cá.

## Kinds que voam: vão para o ShotSystem em lote (plano golpes-agua-planta, T1).
const SHOT_KINDS: Array[String] = ["projectile", "bounce", "homing", "nova", "boomerang", "cone"]
## Kinds de área: vão para o AreaSystem com as regras do web (T2).
## Elétrico/Normal (plano golpes-eletrico-normal, T1): chain, spin e stun (a Onda de Trovão e as zonas de
## atordoar). Plano de erros (T3 e T4): gust, sting, sweep, quake e turret (fantasmas e boneco isca). Psíquico/Veneno (plano
## golpes-psiquico-veneno, T2): shove, pulse, meteor, mine, trail e orbit; e o boomerang nos tiros.
const AREA_KINDS: Array[String] = ["melee", "beam", "aura", "dash", "jet", "charge", "vortex", "chain", "spin", "stun",
	"shove", "pulse", "meteor", "mine", "trail", "orbit", "gust", "sting", "sweep", "quake", "turret"]
## Cores dos tipos (data/type_color.json), lidas uma vez para todas as unidades.
static var _type_colors: Dictionary = {}
const Fx := preload("res://scripts/fire_fx.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const SteelFx := preload("res://scripts/steel_fx.gd")
const DarkFx := preload("res://scripts/dark_fx.gd")
const GhostFx := preload("res://scripts/ghost_fx.gd")
const IceFx := preload("res://scripts/ice_fx.gd")
const EARTH_MUD := Color(0.35, 0.23, 0.12)
const EARTH_ROCK := Color(0.52, 0.49, 0.44)
const EARTH_DUST := Color(0.86, 0.73, 0.45)
const HEAD := 46.0 ## desenho: o "!" da Emboscada fica 46 px acima dos pés

var host: Node2D
## Jogador (true) ou companheiro (false): a cura da Bolha Saltitante só vale para o jogador.
var is_player := true
## Área própria (companheiro): efeitos que duram seguem quem lançou. null = a do mundo (jogador).
var area: AreaSystem
## Recarga restante de cada golpe e de cada potenciador (s), por id.
var generic_cd: Dictionary = {}
var buff_cd: Dictionary = {}
## Relógio dos lançamentos (Desquite evoluído) e, por golpe, quando saiu e quantos contragolpes já deu.
var _clock := 0.0
var _cast_at: Dictionary = {}
var _countered: Dictionary = {}
## Sorpresa evoluída: tempo até olhar de novo, por golpe.
var _ambush_wait: Dictionary = {}
static var _near := PackedInt32Array()


## Encurta (×`k`) o que falta da recarga do golpe `id` (Pássaro Bravo evoluído).
func scale_cd(id: String, k: float) -> void:
	if generic_cd.has(id):
		generic_cd[id] = float(generic_cd[id]) * k


func tick(delta: float) -> void:
	tick_generic(delta)
	tick_buffs(delta)


func tick_generic(delta: float) -> void:
	var bag: Node = host.get("bag")
	if bag == null:
		return
	var owned: Variant = bag.get("moves")
	if not (owned is Array):
		return
	var cd_mul := float(host.get("cd_mul"))
	_clock += delta
	for item in owned:
		var move: Dictionary = item
		if str(move.get("kind", "")) == "buff":
			continue
		var id := str(move.get("id", ""))
		if float(move.get("ambush", 0.0)) > 0.0:
			_ambush(id, move, delta)
		var left := float(generic_cd.get(id, 0.0)) - delta
		if left > 0.0:
			generic_cd[id] = left
			continue
		# Raio giratório: não sai outro enquanto o anterior dura, e a recarga espera (combat.js launch).
		if str(move.get("kind", "")) == "sweep":
			var sys := area if area != null else AreaSystem.of(get_tree())
			if sys and sys.has_sweep(move):
				generic_cd[id] = 0.0
				continue
		var uproar := _uproar(move)
		generic_cd[id] = float(move.get("cd", 0.6)) * cd_mul * _kind_factor("kind_cd_mul", move) * uproar
		# Superaquecimento (`cdAfterCharge`): a recarga só começa a contar depois da carga.
		if int(move.get("cdAfterCharge", 0)) > 0:
			generic_cd[id] = float(generic_cd[id]) + float(move.get("charge", 0.0))
		if uproar < 1.0:
			_uproar_fx(uproar)
		_cast_at[id] = _clock
		_countered[id] = 0
		spawn_generic(move)


## Hipervoz evoluída (combat-normal.js uproarCd): recarrega mais depressa quanto mais inimigos em cima.
func _uproar(move: Dictionary) -> float:
	if float(move.get("uproar", 0.0)) <= 0.0:
		return 1.0
	var e: Dictionary = Balance.evo
	var n := Combat.each_in_circle(host.global_position, float(e["uproar_radius"]), _buffer())
	return maxf(float(e["uproar_floor"]), 1.0 - float(e["uproar_per"]) * float(n))


## Desenho da Hipervoz evoluída: ressonância em volta, mais forte quanto mais a recarga encurtou (sutil).
func _uproar_fx(factor: float) -> void:
	var span := 1.0 - float(Balance.evo["uproar_floor"])
	var k := clampf((1.0 - factor) / maxf(span, 0.001), 0.0, 1.0)
	var side := 90.0 + 110.0 * k
	Fx.spawn(get_tree(), Fx.NE_UPROAR, host.global_position - Vector2(0, 12), Vector2(side, side), 0.5, 0.35 + 0.65 * k)


## Sorpresa evoluída (Emboscada): vários inimigos de vida cheia em cima valem uma palmada na hora, sem gastar a recarga.
func _ambush(id: String, move: Dictionary, delta: float) -> void:
	var left := float(_ambush_wait.get(id, 0.0)) - delta
	if left > 0.0:
		_ambush_wait[id] = left
		return
	var e: Dictionary = Balance.evo
	_ambush_wait[id] = float(e["ambush_every"])
	var center := Vector2.ZERO
	var fresh := 0
	var n := Combat.each_in_circle(host.global_position, float(e["ambush_radius"]), _buffer())
	for k in n:
		if Combat.hp_ratio(_near[k]) >= 0.999:
			center += Combat.pos(_near[k])
			fresh += 1
	if fresh < int(e["ambush_foes"]):
		return
	_ambush_wait[id] = float(e["ambush_wait"])
	var aim0 := float(host.get("aim"))
	host.set("aim", (center / float(fresh) - host.global_position).angle())
	spawn_generic(move)
	host.set("aim", aim0)
	# Desenho: "!" sobre a cabeça e linhas de foco fechando no grupo.
	var tree := get_tree()
	Fx.spawn(tree, Fx.NE_EXCLAIM, host.global_position - Vector2(0, HEAD), Vector2(34, 48), 0.6)
	Fx.spawn(tree, Fx.NE_FOCUS, center / float(fresh) - Vector2(0, 12), Vector2(150, 150), 0.35)
	Cam.kick_in(tree, 1.5)


## Desquite evoluído: por um tempo depois de lançado, cada golpe recebido devolve outro (até `counter`).
func counter_fire(move: Dictionary) -> void:
	var id := str(move.get("id", ""))
	if not _cast_at.has(id) or _clock - float(_cast_at[id]) > float(Balance.evo["counter_window"]):
		return
	if int(_countered.get(id, 0)) >= int(move.get("counter", 0)):
		return
	_countered[id] = int(_countered.get(id, 0)) + 1
	var shots := ShotSystem.of(get_tree())
	if shots:
		shots.counter_shot = true
	spawn_generic(move)
	if shots:
		shots.counter_shot = false


## Desquite: quem bateu em você há pouco, senão o mais próximo.
func _grudge() -> int:
	if host.has_method("grudge_target"):
		return int(host.call("grudge_target"))
	return Combat.nearest_ref(host.global_position, float(Balance.evo["foe_reach"]))


static func _buffer() -> PackedInt32Array:
	if _near.is_empty():
		_near.resize(Combat.MAX_REFS)
	return _near


## Fator do jogador pela forma do golpe (melhorias especiais); o companheiro não tem melhorias.
func _kind_factor(method: String, move: Dictionary) -> float:
	return float(host.call(method, move)) if host.has_method(method) else 1.0


## Cópia do golpe com os números que as melhorias especiais mudam no lançamento (Rajada extra: golpes mín./máx.;
## Impulso: velocidade dos projéteis e giro das órbitas). Sem melhoria, devolve o próprio golpe.
func _adjusted(stats: Dictionary) -> Dictionary:
	var multi := int(host.get("multi_add")) if host.get("multi_add") != null else 0
	var speed := float(host.get("shot_spd_mul")) if host.get("shot_spd_mul") != null else 1.0
	var hits := multi > 0 and float(stats.get("hitsMax", 0.0)) > 0.0
	# A cura da Bolha Saltitante vai para o jogador: o tiro do companheiro não cura.
	var no_leech := not is_player and float(stats.get("leech", 0.0)) > 0.0
	var fast := speed != 1.0 and stats.has("speed") and (SHOT_KINDS.has(str(stats.get("kind", ""))) or str(stats.get("kind", "")) == "orbit")
	if not hits and not fast and not no_leech:
		return stats
	var out := stats.duplicate()
	if no_leech:
		out["leech"] = 0.0
	if hits:
		var cap := int(Balance.syn["hits_cap"])
		var low := clampi(int(stats.get("hitsMin", 1)) + multi, 1, cap)
		out["hitsMin"] = low
		out["hitsMax"] = clampi(int(stats.get("hitsMax", low)) + multi, low, cap)
	if fast:
		out["speed"] = float(stats["speed"]) * speed
	return out


func spawn_generic(base: Dictionary) -> void:
	# O que um companheiro lança não usa a chance de crítico do jogador.
	Combat.by_ally = host.has_method("attack_factor")
	Combat.ally_kit = Combat.kit_of(host) if Combat.by_ally else 0
	_spawn_cast(base)
	Combat.by_ally = false


func _spawn_cast(base: Dictionary) -> void:
	var stats := _adjusted(base)
	var tint := tint_of(str(stats.get("type", "")))
	# Skin do jogador (web combat.js castLook): o tipo que ela pinta muda de cor. Companheiros nunca.
	if not Combat.by_ally and host.has_method("attack_color"):
		tint = host.call("attack_color", str(stats.get("type", "")), tint)
	var aim := float(host.get("aim"))
	var hp := float(host.get("hp"))
	var pinch: String = host.get("pinch_type")
	var extra := 1.0
	if pinch != "" and pinch == str(stats.get("type", "")) and pinch != "fire" and hp > 0.0 and hp < float(host.get("max_hp")) / 3.0:
		extra = 1.35
	if host.get("mono_fire") == false and _single_type() == str(stats.get("type", "")):
		extra *= 1.2
	# Revancha: 1 + grit do golpe × acúmulos (combat-normal.js gritMul).
	extra *= 1.0 + float(stats.get("grit", 0.0)) * float(host.get("grit"))
	extra *= _kind_factor("kind_dmg_mul", stats)
	var cat := Combat.cat_of(stats)
	var type := str(stats.get("type", ""))
	var mul := Combat.attack_mul_of(host, cat, type)
	var kind := str(stats.get("kind", ""))
	Sfx.shot(stats, host.global_position) # som do golpe lançado (forma × tipo; player.js:381 e run-ally.js:195)
	if host.has_method("cast_pose"):
		host.call("cast_pose", stats) # pose do corpo de quem lança (jogador: Brasa e Lança-chamas)
	if SHOT_KINDS.has(kind):
		var shots := ShotSystem.of(get_tree())
		if shots:
			if float(stats.get("seekAttacker", 0.0)) > 0.0:
				shots.forced_target = _grudge()
			shots.owner_node = host # Psíquico evoluído: os tiros giram em volta de quem lançou
			shots.fire(stats, host.global_position, aim, float(stats.get("dmg", 10)) * extra * mul, tint, int(host.get("count_add")))
			shots.forced_target = Combat.NONE
			shots.owner_node = null
		return
	if AREA_KINDS.has(kind):
		var sys := area if area != null else AreaSystem.of(get_tree())
		if sys:
			sys.cast(stats, host, float(stats.get("dmg", 10)) * extra * mul, tint)
		return
	push_warning("MoveCaster: forma sem sistema: %s" % kind)


## Lança cada potenciador equipado quando a recarga dele zera (a recarga também respeita cd_mul).
func tick_buffs(delta: float) -> void:
	var bag: Node = host.get("bag")
	if bag == null:
		return
	var owned: Variant = bag.get("buffs")
	if not (owned is Array):
		return
	var buffs: Buffs = host.get("buffs")
	var aura: BuffAura = host.get("aura")
	var cd_mul := float(host.get("cd_mul"))
	var potency := float(host.get("buff_potency")) if host.get("buff_potency") != null else 1.0
	for item in owned:
		var move: Dictionary = item
		var id := str(move.get("id", ""))
		var left := float(buff_cd.get(id, 0.0)) - delta
		if left > 0.0:
			buff_cd[id] = left
			continue
		buff_cd[id] = float(move.get("cd", 0.9)) * cd_mul
		buffs.cast(move, potency)
		Sfx.shot(move, host.global_position)
		if host.has_method("pay_buff_cost"):
			host.call("pay_buff_cost", move)
		if aura != null:
			aura.pulse(_host_tint(str(move.get("type", ""))))
			if str(move.get("type", "")) == "ground":
				_earth_buff_fx(id)
			elif str(move.get("type", "")) == "steel":
				# Aço (golpes-aco, T6): placas que se fecham ou engrenagem que engata; a aura (placas e engrenagens) é um nó no jogador.
				SteelFx.cast(host, id == "shift-gear")
			elif str(move.get("type", "")) == "dark":
				# Sombrio (golpes-sombrio, T6): selo que se fecha ou garras que raspam; a aura (selos e garras) é um nó no jogador.
				DarkFx.cast(host, id == "hone-claws")
			elif str(move.get("type", "")) == "ghost":
				# Fantasma (golpes-fantasma, T6): selo com chamas roxas ou véu que gira; a aura (chamas e véu) é um nó no jogador.
				GhostFx.cast(host, id == "phantom-force")
			elif str(move.get("type", "")) == "ice":
				# Gelo (golpes-gelo, T6): floco-selo com flocos ou cortinas de aurora; a aura (flocos e véu) é um nó no jogador.
				IceFx.cast(host, id == "aurora-veil")
	_update_aura(owned as Array, buffs, aura)


## Potenciadores de Terra (plano golpes-terra, T5): além do anel na cor do tipo, Reforçar levanta pedrinhas em volta dos
## pés e Lama Esportiva respinga lama. Só desenho.
func _earth_buff_fx(id: String) -> void:
	var feet := host.global_position
	var tree := host.get_tree()
	if id == "mud-sport":
		Parts.burst(tree, Parts.DROP, feet - Vector2(0, 4), 6, 110.0, -PI * 0.5, 2.4, EARTH_MUD, 3.0, 0.55, feet.y + 4.0)
	else:
		Parts.burst(tree, Parts.DEBRIS, feet - Vector2(0, 2), 5, 150.0, -PI * 0.5, 1.4, EARTH_ROCK, 3.0, 0.6, feet.y + 3.0)
		Parts.burst(tree, Parts.DUST, feet, 2, 30.0, -PI * 0.5, 2.6, EARTH_DUST, 10.0, 0.5)


## Elipse do chão: a cor do potenciador com mais acúmulos e a força pela fração dos acúmulos cheios.
func _update_aura(owned: Array, buffs: Buffs, aura: BuffAura) -> void:
	if aura == null:
		return
	var best := 0.0
	var tint := Color.WHITE
	for item in owned:
		var move: Dictionary = item
		var n := buffs.stacks_of(StringName(str(move.get("id", ""))))
		var frac := float(n) / maxf(1.0, float(move.get("stacks", 1)))
		if n > 0 and frac > best:
			best = frac
			tint = _host_tint(str(move.get("type", "")))
	aura.set_ground(tint, best)


func cooldown_left(id: String) -> float:
	return float(generic_cd.get(id, 0.0))


## Lança `move` já, sem esperar a recarga, e a reinicia (Ataque Rápido).
func fire_now(move: Dictionary, total_cd: float) -> void:
	generic_cd[str(move.get("id", ""))] = total_cd
	spawn_generic(move)


## Cor do tipo para quem lança: a da skin do jogador, se ela pinta o tipo (halo e aura do potenciador, web player.js draw).
func _host_tint(type_id: String) -> Color:
	var base := tint_of(type_id)
	return host.call("attack_color", type_id, base) if host.has_method("attack_color") else base


static func tint_of(type_id: String) -> Color:
	if _type_colors.is_empty():
		var colors: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/type_color.json"))
		_type_colors = colors if colors is Dictionary else {"_": "#cccccc"}
	return Color(str(_type_colors.get(type_id, "#cccccc")))


func _single_type() -> String:
	return str(host.call("single_type")) if host.has_method("single_type") else ""
