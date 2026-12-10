class_name RocketAmbush
extends SiteEvent

## Emboscada da Equipe Rocket (plano docs/plans/2026-12-09-kanto.md, fatia K6; bloco `ambush` do tema, números em
## data/site_themes.json). Filho "Ambush" do RunDirector no Esconderijo Rocket. Calendário comum (SiteEvent). Um recruta
## (RocketGrunt, nó único, arte própria) aparece num estalo de fumaça a dist px do jogador e joga as pokébolas: um bando da
## horda em lote (HordeSystem.spawn) com as espécies do elenco de um dos tipos `types` (Normal, Veneno, Sombrio), mais forte
## que a horda comum (vida ×hp, dano ×dmg, velocidade ×spd). Bando derrubado em `secs` s: o recruta larga a bolsa de moedas e
## foge; senão foge sem nada. Sorteios no stream Rng.elite.

const VARIANTS: Array[String] = ["m", "f"]

## Emboscadas vencidas (bando caiu no tempo) e perdidas (checks); inimigos soltos no total.
var won_n := 0
var lost_n := 0
var released := 0
var grunt: RocketGrunt
## Refs do bando vivo (Combat).
var pack := PackedInt32Array()

var _dist := Vector2(250, 320)
var _types: Array[String] = []
var _pack := 4
var _pack_every := 180.0
var _pack_max := 8
var _ring := 58.0
var _hp := 1.5
var _dmg := 1.1
var _spd := 1.1
var _purse := 8
var _purse_value := 5
var _left := 0.0
var _pending := 0 ## bolas ainda no ar (os Pokémon saem quando a bola estoura)
var _throw_t := 0.0
var _sids := PackedInt32Array()
var _drop_at := Vector2.ZERO


func _config() -> Dictionary:
	return SiteTheme.current().ambush_cfg


func _setup(c: Dictionary) -> void:
	_dist = Vector2(float(c["dist"][0]), float(c["dist"][1]))
	for ty: Variant in c["types"]:
		_types.append(str(ty))
	_pack = int(c["pack"])
	_pack_every = float(c["pack_every"])
	_pack_max = int(c["pack_max"])
	_ring = float(c["ring"])
	_hp = float(c["hp"])
	_dmg = float(c["dmg"])
	_spd = float(c["spd"])
	_purse = int(c["purse"])
	_purse_value = int(c["purse_value"])


func active() -> bool:
	return grunt != null and is_instance_valid(grunt) and not grunt.leaving


## Tamanho do bando no segundo `t` da run.
func pack_size(t: float) -> int:
	return mini(_pack_max, _pack + int(t / _pack_every))


func begin(t: float) -> Node2D:
	var player := _player()
	var host := get_tree().get_first_node_in_group("world")
	var horde := _horde()
	if player == null or host == null or horde == null or horde.run_cast == null:
		return null
	var at := free_spot(player.global_position, _dist.x, _dist.y, _ring)
	if is_nan(at.x):
		return null
	_pick_species(horde.run_cast, t)
	if _sids.is_empty():
		return null
	grunt = RocketGrunt.new()
	grunt.name = "RocketGrunt"
	host.add_child(grunt)
	grunt.global_position = at
	grunt.setup(VARIANTS[Rng.elite.randi() % VARIANTS.size()])
	pack.resize(0)
	_pending = pack_size(t)
	_throw_t = 0.35
	_left = _secs
	_scheduled(t)
	_announce("Emboscada da Equipe Rocket!", 2.6, "boss")
	Sfx.ui(Sfx.BOSS)
	return grunt


## Espécies do bando: as do elenco (fora do enxame e das crias) já soltas no tramo de `t` com um dos tipos da emboscada;
## sem nenhuma, qualquer uma já solta.
func _pick_species(cast: RunCast, t: float) -> void:
	_sids.resize(0)
	var top := cast.tier_at(t)
	for sid in cast.defs.size():
		if cast.species_bag[sid] == RunCast.BAG_NEVER or cast.species_tier[sid] > top:
			continue
		for ty: Variant in cast.defs[sid].get("types", []):
			if _types.has(str(ty)):
				_sids.append(sid)
				break
	if not _sids.is_empty():
		return
	for sid in cast.defs.size():
		if cast.species_bag[sid] != RunCast.BAG_NEVER and cast.species_tier[sid] <= top:
			_sids.append(sid)


func _tick_active(delta: float) -> void:
	_left -= delta
	if Combat.boss_alive(&"finale"):
		_end(false)
		return
	# As bolas saem uma a uma (0,25 s), cada Pokémon nasce no ponto da bola.
	if _pending > 0:
		_throw_t -= delta
		if _throw_t <= 0.0:
			_throw_t = 0.25
			_release_one()
		return
	var alive := 0
	for ref in pack:
		if Combat.is_alive(ref):
			alive += 1
	if alive == 0:
		_end(true)
	elif _left <= 0.0:
		_end(false)


func _release_one() -> void:
	_pending -= 1
	var horde := _horde()
	if horde == null or horde.run_cast == null or grunt == null:
		return
	var t := float(_run.get("time"))
	var cast := horde.run_cast
	var n := pack.size()
	var ang := float(n) * 2.39996 + Rng.elite.randf() * 0.4 # ângulo de ouro: o bando em leque em volta dele
	var at := grunt.global_position + Vector2(cos(ang) * _ring, sin(ang) * _ring * 0.75)
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null and bool(map.call("solid", at)):
		at = grunt.global_position
	var sid := _sids[Rng.elite.randi() % _sids.size()]
	grunt.throw_to(at)
	var ref := horde.spawn(sid, at, cast.hp_mul(t) * _hp, cast.dmg_mul(t) * _dmg, cast.spd_mul(t) * _spd)
	if ref >= 0:
		pack.append(ref)
		released += 1


func _end(won: bool) -> void:
	if grunt == null or not is_instance_valid(grunt):
		return
	if won:
		won_n += 1
		_drop_at = grunt.global_position
		_drop.call_deferred(_drop_at)
		_announce("A Equipe Rocket decolou de novo!", 2.4, "tide")
	else:
		lost_n += 1
	grunt.leave()
	grunt = null


func _drop(at: Vector2) -> void:
	ThiefMeowth.drop_coins(get_tree(), at, _purse * _purse_value, _purse)
