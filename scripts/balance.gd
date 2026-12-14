extends Node

## Autoload `Balance`: números de balanceamento lidos de data/balance.json (CLAUDE.md, 2.3).
## Carrega uma vez, em _init (antes de qualquer _ready), e expõe valores tipados.
## Nenhum Dictionary é consultado depois disso.

const PATH := "res://data/balance.json"

# horde
var horde_radius := 0.0
## Multiplicador do golpe crítico (balance.json crit).
var crit_mul := 1.5
## Infestação (golpes-inseto, T1): duração, raio para juntar, fração repartida e teto do grupo.
var infest_time := 0.0
var infest_radius := 0.0
var infest_spread := 0.0
var infest_spread_per := 0.0
var infest_cap := 0
var horde_stop_margin := 0.0
var touch_cooldown := 0.0
var burn_tick := 0.0
const dot_floor := 0.2 ## piso do intervalo entre tiques de queimadura e veneno com Contágio (enemy.js: Math.max(0.2, …))
var burn_first_tick := 0.0
var burn_damage_per_stack := 0.0
var hit_flash := 0.0

# spawn
var spawn_rate_base := 0.0
var spawn_rate_linear := 0.0
var spawn_rate_exponent := 0.0
var spawn_rate_curve_weight := 0.0
var spawn_density := 0.0
var spawn_boss_pressure := 0.0
## Como as melhorias de golpe mexem nos números (moves.js MULT/ADD): quem multiplica, quem soma.
var move_mult: Array = []
var move_add: Array = []
var move_cd_floor := 0.0
## Melhorias especiais de nível (balance.json syn; levelup.js).
var syn: Dictionary = {}
## Números das formas leque, golpe em arco, golpes alternados, raio giratório e tremor (balance.json shapes).
var shapes: Dictionary = {}
## Terreno e golpes de Terra (balance.json ground).
var ground: Dictionary = {}
## Golpes de Lutador (balance.json fight).
var fight: Dictionary = {}
## Golpes de Pedra (balance.json rock).
var rock: Dictionary = {}
## Golpes de Dragão (balance.json dragon).
var dragon: Dictionary = {}
var fairy: Dictionary = {} ## pares da Fada (balance.json fairy)
var rarity: Dictionary = {} ## raridade das cartas: nomes, multiplicadores, pesos, cores e passo da Sorte (balance.json rarity)
var slots: Dictionary = {} ## vagas de golpe, potenciador e melhoria: base e tetos (balance.json slots; plano vagas-e-repertorio)
var shiny: Dictionary = {} ## brilhantes: chance na run, vida e XP, moedas do repetido, fator dos atributos (balance.json shiny)
var ice: Dictionary = {} ## evoluções, golpes novos e pares do Gelo (balance.json ice)
var ghost: Dictionary = {} ## regra do Fantasma, Maldição e pares (balance.json ghost)
var dark: Dictionary = {} ## Retaliação, Ladrão e pares do Sombrio (balance.json dark)
var steel: Dictionary = {} ## lastro, marcha, ímã e pares do Aço (balance.json steel)
var dragon_crit_below := 0.5 ## Garra: crítico extra contra quem perdeu pelo menos isto da vida (a Ferida conta)
## Regras especiais das evoluções (balance.json evo).
var evo: Dictionary = {}
var buff_universal: Array = []
var buff_excluded: Array = []
var buff_max_slots := 0
var buff_reduction_cap := 0.0
var buff_def_type_cap := 0.0
## Chefes (plano 2026-12-11-chefes-dano-real-e-regen): parte do dano de chefe que é real e pausa da regeneração ao apanhar.
## A parte real vem da dificuldade da run (data/difficulty.json boss.true_frac).
var boss_true_frac: float:
	get:
		return RunConfig.diff.boss_true_frac
var regen_pause := 0.0
var ring_margin_min := 0.0
var ring_margin_max := 0.0
var tide_first := 0.0
var tide_every_lo := 0.0
var tide_every_hi := 0.0
var tide_base := 0
var tide_per_secs := 0.0
var tide_k := 0.0
var tide_spread := 0.0
var packed_from := 0.0
var packed_hp := 0.0
var packed_dmg := 0.0
var packed_xp := 0.0

# loot (chances independentes; quem sorteia acumula as faixas)
var heal_chance := 0.0
var magnet_chance := 0.0
var bomb_chance := 0.0
var ticket_chance := 0.0

# pagamento do fim da run (js/game.js applyPayout, js/core/db.js START_COINS)
var start_coins := 0
var payout_seconds_per_coin := 0.0
var payout_coins_per_kill := 0.0
var payout_coins_per_boss := 0
var payout_ticket_after := 0.0

# golpes (desvios do Godot)
## Fogo-fátuo: fração do dano da Brasa do jogador que cada brasa do fantasma causa.
var wisp_ember_mul := 0.0
## Defesas (js/systems/stats.js guard): fator do dano = (ref / defesa)^exp, entre lo e hi.
var guard_ref := 0.0
var guard_exp := 0.0
var guard_lo := 0.0
var guard_hi := 0.0
## IVs (js/data/ivs.js): 0 a `iv_max`; o multiplicador do atributo vai de `iv_min_mul` a `iv_max_mul`.
var iv_max := 0
var iv_min_mul := 0.0
var iv_max_mul := 0.0
var iv_neutral := 0
## Por bola (4), três chances em % seguidas: pior, igual, melhor (12 valores).
var iv_outcome := PackedInt32Array()
var iv_master_perfect := 0.0
var iv_ball_weights := PackedInt32Array()
## Moedas por repetido no gacha, pela bola (0 Poké a 3 Master).
var gacha_refund := PackedInt32Array()
var gacha_shiny_chance := 0.0

# estados de tipo: veneno e confusão (plano golpes-psiquico-veneno, T1)
var poison_cap := 0
var poison_dur := 0.0
var poison_every := 0.0
var poison_hp_pct := 0.0
var poison_stack_flat := 0.0
var poison_level_scale := 0.0
var poison_state_cap := 0.0
var poison_boss_tick_cap := 0.0
var bad_poison_cap := 0
var bad_poison_per := 0.0
var corrode_mul := 0.0
var conf_cap := 0
var conf_dur := 0.0
var conf_step := 0.0
var conf_base := 0.0
var conf_per := 0.0
var resonance_per := 0.0
var reap_per := 0.0
var desv_dur := 0.0
var desv_step := 0.0
var desv_every := 0.0
var desv_radius := 0.0
var desv_cd := 0.0
var desv_boss_cd := 0.0
var desv_max := 0
var desv_dmg_mul := 0.0
var desv_dmg_min := 0.0
var slow_cap := 0.0
var slow_hit_cap := 0.0
var slow_dur := 0.0
## Estados de tipo de Água, Elétrico e Planta (plano estados-de-tipo, T1).
var soak_cap := 0
var soak_dur := 0.0
var soak_per := 0.0
var soak_max := 0.0
## Ancorado (Terra): lentidão, dano de Terra e empurrão por acúmulo; leitura do Reforçar.
var root_cap := 0
var root_dur := 0.0
var root_slow_per := 0.0
var root_dmg_per := 0.0
var root_knock_per := 0.0
var root_anchor_every := 0.0
var root_anchor_radius := 0.0
## Vulnerável (Lutador): todo dano recebido × (1 + vuln_dmg_per × acúmulos).
## Fragmentado (Pedra): o dano recebido vira estilhaços que estouram nos vizinhos.
var shat_cap := 0
var shat_dur := 0.0
var shat_share := 0.0
var shat_share_rock := 0.0
var shat_pool_hp := 0.0
var shat_cap_hp := 0.0
var shat_radius := 0.0
var shat_cd := 0.0
var shat_depth := 0
## Fraqueza (Fada): o dano que o inimigo causa × max(weak_floor, 1 − weak_per × acúmulos) (plano golpes-fada, T1).
var weak_cap := 0
var weak_dur := 0.0
var weak_per := 0.0
var weak_floor := 1.0
## Ímã e Armadura rota (Aço, plano golpes-aco T1).
var magnet_cap := 0
var magnet_dur := 0.0
var break_cap := 0
var break_dur := 0.0
var break_absorb_per := 0.0
var break_absorb_floor := 1.0
var break_dur_per := 0.0
var break_dur_floor := 1.0
## Anticura e Medo (Sombrio, plano golpes-sombrio T1).
var curse_cap := 0
var curse_dur := 0.0
var curse_heal_per := 0.0
var curse_heal_floor := 1.0
var fear_at := 0
var fear_dur := 0.0
var fear_cool := 0.0
var fear_curse_after := 0
var fear_heavy_slow := 0.0
var vuln_cap := 0
var vuln_dur := 0.0
var vuln_dmg_per := 0.0
## Ferida (Dragão): estado de 4 s; a regra do tipo lê +0,25 de vida perdida (plano golpes-dragao, T1).
var wound_dur := 0.0
var wound_refresh := 0.0
var dragon_lost_k := 0.0
var wound_lost := 0.0
## Cegueira (Voador).
var blind_cap := 0
var blind_dur := 0.0
var blind_spread := 0.0
var blind_miss := 0.0
var blind_miss_ang := 0.0
var para_cap := 0
var para_dur := 0.0
var para_slow_per := 0.0
var para_stun := 0.0
var para_stun_heavy := 0.0
## Frio (Gelo, golpes-gelo T1): teto, duração, lentidão por acúmulo, congelamento (e o fator de chefe) e o bônus do quebradiço.
var cold_cap := 0
var cold_dur := 0.0
var cold_slow_per := 0.0
var cold_freeze := 0.0
var cold_freeze_heavy := 0.0
var brittle_mul := 1.0
var leech_cap := 0
var leech_dur := 0.0
var leech_every := 0.0
var leech_per := 0.0
var leech_level := 0.0
var leech_heal := 0.0


func _init() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary:
		push_error("Balance: não foi possível ler %s" % PATH)
		return
	var infest: Dictionary = parsed.get("infest", {})
	infest_time = _num(infest, "time")
	infest_radius = _num(infest, "radius")
	infest_spread = _num(infest, "spread")
	infest_spread_per = _num(infest, "spread_per")
	infest_cap = int(_num(infest, "cap"))
	var horde: Dictionary = parsed.get("horde", {})
	horde_radius = _num(horde, "radius")
	horde_stop_margin = _num(horde, "stop_margin")
	touch_cooldown = _num(horde, "touch_cooldown")
	burn_tick = _num(horde, "burn_tick")
	burn_first_tick = _num(horde, "burn_first_tick")
	burn_damage_per_stack = _num(horde, "burn_damage_per_stack")
	hit_flash = _num(horde, "hit_flash")
	var status: Dictionary = parsed.get("status", {})
	poison_cap = int(_num(status, "poison_cap"))
	poison_dur = _num(status, "poison_dur")
	poison_every = _num(status, "poison_every")
	poison_hp_pct = _num(status, "poison_hp_pct")
	poison_stack_flat = _num(status, "poison_stack_flat")
	poison_level_scale = _num(status, "poison_level_scale")
	poison_state_cap = _num(status, "poison_state_cap")
	poison_boss_tick_cap = _num(status, "poison_boss_tick_cap")
	bad_poison_cap = int(_num(status, "bad_poison_cap"))
	bad_poison_per = _num(status, "bad_poison_per")
	corrode_mul = _num(status, "corrode_mul")
	conf_cap = int(_num(status, "conf_cap"))
	conf_dur = _num(status, "conf_dur")
	conf_step = _num(status, "conf_step")
	conf_base = _num(status, "conf_base")
	conf_per = _num(status, "conf_per")
	resonance_per = _num(status, "resonance_per")
	reap_per = _num(status, "reap_per")
	desv_dur = _num(status, "desv_dur")
	desv_step = _num(status, "desv_step")
	desv_every = _num(status, "desv_every")
	desv_radius = _num(status, "desv_radius")
	desv_cd = _num(status, "desv_cd")
	desv_boss_cd = _num(status, "desv_boss_cd")
	desv_max = int(_num(status, "desv_max"))
	desv_dmg_mul = _num(status, "desv_dmg_mul")
	desv_dmg_min = _num(status, "desv_dmg_min")
	slow_cap = _num(status, "slow_cap")
	slow_hit_cap = _num(status, "slow_hit_cap")
	slow_dur = _num(status, "slow_dur")
	root_cap = int(_num(status, "root_cap"))
	root_dur = _num(status, "root_dur")
	root_slow_per = _num(status, "root_slow_per")
	root_dmg_per = _num(status, "root_dmg_per")
	root_knock_per = _num(status, "root_knock_per")
	root_anchor_every = _num(status, "root_anchor_every")
	root_anchor_radius = _num(status, "root_anchor_radius")
	shat_cap = int(_num(status, "shat_cap"))
	shat_dur = _num(status, "shat_dur")
	shat_share = _num(status, "shat_share")
	shat_share_rock = _num(status, "shat_share_rock")
	shat_pool_hp = _num(status, "shat_pool_hp")
	shat_cap_hp = _num(status, "shat_cap_hp")
	shat_radius = _num(status, "shat_radius")
	shat_cd = _num(status, "shat_cd")
	shat_depth = int(_num(status, "shat_depth"))
	weak_cap = int(_num(status, "weak_cap"))
	weak_dur = _num(status, "weak_dur")
	weak_per = _num(status, "weak_per")
	weak_floor = _num(status, "weak_floor")
	magnet_cap = int(_num(status, "magnet_cap"))
	magnet_dur = _num(status, "magnet_dur")
	break_cap = int(_num(status, "break_cap"))
	break_dur = _num(status, "break_dur")
	break_absorb_per = _num(status, "break_absorb_per")
	break_absorb_floor = _num(status, "break_absorb_floor")
	break_dur_per = _num(status, "break_dur_per")
	break_dur_floor = _num(status, "break_dur_floor")
	curse_cap = int(_num(status, "curse_cap"))
	curse_dur = _num(status, "curse_dur")
	curse_heal_per = _num(status, "curse_heal_per")
	curse_heal_floor = _num(status, "curse_heal_floor")
	fear_at = int(_num(status, "fear_at"))
	fear_dur = _num(status, "fear_dur")
	fear_cool = _num(status, "fear_cool")
	fear_curse_after = int(_num(status, "fear_curse_after"))
	fear_heavy_slow = _num(status, "fear_heavy_slow")
	vuln_cap = int(_num(status, "vuln_cap"))
	vuln_dur = _num(status, "vuln_dur")
	vuln_dmg_per = _num(status, "vuln_dmg_per")
	wound_dur = _num(status, "wound_dur")
	wound_refresh = _num(status, "wound_refresh")
	dragon_lost_k = _num(status, "dragon_lost_k")
	wound_lost = _num(status, "wound_lost")
	blind_cap = int(_num(status, "blind_cap"))
	blind_dur = _num(status, "blind_dur")
	blind_spread = _num(status, "blind_spread")
	blind_miss = _num(status, "blind_miss")
	blind_miss_ang = _num(status, "blind_miss_ang")
	soak_cap = int(_num(status, "soak_cap"))
	soak_dur = _num(status, "soak_dur")
	soak_per = _num(status, "soak_per")
	soak_max = _num(status, "soak_max")
	para_cap = int(_num(status, "para_cap"))
	para_dur = _num(status, "para_dur")
	para_slow_per = _num(status, "para_slow_per")
	para_stun = _num(status, "para_stun")
	para_stun_heavy = _num(status, "para_stun_heavy")
	cold_cap = int(_num(status, "cold_cap"))
	cold_dur = _num(status, "cold_dur")
	cold_slow_per = _num(status, "cold_slow_per")
	cold_freeze = _num(status, "cold_freeze")
	cold_freeze_heavy = _num(status, "cold_freeze_heavy")
	brittle_mul = _num(status, "brittle_mul")
	leech_cap = int(_num(status, "leech_cap"))
	leech_dur = _num(status, "leech_dur")
	leech_every = _num(status, "leech_every")
	leech_per = _num(status, "leech_per")
	leech_level = _num(status, "leech_level")
	leech_heal = _num(status, "leech_heal")
	var spawn: Dictionary = parsed.get("spawn", {})
	spawn_rate_base = _num(spawn, "rate_base")
	spawn_rate_linear = _num(spawn, "rate_linear")
	spawn_rate_exponent = _num(spawn, "rate_exponent")
	spawn_rate_curve_weight = _num(spawn, "rate_curve_weight")
	spawn_density = _num(spawn, "density")
	spawn_boss_pressure = _num(spawn, "boss_pressure")
	ring_margin_min = _num(spawn, "ring_margin_min")
	ring_margin_max = _num(spawn, "ring_margin_max")
	tide_first = _num(spawn, "tide_first")
	tide_every_lo = _num(spawn, "tide_every_lo")
	tide_every_hi = _num(spawn, "tide_every_hi")
	tide_base = int(_num(spawn, "tide_base"))
	tide_per_secs = _num(spawn, "tide_per_secs")
	tide_k = _num(spawn, "tide_k")
	tide_spread = _num(spawn, "tide_spread")
	packed_from = _num(spawn, "packed_from")
	packed_hp = _num(spawn, "packed_hp")
	packed_dmg = _num(spawn, "packed_dmg")
	packed_xp = _num(spawn, "packed_xp")
	var move_mods: Dictionary = parsed.get("move_mods", {})
	move_mult = move_mods.get("mult", [])
	move_add = move_mods.get("add", [])
	move_cd_floor = _num(move_mods, "cd_floor")
	crit_mul = float((parsed.get("crit", {}) as Dictionary).get("mul", 1.5))
	syn = parsed.get("syn", {})
	shapes = parsed.get("shapes", {})
	ground = parsed.get("ground", {})
	fight = parsed.get("fight", {})
	rock = parsed.get("rock", {})
	dragon = parsed.get("dragon", {})
	fairy = parsed.get("fairy", {})
	steel = parsed.get("steel", {})
	dark = parsed.get("dark", {})
	ghost = parsed.get("ghost", {})
	ice = parsed.get("ice", {})
	shiny = parsed.get("shiny", {})
	slots = parsed.get("slots", {})
	rarity = parsed.get("rarity", {})
	dragon_crit_below = float(dragon.get("crit_wound_below", 0.5))
	evo = parsed.get("evo", {})
	var buffs: Dictionary = parsed.get("buffs", {})
	buff_max_slots = int(_num(buffs, "max_slots"))
	buff_reduction_cap = _num(buffs, "reduction_cap")
	buff_def_type_cap = _num(buffs, "def_type_cap")
	buff_universal = buffs.get("universal", [])
	buff_excluded = buffs.get("excluded", [])
	var boss: Dictionary = parsed.get("boss", {})
	regen_pause = _num(boss, "regen_pause")
	var loot: Dictionary = parsed.get("loot", {})
	heal_chance = _num(loot, "heal_chance")
	magnet_chance = _num(loot, "magnet_chance")
	bomb_chance = _num(loot, "bomb_chance")
	ticket_chance = 1.0 / _num(loot, "ticket_one_in")
	var payout: Dictionary = parsed.get("payout", {})
	start_coins = int(_num(payout, "start_coins"))
	payout_seconds_per_coin = _num(payout, "seconds_per_coin")
	payout_coins_per_kill = _num(payout, "coins_per_kill")
	payout_coins_per_boss = int(_num(payout, "coins_per_boss"))
	payout_ticket_after = _num(payout, "ticket_after_seconds")
	var moves: Dictionary = parsed.get("moves", {})
	wisp_ember_mul = _num(moves, "wisp_ember_mul")
	var stats: Dictionary = parsed.get("stats", {})
	guard_ref = _num(stats, "guard_ref")
	guard_exp = _num(stats, "guard_exp")
	guard_lo = _num(stats, "guard_lo")
	guard_hi = _num(stats, "guard_hi")
	var ivs: Dictionary = parsed.get("ivs", {})
	iv_max = int(_num(ivs, "max"))
	iv_min_mul = _num(ivs, "min_mul")
	iv_max_mul = _num(ivs, "max_mul")
	iv_neutral = int(_num(ivs, "neutral"))
	for row: Array in ivs.get("outcome", []):
		for v: Variant in row:
			iv_outcome.append(int(v))
	iv_master_perfect = _num(ivs, "master_perfect")
	for v: Variant in ivs.get("ball_weights", []):
		iv_ball_weights.append(int(v))
	var gacha: Dictionary = parsed.get("gacha", {})
	for v: Variant in gacha.get("refund", []):
		gacha_refund.append(int(v))
	gacha_shiny_chance = 1.0 / _num(gacha, "shiny_one_in")


## Taxa de spawn por segundo no tempo `t`, antes da pressão de chefe (js/systems/spawner.js:95).
func spawn_rate(t: float) -> float:
	return (spawn_rate_base + t * spawn_rate_linear + pow(t / 60.0, spawn_rate_exponent) * spawn_rate_curve_weight) * spawn_density


func _num(section: Dictionary, key: String) -> float:
	if not section.has(key):
		push_error("Balance: chave ausente '%s' em %s" % [key, PATH])
		return 0.0
	return float(section[key])
