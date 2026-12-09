extends SceneTree

const ClearingMap := preload("res://scripts/clearing_map.gd")

## As árvores assadas (data/baked_trees.bin e os conjuntos dos temas, data/baked_trees_<set>.bin) têm de ser idênticas às geradas do zero pelas regras atuais.

func _initialize() -> void:
	for style in WorldBake.TREE_SETS:
		var baked := WorldBake.load_trees(style)
		var fresh := WorldBake.paint_trees(ClearingMap.TREE_SHAPES, style)
		if baked.size() != fresh.size():
			return _fail("arvores %s %d, esperado %d" % [style, baked.size(), fresh.size()])
		for i in fresh.size():
			if baked[i].get_size() != fresh[i].get_size() or baked[i].get_data() != fresh[i].get_data():
				return _fail("arvore %s %d difere" % [style, i])
	print("WORLD_BAKE_OK")
	quit()


func _fail(msg: String) -> void:
	push_error(msg)
	quit(1)
