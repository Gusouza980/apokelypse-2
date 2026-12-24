class_name EasyPhase
extends Node

## Modo Fácil, spawn contínuo num anel logo fora da tela, como o jogo web (js/systems/spawner.js).
## Sem fenda. Para ao chegar no teto de vivos da dificuldade (data/difficulty.json, wild.alive_cap). A espécie sai da sacola do
## tempo da run (RunCast.pick) e nasce com a escala de vida, dano e velocidade desse tempo.

const RING_TRIES := 8
## Largura de mundo visível é a do web (camera_follow.VIEW_W); o anel nasce fora dela.
const RING_PAD := 40.0 # js/core/camera.js:83 (outerRadius = hypot(w, h) / 2 + 40)
## Achatamento vertical do anel (js/systems/spawner.js:99).
const RING_Y := 0.9

var _time := 0.0
var _acc := 2.0
## Segundos até a próxima maré (spawner.js:253): a primeira vem aos 50 s.
var _tide_t := 0.0
var _horde: HordeSystem
var _rng: RandomNumberGenerator


func _ready() -> void:
	add_to_group("phase")
	_rng = Rng.spawn
	_tide_t = Balance.tide_first
	# A horda comum vive em lote (HordeSystem, nó "Horda" da clareira). O elenco vem do RunLoader (set_cast).
	_horde = get_parent().get_node_or_null("Horda") as HordeSystem


func _common_alive() -> int:
	return Combat.common_alive()


## × da horda no tema do local (SiteTheme.horde_k; 1 fora da Zona Safari).
func _site_k() -> float:
	return SiteTheme.current().horde_k


func _alive_cap() -> int:
	return roundi(float(RunConfig.diff.alive_cap) * _site_k())


func _boss_pressure() -> float:
	return Balance.spawn_boss_pressure if Combat.boss_alive(&"milestone") else 1.0


## Chefe final vivo, ou a luta do líder do ginásio em curso (também entre um Pokémon e outro; plano kanto K3).
func _finale_up() -> bool:
	return Combat.boss_alive(&"finale") or get_tree().get_first_node_in_group(&"gym_fight") != null


func _process(delta: float) -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and str(run.get("state")) == "mewtwo":
		return
	if get_tree().get_first_node_in_group("rift_hold") != null:
		return
	if _finale_up():
		return
	_time += delta
	# Com chefe de minuto vivo, o relógio da maré para e o goteio cai a 25% (spawner.js:245 e 253).
	if not Combat.boss_alive(&"milestone"):
		_tide_t -= delta
		if _tide_t <= 0.0:
			_tide()
	var per_sec := Balance.spawn_rate(_time) * _boss_pressure() * RunConfig.diff.spawn * _site_k()
	_acc += per_sec * delta
	var alive := _common_alive()
	while _acc >= 1.0 and alive < _alive_cap():
		_acc -= 1.0
		_spawn_one()
		alive += 1


## Maré: uma avalanche de um lado só, a cada 38 a 56 s (spawner.js:253-262). Nasce até o teto de vivos.
func _tide() -> void:
	_tide_t = _rng.randf_range(Balance.tide_every_lo, Balance.tide_every_hi)
	var base := _rng.randf() * TAU
	var n := mini(_alive_cap() - _common_alive(), roundi(float(Balance.tide_base + int(floorf(_time / Balance.tide_per_secs))) * Balance.tide_k * RunConfig.diff.spawn * _site_k()))
	for i in n:
		_spawn_one(base + _rng.randf_range(-Balance.tide_spread, Balance.tide_spread))
	var run := get_tree().get_first_node_in_group("run")
	if run != null and n > 0:
		run.call("announce", "Maré de Pokémon!", 2.2, "tide")


## `angle`: direção do anel (rad) ou null para sortear (goteio normal).
func _spawn_one(angle: Variant = null) -> void:
	if _horde == null or _horde.species_count() == 0:
		return
	var cast := _horde.run_cast
	var sid := 0
	var hp_mul := 1.0
	var dmg_mul := 1.0
	var spd_mul := 1.0
	if cast != null:
		sid = cast.pick(_time, _rng)
		hp_mul = cast.hp_mul(_time)
		dmg_mul = cast.dmg_mul(_time)
		spd_mul = cast.spd_mul(_time)
	else:
		sid = _rng.randi() % _horde.species_count()
	var flies := (_horde.species_flags[sid] & HordeSystem.FLAG_HOVERS) != 0 or (WorldGen.lake and (_horde.species_flags[sid] & HordeSystem.FLAG_SWIMS) != 0)
	var role := -1
	if cast != null and _plain(_horde.species_kind[sid]):
		role = int(HordeSystem.KIND_OF.get(cast.wild_role(_time, _rng, _horde.role_counts()), -1))
	# Campo cheio: quem nasce com 85% do teto ou mais vem reforçado, para a dificuldade não cair (spawner.js:153).
	var packed := float(_common_alive()) >= float(_alive_cap()) * Balance.packed_from
	var at := _ring_point(flies, angle)
	# Brilhante (spawner.js rollShiny): um em `wild_one_in` vira um nó com a folha brilhante, no lugar do inimigo da horda.
	if ShinyWild.roll(int(_horde.species_dex[sid])):
		if ShinyWild.spawn(self, ShinyWild.def_of(cast, int(_horde.species_dex[sid]), sid), at, hp_mul, dmg_mul, spd_mul):
			return
	_horde.spawn(sid, at, hp_mul, dmg_mul, spd_mul, role, packed)


## Só quem persegue, investe ou atira de perto recebe papel extra (spawner.js ROLE_PLAIN: chase, charger, ranged, tank).
func _plain(k: int) -> bool:
	return k == HordeSystem.KIND_CHASE or k == HordeSystem.KIND_CHARGER or k == HordeSystem.KIND_RANGED


## Ponto do anel fora da tela, num ângulo sorteado: raio externo da câmera + rand(margem). Tenta algumas vezes achar
## chão livre (voadores não precisam), como o freePoint do web.
func _ring_point(flies: bool, forced: Variant = null) -> Vector2:
	return ring_point(get_tree(), _rng, flies, _rng.randf() * TAU if forced == null else float(forced))


## O mesmo anel em volta do jogador, no ângulo `angle` (rad); também usado pela horda para os rezagados.
static func ring_point(tree: SceneTree, rng: RandomNumberGenerator, flies: bool, angle: float) -> Vector2:
	var player := tree.get_first_node_in_group("player") as Node2D
	var origin := player.global_position if player else Vector2.ZERO
	var map := tree.get_first_node_in_group("clearing_map")
	var outer := outer_radius(tree.root.get_viewport())
	var at := origin
	for i in RING_TRIES:
		var a := angle if i == 0 else angle + rng.randf_range(-0.9, 0.9)
		var d := outer + rng.randf_range(Balance.ring_margin_min, Balance.ring_margin_max)
		at = origin + Vector2(cos(a) * d, sin(a) * d * RING_Y)
		if (WorldGen.halls and not VictoryLayout.same_hall(at)) or (WorldGen.tower and not SproutLayout.inside(at)) or (WorldGen.aerie and not VioletLayout.fits(at, flies)) or (WorldGen.ruins and not AlphLayout.inside(at)) or (WorldGen.mall and not GoldenrodLayout.inside(at)) or (WorldGen.theater and not EcruteakLayout.inside(at)) \
			or (WorldGen.glasshouse and not AzaleaLayout.inside(at)) or (WorldGen.dojo and not CianwoodLayout.inside(at)) or (WorldGen.burned and not BurnedLayout.inside(at)) or (WorldGen.winterhouse and not MahoganyLayout.inside(at)) \
			or (WorldGen.beacon and not OlivineLayout.inside(at)) or (WorldGen.lake and not RageLayout.inside(at)) or (WorldGen.whirl and not WhirlLayout.inside(at)) \
			or (WorldGen.dragon_den and not BlackthornLayout.inside(at)) or (WorldGen.bell and not BellLayout.inside(at)) \
			or (WorldGen.mountain and not SilverLayout.same_stage(at)):
			continue
		if flies or map == null or not map.has_method("solid") or not map.solid(at):
			return at
	if WorldGen.tower:
		return SproutLayout.spawn_point(origin, outer, rng)
	if WorldGen.aerie:
		return VioletLayout.spawn_point(origin, outer, rng)
	if WorldGen.ruins:
		return AlphLayout.spawn_point(origin, outer, rng)
	if WorldGen.mall:
		return GoldenrodLayout.spawn_point(origin, outer, rng)
	if WorldGen.theater:
		return EcruteakLayout.spawn_point(origin, outer, rng)
	if WorldGen.dojo:
		return CianwoodLayout.spawn_point(origin, outer, rng)
	if WorldGen.glasshouse:
		return AzaleaLayout.spawn_point(origin, outer, rng)
	if WorldGen.beacon:
		return OlivineLayout.spawn_point(origin, outer, rng)
	if WorldGen.dragon_den:
		return BlackthornLayout.spawn_point(origin, outer, rng)
	if WorldGen.mountain:
		return SilverLayout.spawn_point(origin, outer, rng)
	if WorldGen.burned:
		return BurnedLayout.spawn_point(origin, outer, rng)
	if WorldGen.winterhouse:
		return MahoganyLayout.spawn_point(origin, outer, rng)
	if WorldGen.lake:
		return RageLayout.spawn_point(origin, outer, rng)
	if WorldGen.whirl:
		return WhirlLayout.spawn_point(origin, outer, rng)
	if WorldGen.bell:
		return BellLayout.spawn_point(origin, outer, rng)
	return VictoryLayout.spawn_point(origin, outer, rng) if WorldGen.halls else at


## Raio do círculo que envolve a vista em px de mundo (câmera do jogo).
static func outer_radius(viewport: Viewport) -> float:
	var cam := viewport.get_camera_2d()
	var zoom := cam.zoom.x if cam else 1.0
	var view := viewport.get_visible_rect().size / zoom
	return view.length() * 0.5 + RING_PAD
