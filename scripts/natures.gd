class_name Natures
extends RefCounted

## Naturezas (js/systems/mons.js e js/data/natures.js; plano 2026-12-09-naturezas-e-vitaminas). Cada Pokémon do jogador
## tem uma por raiz da linha evolutiva: +10% num atributo da espécie e −10% noutro (5 neutras), aplicados ANTES do IV,
## como no web (applyNature no mon e depois playStats). A vida nunca muda.
##
## Persistência (como o web): a natureza sorteada não se grava; sai de um hash fixo da conta e da raiz
## (save.created + ":" + raiz + ":nat", o mesmo FNV do mons.js). Assim os saves antigos já têm a sua sem migração e um save
## do web dá as mesmas naturezas aqui. A trocada por Menta fica em save.pnat[raiz] = [id, data] (gravada pela Menta da
## Loja Kecleon, KecleonShop.use_mint). Save com created 0 (só na memória: checks, estresse e bot) = todas neutras, para os números
## de teste não mudarem com a data.
## Nada disto roda no laço quente: o parceiro resolve a natureza uma vez no início da run (charmander._apply_species).

const STATS: Array[String] = ["pa", "sa", "df", "sd", "spd"]
const NEUTRAL := "hardy"

static var _list: Array[Dictionary] = []
static var _by_id: Dictionary = {}
static var _names: Dictionary = {}
static var _up_text: Dictionary = {}
static var _down_text: Dictionary = {}
static var _evo: Dictionary = {}
static var mul := 0.1


static func ensure() -> void:
	if not _list.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/natures.json"))
	if not (parsed is Dictionary):
		push_error("natures.json ilegível")
		return
	var d: Dictionary = parsed
	mul = float(d.get("mul", 0.1))
	_names = d.get("stat_names", {})
	_up_text = d.get("up_text", {})
	_down_text = d.get("down_text", {})
	for item in d.get("list", []):
		if item is Dictionary:
			var n := {"id": str(item["id"]), "name": str(item["name"]), "en": str(item.get("en", "")),
				"up": str(item.get("up", "")), "down": str(item.get("down", ""))}
			_list.append(n)
			_by_id[n["id"]] = n


static func count() -> int:
	ensure()
	return _list.size()


static func info(id: String) -> Dictionary:
	ensure()
	return _by_id.get(id, _by_id.get(NEUTRAL, {}))


static func is_valid(id: String) -> bool:
	ensure()
	return _by_id.has(id)


## Nome do atributo ("Ataque", "Def. Esp."...).
static func stat_name(key: String) -> String:
	ensure()
	return str(_names.get(key, key))


## Hash do mons.js (FNV-1a de 32 bits + mistura do MurmurHash), em [0, 1). Igual bit a bit ao web: Math.imul é o produto
## nos 32 bits de baixo, aqui com máscara (os produtos cabem nos 64 bits do int).
static func hash01(text: String) -> float:
	const M := 0xFFFFFFFF
	var h := 2166136261
	for i in text.length():
		h = (h ^ text.unicode_at(i)) & M
		h = (h * 16777619) & M
	h = (h ^ (h >> 13)) & M
	h = (h * 0x5bd1e995) & M
	h = (h ^ (h >> 15)) & M
	return float(h) / 4294967296.0


## Natureza sorteada (sem Menta) da raiz `root` na conta criada em `created` (mons.js rolledNature).
static func rolled(created: int, root: int) -> String:
	ensure()
	if created <= 0:
		return NEUTRAL
	var i := int(floor(hash01("%d:%d:nat" % [created, root]) * float(_list.size())))
	return str(_list[clampi(i, 0, _list.size() - 1)]["id"])


## Raiz da linha (evo.json "root"), como MegaEvo.root_of; lida aqui porque o mega_evo.gd usa o autoload Balance pelo nome e
## não compila nos scripts -s que carregam este arquivo.
static func root_of(dex: int) -> int:
	if _evo.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
		_evo = parsed if parsed is Dictionary else {"_": 0}
	var row: Variant = _evo.get(str(dex))
	return int((row as Dictionary).get("root", dex)) if row is Dictionary else dex


## Natureza de `dex` (qualquer forma da linha) no save `save` (o dicionário do SaveGame): a da Menta, se houver, ou a
## sorteada (mons.js natureOf).
static func of_save(save: Dictionary, dex: int) -> String:
	var root := root_of(dex)
	var pnat: Variant = save.get("pnat")
	if pnat is Dictionary:
		var entry: Variant = (pnat as Dictionary).get(str(root))
		if entry is Array and not (entry as Array).is_empty() and is_valid(str((entry as Array)[0])):
			return str((entry as Array)[0])
	return rolled(int(save.get("created", 0)), root)


## Natureza de `dex` no save do jogo (autoload SaveGame); sem save, neutra.
static func of_dex(dex: int) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var save := tree.root.get_node_or_null("SaveGame") if tree else null
	if save == null:
		return NEUTRAL
	return of_save(save.call("data"), dex)


## Fator da natureza `id` no atributo `key` (1,1 / 0,9 / 1).
static func factor(id: String, key: String) -> float:
	var n := info(id)
	if str(n.get("up", "")) == key:
		return 1.0 + mul
	if str(n.get("down", "")) == key:
		return 1.0 - mul
	return 1.0


## Cópia da espécie `mon` (linha do pokedex.json) com a natureza aplicada (mons.js applyNature): o atributo que sobe ×1,1,
## o que desce ×0,9 e `atk` refeito como o maior dos dois ataques. O pokedex.json não é tocado.
static func apply(mon: Dictionary, id: String) -> Dictionary:
	var n := info(id)
	if n.is_empty() or str(n.get("up", "")) == "":
		return mon
	var out := mon.duplicate()
	var atk := float(mon.get("atk", 1.0))
	if not out.has("pa"):
		out["pa"] = atk
	if not out.has("sa"):
		out["sa"] = atk
	if not out.has("df"):
		out["df"] = Stats.DEFAULT_DEF
	if not out.has("sd"):
		out["sd"] = Stats.DEFAULT_DEF
	var up := str(n["up"])
	var down := str(n["down"])
	out[up] = float(out[up]) * (1.0 + mul)
	out[down] = float(out[down]) * (1.0 - mul)
	out["atk"] = maxf(float(out["pa"]), float(out["sa"]))
	out["nature"] = str(n["id"])
	return out


## Linha curta para a UI: "+10% Defesa · -10% Ataque" ou "Neutra: nenhum atributo muda." (hífen: a Silkscreen não
## tem o sinal de menos).
static func effect_text(id: String) -> String:
	var n := info(id)
	if str(n.get("up", "")) == "":
		return "Neutra: nenhum atributo muda."
	return "+%d%% %s · -%d%% %s" % [roundi(mul * 100.0), stat_name(str(n["up"])), roundi(mul * 100.0), stat_name(str(n["down"]))]


## Descrição curta do efeito em jogo ("Golpes físicos batem mais; anda mais devagar.").
static func desc(id: String) -> String:
	var n := info(id)
	if str(n.get("up", "")) == "":
		return "Neutra: nenhum atributo muda."
	var text := "%s; %s." % [str(_up_text.get(str(n["up"]), "")), str(_down_text.get(str(n["down"]), ""))]
	return text.substr(0, 1).to_upper() + text.substr(1)
