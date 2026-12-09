class_name KecleonShop
extends RefCounted

## Loja Kecleon e Mochila (js/data/shop.js, js/systems/mons.js; plano 2026-12-09-loja-kecleon).
## Compra com moedas; o comprado vai para a Mochila do save:
##   save.bag[id]     objetos (Menta)
##   save.tms[golpe]  MTs ainda não usadas
##   save.tmbuy       {"AAAAMMDD": [golpes]} comprados hoje (limite de 1 por MT por dia de Brasília)
## Ensinar uma MT a gasta e grava o golpe na linha evolutiva (save.ptm[raiz], para sempre): o golpe entra no pool da run
## daquele Pokémon (cartas de nível, Golpe inicial e Repertório), mesmo sendo de outro tipo. A Menta grava
## save.pnat[raiz] = [natureza, data], que Natures.of_save já lê.
## As 8 MTs do dia são as mesmas para todos (semente: a data em Brasília, como o web); `day_override` fixa o dia nos testes.
## Tudo aqui é chamado em eventos de menu ou uma vez no começo da run; nada roda por quadro.

const M32 := 0xFFFFFFFF

## Dia fixo ("AAAAMMDD") para testes e capturas; vazio = o dia de hoje.
static var day_override := ""

static var _loaded := false
static var daily := 8
static var seed_prefix := "kecleon:"
static var utc_offset_hours := -3
static var stack_cap := 999
## Quantas vezes a mesma MT pode ser comprada por dia de Brasília (shop.json; desvio pedido pelo dono, o web não limita).
static var tm_daily_limit := 1
static var default_price := 400
static var order: Array[String] = []
static var _items: Dictionary = {}
static var _price: Dictionary = {}
## golpe -> PackedInt32Array dos dex que o aprendem por MT; dex -> Array[String] (G.TM_OF), montado uma vez.
static var _tm_moves: Dictionary = {}
static var _tm_of: Dictionary = {}
## MTs à venda (as de tms.json que existem em moves.json), em ordem alfabética (shop.js dailyTms: .sort()).
static var _sellable: Array[String] = []
static var _book: Dictionary = {}
## level_offer.gd carregado na hora (não preload: ele usa o autoload Rng pelo nome e não compilaria nos scripts -s).
static var _offer: GDScript
## dex -> {golpe: true} do pool dos tipos (o que ele já aprende sem MT), montado na primeira consulta.
static var _natural: Dictionary = {}


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var shop: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/shop.json"))
	if shop is Dictionary:
		var d: Dictionary = shop
		daily = int(d.get("daily", 8))
		seed_prefix = str(d.get("seed_prefix", "kecleon:"))
		utc_offset_hours = int(d.get("utc_offset_hours", -3))
		stack_cap = int(d.get("stack_cap", 999))
		tm_daily_limit = int(d.get("tm_daily_limit", 1))
		_items = d.get("items", {})
		order.clear()
		for id: Variant in d.get("order", []):
			order.append(str(id))
	var tms: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/tms.json"))
	_offer = load("res://scripts/level_offer.gd")
	_book = _offer.call("_moves_book")
	if tms is Dictionary:
		var t: Dictionary = tms
		default_price = int(t.get("default_price", 400))
		_price = t.get("price", {})
		var moves: Dictionary = t.get("moves", {})
		for id: String in moves.keys():
			var dexes := PackedInt32Array()
			for v: Variant in moves[id]:
				dexes.append(int(v))
			_tm_moves[id] = dexes
			if _book.has(id):
				_sellable.append(id)
			for dex in dexes:
				if not _tm_of.has(dex):
					_tm_of[dex] = [] as Array[String]
				(_tm_of[dex] as Array[String]).append(id)
	_sellable.sort()


# ---------------------------------------------------------------- objetos e preços

static func item(id: String) -> Dictionary:
	ensure()
	return _items.get(id, {})


static func item_price(id: String) -> int:
	return int(item(id).get("price", 0))


static func tm_price(id: String) -> int:
	ensure()
	return int(_price.get(id, default_price))


## MTs que existem no port (as que a loja pode sortear).
static func sellable() -> Array[String]:
	ensure()
	return _sellable


static func move_info(id: String) -> Dictionary:
	ensure()
	return _book.get(id, {})


# ---------------------------------------------------------------- MTs de hoje

## Dia de hoje em Brasília, "AAAAMMDD" (shop.js today: America/Sao_Paulo, que não tem horário de verão desde 2019).
static func today() -> String:
	ensure()
	if day_override != "":
		return day_override
	return day_of_unix(int(Time.get_unix_time_from_system()))


static func day_of_unix(unix: int) -> String:
	var d := Time.get_date_dict_from_unix_time(unix + utc_offset_hours * 3600)
	return "%04d%02d%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


## Segundos até a troca das MTs (meia-noite de Brasília).
static func seconds_to_rotation() -> int:
	ensure()
	var local := int(Time.get_unix_time_from_system()) + utc_offset_hours * 3600
	return 86400 - posmod(local, 86400)


## Math.imul: produto nos 32 bits de baixo, em duas metades para não estourar o int de 64 bits.
static func _imul(a: int, b: int) -> int:
	a &= M32
	b &= M32
	return ((a * (b & 0xFFFF)) + (((a * (b >> 16)) & 0xFFFF) << 16)) & M32


## shop.js rng: FNV-1a de 32 bits da semente e depois o gerador (estado h, número em [0, 1)). Igual bit a bit ao web.
class ShopRng:
	var h := 0

	func _init(text: String) -> void:
		var x := 2166136261
		for i in text.length():
			x = (x ^ text.unicode_at(i)) & 0xFFFFFFFF
			x = KecleonShop._imul(x, 16777619)
		h = x

	func next() -> float:
		h = (h + 0x6D2B79F5) & 0xFFFFFFFF
		var t := h
		t = KecleonShop._imul(t ^ (t >> 15), t | 1)
		t = (t ^ ((t + KecleonShop._imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0


## As MTs à venda no dia `day` (shop.js dailyTms): embaralha a lista em ordem alfabética com a semente do dia e pega as
## primeiras 8; se nenhuma serve ao parceiro `partner` (save), a última vira uma que ele aprende (semente do dia + dex).
static func daily_tms(save: Dictionary, day := "", partner := -1) -> Array[String]:
	ensure()
	if day == "":
		day = today()
	var all: Array[String] = _sellable.duplicate()
	var r := ShopRng.new(seed_prefix + day)
	for i in range(all.size() - 1, 0, -1):
		var j := int(floor(r.next() * float(i + 1)))
		var held := all[i]
		all[i] = all[j]
		all[j] = held
	var list: Array[String] = all.slice(0, daily)
	if partner < 0:
		partner = int(save.get("partner", -1))
	if partner > 0:
		var fits := false
		for id in list:
			if can_learn(save, partner, id):
				fits = true
				break
		if not fits:
			var mine := learnable(save, partner)
			mine.sort()
			if not mine.is_empty():
				list[daily - 1] = mine[int(floor(ShopRng.new("%s%s:%d" % [seed_prefix, day, partner]).next() * float(mine.size())))]
	return list


# ---------------------------------------------------------------- MT por Pokémon (mons.js)

## MTs que `dex` aprende nos jogos (G.TM_OF), só as que existem no port.
static func tm_of(dex: int) -> Array[String]:
	ensure()
	var out: Array[String] = []
	for id: String in _tm_of.get(dex, [] as Array[String]):
		if _book.has(id):
			out.append(id)
	return out


## Golpes que `dex` já aprendeu por MT (save.ptm da raiz), só os que existem no port.
static func taught(save: Dictionary, dex: int) -> Array[String]:
	ensure()
	var out: Array[String] = []
	var ptm: Variant = save.get("ptm")
	if not (ptm is Dictionary):
		return out
	var l: Variant = (ptm as Dictionary).get(str(Natures.root_of(dex)))
	if l is Array:
		for id: Variant in l:
			if _book.has(str(id)) and not out.has(str(id)):
				out.append(str(id))
	return out


## Já sabe sem MT (é do pool dos tipos dele)? (mons.js natural)
static func natural(dex: int, id: String) -> bool:
	ensure()
	if not _natural.has(dex):
		var pool := {}
		var ids: Array = _offer.call("pool_for", Stats.mon_of(dex).get("types", []), _book)
		for m: Variant in ids:
			pool[m] = true
		_natural[dex] = pool
	return (_natural[dex] as Dictionary).has(id)


## MTs que `dex` ainda pode aprender (mons.js learnable): as dele nos jogos, menos as do tipo e as já aprendidas.
static func learnable(save: Dictionary, dex: int) -> Array[String]:
	var done := taught(save, dex)
	var out: Array[String] = []
	for id in tm_of(dex):
		if not natural(dex, id) and not done.has(id):
			out.append(id)
	return out


static func can_learn(save: Dictionary, dex: int, id: String) -> bool:
	return learnable(save, dex).has(id)


## Pokémon seus (dex de `owned`) que ainda podem aprender `id`, um por linha evolutiva (o golpe vale para a linha toda).
static func learners(save: Dictionary, owned: Array, id: String) -> Array[int]:
	var roots := {}
	var out: Array[int] = []
	for v: Variant in owned:
		var dex := int(v)
		var root := Natures.root_of(dex)
		if roots.has(root) or not can_learn(save, dex, id):
			continue
		roots[root] = true
		out.append(dex)
	return out


# ---------------------------------------------------------------- Mochila

static func count(save: Dictionary, id: String) -> int:
	var bag: Variant = save.get("bag")
	return int((bag as Dictionary).get(id, 0)) if bag is Dictionary else 0


static func tm_count(save: Dictionary, id: String) -> int:
	var tms: Variant = save.get("tms")
	return int((tms as Dictionary).get(id, 0)) if tms is Dictionary else 0


## MTs na Mochila (golpe -> quantas), só as que existem no port, por nome.
static func bag_tms(save: Dictionary) -> Array[String]:
	ensure()
	var out: Array[String] = []
	var tms: Variant = save.get("tms")
	if tms is Dictionary:
		for id: Variant in (tms as Dictionary).keys():
			if _book.has(str(id)) and int((tms as Dictionary)[id]) > 0:
				out.append(str(id))
	out.sort_custom(func(a: String, b: String) -> bool: return str((_book[a] as Dictionary).get("name", a)) < str((_book[b] as Dictionary).get("name", b)))
	return out


static func _take(save: Dictionary, key: String, id: String) -> bool:
	var bag: Variant = save.get(key)
	if not (bag is Dictionary) or int((bag as Dictionary).get(id, 0)) <= 0:
		return false
	var left := int((bag as Dictionary)[id]) - 1
	if left <= 0:
		(bag as Dictionary).erase(id)
	else:
		(bag as Dictionary)[id] = left
	return true


## Põe uma MT na Mochila (recompensa única de local, Regions.record_win; plano kanto, K2).
static func grant_tm(save: Dictionary, id: String) -> void:
	ensure()
	_give(save, "tms", id)


static func _give(save: Dictionary, key: String, id: String) -> void:
	if not (save.get(key) is Dictionary):
		save[key] = {}
	var bag: Dictionary = save[key]
	bag[id] = mini(stack_cap, int(bag.get(id, 0)) + 1)


# ---------------------------------------------------------------- comprar

## Compradas hoje (plano, Ajustes pós-aprovação): save.tmbuy = {"AAAAMMDD": [golpes]}, só com a chave do dia da última
## compra. Outra data na chave vale como zero (troca de dia); a compra seguinte apaga a data velha.
static func bought_today(save: Dictionary, id: String, day := "") -> int:
	if day == "":
		day = today()
	var rec: Variant = save.get("tmbuy")
	if not (rec is Dictionary):
		return 0
	var list: Variant = (rec as Dictionary).get(day)
	return (list as Array).count(id) if list is Array else 0


## Quantas compras de MT foram feitas hoje (para o contador da loja).
static func bought_today_total(save: Dictionary, day := "") -> int:
	if day == "":
		day = today()
	var rec: Variant = save.get("tmbuy")
	var list: Variant = (rec as Dictionary).get(day) if rec is Dictionary else null
	return (list as Array).size() if list is Array else 0


static func _mark_bought(save: Dictionary, id: String, day: String) -> void:
	var rec: Variant = save.get("tmbuy")
	var list: Array = []
	if rec is Dictionary and (rec as Dictionary).get(day) is Array:
		list = (rec as Dictionary)[day]
	list.append(id)
	save["tmbuy"] = {day: list}


## Por que `key` ("mint" ou "tm:<golpe>") não pode ser comprado agora; "" = pode. `owned` = dex do jogador.
## Desvios do web (plano, Decisões e Ajustes pós-aprovação): cada MT só pode ser comprada `tm_daily_limit` vez(es) por
## dia de Brasília, e a MT que nenhum Pokémon seu ainda pode aprender fica bloqueada (seria uma cópia sem uso). A MT
## comprada fica na Mochila e serve a qualquer Pokémon seu que a aprenda.
static func block_reason(save: Dictionary, key: String, owned: Array, day := "") -> String:
	ensure()
	if day == "":
		day = today()
	var tm := key.substr(3) if key.begins_with("tm:") else ""
	if tm == "" and not _items.has(key):
		return "Isso não está à venda."
	if tm != "" and not daily_tms(save, day).has(tm):
		return "Essa MT não está à venda hoje."
	if tm != "" and bought_today(save, tm, day) >= tm_daily_limit:
		return "Já comprou esta MT hoje."
	var price := tm_price(tm) if tm != "" else item_price(key)
	var held := tm_count(save, tm) if tm != "" else count(save, key)
	if held >= stack_cap:
		return "A Mochila já está cheia disso."
	if tm != "" and learners(save, owned, tm).is_empty():
		return "Nenhum Pokémon seu aprende."
	if int(save.get("coins", 0)) < price:
		return "Moedas insuficientes."
	return ""


## Compra (shop.js buy) → {ok, error}. Só mexe no dicionário: quem chama grava o save.
static func buy(save: Dictionary, key: String, owned: Array, day := "") -> Dictionary:
	if day == "":
		day = today()
	var why := block_reason(save, key, owned, day)
	if why != "":
		return {"ok": false, "error": why}
	var tm := key.substr(3) if key.begins_with("tm:") else ""
	var price := tm_price(tm) if tm != "" else item_price(key)
	save["coins"] = int(save.get("coins", 0)) - price
	if tm != "":
		_give(save, "tms", tm)
		_mark_bought(save, tm, day)
	else:
		_give(save, "bag", key)
	return {"ok": true, "error": ""}


# ---------------------------------------------------------------- usar

## Ensina a MT `id` da Mochila a `dex` (mons.js teach): gasta a MT e grava o golpe na linha. Falso se não pode.
static func teach(save: Dictionary, dex: int, id: String) -> bool:
	if not can_learn(save, dex, id) or not _take(save, "tms", id):
		return false
	if not (save.get("ptm") is Dictionary):
		save["ptm"] = {}
	var list := taught(save, dex)
	list.append(id)
	(save["ptm"] as Dictionary)[str(Natures.root_of(dex))] = list
	return true


## Usa uma Menta: a natureza de `dex` (linha toda) vira `nature` (dex-extras.js). Falso sem Menta, natureza inválida
## ou igual à de agora.
static func use_mint(save: Dictionary, dex: int, nature: String) -> bool:
	if not Natures.is_valid(nature) or Natures.of_save(save, dex) == nature or not _take(save, "bag", "mint"):
		return false
	if not (save.get("pnat") is Dictionary):
		save["pnat"] = {}
	(save["pnat"] as Dictionary)[str(Natures.root_of(dex))] = [nature, int(Time.get_unix_time_from_system() * 1000.0)]
	return true


## Golpes de MT do parceiro da run (resolvidos uma vez no começo dela, charmander._apply_species). Sem save, nenhum.
static func run_tms(dex: int) -> Array[String]:
	var tree := Engine.get_main_loop() as SceneTree
	var save := tree.root.get_node_or_null("SaveGame") if tree else null
	if save == null:
		return [] as Array[String]
	return taught(save.call("data"), dex)
