extends RefCounted

## Três cartas de nível, sorteadas por peso, como o jogo antigo.

const STATS: Array[Dictionary] = [
	{"id": "hp", "title": "Vigor", "desc": "+20 de vida máxima, e recupera esses 20.", "max": 0},
	{"id": "atk", "title": "Potência", "desc": "+10% de dano em todos os golpes.", "max": 40},
	{"id": "spd", "title": "Corrida", "desc": "+7% de velocidade.", "max": 8},
	{"id": "cd", "title": "Reflexos", "desc": "-8% de recarga em todos os golpes.", "max": 10},
	{"id": "def", "title": "Couraça", "desc": "+6% de redução do dano recebido.", "max": 12},
	{"id": "rgn", "title": "Síntese", "desc": "+0,9 de vida por segundo.", "max": 0},
	{"id": "mag", "title": "Ímã", "desc": "+30% no raio de coleta.", "max": 6},
	{"id": "xp", "title": "Aprendizado", "desc": "+12% de experiência.", "max": 8},
	{"id": "heal", "title": "Fruta", "desc": "Recupera 45% da vida agora.", "max": 0},
	{"id": "area", "title": "Extensão", "desc": "+12% de área em todos os golpes.", "max": 8, "needs": "area"},
	{"id": "shots", "title": "Saraivada", "desc": "+1 projétil nos golpes que disparam.", "max": 2, "needs": "ember"},
	{"id": "syn_orbit", "title": "Órbita extra", "desc": "+1 orbe nos golpes de órbita.", "max": 2, "needs": "fire-spin"},
	# Melhorias especiais (levelup.js): só saem com um golpe que tenha uma das etiquetas (`tags_of`); peso 6.
	{"id": "syn_mine", "title": "Campo minado", "desc": "Suas minas ficam 30% maiores e batem 20% mais.", "max": 2, "tags": ["mine"], "w": 6.0},
	{"id": "syn_dash", "title": "Embestida", "desc": "Suas investidas batem 20% mais e recarregam 15% mais rápido.", "max": 1, "tags": ["dash"], "w": 6.0},
	{"id": "syn_turret", "title": "Torreta extra", "desc": "+1 torreta ao mesmo tempo nos golpes de torreta.", "max": 2, "tags": ["turret"], "w": 6.0},
	{"id": "syn_multi", "title": "Rajada extra", "desc": "+1 golpe mínimo e máximo nos golpes de vários golpes.", "max": 2, "tags": ["multihit"], "w": 6.0},
	{"id": "syn_vortex", "title": "Redemoinho extra", "desc": "+1 redemoinho por lançamento, no 2º inimigo, puxando 20% mais.", "max": 2, "tags": ["vortex"], "w": 6.0},
	{"id": "syn_meteor", "title": "Chuva extra", "desc": "+1 meteoro por lançamento, caindo 20% mais rápido.", "max": 2, "tags": ["meteor"], "w": 6.0},
	{"id": "syn_toxin", "title": "Virulência", "desc": "Golpes que envenenam ou queimam põem +1 acúmulo.", "max": 2, "tags": ["contagion"], "w": 6.0},
	{"id": "syn_blaze", "title": "Incêndio", "desc": "Quem morre queimado passa metade da queimadura aos 2 mais perto (+1 por melhoria).", "max": 2, "tags": ["burn"], "w": 6.0},
	{"id": "syn_mind", "title": "Mente aberta", "desc": "Confusão e Desvarío duram +1 s e o Desvarío bate 30% mais.", "max": 2, "tags": ["conf"], "w": 6.0},
	{"id": "syn_frenzy", "title": "Frenesi", "desc": "Acertar com Dragão quem está abaixo de 30% de vida dá Frenesi (máx. 5, 3 s): +6% de dano de Dragão e +3% de velocidade cada.", "max": 1, "tags": ["finisher"], "w": 6.0},
	{"id": "syn_grit", "title": "Aguante", "desc": "A Revancha chega a 7 acúmulos e dura 2 s a mais.", "max": 1, "tags": ["grit"], "w": 6.0},
	{"id": "syn_aura", "title": "Aura ampla", "desc": "+25% de área em auras e rastros.", "max": 2, "tags": ["aura", "trail"], "w": 6.0},
	{"id": "pspd", "title": "Impulso", "desc": "+15% de velocidade dos projéteis; as órbitas giram mais rápido.", "max": 6, "tags": ["projectile", "orbit"]},
	{"id": "syn_cover", "title": "Cobertura", "desc": "+12% de dano com golpes que não são do seu tipo principal.", "max": 3, "w": 6.0},
]


## Melhorias de atributo sem raridade (contagens, não valores; levelup.js noTier).
const NO_TIER: Array[String] = ["shots", "syn_dash", "syn_orbit", "syn_turret", "syn_multi", "syn_vortex", "syn_meteor", "syn_toxin", "syn_blaze", "syn_mind", "syn_frenzy", "syn_grit"]


## `count` = cartas da oferta (3, ou 4 com a Oferta extra); `banned` = ids vetados na run (golpes, potenciadores, evoluções).
## `luck` = pontos de Sorte de raridade (Tenda): sorteia a raridade das cartas de golpe novo e de melhoria de atributo.
static func build(bag: Node, stacks: Dictionary, order: Array, count := 3, banned := {}, luck := 0) -> Array:
	var pool: Array[Dictionary] = []
	var book := _moves_book()
	var owned_now: Variant = bag.get("moves")
	var full := owned_now is Array and (owned_now as Array).size() >= int(bag.get("max_dmg"))
	var buffs_full: bool = bool(bag.call("buffs_full"))
	var new_ids: Array[String] = _pool(bag, book)
	_shuffle(new_ids, Rng.offer)
	if not banned.is_empty():
		var kept: Array[String] = []
		for id in new_ids:
			if not banned.has(id):
				kept.append(id)
		new_ids = kept
	var take := mini(8, new_ids.size())
	for n in take:
		var id: String = new_ids[n]
		var info: Dictionary = book[id]
		var is_buff := str(info.get("kind", "")) == "buff"
		var slot_full := buffs_full if is_buff else full
		pool.append({
			"kind": "new", "id": id, "title": str(info.get("name", id)), "slot": "buff" if is_buff else "move",
			"desc": "Aprende este potenciador." if is_buff else "Aprende este golpe.",
			"replace": slot_full, "w": 2.0 if slot_full else 10.0, "key": "new:" + id, "roll_tier": true, "tier": 0, "show_tier": true,
		})
	var owned: Variant = bag.get("moves")
	var owned_buffs: Variant = bag.get("buffs")
	if owned is Array:
		for item in (owned as Array) + (owned_buffs as Array):
			var move: Dictionary = item
			if banned.has(str(move.get("id", ""))):
				continue
			var lvl := int(move.get("lvl", 1))
			var ups: Array = move.get("ups", [])
			if lvl >= int(move.get("max_lvl", 5)) or lvl - 1 >= ups.size():
				continue
			var step: Dictionary = ups[lvl - 1]
			pool.append({
				"kind": "up", "id": str(move.get("id", "")), "title": str(move.get("name", "")),
				"desc": "Nv. %d → %d. %s" % [lvl, lvl + 1, str(step.get("text", ""))],
				"replace": false, "w": 8.0, "key": "up:" + str(move.get("id", "")),
				"tier": int(move.get("tier", 0)), "show_tier": true,
			})
	var stats_full := order.size() >= int(bag.get("max_stat"))
	var base_w := 7.0 if full and buffs_full else 4.0
	for stat in STATS:
		var sid := str(stat["id"])
		var cap := int(stat["max"])
		if cap > 0 and int(stacks.get(sid, 0)) >= cap:
			continue
		if stat.has("tags") and not _has_tag(bag, stat["tags"]):
			continue
		var needs := str(stat.get("needs", ""))
		if needs == "area":
			if not _has_kind(bag, ["jet", "orbit", "pulse", "nova", "aura"]):
				continue
		elif needs == "ember":
			if not _has_kind(bag, ["projectile"]):
				continue
		elif needs == "fire-spin":
			if not _has_kind(bag, ["orbit"]):
				continue
		elif needs != "" and not bool(bag.call("has", needs)):
			continue
		var fresh := sid != "heal" and int(stacks.get(sid, 0)) == 0
		var swap := fresh and stats_full
		var weight := float(stat.get("w", base_w)) * (0.2 if swap else 1.0)
		pool.append({
			"kind": "stat", "id": sid, "title": str(stat["title"]), "desc": str(stat["desc"]),
			"replace": swap, "w": weight, "key": "stat:" + sid,
			"roll_tier": not NO_TIER.has(sid), "tier": 0, "show_tier": not NO_TIER.has(sid),
		})
	var golden: Array[Dictionary] = []
	if owned is Array:
		for item in owned:
			var grown: Dictionary = item
			if bool(grown.get("evolved", false)) or banned.has(str(grown.get("id", ""))):
				continue
			if int(grown.get("lvl", 1)) < int(grown.get("max_lvl", 5)):
				continue
			var need_id := str(grown.get("evo_needs", ""))
			if need_id == "" or int(stacks.get(need_id, 0)) <= 0:
				continue
			var mid := str(grown.get("id", ""))
			golden.append({
				"kind": "evo", "id": mid, "title": str(grown.get("name", mid)),
				"desc": _evo_text(mid), "replace": false, "w": 40.0, "key": "evo:" + mid,
				"tier": int(grown.get("tier", 0)), "show_tier": true,
			})
	var rest: Array = _pick(pool, count - golden.size(), Rng.offer)
	var out: Array[Dictionary] = []
	for card in golden:
		out.append(card)
	for card in rest:
		if card is Dictionary:
			out.append(card)
	# Raridade: só as cartas que ficaram na oferta sorteiam (stream próprio, não muda quais cartas saem).
	for card in out:
		if bool(card.get("roll_tier", false)):
			card["tier"] = CardRarity.roll(luck)
	return out


## moves.json lido uma vez (CLAUDE.md 2.3); antes era relido a cada subida de nível.
static var _book_cache: Dictionary = {}


static func _moves_book() -> Dictionary:
	if _book_cache.is_empty():
		var defs: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
		if defs is Dictionary:
			_book_cache = defs
	return _book_cache


static func _pool(bag: Node, book: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for id in learnable(bag, book):
		if not bool(bag.call("has", id)):
			ids.append(id)
	return ids


## Tudo o que o dono do `bag` pode aprender, equipado ou não: o pool dos tipos dele, os golpes de MT e o Tutor dos
## companheiros.
## Também serve o seletor de ataques do painel de teste (dev_move_picker.gd).
static func learnable(bag: Node, book: Dictionary) -> Array[String]:
	var types: Array = []
	var player := bag.get_parent()
	if player and player.has_method("_mon"):
		var mon: Dictionary = player.call("_mon", int(player.get("species")))
		types = mon.get("types", [])
	var ids := pool_for(types, book)
	# MTs da Loja Kecleon (moves.js poolFor inclui Mons.taught): golpes de qualquer tipo que a linha aprendeu, resolvidos
	# no começo da run (charmander.tm_moves).
	var tms: Variant = player.get("tm_moves") if player else null
	if tms is Array:
		for id: String in tms:
			if book.has(id) and not ids.has(id):
				ids.append(id)
	# Tutor de um companheiro: golpes da espécie dele que o jogador passa a poder aprender.
	var bonus: Variant = player.get("bonus") if player else null
	if bonus is AllyBonus:
		for id: String in (bonus as AllyBonus).learn:
			if book.has(id) and not ids.has(id):
				ids.append(id)
	return ids


## Golpes que um Pokémon dos `types` pode aprender (moves.js poolFor): ataques Normal (menos os `normalOnly`, que só
## o Normal aprende) e dos tipos dele, mais os 3 potenciadores universais e os do tipo dele (o Normal só para o
## Normal). Os que dependem de clima, que o port não tem, ficam fora (balance.json buffs.excluded). Também serve o
## Tutor dos companheiros (AllyRoll).
static func pool_for(types: Array, book: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for key in book.keys():
		var move: Dictionary = book[key]
		var typ := str(move.get("type", ""))
		var id := str(key)
		if str(move.get("kind", "")) == "buff":
			if Balance.buff_excluded.has(id):
				continue
			if not Balance.buff_universal.has(id) and not types.has(typ):
				continue
			ids.append(id)
			continue
		if typ != "normal" and not types.has(typ):
			continue
		# normalOnly: golpe Normal exclusivo de quem é Normal (plano golpes-eletrico-normal, T1).
		if int(move.get("normalOnly", 0)) > 0 and not types.has("normal"):
			continue
		ids.append(id)
	return ids


## Etiquetas de um golpe (moves.js tagsOf), para saber quais melhorias especiais valem para ele.
const KIND_TAGS := {
	"projectile": ["projectile", "area"], "nova": ["projectile", "area"], "cone": ["projectile", "area"],
	"homing": ["projectile", "area"], "bounce": ["projectile", "area"], "boomerang": ["projectile", "area"],
	"melee": ["melee", "area"], "beam": ["area"], "jet": ["area"], "sweep": ["duration", "area"],
	"spin": ["area"], "quake": ["area"], "shove": ["area"], "stun": ["area"], "vortex": ["vortex", "area"],
	"charge": ["area"], "pulse": ["area"], "aura": ["aura", "area"], "trail": ["trail", "area"], "dash": ["dash", "area"],
	"gust": ["area"], "sting": ["area", "multihit"], "orbit": ["orbit", "area"], "mine": ["mine", "area"],
	"meteor": ["meteor", "area"], "turret": ["turret", "area"], "chain": ["chain"], "buff": [],
}
const TYPE_TAG := {"fire": "burn", "water": "soak", "electric": "para", "grass": "leech", "ice": "cold",
	"fighting": "vuln", "ground": "root", "flying": "blind", "psychic": "conf", "rock": "shatter", "dark": "healcut",
	"steel": "break", "fairy": "weak", "dragon": "finisher"}


static func tags_of(move: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if str(move.get("id", "")) == "thunder-wave":
		return ["area"]
	var kind := str(move.get("kind", ""))
	out.assign(KIND_TAGS.get(kind, []))
	if float(move.get("burn", 0.0)) > 0.0 or float(move.get("poison", 0.0)) > 0.0:
		out.append("contagion")
	if float(move.get("infest", 0.0)) > 0.0:
		out.append("infest")
	var typ := str(move.get("type", ""))
	if kind != "buff" and TYPE_TAG.has(typ):
		out.append(str(TYPE_TAG[typ]))
	if float(move.get("hitsMax", 0.0)) > 0.0 and not out.has("multihit"):
		out.append("multihit")
	if float(move.get("grit", 0.0)) > 0.0 or float(move.get("gritGain", 0.0)) > 0.0 or str(move.get("id", "")) == "belly-drum":
		out.append("grit")
	if str(move.get("id", "")) in ["spectral-thief", "trailblaze"]:
		out.append("melee")
	return out


static func _has_tag(bag: Node, wanted: Array) -> bool:
	for list: Variant in [bag.get("moves"), bag.get("buffs")]:
		if not (list is Array):
			continue
		for item in list:
			var tags := tags_of(item)
			for t in wanted:
				if tags.has(str(t)):
					return true
	return false


static func _has_kind(bag: Node, kinds: Array) -> bool:
	var owned: Variant = bag.get("moves")
	if not (owned is Array):
		return false
	for item in owned:
		var move: Dictionary = item
		if kinds.has(str(move.get("kind", ""))):
			return true
	return false


## O que a evolução do golpe dá (data/moves.json evo_text, o texto do web). Brasa, Lança-chamas e Giro de Fogo têm
## regras próprias do port, descritas aqui.
static func _evo_text(id: String) -> String:
	if id == "ember":
		return "No impacto, explode num raio de 64 e o dano sobe."
	if id == "flamethrower":
		return "O jato não apaga enquanto houver inimigo na mira."
	if id == "fire-spin":
		return "O anel fica contínuo, maior e mais forte."
	return str((_moves_book().get(id, {}) as Dictionary).get("evo_text", ""))


## Fisher-Yates com a RNG da run, no lugar do shuffle() global (CLAUDE.md, seção 3).
static func _shuffle(ids: Array[String], rng: RandomNumberGenerator) -> void:
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held := ids[i]
		ids[i] = ids[j]
		ids[j] = held


static func _pick(pool: Array[Dictionary], count: int, rng: RandomNumberGenerator) -> Array:
	var picked: Array[Dictionary] = []
	var bag: Array[Dictionary] = pool.duplicate()
	while picked.size() < count and not bag.is_empty():
		var total := 0.0
		for card in bag:
			total += float(card["w"])
		var roll := rng.randf() * total
		var idx := 0
		for i in bag.size():
			roll -= float(bag[i]["w"])
			if roll <= 0.0:
				idx = i
				break
		var chosen: Dictionary = bag[idx]
		bag.remove_at(idx)
		picked.append(chosen)
	return picked
