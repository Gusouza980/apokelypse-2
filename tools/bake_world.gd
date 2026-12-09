extends SceneTree

const ClearingMap := preload("res://scripts/clearing_map.gd")

## Gera data/baked_trees.bin e os conjuntos dos temas (data/baked_trees_<set>.bin, plano kanto K2) (plano 2026-12-02-loading-da-run, T1; a decoração saiu no plano 2026-12-08-mapa-infinito).
## Uso: godot --headless --path . --script res://tools/bake_world.gd

func _initialize() -> void:
	for style in WorldBake.TREE_SETS:
		var trees := WorldBake.paint_trees(ClearingMap.TREE_SHAPES, style)
		WorldBake.save_trees(trees, style)
		print("BAKE_OK arvores ", trees.size(), " ", WorldBake.path_of(style))
	quit()
