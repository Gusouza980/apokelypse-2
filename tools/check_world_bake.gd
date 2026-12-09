extends SceneTree

const ClearingMap := preload("res://scripts/clearing_map.gd")

## As árvores assadas (data/baked_trees.bin) têm de ser idênticas às geradas do zero pelas regras atuais.

func _initialize() -> void:
	var baked := WorldBake.load_trees()
	var fresh := WorldBake.paint_trees(ClearingMap.TREE_SHAPES)
	if baked.size() != fresh.size():
		return _fail("arvores %d, esperado %d" % [baked.size(), fresh.size()])
	for i in fresh.size():
		if baked[i].get_size() != fresh[i].get_size() or baked[i].get_data() != fresh[i].get_data():
			return _fail("arvore %d difere" % i)
	print("WORLD_BAKE_OK")
	quit()


func _fail(msg: String) -> void:
	push_error(msg)
	quit(1)
