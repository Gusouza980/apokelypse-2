extends SceneTree

## Clima, lógica (plano 2026-12-08-clima, W1): intensidade, multiplicadores por tipo, dano de areia e neve, velocidade da neve,
## sorteio com seed (chance, duração, pesos), golpe do jogador e golpe inimigo mexidos pelo clima.

var _scene: Node
var _frames := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 1e-3


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	if _frames < 5:
		return false
	_run()
	print("ERROR: %s" % _fail if _fail != "" else "WEATHER_W1_OK")
	quit(1 if _fail != "" else 0)
	return true


func _run() -> void:
	var W := load("res://scripts/weather.gd")
	var J := root.get_node("Journal")
	var types: Array = J.get("types")
	var t := func(n: String) -> int: return types.find(n)
	W.call("ensure")
	W.call("reset")
	_check(float(W.call("mult", "fire")) == 1.0 and not bool(W.call("hurts", t.call("fire"), -1)), "sem clima não muda nada")
	# Entrada e saída em 3 s.
	W.call("start", "rain", 60.0)
	W.call("advance", 1.5)
	_check(_near(W.get("lvl"), 0.5) and _near(W.call("mult", "water"), 1.25) and _near(W.call("mult", "fire"), 0.75), "meia intensidade %s" % W.get("lvl"))
	W.call("advance", 10.0)
	_check(_near(W.call("mult", "water"), 1.5) and _near(W.call("mult", "electric"), 1.2) and _near(W.call("mult", "fire"), 0.5) and _near(W.call("mult", "normal"), 1.0), "chuva cheia")
	W.call("advance", 47.0)
	_check(_near(W.get("lvl"), 0.5), "saída: %s" % W.get("lvl"))
	_check(bool(W.call("advance", 5.0)) and W.get("kind") == "", "acabou")
	# Sol, areia, neve, névoa.
	W.call("start", "sun", 60.0, true)
	_check(_near(W.call("mult", "fire"), 1.5) and _near(W.call("mult", "water"), 0.5), "sol")
	W.call("start", "fog", 60.0, true)
	_check(_near(W.call("mult", "ghost"), 1.3) and _near(W.call("mult", "fairy"), 1.3) and _near(W.call("mult", "psychic"), 1.3), "névoa")
	W.call("start", "sand", 60.0, true)
	_check(_near(W.call("mult", "rock"), 1.3) and _near(W.call("mult", "steel"), 1.3), "areia")
	var fire: int = t.call("fire")
	var rock: int = t.call("rock")
	var ground: int = t.call("ground")
	var flying: int = t.call("flying")
	_check(bool(W.call("hurts", fire, flying)) and not bool(W.call("hurts", rock, flying)) and not bool(W.call("hurts", fire, ground)) and not bool(W.call("hurts", rock, ground)), "areia: Pedra e Terra imunes, o resto sofre")
	_check(_near(W.call("speed_of", fire, -1), 1.0), "areia não atrasa")
	W.call("start", "snow", 60.0, true)
	var ice: int = t.call("ice")
	_check(bool(W.call("hurts", fire, -1)) and not bool(W.call("hurts", ice, -1)) and not bool(W.call("hurts", fire, ice)), "neve: Gelo imune (também o duplo)")
	_check(_near(W.call("speed_of", fire, -1), 0.9) and _near(W.call("speed_of", ice, -1), 1.0), "neve atrasa 10% quem não é Gelo")
	_check(_near(W.call("mult", "ice"), 1.5), "gelo ×1,5")
	W.call("clear")
	_check(W.get("kind") == "" and not bool(W.get("slow_snow")), "clear")

	var run := get_first_node_in_group("run")
	var wr := run.get_node("Weather")
	var p := get_first_node_in_group("player")
	# O golpe do jogador e o golpe inimigo mudam com o clima.
	var C := root.get_node("Combat")
	var base: float = C.call("attack_mul", 0, "water")
	W.call("start", "rain", 60.0, true)
	_check(_near(float(C.call("attack_mul", 0, "water")) / base, 1.5), "golpe de Água na chuva ×1,5")
	_check(_near(float(C.call("attack_mul", 0, "fire")) / float(C.call("attack_mul", 0, "")), 0.5), "golpe de Fogo na chuva ×0,5")
	p.set("hp", float(p.get("max_hp")))
	p.set("_hurt_cd", 0.0)
	p.set("shield_t", 0.0)
	p.call("hurt", 20.0, "t", -1, t.call("water"), -1)
	var lost_rain := float(p.get("max_hp")) - float(p.get("hp"))
	W.call("clear")
	p.set("hp", float(p.get("max_hp")))
	p.set("_hurt_cd", 0.0)
	p.set("shield_t", 0.0)
	p.call("hurt", 20.0, "t", -1, t.call("water"), -1)
	var lost_plain := float(p.get("max_hp")) - float(p.get("hp"))
	_check(_near(lost_rain / lost_plain, 1.5), "golpe inimigo de Água na chuva ×1,5 (%s / %s)" % [lost_rain, lost_plain])
	# Dano de areia no jogador (Charizard é Fogo/Voador) e na horda.
	var horde := get_first_node_in_group("horde")
	# A clareira só tem 5 espécies, sem Pedra nem Terra: a 2ª vira Pedra só para o teste.
	var sid_fire := 0
	var sid_rock := 1
	horde.species_type_a[sid_fire] = fire
	horde.species_type_b[sid_fire] = -1
	horde.species_type_a[sid_rock] = rock
	horde.species_type_b[sid_rock] = -1
	var i_a: int = horde.call("spawn", sid_fire, Vector2(100000, 100000))
	var i_b: int = horde.call("spawn", sid_rock, Vector2(100000, 100100))
	var hp_a: float = horde.get("hp")[horde.call("index_of", i_a)]
	var hp_b: float = horde.get("hp")[horde.call("index_of", i_b)]
	W.call("start", "sand", 60.0, true)
	p.set("hp", float(p.get("max_hp")))
	wr.set("_chip_t", 0.0)
	wr.call("_chip")
	var cost := float(p.get("max_hp")) * 0.012
	_check(_near(float(p.get("max_hp")) - float(p.get("hp")), maxf(1.0, cost)), "jogador perdeu 1,2%% da vida (%s)" % (float(p.get("max_hp")) - float(p.get("hp"))))
	var ia: int = horde.call("index_of", i_a)
	var ib: int = horde.call("index_of", i_b)
	_check(ia >= 0 and float(horde.get("hp")[ia]) < hp_a, "inimigo comum sofreu a areia")
	_check(ib >= 0 and _near(float(horde.get("hp")[ib]), hp_b), "inimigo de Pedra/Terra não sofreu")
	# Nunca deixa KO: com 1,5 de vida o jogador não perde nada.
	p.set("hp", 1.5)
	wr.call("_chip")
	_check(_near(float(p.get("hp")), 1.5), "o clima não mata o jogador")
	W.call("clear")
	# Sorteio: 18% por checagem, duração 55 a 75 s, pesos da floresta.
	run.set("time", 500.0)
	var starts := 0
	var kinds := {}
	var dmin := 1e9
	var dmax := 0.0
	for k in 3000:
		W.call("clear")
		wr.set("_check_t", 0.0)
		wr.call("_physics_process", 0.01)
		if W.get("kind") != "":
			starts += 1
			kinds[W.get("kind")] = int(kinds.get(W.get("kind"), 0)) + 1
			dmin = minf(dmin, float(W.get("dur")))
			dmax = maxf(dmax, float(W.get("dur")))
	var rate := float(starts) / 3000.0
	_check(rate > 0.15 and rate < 0.21, "chance por checagem %s" % rate)
	_check(dmin >= 55.0 and dmax <= 75.0, "duração %s..%s" % [dmin, dmax])
	_check(int(kinds.get("rain", 0)) > int(kinds.get("fog", 0)) and int(kinds.get("fog", 0)) > int(kinds.get("sun", 0)) and int(kinds.get("sun", 0)) > int(kinds.get("snow", 0)), "pesos %s" % kinds)
	# Antes dos 120 s nunca vem clima.
	run.set("time", 100.0)
	W.call("clear")
	for k in 200:
		wr.set("_check_t", 0.0)
		wr.call("_physics_process", 0.01)
	_check(W.get("kind") == "", "nada antes dos 120 s")
