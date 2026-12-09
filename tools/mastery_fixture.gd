extends RefCounted

## Dados de exemplo da Maestria para check_mastery_ui.gd e capture_mastery.gd. Só no save em memória
## (SaveGame.use_memory_defaults): nunca grava no save real.
## Fogo 12 (temático do 10 ganho), Água 5, Grama 2 e Veneno 3 (o Bulbasaur tem medalha no tipo secundário),
## Normal 1 e Dragão 30 (barra antiga do web, pmasteryOver). Total 53 níveis, 23 medalhas.

const LEVELS := 53
const MEDALS := 23
const OWNED: Array[int] = [4, 6, 37, 58, 77, 155, 255, 390, 7, 54, 1, 23, 29, 32, 41, 88, 109, 13, 43, 48, 69, 72, 92,
	16, 19, 21, 52, 83, 84, 108, 115, 128, 132, 133, 137, 147]


static func fill(tree: SceneTree) -> void:
	tree.root.get_node("SaveGame").call("use_memory_defaults")
	var cfg: Node = tree.root.get_node("RunConfig")
	cfg.set("dex", 4)
	var owned: Array[int] = []
	owned.assign(OWNED)
	cfg.set("owned", owned)
	var data: Dictionary = tree.root.get_node("SaveGame").call("data")
	data["pmastery"] = {
		"4": {"kills": 30000, "pm": [1500, 3000, 6000]},
		"37": {"kills": 9000, "pm": [1500, 3000, 6000]},
		"58": {"kills": 9000, "pm": [1500, 3000, 6000]},
		"77": {"kills": 4200, "pm": [1500, 3000]},
		"155": {"kills": 2100, "pm": [1500]},
		"255": {"kills": 640},
		"7": {"kills": 12000, "pm": [1500, 3000, 6000]},
		"54": {"kills": 3500, "pm": [1500, 3000]},
		"1": {"kills": 4100, "pm": [1500, 3000], "sm": [3000]},
		"23": {"kills": 800},
		"88": {"kills": 5000, "pm": [1500, 3000]},
		"16": {"kills": 2500, "pm": [1500]},
	}
	data["pmasteryOver"] = {"dragon": 10000000}
	Mastery.rebuild_xp(data)
