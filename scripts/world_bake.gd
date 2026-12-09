class_name WorldBake
extends RefCounted

## Dados determinísticos do mapa aberto, gerados uma vez por tools/bake_world.gd e lidos no carregamento
## (plano 2026-12-02-loading-da-run, T1): pintar as 12 árvores custava boa parte do ~1,5 s do quadro da troca
## de cena. Se as regras das árvores mudarem, rode a ferramenta de novo (tools/check_world_bake.gd falha se o
## arquivo estiver defasado). A decoração deixou de ser assada: com o mapa infinito ela é montada por pedaço em
## jogo (plano 2026-12-08-mapa-infinito).

const TREES_PATH := "res://data/baked_trees.bin"
## Conjuntos de árvores dos temas de local (SiteTheme.tree_set; plano kanto K2): data/baked_trees_<set>.bin.
const TREE_SETS: Array[String] = ["", "forest", "garden"]
const TreePainter := preload("res://scripts/tree_painter.gd")


## Pinta as árvores do zero: `shapes` formas, cada uma fria e quente (índice = forma * 2 + quente). `style`: "" o
## bosque de sempre, "forest" a mata da Floresta de Viridian, "garden" o jardim de Celadon (TreePainter.paint).
static func paint_trees(shapes: int, style := "") -> Array[Image]:
	var painter := TreePainter.new()
	var out: Array[Image] = []
	for shape in shapes:
		for warm in 2:
			out.append(painter.paint(shape, warm == 1, style))
	return out


static func path_of(style: String) -> String:
	return TREES_PATH if style == "" else "res://data/baked_trees_%s.bin" % style


static func save_trees(images: Array[Image], style := "") -> void:
	var f := FileAccess.open(path_of(style), FileAccess.WRITE)
	f.store_16(images.size())
	for img in images:
		f.store_16(img.get_width())
		f.store_16(img.get_height())
		f.store_buffer(img.get_data())


static func load_trees(style := "") -> Array[Image]:
	var out: Array[Image] = []
	var f := FileAccess.open(path_of(style), FileAccess.READ)
	var n := f.get_16()
	for i in n:
		var w := f.get_16()
		var h := f.get_16()
		out.append(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, f.get_buffer(w * h * 4)))
	return out
