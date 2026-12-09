extends SceneTree

## Contas de nível e evolução dos golpes (plano 2026-12-04-ataques-erros-e-evolucao, T1): os 148 ataques, nível a nível
## e evoluídos, têm os mesmos números que o código do web calcula (tools/fixtures/web_move_levels.json, gerado em Node a
## partir de js/data/moves.js). Também: todo golpe que evolui no web tem efeito e texto de evolução.
## Uso: godot --headless --path . --script res://tools/check_moves_t1_levels.gd

const KEYS: Array[String] = ["dmg", "cd", "speed", "radius", "dur", "arc", "width", "spread", "life", "size", "rate",
	"pull", "knock", "stun", "charge", "lure", "count", "pierce", "stacks", "bounce", "crit", "hitsMin", "hitsMax",
	"leap", "frags"]

var _fails := 0
var _first := ""


## Golpes cuja evolução é desenho do port, não a do web (o web não tem evolução própria para o Lutador): ficam fora da
## comparação da evolução; os níveis de 1 a 5 continuam comparados. Plano 2026-12-06-golpes-lutador.
## Golpes que só existem no port (não há referência no web); a mecânica deles é conferida nos checks do plano de cada tipo.
const NEW_MOVES: Array[String] = ["mach-punch", "close-combat", "focus-blast", "brick-break", "power-up-punch",
	"stealth-rock", "rock-blast", "stone-edge", "rollout", "rock-wrecker", "dragon-darts", "charm", "misty-terrain", "bullet-punch", "heavy-slam", "snarl", "pursuit", "knock-off", "payback", "thief", "spirit-shackle", "grudge", "blizzard", "frost-breath", "icicle-spear", "avalanche", "aurora-beam"]
## Equilíbrio do Lutador (plano 2026-12-06-golpes-lutador, T6): o dano dos 5 golpes antigos de Lutador vale `FIGHT_DMG` vezes o do web
## (o bot mostrou o tipo muito abaixo dos já reformulados). Os níveis continuam comparados, com esse fator no dano.
const FIGHT_DMG := 1.3
## Desvio de equilíbrio do plano 2026-12-06-balanceamento-veneno-planta: Planta e Veneno estavam muito acima dos outros tipos
## no bot, então o dano base dos golpes de ataque dos dois tipos vale `GRASS_POISON_DMG` vezes o do web. Tabela: id do golpe -> fator por chave.
const GRASS_POISON_DMG := 0.9
const FIRE_DMG := 1.8
const FIRE_CD := 0.7
const GHOST_DMG := 1.4
const GHOST_CD := 0.65
## Dragão (plano 2026-12-06-golpes-dragao, T7): dano ×1,25 nos 9 ataques que vêm do web (o bot mostrou o tipo abaixo da média).
const DRAGON_DMG := 1.25
## Fada (plano 2026-12-07-golpes-fada, T7): dano ×1,7 nos 8 ataques que vêm do web (o bot mostrou o tipo abaixo da média; ver o plano).
const FAIRY_DMG := 1.7
## Equilíbrio do Aço (plano 2026-12-07-golpes-aco, T7): o dano dos 8 ataques antigos de Aço vale `STEEL_DMG` vezes o do web.
const STEEL_DMG := 1.7
## Equilíbrio do Sombrio (plano 2026-12-07-golpes-sombrio, T7): o dano dos 5 ataques antigos de Sombrio vale `DARK_DMG` vezes o do web.
const DARK_DMG := 1.7
const BALANCE_MUL := {
	"vine-whip": {"dmg": GRASS_POISON_DMG}, "razor-leaf": {"dmg": GRASS_POISON_DMG}, "leaf-storm": {"dmg": GRASS_POISON_DMG},
	"giga-drain": {"dmg": GRASS_POISON_DMG}, "seed-bomb": {"dmg": GRASS_POISON_DMG}, "energy-ball": {"dmg": GRASS_POISON_DMG},
	"solar-beam": {"dmg": GRASS_POISON_DMG}, "leaf-tornado": {"dmg": GRASS_POISON_DMG}, "bullet-seed": {"dmg": GRASS_POISON_DMG},
	"trailblaze": {"dmg": GRASS_POISON_DMG}, "sludge": {"dmg": GRASS_POISON_DMG}, "poison-sting": {"dmg": GRASS_POISON_DMG},
	"toxic": {"dmg": GRASS_POISON_DMG}, "toxic-spikes": {"dmg": GRASS_POISON_DMG}, "acid-spray": {"dmg": GRASS_POISON_DMG},
	"venoshock": {"dmg": GRASS_POISON_DMG}, "sludge-wave": {"dmg": GRASS_POISON_DMG}, "cross-poison": {"dmg": GRASS_POISON_DMG},
	# Desvio de equilíbrio do plano 2026-12-06-balanceamento-fogo-fantasma: Fogo (dano ×1,8, recarga ×0,7) e Fantasma (dano ×1,4,
	# recarga ×0,65) estavam abaixo da média no bot. Os fatores de `dmg` e `cd` valem para o golpe base; as `ups` continuam multiplicadores.
	"ember": {"dmg": FIRE_DMG, "cd": FIRE_CD}, "flamethrower": {"dmg": FIRE_DMG, "cd": FIRE_CD},
	"fire-spin": {"dmg": FIRE_DMG, "cd": FIRE_CD}, "heat-wave": {"dmg": FIRE_DMG, "cd": FIRE_CD},
	"will-o-wisp": {"dmg": FIRE_DMG, "cd": FIRE_CD}, "flame-wheel": {"dmg": FIRE_DMG, "cd": FIRE_CD},
	"flame-charge": {"dmg": FIRE_DMG, "cd": FIRE_CD}, "fire-punch": {"dmg": FIRE_DMG, "cd": FIRE_CD},
	"eruption": {"dmg": FIRE_DMG, "cd": FIRE_CD}, "overheat": {"dmg": FIRE_DMG, "cd": FIRE_CD},
	"lick": {"dmg": GHOST_DMG, "cd": GHOST_CD}, "shadow-ball": {"dmg": GHOST_DMG, "cd": GHOST_CD},
	"hex": {"dmg": GHOST_DMG, "cd": GHOST_CD}, "shadow-sneak": {"dmg": GHOST_DMG, "cd": GHOST_CD},
	"ominous-wind": {"dmg": GHOST_DMG, "cd": GHOST_CD}, "last-respects": {"dmg": GHOST_DMG, "cd": GHOST_CD},
	"shadow-bone": {"dmg": GHOST_DMG, "cd": GHOST_CD}, "spectral-thief": {"dmg": GHOST_DMG, "cd": GHOST_CD},
	# Dragão: só o dano.
	"dragon-rage": {"dmg": DRAGON_DMG},
	"dragon-breath": {"dmg": DRAGON_DMG},
	"dragon-claw": {"dmg": DRAGON_DMG},
	"outrage": {"dmg": DRAGON_DMG},
	"draco-meteor": {"dmg": DRAGON_DMG},
	"dragon-pulse": {"dmg": DRAGON_DMG},
	"dragon-tail": {"dmg": DRAGON_DMG},
	"scale-shot": {"dmg": DRAGON_DMG},
	"spacial-rend": {"dmg": DRAGON_DMG},
	# Fada: só o dano.
	"fairy-wind": {"dmg": FAIRY_DMG},
	"dazzling-gleam": {"dmg": FAIRY_DMG},
	"draining-kiss": {"dmg": FAIRY_DMG},
	"play-rough": {"dmg": FAIRY_DMG},
	"disarming-voice": {"dmg": FAIRY_DMG},
	"moonblast": {"dmg": FAIRY_DMG},
	"fairy-lock": {"dmg": FAIRY_DMG},
	"spirit-break": {"dmg": FAIRY_DMG},
	"metal-claw": {"dmg": STEEL_DMG},
	"flash-cannon": {"dmg": STEEL_DMG},
	"meteor-mash": {"dmg": STEEL_DMG},
	"mirror-shot": {"dmg": STEEL_DMG},
	"gyro-ball": {"dmg": STEEL_DMG},
	"steel-spikes": {"dmg": STEEL_DMG},
	"iron-head": {"dmg": STEEL_DMG},
	"magnet-bomb": {"dmg": STEEL_DMG},
	"bite": {"dmg": DARK_DMG},
	"dark-pulse": {"dmg": DARK_DMG},
	"night-shade": {"dmg": DARK_DMG},
	"sucker-punch": {"dmg": DARK_DMG},
	"night-slash": {"dmg": DARK_DMG},
}
## Pedra (plano 2026-12-06-golpes-pedra, T2): só a evolução é desenho do port (o web não tem evolução própria para o Pedra); os
## níveis de 1 a 5 continuam iguais aos do web.
const ROCK_EVO: Array[String] = ["rock-throw", "rock-slide", "rock-tomb", "ancient-power", "power-gem"]
const OWN_EVO: Array[String] = ["karate-chop", "aura-sphere", "rolling-kick", "vacuum-wave", "dynamic-punch"]


func _process(_delta: float) -> bool:
	var bag := load("res://scripts/move_bag.gd") as GDScript
	var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	var ref: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://tools/fixtures/web_move_levels.json")) as Dictionary)["moves"]
	var attacks := 0
	var made := 0
	var evolving := 0
	for id: String in moves:
		var def: Dictionary = moves[id]
		if str(def.get("kind", "")) == "buff":
			continue
		if NEW_MOVES.has(id):
			made += 1
			continue
		attacks += 1
		_check(ref.has(id), "%s: sem referência do web" % id)
		var web: Dictionary = ref[id]
		var levels: Array = web["levels"]
		var item: Dictionary = def.duplicate(true)
		item["lvl"] = 1
		for l in levels.size():
			if l > 0:
				item = bag.call("leveled", item)
				_check(not item.is_empty(), "%s: não subiu para o nível %d" % [id, l + 1])
				if item.is_empty():
					break
			_compare(id, "nv %d" % (l + 1), item, levels[l])
		if web["evolved"] == null:
			_check(not def.has("evo_needs") or str(def.get("evo_needs", "")) == "", "%s: no web não evolui" % id)
			continue
		evolving += 1
		_check(not (def.get("evo_mods", {}) as Dictionary).is_empty(), "%s: evolução sem efeito" % id)
		_check(str(def.get("evo_text", "")) != "", "%s: sem texto de evolução" % id)
		var grown: Dictionary = item.duplicate(true)
		bag.call("apply_mods", grown, def["evo_mods"])
		if not OWN_EVO.has(id) and not ROCK_EVO.has(id):
			_compare(id, "evoluído", grown, web["evolved"])
	_check(attacks == 148, "ataques: %d" % attacks)
	_check(made == NEW_MOVES.size(), "golpes novos do port: %d" % made)
	_check(evolving == 144, "com evolução: %d" % evolving)
	if _fails > 0:
		push_error("%d diferenças; a primeira: %s" % [_fails, _first])
		quit(1)
	else:
		print("MOVES_T1_OK %d ataques, %d com evolução" % [attacks, evolving])
		quit()
	return true


func _compare(id: String, where: String, item: Dictionary, web: Dictionary) -> void:
	for key in KEYS:
		if not web.has(key):
			continue
		var want := float(web[key])
		if key == "dmg" and OWN_EVO.has(id):
			want *= FIGHT_DMG
		if BALANCE_MUL.has(id):
			want *= float((BALANCE_MUL[id] as Dictionary).get(key, 1.0))
		var got := float(item.get(key, 0.0))
		_check(absf(want - got) < 0.0005 * maxf(1.0, absf(want)), "%s %s %s: port %s, web %s" % [id, where, key, str(got), str(want)])


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		if _first == "":
			_first = msg
		if _fails <= 12:
			print("  ", msg)
