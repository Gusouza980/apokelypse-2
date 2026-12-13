class_name WebImport
extends RefCounted

## Importa a partida exportada pelo web (plano docs/plans/2026-12-13-importar-partida-web.md).
## O arquivo é { app, format, exported, save } com `save` igual a G.DB.save do web (js/core/db.js). A fusão
## nunca apaga o que o Godot já tem: número vai para o máximo, data de conquista para a menor, booleano em "ou",
## lista de textos em união. Chave que só o web conhece entra como veio (skins, fxOwn, pity…), para as fatias
## que ainda não existem não perderem nada. Importar duas vezes dá o mesmo save.

const APP := "apokelypse-web"
const FORMAT := 1
## Campos de controle do web que não se importam: o Godot põe os seus.
const SKIP := ["v", "created", "updated", "name", "partner", "partnerShiny"]
## Cópia do save antes de importar (nada do Godot se perde se a importação não agradar).
const BACKUP := "user://save.antes-do-web.json"


## Lê o arquivo. Devolve {ok, error, save}. Aceita o envelope de exportação ou um save cru.
static func read_export(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {"ok": false, "error": "O arquivo não é uma partida do web.", "save": {}}
	var save: Dictionary = json.data
	if save.has("app") or save.has("format"):
		if str(save.get("app", "")) != APP or int(save.get("format", 0)) != FORMAT:
			return {"ok": false, "error": "Formato de exportação não reconhecido.", "save": {}}
		if not (save.get("save") is Dictionary):
			return {"ok": false, "error": "O arquivo não traz a partida.", "save": {}}
		save = save["save"]
	if not (save.get("owned") is Dictionary) or (save["owned"] as Dictionary).is_empty():
		return {"ok": false, "error": "A partida do arquivo não tem nenhum Pokémon.", "save": {}}
	return {"ok": true, "error": "", "save": _ints(save)}


## Funde a partida do web no save do Godot (autoload SaveGame), migra e grava. Devolve
## {ok, error, owned_added, shiny_added}.
static func apply(save: Node, text: String) -> Dictionary:
	var read := read_export(text)
	if not read["ok"]:
		return read
	var local: Dictionary = save.call("data")
	var owned_before := (local.get("owned", {}) as Dictionary).size()
	var shiny_before := (local.get("shiny", {}) as Dictionary).size()
	var path := str(save.get("path"))
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(BACKUP))
	merge(local, read["save"])
	save.call("migrate", local)
	if not save.call("save_file"):
		return {"ok": false, "error": "Não foi possível gravar a partida.", "owned_added": 0, "shiny_added": 0}
	# O RunConfig é o que o jogo consulta, e o próximo commit o grava por cima: sem isto a importação se perderia.
	save.call("apply_to_config")
	return {
		"ok": true, "error": "",
		"owned_added": (local["owned"] as Dictionary).size() - owned_before,
		"shiny_added": (local["shiny"] as Dictionary).size() - shiny_before,
	}


## Funde `web` em `local` (no lugar). Ver as regras no topo do arquivo.
static func merge(local: Dictionary, web: Dictionary) -> void:
	# O parceiro é uma escolha, não um número a maximizar: vale o do web (o migrate troca se não for do jogador).
	if web.get("partner") is int or web.get("partner") is float:
		local["partner"] = int(web["partner"])
	_partner_shiny(local, web)
	for key: Variant in web.keys():
		if SKIP.has(str(key)):
			continue
		if not local.has(key) or local[key] == null:
			local[key] = _copy(web[key])
		else:
			local[key] = _merge_value(str(key), local[key], web[key])


## Aparência (plano skins-e-shinies-do-web, F3): o web tem um só liga/desliga do brilhante (`partnerShiny`, do parceiro); o
## Godot guarda a versão por linha (`shinyOff`). A escolha do web vale para a linha do parceiro do web. As skins (`skins`)
## e a skin escolhida (`skinPick`) entram pela fusão comum; o migrate completa a linha e limpa o que não vale (Skins).
static func _partner_shiny(local: Dictionary, web: Dictionary) -> void:
	if not web.has("partnerShiny") or not (web.get("partner") is int or web.get("partner") is float):
		return
	if not (local.get("shinyOff") is Dictionary):
		local["shinyOff"] = {}
	var root := str(ShinyCollection.root_of(int(web["partner"])))
	if bool(web["partnerShiny"]):
		(local["shinyOff"] as Dictionary).erase(root)
	else:
		local["shinyOff"][root] = true


static func _merge_value(key: String, a: Variant, b: Variant) -> Variant:
	if a is Dictionary and b is Dictionary:
		if key == "iv":
			return b if _iv_total(b) > _iv_total(a) else a
		var out: Dictionary = a
		for k: Variant in (b as Dictionary).keys():
			if not out.has(k) or out[k] == null:
				out[k] = _copy(b[k])
			else:
				out[k] = _merge_value(str(k), out[k], b[k])
		return out
	if (a is int or a is float) and (b is int or b is float):
		var x: float = a
		var y: float = b
		if key == "at":
			if x == 0.0:
				return b
			if y == 0.0:
				return a
			return a if x <= y else b
		return a if x >= y else b
	if a is bool and b is bool:
		return a or b
	if a is Array and b is Array:
		if _all_strings(a) and _all_strings(b):
			var out_list: Array = (a as Array).duplicate()
			for s: Variant in b:
				if not out_list.has(s):
					out_list.append(s)
			return out_list
		return _copy(b) if (a as Array).is_empty() else a
	return a if a != null else _copy(b)


static func _all_strings(list: Array) -> bool:
	for x: Variant in list:
		if not (x is String):
			return false
	return true


static func _iv_total(iv: Dictionary) -> int:
	var t := 0
	for v: Variant in iv.values():
		if v is int or v is float:
			t += int(v)
	return t


static func _copy(v: Variant) -> Variant:
	if v is Dictionary or v is Array:
		return v.duplicate(true)
	return v


## JSON do Godot lê todo número como float; o que é inteiro vira int (como SaveGame._normalize).
static func _ints(v: Variant) -> Variant:
	if v is float and is_equal_approx(v, roundf(v)):
		return int(v)
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _ints(v[k])
		return out
	if v is Array:
		var list := []
		for x: Variant in v:
			list.append(_ints(x))
		return list
	return v
