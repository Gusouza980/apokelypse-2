class_name GroundShader
extends RefCounted

## terrain.gdshader só com os estilos de chão que o local usa. Com os 18 num shader só, a primeira compilação (sem cache do
## driver) levava uns 17 s em qualquer mapa. Aqui a comparação de cada estilo que não entra vira `false`, e o compilador joga
## fora a função dele. Um estilo só: as comparações somem de vez. O pixel é o mesmo (tools/check_ground_shader.gd).
## As variantes ficam guardadas: voltar a um local não compila de novo, e a Liga usa uma só para as quatro câmaras.

const BASE := preload("res://shaders/terrain.gdshader")

static var _made: Dictionary = {} ## código dos estilos ("13,2") -> Shader


## Estilos do local: o do tema e, na Liga, os das câmaras (trocar de shader no meio da run travaria).
static func styles_of(theme: SiteTheme) -> PackedInt32Array:
	var out := PackedInt32Array([theme.ground_style])
	if theme.site == "elite_four":
		var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/league_halls.json"))
		for hall: Dictionary in book["stages"]:
			var style := int((hall["terrain"] as Dictionary)["style"])
			if not out.has(style):
				out.append(style)
	return out


static func of(styles: PackedInt32Array) -> Shader:
	var key := str(styles)
	if not _made.has(key):
		var shader := Shader.new()
		shader.code = code_of(styles)
		_made[key] = shader
	return _made[key]


static func code_of(styles: PackedInt32Array) -> String:
	var cut := RegEx.create_from_string("ground_style == (\\d+)")
	var code := BASE.code
	var hits := cut.search_all(code)
	for i in range(hits.size() - 1, -1, -1):
		var hit := hits[i]
		var known := styles.has(int(hit.get_string(1)))
		if known and styles.size() > 1:
			continue
		code = code.substr(0, hit.get_start()) + ("true" if known else "false") + code.substr(hit.get_end())
	return code
