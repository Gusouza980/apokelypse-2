extends SceneTree

const ClearingMap := preload("res://scripts/clearing_map.gd")

## Gera data/baked_trees.bin (plano 2026-12-02-loading-da-run, T1; a decoração saiu no plano 2026-12-08-mapa-infinito).
## Uso: godot --headless --path . --script res://tools/bake_world.gd

func _initialize() -> void:
	var trees := WorldBake.paint_trees(ClearingMap.TREE_SHAPES)
	WorldBake.save_trees(trees)
	print("BAKE_OK arvores ", trees.size())
	quit()
