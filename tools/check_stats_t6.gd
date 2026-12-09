extends SceneTree

## Atributos e dano pela espécie (plano ivs-e-bolas-do-gacha, T6): `Stats.play_stats` (espécie × IV, como o
## ivs.js apply do web), categoria do golpe (físico, especial, nenhuma), `Combat.attack_mul` (o ataque da
## espécie multiplica o dano do golpe pela categoria), o parceiro da run leva os atributos com o IV e o
## golpe genérico usa a categoria. (Com -s o SaveGame fica desligado: nada é gravado.)

var _scene: Node
var _step := 0
var _wait := 0


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var combat: Node = root.get_node("Combat")
	var cfg: Node = root.get_node("RunConfig")
	match _step:
		0:
			var dex: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
			var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
			var charm: Dictionary = dex[3]
			# IV neutro (14): ~99,35 % de cada atributo (hp 88 vira 87, spd 105 vira 104).
			var st: Dictionary = Stats.play_stats(charm, Ivs.neutral())
			if int(st["hp"]) != 87 or int(st["spd"]) != 104 or not is_equal_approx(float(st["pa"]), 0.98) or not is_equal_approx(float(st["sa"]), 1.02) \
					or int(st["df"]) != 43 or int(st["sd"]) != 50 or not is_equal_approx(float(st["atk"]), 1.02):
				return _fail("neutro: %s" % str(st))
			# IV 0 vale 70 % e IV 31 vale 135 %, cada atributo com o seu IV (ordem hp, atk, spa, def, sdf, spd).
			var low: Dictionary = Stats.play_stats(charm, PackedInt32Array([0, 0, 0, 0, 0, 0]))
			var top: Dictionary = Stats.play_stats(charm, PackedInt32Array([31, 31, 31, 31, 31, 31]))
			if int(low["hp"]) != 62 or int(top["hp"]) != 119 or not is_equal_approx(float(low["pa"]), 0.69) or not is_equal_approx(float(top["sa"]), 1.39):
				return _fail("extremos: %s %s" % [str(low), str(top)])
			var mixed: Dictionary = Stats.play_stats(charm, PackedInt32Array([31, 0, 31, 0, 31, 0]))
			if int(mixed["hp"]) != 119 or not is_equal_approx(float(mixed["pa"]), 0.69) or not is_equal_approx(float(mixed["sa"]), 1.39) \
					or int(mixed["df"]) != 30 or int(mixed["sd"]) != 68 or int(mixed["spd"]) != 74:
				return _fail("IV por atributo: %s" % str(mixed))
			# Categoria do golpe.
			if combat.call("cat_of", moves["ember"]) != Stats.SPECIAL or combat.call("cat_of", moves["bug-bite"]) != Stats.PHYSICAL \
					or combat.call("cat_of", moves["work-up"]) != Stats.NONE or combat.call("cat_of", {}) != Stats.NONE:
				return _fail("categorias dos golpes")
			# O ataque da espécie multiplica o dano pela categoria; sem categoria, só o do jogador.
			combat.call("set_species_attack", 0.5, 2.0)
			var base := float(combat.call("player_mul"))
			if not is_equal_approx(float(combat.call("attack_mul", Stats.PHYSICAL)), base * 0.5) \
					or not is_equal_approx(float(combat.call("attack_mul", Stats.SPECIAL)), base * 2.0) \
					or not is_equal_approx(float(combat.call("attack_mul", Stats.NONE)), base):
				return _fail("attack_mul")
			# Parceiro da run: Squirtle com IV 31 em tudo (90 de vida vira 122; ataques 0,96 e 0,97 viram ~1,30).
			cfg.dex = 7
			cfg.ivs[7] = PackedInt32Array([31, 31, 31, 31, 31, 31])
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 3:
				return false
			var player := _scene.get_node("Charmander")
			if int(player.get("species")) != 7 or not is_equal_approx(float(player.get("max_hp")), 122.0):
				return _fail("parceiro com IV 31: vida %s" % str(player.get("max_hp")))
			var base2 := float(combat.call("player_mul"))
			if not is_equal_approx(float(combat.call("attack_mul", Stats.PHYSICAL)), base2 * 1.30) \
					or not is_equal_approx(float(combat.call("attack_mul", Stats.SPECIAL)), base2 * 1.31):
				return _fail("ataque do parceiro: %s / %s" % [str(combat.call("attack_mul", Stats.PHYSICAL)), str(combat.call("attack_mul", Stats.SPECIAL))])
			print("STATS_T6_OK")
			quit()
			return true
	return false
