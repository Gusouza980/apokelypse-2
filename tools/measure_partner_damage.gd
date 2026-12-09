extends SceneTree

## Dano nominal do golpe inicial de alguns parceiros (plano ivs-e-bolas-do-gacha, T6): por golpe e por
## segundo, com os multiplicadores que o jogo usa. Serve para medir o antes e o depois do ataque da espécie
## (`atk × fit`) e dos IVs. Uso: godot --headless --path . -s res://tools/measure_partner_damage.gd
## Sem aleatoriedade: só números. (Com -s o SaveGame fica desligado.)

const PARTNERS: Array[int] = [4, 7, 1, 150]
var _frame := 0
var _at := 0
var _scene: Node
var _moves: Dictionary
var _by_dex := {}


func _initialize() -> void:
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	for mon: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json")):
		_by_dex[int(mon["dex"])] = mon


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame % 4 == 1:
		if _at >= PARTNERS.size():
			quit()
			return true
		root.get_node("RunConfig").dex = PARTNERS[_at]
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		for name_ in ["FaseFacil"]:
			var node := _scene.get_node_or_null(name_)
			if node:
				node.free()
	elif _frame % 4 == 3:
		_report(PARTNERS[_at])
		_scene.queue_free()
		_at += 1
	return false


func _report(id: int) -> void:
	var combat: Node = root.get_node("Combat")
	var player := _scene.get_node("Charmander")
	var mon: Dictionary = _by_dex[id]
	var start := str(player.call("_start_move", id, mon["types"]))
	var move: Dictionary = _moves.get(start, {})
	var cat := str(move.get("cat", ""))
	var mul := float(combat.call("attack_mul", combat.call("cat_of", move))) if combat.has_method("attack_mul") else float(combat.call("player_mul"))
	var dmg := float(move.get("dmg", 0.0))
	var cd := float(move.get("cd", 1.0)) * float(player.get("cd_mul"))
	print("MEASURE %-10s dex %3d  hp %6.1f  spd %6.1f  golpe %-14s %-8s dmg %5.1f x%.3f = %6.2f/golpe  cd %.2f  %6.1f/s" % [
		mon["name"], id, float(player.get("max_hp")), float(player.get("speed_base")), start, cat, dmg, mul, dmg * mul, cd, dmg * mul / cd])
