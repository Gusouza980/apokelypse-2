extends Node

## Melhorias permanentes (plano docs/plans/2026-11-29-melhorias.md), como js/data/upgrades.js
## (do Pokémon, por linha evolutiva) e js/data/trainer.js (do treinador, todas as runs).
## Lê data/upgrades.json e data/trainer.json uma vez; os níveis vivem no save (pupg, tupg,
## pdiff) do SaveGame. A run lê os bônus prontos em `perks_for` (T2), nunca este Dictionary.

const POKE := "poke"
const TRAINER := "trainer"
const MODES: Array[String] = ["easy", "normal", "hard"] ## índice = pdiff do web (0 Fácil … 2 Difícil)

## Por tipo: id -> linha da lista do web (name, unit, max, base, grow).
var _rows: Dictionary = {POKE: {}, TRAINER: {}}
## Por tipo: ids que o port honra, na ordem dos dados (o painel mostra estes).
var _port: Dictionary = {POKE: [] as Array[String], TRAINER: [] as Array[String]}
var _cap: Dictionary = {}
var _root: Dictionary = {}

## Bônus da run atual, montados uma vez em `begin_run` (o loot lê este float, não o save).
var run_ticket_mul := 1.0
var run_shiny_luck := 0.0
var run_dot_dmg := 1.0 ## Toxinas: × no dano de queimadura e veneno
var run_chest_mul := 1.0 ## Cazatesoros na run
var run_map_range := 0.0 ## Mapa do tesouro: alcance do radar na run (0 = sem radar)
var run_eye := 0 ## Olho de águia: nível na run (a seta de brilhante lê este int)
var run_dot_cd := 1.0 ## Contágio: × no intervalo entre tiques (piso em Balance)
var run_bag_slots := 3 ## Bolsa grande: espaços de item ativo na run
var run_item_luck := 1.0 ## Faro de tesouro: × na chance de item ativo
var run_held_coin := 1.0 ## objetos equipados: × nas moedas da run
var run_held_luck := 0 ## objetos equipados: pontos de Sorte nas cartas
var run_held_slots := 1 ## Bolsos de objeto: espaços de objeto equipável na run


## Bônus prontos para a run (upgrades.js perks + trainer.js perks), só com o que o port honra.
class Perks:
	extends RefCounted
	var hp := 0.0 ## +8 por nível
	var atk_mul := 1.0
	var spd_mul := 1.0
	var cd_mul := 1.0
	var dmg_reduce := 0.0
	var regen := 0.0
	var xp_mul := 1.0
	var radius_mul := 1.0
	var melee_reach_mul := 1.0 ## Braços Longos: +6% de alcance corpo a corpo por nível
	var crit := 0.0 ## Golpe Crítico: +3% de chance por nível
	var infest_add := 0 ## Enxame: +1 vaga no grupo da Infestação por nível
	var infest_link := 0 ## Elo: nível; cada um soma 10% ao dano repartido (Balance.infest_spread_per)
	var multi_add := 0 ## Multigolpe: +1 no mínimo e no máximo de golpes por nível
	var coin_mul := 1.0
	var ticket_mul := 1.0
	var magnet_mul := 1.0
	var ticket_magnet := 1.0
	var start_coins := 0
	## Companheiros (trainer.js): eficiência dos potenciadores e golpes, chance de captura somada, velocidade da cena
	## da Pokébola (×) e deslocamento dos pesos de raridade do vínculo e das traits (níveis).
	var ally_eff := 0.5
	var ally_capture := 0.0
	var catch_speed := 1.0
	var ally_tier := 0
	var ally_trait := 0
	var legend_capture := 0.0 ## Caçador de fendas: chance somada à captura de lendário (LegendCapture.chance)
	var slots_dmg := 0 ## Espaços de ataque: +1 vaga por nível
	var slots_buf := 0 ## Espaços de potencializador
	var slots_stat := 0 ## Espaços de melhoria
	var dot_dmg := 1.0 ## Toxinas: +6% por nível
	var dot_cd := 1.0 ## Contágio: −5% por nível
	var shots := 0 ## Rajada: +1 projétil por nível
	var start_pick := false ## Golpe inicial comprado
	var start2_pick := false ## Segundo golpe inicial comprado
	var start_moves := 1 ## Repertório: 2 = começa a run com um segundo ataque sorteado
	## Cartas de nível (trainer.js): chance de 4 cartas, chance de escolha dupla, trocas e vetos da Tenda.
	var cards4 := 0.0
	var luck := 0 ## Sorte de raridade: pontos que empurram o sorteio para as raridades altas
	var double_pick := 0.0
	var rerolls := 0
	var bans := 0
	var chest_mul := 1.0 ## Cazatesoros: +35% de baús por nível
	var map_range := 0.0 ## Mapa do tesouro: alcance do radar em px (0 sem a melhoria)
	var eye_level := 0 ## Olho de águia: nível (+90 px de aviso de brilhante)
	var bag_slots := 3 ## Bolsa grande: 3 + nível (teto em actives.json)
	var item_luck := 1.0 ## Faro de tesouro: 1 + 0,15 por nível
	var mega_bracelet := false ## Megapulseira: permite megaevoluir na run
	var mega_luck := 0 ## Sorte de megapedra: nível (+0,16% de queda por nível)
	var held_slots := 1 ## Bolsos de objeto: 1 + nível (máx. 3 níveis)
	var shiny_luck := 0.0 ## Sorte brilhante: +0,2 por nível sobre a chance de brilhante selvagem (trainer.js shinyBonus = nível × 0,2/4096)


func _init() -> void:
	_load(POKE, "res://data/upgrades.json")
	_load(TRAINER, "res://data/trainer.json")
	var evo: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
	if evo is Dictionary:
		for key in (evo as Dictionary).keys():
			_root[int(str(key))] = int((evo[key] as Dictionary).get("root", int(str(key))))


func _load(kind: String, path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("Upgrades: não leu %s" % path)
		return
	for row in (parsed as Dictionary).get("list", []):
		_rows[kind][str(row["id"])] = row
	var ids: Array[String] = []
	for id in (parsed as Dictionary).get("port", []):
		ids.append(str(id))
	_port[kind] = ids
	if (parsed as Dictionary).has("cap"):
		_cap = parsed["cap"]


## js/data/upgrades.js perks + js/data/trainer.js perks, para o Pokémon `dex` (linha dele).
func perks_for(dex: int) -> Perks:
	var p := Perks.new()
	p.hp = 8.0 * level(POKE, "hp", dex)
	p.atk_mul = 1.0 + 0.04 * level(POKE, "atk", dex)
	p.spd_mul = 1.0 + 0.03 * level(POKE, "spd", dex)
	p.cd_mul = 1.0 - 0.03 * level(POKE, "cd", dex)
	p.dmg_reduce = 0.02 * level(POKE, "def", dex)
	p.regen = 0.2 * level(POKE, "regen", dex)
	p.xp_mul = 1.0 + 0.05 * level(POKE, "xp", dex)
	p.radius_mul = 1.0 + 0.05 * level(POKE, "area", dex)
	p.melee_reach_mul = 1.0 + 0.06 * level(POKE, "mreach", dex)
	p.crit = 0.03 * level(POKE, "crit", dex)
	p.infest_add = level(POKE, "infestn", dex)
	p.infest_link = level(POKE, "infestpct", dex)
	p.multi_add = level(POKE, "multihit", dex)
	p.slots_dmg = level(POKE, "slotsDmg", dex)
	p.slots_buf = level(POKE, "slotsBuf", dex)
	p.slots_stat = level(POKE, "slotsStat", dex)
	p.dot_dmg = 1.0 + 0.06 * level(POKE, "dotdmg", dex)
	p.dot_cd = 1.0 - 0.05 * level(POKE, "dotcd", dex)
	p.shots = level(POKE, "shots", dex)
	p.start_pick = level(POKE, "start", dex) > 0
	p.start2_pick = level(POKE, "start2", dex) > 0
	p.start_moves = 1 + level(POKE, "moves", dex)
	p.coin_mul = 1.0 + 0.08 * level(TRAINER, "coins")
	p.ticket_mul = 1.0 + 0.25 * level(TRAINER, "ticket")
	p.magnet_mul = 1.0 + 0.12 * level(TRAINER, "magnet")
	p.ticket_magnet = 1.0 + 0.40 * level(TRAINER, "tmag")
	p.start_coins = 40 * level(TRAINER, "start")
	var eff: Dictionary = AllyRoll.data()["efficiency"]
	p.ally_eff = float(eff["base"]) + float(eff["per_level"]) * level(TRAINER, "ally")
	p.ally_capture = 0.02 * level(TRAINER, "allycap")
	p.catch_speed = 1.0 + 0.20 * level(TRAINER, "catchspd")
	p.ally_tier = level(TRAINER, "allytier")
	p.ally_trait = level(TRAINER, "allytrait")
	p.legend_capture = LegendCapture.per_level() * level(TRAINER, "legcap")
	p.cards4 = 0.14 * level(TRAINER, "cards4")
	p.double_pick = 0.08 * level(TRAINER, "double")
	p.luck = level(TRAINER, "luck")
	p.chest_mul = 1.0 + 0.35 * level(TRAINER, "chest")
	var map_level := level(TRAINER, "map")
	p.map_range = 1400.0 + 400.0 * map_level if map_level > 0 else 0.0
	p.eye_level = level(TRAINER, "eye")
	ActiveItems.ensure()
	p.bag_slots = mini(ActiveItems.max_slots, ActiveItems.base_slots + level(TRAINER, "slots"))
	p.item_luck = 1.0 + 0.15 * level(TRAINER, "itemluck")
	p.held_slots = 1 + level(TRAINER, "heldslots")
	p.mega_bracelet = level(TRAINER, "megabracelet") > 0
	p.mega_luck = level(TRAINER, "megaluck")
	p.rerolls = level(TRAINER, "reroll")
	p.bans = level(TRAINER, "ban")
	p.shiny_luck = float(Balance.shiny["luck_per"]) * float(level(TRAINER, "shiny"))
	return p


## Começo da run: guarda o que o loot consulta e devolve os bônus para o jogador.
func begin_run(dex: int) -> Perks:
	var p := perks_for(dex)
	run_ticket_mul = p.ticket_mul
	run_shiny_luck = p.shiny_luck
	run_dot_dmg = p.dot_dmg
	run_dot_cd = p.dot_cd
	run_eye = p.eye_level
	run_chest_mul = p.chest_mul
	run_map_range = p.map_range
	run_bag_slots = p.bag_slots
	run_item_luck = p.item_luck
	run_held_slots = p.held_slots
	run_held_coin = 1.0
	run_held_luck = 0
	return p


## Ids que o painel mostra (os que o port honra).
func ids(kind: String) -> Array[String]:
	return _port[kind]


func info(kind: String, id: String) -> Dictionary:
	return _rows[kind].get(id, {})


## Raiz da linha evolutiva: Charmeleon e Charizard dividem as melhorias do Charmander.
func root_of(dex: int) -> int:
	return int(_root.get(dex, dex))


## Custo do nível `level` (0 = o primeiro): round(base · grow^level / 10) · 10, como no web.
func cost(kind: String, id: String, level: int) -> int:
	var row: Dictionary = info(kind, id)
	if row.is_empty():
		return 0
	return int(round(float(row["base"]) * pow(float(row["grow"]), float(level)) / 10.0)) * 10


func max_level(kind: String, id: String) -> int:
	return int(info(kind, id).get("max", 0))


## Nível comprado, recortado ao máximo (um save editado à mão não dá mais poder, como no web).
func level(kind: String, id: String, dex: int = 0) -> int:
	var bag := _bag(kind, dex, false)
	return clampi(int(bag.get(id, 0)), 0, max_level(kind, id))


## Pontos gastos no Pokémon: soma dos níveis de todas as melhorias da lista (upgrades.js spent).
func spent(dex: int) -> int:
	var bag := _bag(POKE, dex, false)
	var total := 0
	for id: String in _rows[POKE].keys():
		total += clampi(int(bag.get(id, 0)), 0, max_level(POKE, id))
	return total


## Teto de pontos da linha: 60, ou 70/85/100 depois de vencer Fácil/Normal/Difícil (capOf).
func cap_of(dex: int) -> int:
	var beaten := beaten_of(dex)
	if beaten < 0:
		return int(_cap.get("base", 60))
	return int(_cap.get(MODES[beaten], 60))


## Teto de pontos de quem venceu até a dificuldade `tier` (0 Fácil, 1 Normal, 2 Difícil; -1 nenhuma).
func cap_at(tier: int) -> int:
	return int(_cap.get("base", 60)) if tier < 0 else int(_cap.get(MODES[clampi(tier, 0, 2)], 60))


## Dificuldade mais alta vencida com a linha: -1 nenhuma, 0 Fácil, 1 Normal, 2 Difícil.
func beaten_of(dex: int) -> int:
	var save := _save()
	if save == null:
		return -1
	var pdiff: Dictionary = save.call("data").get("pdiff", {})
	var key := str(root_of(dex))
	if not pdiff.has(key):
		return -1
	return clampi(int(pdiff[key]), -1, 2)


## Por que não dá para comprar o próximo nível ("" = dá): "max", "cap" ou "coins".
func block_reason(kind: String, id: String, dex: int = 0) -> String:
	var now := level(kind, id, dex)
	if now >= max_level(kind, id):
		return "max"
	if kind == POKE and spent(dex) >= cap_of(dex):
		return "cap"
	if str(info(kind, id).get("needs", "")) != "" and level(kind, str(info(kind, id)["needs"]), dex) < 1:
		return "needs"
	var save := _save()
	if save == null or int(save.call("coins")) < cost(kind, id, now):
		return "coins"
	return ""


## A frase do motivo de não poder comprar ("" se dá): faltam moedas, no máximo ou teto de pontos da linha.
func block_text(kind: String, id: String, dex: int = 0) -> String:
	match block_reason(kind, id, dex):
		"needs":
			return "Precisa de %s." % str(info(kind, str(info(kind, id)["needs"])).get("name", ""))
		"coins":
			return "Faltam %d moedas." % (cost(kind, id, level(kind, id, dex)) - int(_save().call("coins")))
		"max":
			return "Esta melhoria já está no máximo."
		"cap":
			var next: Array[String] = ["o Fácil", "o Normal", "o Difícil"]
			var beaten := beaten_of(dex)
			var tail := "Vença %s com esta linha para subir o teto." % next[beaten + 1] if beaten < 2 else ""
			return "A linha usou os %d pontos do teto. %s" % [cap_of(dex), tail]
	return ""


## Compra o próximo nível: desconta as moedas, sobe o nível e grava. Devolve se comprou.
func buy(kind: String, id: String, dex: int = 0) -> bool:
	if block_reason(kind, id, dex) != "":
		return false
	var save := _save()
	var now := level(kind, id, dex)
	if not bool(save.call("spend_coins", cost(kind, id, now))):
		return false
	_bag(kind, dex, true)[id] = now + 1
	save.call("economy_event", {"kind":"upgrade","group":kind,"id":id,"dex":dex})
	save.call("save_file")
	return true


## Vitória num modo: grava a mais alta da linha (recordWin) e devolve se o teto subiu.
func record_win(dex: int, mode: String) -> bool:
	var tier := MODES.find(mode)
	var save := _save()
	if tier < 0 or save == null:
		return false
	var before := cap_of(dex)
	var pdiff: Dictionary = save.call("data")["pdiff"]
	pdiff[str(root_of(dex))] = maxi(beaten_of(dex), tier)
	return cap_of(dex) > before


func _bag(kind: String, dex: int, create: bool) -> Dictionary:
	var save := _save()
	if save == null:
		return {}
	var data: Dictionary = save.call("data")
	if kind == TRAINER:
		return data["tupg"]
	var pupg: Dictionary = data["pupg"]
	var key := str(root_of(dex))
	if not pupg.has(key):
		if not create:
			return {}
		pupg[key] = {}
	return pupg[key]


func _save() -> Node:
	return get_node_or_null("/root/SaveGame")
