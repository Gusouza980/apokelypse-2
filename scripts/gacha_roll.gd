extends RefCounted

## Tiragem do gacha (js/systems/gacha.js pull): 1 ticket por Pokémon, cada inicial do banner (forma
## inicial com sprite, sem lendário) com a mesma chance. O Pokémon não tem raridade: a **bola** (Poké,
## Super, Ultra ou Master; Balance.iv_ball_weights) é sorteada à parte e decide a chance de os IVs
## virem melhores que os da cópia que o jogador já tem (Ivs.roll_gacha). Repetido devolve moedas pela
## bola (Balance.gacha_refund). O brilhante (Balance.gacha_shiny_chance; plano 2026-12-08-shinies, S4; web gacha.js pull) entra na coleção e vale para a linha
## evolutiva toda; **não se repete**: se a linha do sorteado já tem o brilhante sai outro do banner cuja linha falte, e se não falta nenhum sai normal.
## O IV novo do repetido não troca o do jogador: a tela pergunta (ref = o IV atual no momento da tiragem).
## Cada item: dex, name, shiny, shiny_new, fresh, ball (0 a 3), iv, ref (vazio se novo), refund (0 no brilhante, mesmo com a versão normal já sua),
## trait (id da trait que veio, "" se nenhuma) e trait_new (false se a linha já a tinha: não ganha nada, como o web).
## Trait (plano 2026-12-09-traits; gacha.js:196-207): 30% por tirada, com raridade; vai para a linha do sorteado. Stream
## próprio (Rng.traits): as espécies, bolas e IVs saem iguais aos de antes das traits.

static var _pool: Dictionary = {}
static var _names: Dictionary = {}


## Há tickets para tirar `count` (1 ou 10)? O ×10 usa 10 comuns ou 1 ticket ×10.
static func can_pull(count: int) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var cfg := tree.root.get_node_or_null("RunConfig") if tree else null
	if cfg == null:
		return false
	return int(cfg.tickets) >= count or (count == 10 and int(cfg.tickets_ten) >= 1)


static func pull(count: int, gen: int) -> Array:
	if not can_pull(count):
		return []
	var tree := Engine.get_main_loop() as SceneTree
	var cfg := tree.root.get_node("RunConfig")
	var spent_ten := count == 10 and int(cfg.tickets) < 10
	if spent_ten:
		cfg.tickets_ten -= 1
	else:
		cfg.tickets -= count
	var list := banner(gen)
	if list.is_empty():
		if spent_ten:
			cfg.tickets_ten += 1
		else:
			cfg.tickets += count
		return []
	# Stream com seed (CLAUDE.md seção 3). Busca pelo nó, não pelo nome global `Rng`: assim
	# scripts -s que dão preload neste arquivo compilam (o nome do autoload não existe ali).
	var rng: RandomNumberGenerator = tree.root.get_node("Rng").gacha
	var trait_rng: RandomNumberGenerator = tree.root.get_node("Rng").traits
	var save_data: Dictionary = {}
	var bal: Node = tree.root.get_node("Balance")
	var save: Node = tree.root.get_node_or_null("SaveGame")
	var refunds: PackedInt32Array = bal.get("gacha_refund")
	var weights := ball_weights(tree)
	var shiny_chance: float = bal.get("gacha_shiny_chance")
	if save:
		save_data = save.call("data")
	var out: Array = []
	for _i in count:
		var dex: int = list[rng.randi() % list.size()]
		var shiny := rng.randf() < shiny_chance
		if shiny:
			# Os brilhantes não se repetem (gacha.js pull): sai outro do banner cuja linha falte; sem nenhum faltando, sai normal.
			var pick := _shiny_pick(dex, list, save, rng)
			shiny = pick > 0
			if shiny:
				dex = pick
		var ball := _roll_ball(weights, rng)
		var ref: PackedInt32Array = PackedInt32Array()
		var iv: PackedInt32Array
		var refund := 0
		var fresh := not bool(cfg.call("owns", dex))
		if fresh:
			iv = Ivs.roll(rng)
			cfg.call("grant", dex, iv)
		else:
			ref = cfg.call("iv_of", dex)
			iv = Ivs.roll_gacha(ball, ref, rng)
			refund = 0 if shiny else refunds[ball]
			if save and refund > 0:
				save.call("add_coins", refund)
		if shiny and save:
			save.call("grant_shiny", dex, "gacha")
		var won := Traits.roll(trait_rng) # ("trait" é palavra reservada no GDScript 4.7)
		var trait_new := won != "" and Traits.grant(save_data, dex, won)
		out.append({"dex": dex, "name": str(_names.get(dex, str(dex))), "shiny": shiny, "shiny_new": shiny, "fresh": fresh, "ball": ball, "iv": iv, "ref": ref, "refund": refund,
			"trait": won, "trait_new": trait_new})
	# js/systems/gacha.js:200: stats.pulls += n. Também leva o desconto dos tickets para o save.
	cfg.call("note_pulls", count)
	return out


## Dex do brilhante a entregar: o próprio `dex` se a linha dele ainda não tem o brilhante, senão um do banner cuja linha falte; 0 se não há nenhum.
static func _shiny_pick(dex: int, list: Array[int], save: Node, rng: RandomNumberGenerator) -> int:
	var data: Dictionary = save.call("data") if save else {}
	if ShinyCollection.can_hold(dex) and not ShinyCollection.line_has(data, dex):
		return dex
	var missing: Array[int] = []
	for d in list:
		if ShinyCollection.can_hold(d) and not ShinyCollection.line_has(data, d):
			missing.append(d)
	return 0 if missing.is_empty() else missing[rng.randi() % missing.size()]


## Sorteia a bola pelos pesos (50 / 30 / 18 / 2), como o `rollBallTier` do web.
## Pesos das bolas com a Mão experiente no gacha (gacha.js rollBallTier: shiftWeights, 3 pontos por nível).
static func ball_weights(tree: SceneTree) -> PackedFloat32Array:
	var base: PackedInt32Array = tree.root.get_node("Balance").get("iv_ball_weights")
	var up: Node = tree.root.get_node_or_null("Upgrades")
	var lvl := int(up.call("level", "trainer", "gachaball")) if up else 0
	return AllyRoll.shifted(Array(base), lvl)


static func _roll_ball(weights: PackedFloat32Array, rng: RandomNumberGenerator) -> int:
	var sum := 0
	for w in weights:
		sum += w
	var x := rng.randf() * float(sum)
	for i in weights.size():
		x -= float(weights[i])
		if x <= 0.0:
			return i
	return 0


## Formas iniciais da geração com sprite e sem lendário (js/systems/gacha.js pullable e inBanner).
static func banner(gen: int) -> Array[int]:
	if _pool.has(gen):
		return _pool[gen]
	var dexes: Array[int] = []
	var pokedex: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	var evo: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
	var book: Dictionary = evo if evo is Dictionary else {}
	if pokedex is Array:
		for entry in pokedex:
			if not (entry is Dictionary):
				continue
			var mon: Dictionary = entry
			var dex := int(mon.get("dex", 0))
			if int(mon.get("gen", 0)) != gen or bool(mon.get("leg", false)):
				continue
			var row: Dictionary = book.get(str(dex), {})
			if int(row.get("root", dex)) != dex:
				continue
			if not ResourceLoader.exists("res://assets/pokemon/%d/Idle.png" % dex):
				continue
			_names[dex] = str(mon.get("name", str(dex)))
			dexes.append(dex)
	_pool[gen] = dexes
	return dexes
