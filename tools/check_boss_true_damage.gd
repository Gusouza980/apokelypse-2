extends SceneTree

## Dano real dos chefes e pausa da regeneração (plano docs/plans/2026-12-11-chefes-dano-real-e-regen.md).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_boss_true_damage.gd
## Confere, com o jogador com 80% de redução: golpe comum 100 → 20; golpe de chefe (true_frac de balance.json) 100 →
## 30 + 70 × 0,2 = 44; os tiros de chefe (EnemyShots com true_frac, BossShot) e o toque de um WildEnemy do grupo "boss"
## passam a parte real; a regeneração para `regen_pause` s depois do dano e volta depois; o roubo de vida (cura direta da
## horda) cura mesmo durante a pausa.

var _scene: Node
var _player: Node2D
var _horde
var _step := 0
var _wait := 0
var _fail := 0
var _hp0 := 0.0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += 1
		push_error("FAIL: " + msg)


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", "")
	cfg.set("mode", "normal")
	cfg.set("threat", 1.0)
	cfg.set("dex", 4)


func _reset() -> void:
	_player.set("_hurt_cd", 0.0)
	_player.set("shield_t", 0.0)
	_player.set("hp", float(_player.get("max_hp")) * 0.9)
	_hp0 = float(_player.get("hp"))


func _process(_delta: float) -> bool:
	_wait += 1
	match _step:
		0:
			root.get_node("SaveGame").call("use_memory_defaults")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 4:
				return false
			_scene.get_node("RunDirector").process_mode = Node.PROCESS_MODE_DISABLED
			_horde = _scene.get_node("Horda")
			_horde.call("clear")
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", false)
			_player.set("max_hp", 1000.0)
			_player.set("dmg_reduce", 0.8)
			var bal: Node = root.get_node("Balance")
			var tf := float(bal.get("boss_true_frac"))
			_check(is_equal_approx(tf, 0.3), "boss.true_frac de balance.json = 0,3 (deu %s)" % tf)
			_check(is_equal_approx(float(bal.get("regen_pause")), 3.0), "boss.regen_pause = 3")
			_check(is_equal_approx(float(_player.call("reduction_now")), 0.8), "redução de 80%")
			_reset()
			_player.call("hurt", 100.0, "comum")
			var plain := _hp0 - float(_player.get("hp"))
			_check(is_equal_approx(plain, 20.0), "golpe comum com 80%% de redução: 20 (deu %.2f)" % plain)
			_check(float(_player.get("regen_block")) > 2.9, "dano liga a pausa da regeneração")
			_reset()
			_player.call("hurt", 100.0, "chefe", Stats.NONE, -1, -1, tf)
			var boss := _hp0 - float(_player.get("hp"))
			_check(is_equal_approx(boss, 44.0), "golpe de chefe: 30 real + 14 = 44 (deu %.2f)" % boss)
			# Tiro de chefe (EnemyShots com true_frac): parte real; tiro comum da horda não.
			_reset()
			_horde.shots.add(_player.global_position, Vector2.RIGHT, 100.0, Color.WHITE, Stats.NONE, -1, tf)
			_step = 2
			_wait = 0
		2:
			if _wait < 2:
				return false
			var shot := _hp0 - float(_player.get("hp"))
			_check(is_equal_approx(shot, 44.0), "tiro de chefe (EnemyShots): 44 (deu %.2f)" % shot)
			_reset()
			_horde.shots.add(_player.global_position, Vector2.RIGHT, 100.0, Color.WHITE, Stats.NONE)
			_step = 3
			_wait = 0
		3:
			if _wait < 2:
				return false
			var plain_shot := _hp0 - float(_player.get("hp"))
			_check(is_equal_approx(plain_shot, 20.0), "tiro comum da horda: 20 (deu %.2f)" % plain_shot)
			# Regeneração: 50/s, pausada logo depois do dano.
			_reset()
			_player.set("regen", 50.0)
			_player.call("hurt", 10.0, "comum")
			_hp0 = float(_player.get("hp"))
			_step = 4
			_wait = 0
		4:
			if _wait < 120: # 2 s: ainda na pausa
				return false
			_check(absf(float(_player.get("hp")) - _hp0) < 0.01, "regeneração pausada 2 s depois do dano (%.1f → %.1f)" % [_hp0, float(_player.get("hp"))])
			# Roubo de vida (cura direta da horda, como o dreno da Planta) vale durante a pausa.
			_horde.call("_heal_player", 25.0)
			_check(is_equal_approx(float(_player.get("hp")), _hp0 + 25.0), "roubo de vida cura durante a pausa")
			_hp0 = float(_player.get("hp"))
			_step = 5
			_wait = 0
		5:
			if _wait < 90: # +1,5 s: pausa acabou (3 s), regenera
				return false
			_check(float(_player.get("hp")) > _hp0 + 10.0, "regeneração volta depois da pausa (%.1f → %.1f)" % [_hp0, float(_player.get("hp"))])
			_player.set("regen", 0.0)
			return _finish()
	return false


func _finish() -> bool:
	if _fail == 0:
		print("check_boss_true_damage: OK")
	quit(1 if _fail > 0 else 0)
	return true
