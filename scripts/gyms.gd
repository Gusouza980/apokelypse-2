class_name Gyms
extends RefCounted

## Dados da luta do líder (plano docs/plans/2026-12-09-kanto.md, fatia K3). Lê data/gyms.json UMA vez e monta um `Gym`
## tipado por local de ginásio, juntando o que já está em data/regions.json (líder, tipo e nome da insígnia, equipe,
## duração da horda). Quem usa: SiteTheme (final "gym"), RunDirector/GymBattle (a luta), GymArena e a mecânica da arena,
## o cartão de apresentação (GymIntro) e o mapa regional (texto do painel). Nada aqui roda por quadro.

const PATH := "res://data/gyms.json"
const MOVES_PATH := "res://data/gym_moves.json"
const LEAGUE_PATH := "res://data/elite_four.json"
const LEGEND_PATH := "res://data/legend_finales.json" ## finais com lendário dos mapas secretos (plano 2026-12-22)

## Formas de lançamento (`Move.cast`, plano 2026-12-12-elite-quatro-ataques §3.4). As 13 primeiras são os padrões de
## gym_moves.json (`pattern`), na mesma ordem de CAST_NAMES; depois os casts comuns (HazardCasts) e as operações de corpo
## do GymMon. O texto do JSON vira este enum uma vez, no carregamento.
enum { C_FAN, C_BEAM, C_CONE, C_BURST, C_RAIN, C_NOVA, C_PULSE, C_MINES, C_VORTEX, C_QUAKE, C_SPIN, C_HOMING, C_DASH,
	C_ROT_CONE, C_RADIAL_WAVES, C_DRIFT_ZONES, C_SECTORS_CLOSE, C_STRIKES, C_VOLLEY, C_MARKS, C_EDGE_LINES, C_FISSURES,
	C_BEAM_SWEEP, C_WAVE_WALL, C_CAGE, C_COIL, C_CROSS, C_ELEMENTAL, C_ORBIT_LAUNCH, C_EDGE_CONVERGE, C_MIND_WAVE, C_COMBO,
	C_LEAP, C_DIVE, C_BURROW, C_BLINK, C_BLINK_BEHIND, C_GUARD, C_CHANNEL, C_MIRROR, C_DECOYS, C_DARK, C_SHRINK, C_RUSH, C_ARENA }
const CAST_NAMES: Array[String] = ["fan", "beam", "cone", "burst", "rain", "nova", "pulse", "mines", "vortex", "quake", "spin",
	"homing", "dash", "rot_cone", "radial_waves", "drift_zones", "sectors_close", "strikes", "volley", "marks", "edge_lines",
	"fissures", "beam_sweep", "wave_wall", "cage", "coil", "cross", "elemental", "orbit_launch", "edge_converge", "mind_wave",
	"combo",
	"leap", "dive", "burrow", "blink", "blink_behind", "guard", "channel", "mirror",
	"decoys", "dark", "shrink", # Agatha (fatia E3): cópias do corpo, escuridão do Pesadelo, arena que encolhe
	"rush", # Lance (fatia E4): o corpo some e cruza a arena de borda a borda (Velocidade Extrema)
	"arena"] # Zapdos da Usina (plano 2026-12-22): o golpe é da mecânica da arena (`cast_move`), pelo id
const GYM_PATTERNS := 13 ## casts < isto são padrões de ginásio (GymMon._spawn / investida)
const ONHIT_NAMES: Array[String] = ["", "slow", "confuse", "frost", "drowsy", "grab"] ## índice = LegendHazards.ON_*
enum { LEAVE_NONE, LEAVE_ICE, LEAVE_POISON, LEAVE_FIRE }
const LEAVE_NAMES: Array[String] = ["", "ice_patch", "poison_pool", "fire_pool"]
## Fim do canal que ninguém interrompeu. SMASH (Quebra-Concha): pausa × `value` e dano recebido × `taken` até cair.
enum { DONE_NONE, DONE_HEAL, DONE_BUFF_DMG, DONE_BUFF_CD, DONE_SMASH }
const DONE_NAMES: Array[String] = ["", "heal", "buff_dmg", "buff_cd", "smash"]
const BIG_TELE := 0.9 ## golpe com aviso a partir disto (ou de fúria) é "grande": espera o evento da câmara passar


## Um golpe sorteado para um Pokémon do líder (data/gym_moves.json): padrão do perigo com aviso (GymMon lança).
class Move:
	var id := ""
	var name := ""
	var type := "" ## tipo do golpe
	var pattern := "" ## fan, beam, cone, burst, rain, nova, pulse, mines, vortex, quake, spin, homing ou dash
	var tele := 0.6 ## aviso em s no nível 3
	var k := 1.0 ## dano relativo ao dano-base do Pokémon
	var n := 1
	var r := 0.0
	var w := 0.0
	var len := 0.0
	var spread := 0.0
	var life := 0.0
	var rage_only := false ## só com o ás em fúria (o último golpe do ás)
	var cast := -1 ## C_* (o `pattern` dos golpes de ginásio também vira cast)
	# --- Kit fixo da Liga (elite_four.json `team[].kit`, plano 2026-12-12-elite-quatro-ataques §3.3) ---
	var kit := false ## veio de um kit: `tele` é absoluto (nível 5 já embutido) e a geometria abaixo vale sem × tamanho
	var phase := 1 ## fase do Pokémon (barras perdidas + 1) que libera o golpe
	var rage := false ## só na fúria do ás
	var sub := false ## só sai como passo de outro golpe (`steps`)
	var opener := false ## sai uma vez, logo que a fase dele chega (Quebra-Concha); depois nunca mais
	var big := false ## espera o evento da câmara (arena_league.busy)
	var weight := 1.0
	var rest := 0.0 ## pausa depois do golpe (0 = `moves.every`)
	var recover := 0.0 ## s parado e Exposto depois do golpe
	var fixed := 0.0 ## dano fixo × boss_dmg_mul, 100% real, sem ameaça nem barras (0 = dano normal)
	var onhit := 0 ## LegendHazards.ON_*
	var onhit_s := 0.0
	var leave := LEAVE_NONE
	var leave_r := 30.0
	var leave_life := 3.0
	var leave_k := 0.3 ## dano por tique da poça, relativo ao dano do golpe
	var leave_n := 0 ## investida: poças deixadas pela pista (0 = nenhuma)
	var steps_at := PackedFloat32Array() ## combo: instante de cada passo
	var steps_use := PackedInt32Array() ## e o índice do golpe `sub` no kit
	var channel_secs := 0.0
	var channel_break := 0.05 ## fração da vida máxima perdida durante o canal que o interrompe
	var channel_done := DONE_NONE
	var channel_val := 0.0
	var channel_max := 3
	var channel_taken := 1.0 ## SMASH: dano recebido depois do canal
	var guard_k := 0.5
	# Geometria (0 = o padrão do cast)
	var width := 0.0
	var half := 0.0
	var speed := 0.0
	var spin := 0.0
	var gap := 0.0
	var gap_spin := 0.0
	var act := 0.0
	var lock := 0.0
	var push := 0.0
	var pull := 0.0
	var r0 := 0.0
	var r1 := 0.0
	var thick := 0.0
	var stagger := 0.0
	var beat := 0.0
	var orbit := 0.0
	var waves := 1 ## ondas ou salvas (radial_waves, volley)
	var ahead := 0.0 ## `burst` do kit: o círculo nasce a esta distância à frente da origem, rumo ao jogador (0 = no jogador)
	var offset := 0.0 ## `mind_wave`: desvio (rad) da abertura em relação ao eixo do jogador
	var n_phase3 := 0 ## na fase 3, quantas vezes (paredes do `wave_wall`, salvas do `volley`); 0 = como nas outras fases
	var flip_at := 0.0 ## `spin`: s depois do golpe em que o giro inverte (0 = nunca)
	var flip_phase := 1 ## fase a partir da qual o giro inverte
	var gap_min := 120.0 ## `wave_wall`: distância mínima (px) do vão até o jogador projetado na parede
	# --- Bruno (fatia E2) ---
	var fall := 0.0 ## salto: s de Exposto quando o pouso não acerta (Queda do Chute Alto); 0 = sem queda
	var fall_pct := 0.0 ## e a fração da vida máxima que ele perde na queda
	var sink := 0.0 ## cavar/mergulho: s visível antes de sumir (a entrada)
	var in_cage := false ## chuva: cai dentro da última cela (Tumba de Rochas), não em volta do jogador
	var on_body := false ## vórtice: nasce no corpo, não no jogador (Arremesso Sísmico)
	var reopen := false ## sai também uma vez a cada fase nova e troca as minas antigas (Pedras Furtivas)
	# --- Agatha (fatia E3, regra Engano) ---
	var fakes := 0 ## cópias-isca de cada perigo com dano (LegendHazards.F_FAKE: nunca ferem, sem sombra); o real ganha F_SHADOW
	var fake_d := 0.0 ## círculo com isca: distância (px) entre o real e a isca, os dois em volta do jogador
	var dist := 0.0 ## blink/decoys: distância (px) do ponto de chegada (ou das cópias) ao jogador (0 = o padrão do cast)
	var flee := false ## investida: corre para longe do jogador (a fuga da Troca de Pele)
	var shed := false ## a pele que fica: o círculo do golpe é uma cópia do corpo, a verdadeira (com sombra), que explode
	var clones := false ## edge_lines: as linhas saem de clones numerados (Desfile Fantasma), todas a `r` do jogador
	var if_confused := false ## passo de combo que só sai se o jogador estiver confuso nessa hora (Comedor de Sonhos)
	var heal_hit := 0.0 ## fração da vida máxima que o Pokémon cura quando este golpe acerta (Comedor de Sonhos)
	# --- Lance (fatia E4, regra Céu) ---
	var recharge := false ## Hiper-raio: o `recover` depois dele é a Recarga (o visual põe fumaça; o check exige recover)
	var dazed := false ## Ultraje: o `recover` depois dele é o cambaleio confuso do próprio Pokémon (só o visual muda)
	var chase := 0.0 ## vórtice: px/s com que a zona segue o jogador depois do aviso (Furacão)
	var lead := 0.0 ## rush: s de antecipação do movimento do jogador em cada travessia (Velocidade Extrema)
	var channel_spd := 1.0 ## canal BUFF_CD: velocidade do corpo × isto por acúmulo (Dança do Dragão)

	func copy_from(o: Move) -> void:
		id = o.id
		name = o.name
		type = o.type
		pattern = o.pattern
		tele = o.tele
		k = o.k
		n = o.n
		r = o.r
		w = o.w
		len = o.len
		spread = o.spread
		life = o.life
		rage_only = o.rage_only
		cast = o.cast


## Peça fixa própria da arena (fatia K5b, `arena.pieces`): o caractere do layout, o desenho (ArenaBlock) e a altura.
## Fatia K5c: `shots` false = peça baixa (o tiro passa por cima; o lago e os canteiros de Celadon) e `flat` true = sem
## ArenaBlock (o shader do chão desenha a peça, como o lago).
## Fatia K5f: `mark` true = marca de chão (não bloqueia nada nem monta ArenaBlock; a ArenaGrid só guarda o caractere em
## `cell_char` para a mecânica e o shader lerem: as ilhas de basalto e as pontes de obsidiana de Cinnabar).
## Fatia K5g: `dynamic` true = grupo que abre e fecha (como os muros de Pewter, ArenaGrid.set_group), com o desenho e o
## `shots`/`flat` da peça: a terra solta de Viridian que desaba em fosso (chata e baixa).
class Piece:
	var key := ""
	var style := ""
	var height := 40.0
	var shots := true
	var flat := false
	var mark := false
	var dynamic := false


## Regra do integrante da Liga (elite_four.json `leaders[].rule`): vale para a equipe toda; `text` vai no cartão.
class Rule:
	var id := ""
	var text := ""
	var frost_max := 3
	var frost_decay_s := 4.0
	var frost_slow_s := 1.4
	var beat_pips := false
	var fake_alpha := 0.5
	var fixed_dragon_rage := 18.0
	var name := "" ## nome curto da regra no cartão (Geada, Ritmo...)


class Member:
	var dex := 0
	var name := ""
	var hp := 1000.0
	var spd := 60.0
	var touch := 10.0
	var scale := 1.0
	var radius_k := 1.0
	var ace := false
	var slots := 3 ## golpes sorteados ao entrar
	var every := 1.7 ## pausa entre golpes, em s
	var dmg := 12.0 ## dano-base dos golpes
	var bars := 1
	var bar_bonus := 0.0
	var bars_before := 0
	var types: Array[String] = [] ## tipos do Pokémon (data/pokedex.json)
	var kit: Array[Move] = [] ## kit fixo (Liga e líderes reformados; vazio: sorteio de `slots` golpes dos tipos)
	## Ginásio com kit (plano 2026-12-14-lideres-padrao-elite): fases por fração de vida e o multiplicador de dano dos
	## golpes. Na Liga as fases vêm das barras e o multiplicador é o do nível 5 (0 aqui).
	var phases := 1
	var rage_at := 0.0 ## fração de vida da fúria (0 = Gyms.rage_at)
	var kit_k := 0.0
	var rule: Rule ## regra do integrante (só na Liga com `rule`)


class Gym:
	var site := ""
	var league_stage := -1
	## Final com lendário (legend_finales.json): arena maior, sem cartão de líder nem insígnia.
	var legend := false
	## Final `legend` com treinador e equipe (Ancião Li): fala e apresenta como líder.
	var trainer := false
	var tiles := 0 ## raio da arena em tiles (0 = Gyms.arena_tiles)
	var enter := Vector2i.ZERO
	var player := Vector2i.ZERO
	var call_text := ""
	var waves: Array[PackedInt32Array] = []
	var wave_tiers := PackedInt32Array()
	var leader := ""
	var title := ""
	var portrait := ""
	var quote := ""
	var badge_type := ""
	var badge_name := ""
	var horde_s := 480.0
	var mechanic := ""
	var arena_text := ""
	var rage_text := "" ## faixa da fúria do ás: "<Pokémon> está furioso! " + isto (o que a arena faz)
	var layout := PackedStringArray()
	var pieces: Dictionary = {} ## caractere -> Piece (peças fixas além do '#')
	var arena_cfg: Dictionary = {} ## bloco de `arenas.<mecânica>` (lido uma vez pela mecânica)
	var team: Array[Member] = []
	## Cartão de líder final (fatia K5g, bloco `card`): faixa de destaque ("" = cartão de sempre) e duração própria (0 = a
	## da moldura).
	var card_tag := ""
	var card_s := 0.0
	var rule: Rule ## regra do integrante da Liga (null: sem regra)

	## Caracteres de peça fixa do layout ('#' e os de `pieces`, menos as marcas de chão e os grupos), para a ArenaGrid.
	func fixed_chars() -> String:
		var out := "#"
		for k: String in pieces.keys():
			var pc := pieces[k] as Piece
			if not pc.mark and not pc.dynamic:
				out += k
		return out

	## Caracteres de grupo com desenho próprio (fatia K5g: a terra solta que desaba), na ordem do layout.
	func dynamic_chars() -> String:
		var out := ""
		for k: String in pieces.keys():
			if (pieces[k] as Piece).dynamic:
				out += k
		return out

	## Caracteres de marca de chão (fatia K5f: chão livre que a mecânica reconhece), para a ArenaGrid.
	func mark_chars() -> String:
		var out := ""
		for k: String in pieces.keys():
			if (pieces[k] as Piece).mark:
				out += k
		return out

	## Caracteres de peça baixa (o tiro passa por cima), para a ArenaGrid.
	func pass_chars() -> String:
		var out := ""
		for k: String in pieces.keys():
			if not (pieces[k] as Piece).shots:
				out += k
		return out

	## "Geodude, Onix e Kabutops (ás)".
	func team_text() -> String:
		var names: Array[String] = []
		for m in team:
			names.append(m.name + (" (ás)" if m.ace else ""))
		if names.size() <= 1:
			return "".join(names)
		return ", ".join(names.slice(0, names.size() - 1)) + " e " + names[-1]


## Moldura comum (bloco `frame`).
static var intro_s := 3.8
static var gap_s := 2.2
static var arena_tiles := 13
static var enter_tile := Vector2i(0, -10)
static var player_tile := Vector2i(0, 10)
static var member_xp := 240
static var rage_at := 0.5
static var rage_cd_k := 0.6
static var rage_spd_k := 1.25
static var rage_extra := 2
static var hit_cap_pct := 0.01
## Golpes por tipo e níveis (data/gym_moves.json).
static var move_pool: Dictionary = {} ## tipo -> Array[Move]
static var lvl_dmg := PackedFloat32Array()
static var lvl_n_add := PackedInt32Array()
static var lvl_size := PackedFloat32Array()
static var lvl_tele := PackedFloat32Array()
static var tele_min := 0.35
static var lvl_first := Vector2i(1, 3)
static var lvl_ace := Vector2i(3, 5)
## Liga (elite_four.json, raiz): dano recebido no Exposto, teto do fator de barras na cadência, aviso mínimo dos kits e os
## ids que podem repetir dentro de um integrante (§4.4 do plano).
static var exposed_k := 1.25
static var bar_cd_cap := 1.35
static var league_tele_min := 0.3
static var repeat_ok := PackedStringArray()
static var _shot_color: Dictionary = {}
static var _gyms: Dictionary = {}
static var league: Array[Gym] = []
static var _legends: Dictionary = {}
## Local com chefe final variável (Zona Safari): {local: {dex: Gym}}; o que vale agora está em `_legends`.
static var _variants: Dictionary = {}
static var _loaded := false


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		push_error("gyms.json ilegível")
		return
	var d: Dictionary = parsed
	var f: Dictionary = d["frame"]
	intro_s = float(f["intro_s"])
	gap_s = float(f["gap_s"])
	arena_tiles = int(f["arena_tiles"])
	enter_tile = Vector2i(int(f["enter"][0]), int(f["enter"][1]))
	player_tile = Vector2i(int(f["player"][0]), int(f["player"][1]))
	member_xp = int(f["xp"])
	var ace: Dictionary = f["ace"]
	rage_at = float(ace["rage_at"])
	rage_cd_k = float(ace["cd_k"])
	rage_spd_k = float(ace["spd_k"])
	rage_extra = int(ace["extra"])
	hit_cap_pct = float(f.get("hit_cap_pct", 0.01))
	_shot_color = f["shot_color"]
	_load_moves()
	var arenas: Dictionary = d.get("arenas", {})
	var leaders: Dictionary = d.get("leaders", {})
	for site_id: String in leaders.keys():
		var g := _gym_from(site_id, leaders[site_id], arenas)
		if g != null:
			_gyms[site_id] = g
	_load_league()
	_load_legends()


## A Liga é um único local. Cada câmara aproveita a mesma ficha de luta de um ginásio, sem conceder insígnia.
static func _load_league() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LEAGUE_PATH))
	var site_id := str(d["site"])
	var leaders: Array = d["leaders"]
	exposed_k = float(d.get("exposed_k", exposed_k))
	bar_cd_cap = float(d.get("bar_cd_cap", bar_cd_cap))
	league_tele_min = float(d.get("tele_min", league_tele_min))
	repeat_ok = PackedStringArray(d.get("repeat_ok", []))
	for i in leaders.size():
		var ld: Dictionary = leaders[i]
		var g := _gym_from(site_id, ld, {}, i)
		if ld.has("rule"):
			g.rule = rule_from(ld["rule"])
		var rows: Array = ld["team"]
		for j in rows.size():
			g.team[j].rule = g.rule
			if (rows[j] as Dictionary).has("kit"):
				g.team[j].kit = kit_from((rows[j] as Dictionary)["kit"], g.team[j].types, g.leader + "/" + g.team[j].name)
		g.horde_s /= float(leaders.size())
		g.badge_name = "Elite 4 · %d/%d" % [i + 1, leaders.size()]
		g.card_tag = "LIGA DE KANTO  ·  %s" % g.badge_name.to_upper()
		g.arena_cfg = {"floor": {"shader": "res://shaders/league_floor.gdshader", "stage": i}}
		_shot_color[g.badge_type] = ld["color"]
		for wave: Dictionary in ld["waves"]:
			g.waves.append(PackedInt32Array(wave["dex"]))
			g.wave_tiers.append(int(wave["tier"]))
		for j in g.team.size():
			var m := g.team[j]
			m.bars = int(d["bars"])
			m.bars_before = j * m.bars
			m.bar_bonus = float(d["bar_bonus"])
		league.append(g)


## Finais com lendário dos mapas secretos: a ficha de um líder, com arena de `tiles` e o layout montado dos `pillars`.
static func _load_legends() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEGEND_PATH))
	if not (parsed is Dictionary):
		push_error("legend_finales.json ilegível")
		return
	var leaders: Dictionary = parsed["leaders"]
	for site_id: String in leaders.keys():
		var ld: Dictionary = leaders[site_id]
		var by_dex := {}
		for v: Dictionary in ld.get("variants", []):
			var full := ld.duplicate()
			full.merge(v, true)
			by_dex[int(v["team"][0]["dex"])] = _legend_from(site_id, full, parsed["arenas"])
		if by_dex.is_empty():
			_legends[site_id] = _legend_from(site_id, ld, parsed["arenas"])
		else:
			_variants[site_id] = by_dex
			_legends[site_id] = by_dex.values()[0]


## Escolhe o chefe final de um local com variantes; false se ele não está entre elas.
static func pick_legend(site_id: String, dex: int) -> bool:
	ensure()
	var by_dex: Dictionary = _variants.get(site_id, {})
	if not by_dex.has(dex):
		return false
	_legends[site_id] = by_dex[dex]
	return true


static func legend_dexes(site_id: String) -> Array:
	ensure()
	return (_variants.get(site_id, {}) as Dictionary).keys()


static func _legend_from(site_id: String, ld: Dictionary, arenas: Dictionary) -> Gym:
	var g := _gym_from(site_id, ld, arenas, -1, true)
	if g == null:
		return null
	g.legend = true
	g.trainer = bool(ld.get("trainer", false))
	g.tiles = int(ld["tiles"])
	g.enter = Vector2i(int(ld["enter"][0]), int(ld["enter"][1]))
	g.player = Vector2i(int(ld["player"][0]), int(ld["player"][1]))
	g.call_text = str(ld["call_text"])
	g.arena_cfg = g.arena_cfg.duplicate()
	g.arena_cfg["pillars"] = ld["arena"]["pillars"]
	g.arena_cfg["cables"] = ld["arena"].get("cables", [])
	g.arena_cfg["pools"] = ld["arena"].get("pools", [])
	g.arena_cfg["ice_zones"] = ld["arena"].get("ice_zones", [])
	var side := g.tiles * 2 + 1
	var rows: Array[PackedByteArray] = []
	for _y in side:
		var row := PackedByteArray()
		row.resize(side)
		row.fill(".".unicode_at(0))
		rows.append(row)
	for p: Array in ld["arena"]["pillars"]:
		for k in 4:
			rows[int(p[1]) + g.tiles + k / 2][int(p[0]) + g.tiles + k % 2] = "P".unicode_at(0)
	# Muros móveis (Articuno): letra -> [x, y, largura, altura] em tiles relativos ao centro.
	var walls: Dictionary = ld["arena"].get("walls", {})
	g.arena_cfg["walls"] = walls
	for letter: String in walls:
		var w: Array = walls[letter]
		for y in int(w[3]):
			for x in int(w[2]):
				rows[int(w[1]) + y + g.tiles][int(w[0]) + x + g.tiles] = letter.unicode_at(0)
	g.layout.clear()
	for row in rows:
		g.layout.append(row.get_string_from_ascii())
	return g


static func _gym_from(site_id: String, ld: Dictionary, arenas: Dictionary, stage := -1, legend := false) -> Gym:
	var s := Regions.site(site_id)
	if s == null or (not legend and s.kind != (Regions.KIND_LEAGUE if stage >= 0 else Regions.KIND_GYM)):
		push_error("gyms.json: %s não é ginásio em regions.json" % site_id)
		return null
	var g := Gym.new()
	g.site = site_id
	g.league_stage = stage
	g.leader = str(ld.get("leader", s.leader))
	g.title = str(ld.get("title", ""))
	g.portrait = str(ld.get("portrait", ""))
	g.quote = str(ld.get("quote", ""))
	g.badge_type = str(ld.get("type", s.badge_type))
	g.badge_name = s.badge_name
	g.horde_s = float(s.duration_s)
	var ar: Dictionary = ld["arena"]
	g.mechanic = "league" if stage >= 0 else str(ar["mechanic"])
	g.arena_text = str(ar.get("text", s.arena))
	g.rage_text = str(ar.get("rage_text", "A arena acelera"))
	for line: Variant in ar.get("layout", ["."]):
		g.layout.append(str(line))
	var pd: Dictionary = ar.get("pieces", {})
	for key: String in pd.keys():
		var pc := Piece.new()
		pc.key = key
		pc.style = str((pd[key] as Dictionary).get("style", ""))
		pc.height = float((pd[key] as Dictionary).get("height", 40.0))
		pc.shots = bool((pd[key] as Dictionary).get("shots", true))
		pc.flat = bool((pd[key] as Dictionary).get("flat", false))
		pc.mark = bool((pd[key] as Dictionary).get("mark", false))
		pc.dynamic = bool((pd[key] as Dictionary).get("dynamic", false))
		g.pieces[key] = pc
	var card: Dictionary = ld.get("card", {})
	g.card_tag = str(card.get("tag", ""))
	g.card_s = float(card.get("len", 0.0))
	g.arena_cfg = arenas.get(g.mechanic, {})
	var rows: Array = ld["team"]
	for i in rows.size():
		var md: Dictionary = rows[i]
		var m := Member.new()
		m.dex = int(md["dex"])
		m.name = str(Stats.mon_of(m.dex).get("name", "#%d" % m.dex))
		m.hp = float(md["hp"])
		m.spd = float(md["spd"])
		m.touch = float(md["touch"])
		m.scale = float(md.get("scale", 1.0))
		m.radius_k = float(md.get("radius_k", 1.0))
		m.ace = i == rows.size() - 1
		var mv: Dictionary = md["moves"]
		m.slots = int(mv.get("slots", 0)) # a Liga com `kit` não sorteia
		m.every = float(mv["every"])
		m.dmg = float(mv["dmg"])
		for t: Variant in Stats.mon_of(m.dex).get("types", []):
			m.types.append(str(t))
		if stage < 0 and md.has("kit"):
			m.kit = kit_from(md["kit"], m.types, g.leader + "/" + m.name)
			m.phases = maxi(1, int(md.get("phases", 2)))
			m.rage_at = float(md.get("rage_at", 0.0))
			m.kit_k = float(mv.get("kit_k", 1.0))
		g.team.append(m)
	if stage < 0 and ld.has("rule"):
		g.rule = rule_from(ld["rule"])
		for m in g.team:
			m.rule = g.rule
	return g


static func _load_moves() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVES_PATH))
	if not (parsed is Dictionary):
		push_error("gym_moves.json ilegível")
		return
	var d: Dictionary = parsed
	var names: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	var lv: Dictionary = d["levels"]
	lvl_dmg = PackedFloat32Array(lv["dmg"])
	lvl_size = PackedFloat32Array(lv["size"])
	lvl_tele = PackedFloat32Array(lv["tele"])
	lvl_n_add.clear()
	for v: Variant in lv["n_add"]:
		lvl_n_add.append(int(v))
	tele_min = float(d["tele_min"])
	var ml: Dictionary = d["member_levels"]
	lvl_first = Vector2i(int(ml["first"][0]), int(ml["first"][1]))
	lvl_ace = Vector2i(int(ml["ace"][0]), int(ml["ace"][1]))
	var types: Dictionary = d["types"]
	for t: String in types.keys():
		var arr: Array[Move] = []
		for md: Dictionary in types[t]:
			var m := Move.new()
			m.id = str(md["id"])
			m.name = str((names as Dictionary).get(m.id, {}).get("name", m.id))
			m.type = t
			m.pattern = str(md["pattern"])
			m.tele = float(md["tele"])
			m.k = float(md["k"])
			m.n = int(md.get("n", 1))
			m.r = float(md.get("r", 0.0))
			m.w = float(md.get("w", 0.0))
			m.len = float(md.get("len", 0.0))
			m.spread = float(md.get("spread", 0.0))
			m.life = float(md.get("life", 0.0))
			m.cast = CAST_NAMES.find(m.pattern)
			arr.append(m)
		move_pool[t] = arr


## Regra do integrante, lida uma vez.
static func rule_from(d: Dictionary) -> Rule:
	var r := Rule.new()
	r.id = str(d.get("id", ""))
	r.text = str(d.get("text", ""))
	r.name = str(d.get("name", ""))
	r.frost_max = int(d.get("frost_max", r.frost_max))
	r.frost_decay_s = float(d.get("frost_decay_s", r.frost_decay_s))
	r.frost_slow_s = float(d.get("frost_slow_s", r.frost_slow_s))
	r.beat_pips = bool(d.get("beat_pips", false))
	r.fake_alpha = float(d.get("fake_alpha", r.fake_alpha))
	r.fixed_dragon_rage = float(d.get("fixed_dragon_rage", r.fixed_dragon_rage))
	return r


## Golpe de ginásio `tipo/id` de gym_moves.json (null: não existe).
static func gym_move(ref: String) -> Move:
	ensure()
	var parts := ref.split("/")
	if parts.size() != 2:
		return null
	for mv: Move in move_pool.get(parts[0], []):
		if mv.id == parts[1]:
			return mv
	return null


## Kit fixo da Liga (lista de golpes do JSON) convertido UMA vez em Move tipado: `cast` vira enum, `use_gym` herda o golpe
## de ginásio (os campos do kit sobrescrevem), `steps` viram índices no kit. `types`: tipos do Pokémon (o tipo do golpe,
## sem `type` nem `use_gym`, é o primeiro). `who` só aparece nos erros. Erros de dados vão para push_error.
static func kit_from(rows: Array, types: Array[String], who := "") -> Array[Move]:
	ensure()
	var out: Array[Move] = []
	var ids := PackedStringArray()
	for row: Dictionary in rows:
		var m := Move.new()
		if row.has("use_gym"):
			var base := gym_move(str(row["use_gym"]))
			if base == null:
				push_error("kit %s: use_gym %s não existe" % [who, str(row["use_gym"])])
			else:
				# O golpe herdado entra já no nível 5 (aviso, tamanho e quantidade): o kit guarda números finais.
				m.copy_from(base)
				var top := lvl_size.size() - 1
				m.tele = base.tele * lvl_tele[top]
				m.r = base.r * lvl_size[top]
				m.w = base.w * lvl_size[top]
				m.n = base.n + lvl_n_add[top]
		m.kit = true
		m.id = str(row.get("id", m.id))
		m.name = str(row.get("name", m.name))
		m.type = str(row.get("type", m.type if m.type != "" else (types[0] if not types.is_empty() else "")))
		if row.has("cast"):
			m.cast = CAST_NAMES.find(str(row["cast"]))
			if m.cast < 0:
				push_error("kit %s: cast %s desconhecido em %s" % [who, str(row["cast"]), m.id])
		m.pattern = CAST_NAMES[m.cast] if m.cast >= 0 and m.cast < GYM_PATTERNS else ""
		m.tele = float(row.get("tele", m.tele))
		m.k = float(row.get("k", m.k))
		m.n = int(row.get("n", m.n))
		m.r = float(row.get("r", m.r))
		m.w = float(row.get("w", m.w))
		m.len = float(row.get("len", m.len))
		m.spread = float(row.get("spread", m.spread))
		m.life = float(row.get("life", m.life))
		m.phase = int(row.get("phase", 1))
		m.rage = bool(row.get("rage", false))
		m.rage_only = m.rage
		m.sub = bool(row.get("sub", false))
		m.opener = bool(row.get("opener", false))
		m.weight = float(row.get("weight", 1.0))
		m.rest = float(row.get("rest", 0.0))
		m.recover = float(row.get("recover", 0.0))
		m.fixed = float(row.get("fixed", 0.0))
		m.onhit = ONHIT_NAMES.find(str(row.get("onhit", "")))
		if m.onhit < 0:
			push_error("kit %s: onhit %s desconhecido em %s" % [who, str(row["onhit"]), m.id])
			m.onhit = 0
		m.onhit_s = float(row.get("onhit_s", 0.0))
		m.leave = maxi(0, LEAVE_NAMES.find(str(row.get("leave", ""))))
		m.leave_r = float(row.get("leave_r", m.leave_r))
		m.leave_life = float(row.get("leave_life", m.leave_life))
		m.leave_k = float(row.get("leave_k", 0.0 if m.leave == LEAVE_ICE else m.leave_k))
		m.leave_n = int(row.get("leave_n", 0))
		var ch: Dictionary = row.get("channel", {})
		m.channel_secs = float(ch.get("secs", 0.0))
		m.channel_break = float(ch.get("break_pct", m.channel_break))
		m.channel_done = maxi(0, DONE_NAMES.find(str(ch.get("done", ""))))
		m.channel_val = float(ch.get("value", 0.0))
		m.channel_max = int(ch.get("max", m.channel_max))
		m.channel_taken = float(ch.get("taken", 1.0))
		m.guard_k = float(row.get("guard_k", m.guard_k))
		m.width = float(row.get("width", 0.0))
		m.half = float(row.get("half", 0.0))
		m.speed = float(row.get("speed", 0.0))
		m.spin = float(row.get("spin", 0.0))
		m.gap = float(row.get("gap", 0.0))
		m.gap_spin = float(row.get("gap_spin", 0.0))
		m.act = float(row.get("act", 0.0))
		m.lock = float(row.get("lock", 0.0))
		m.push = float(row.get("push", 0.0))
		m.pull = float(row.get("pull", 0.0))
		m.r0 = float(row.get("r0", 0.0))
		m.r1 = float(row.get("r1", 0.0))
		m.thick = float(row.get("thick", 0.0))
		m.stagger = float(row.get("stagger", 0.0))
		m.beat = float(row.get("beat", 0.0))
		m.orbit = float(row.get("orbit", 0.0))
		m.waves = int(row.get("waves", 1))
		m.ahead = float(row.get("ahead", 0.0))
		m.offset = float(row.get("offset", 0.0))
		m.n_phase3 = int(row.get("n_phase3", 0))
		m.flip_at = float(row.get("flip_at", 0.0))
		m.flip_phase = int(row.get("flip_phase", 1))
		m.gap_min = float(row.get("gap_min", m.gap_min))
		m.fall = float(row.get("fall", 0.0))
		m.fall_pct = float(row.get("fall_pct", 0.0))
		m.sink = float(row.get("sink", 0.0))
		m.in_cage = bool(row.get("in_cage", false))
		m.on_body = bool(row.get("on_body", false))
		m.reopen = bool(row.get("reopen", false))
		m.fakes = int(row.get("fakes", 0))
		m.fake_d = float(row.get("fake_d", 0.0))
		m.dist = float(row.get("dist", 0.0))
		m.flee = bool(row.get("flee", false))
		m.shed = bool(row.get("shed", false))
		m.clones = bool(row.get("clones", false))
		m.if_confused = bool(row.get("if_confused", false))
		m.heal_hit = float(row.get("heal_hit", 0.0))
		m.recharge = bool(row.get("recharge", false))
		m.dazed = bool(row.get("dazed", false))
		m.chase = float(row.get("chase", 0.0))
		m.lead = float(row.get("lead", 0.0))
		m.channel_spd = float(ch.get("spd", 1.0))
		if m.cast == C_CHANNEL and m.recover > 0.0:
			push_error("kit %s: canal %s com recover (o Exposto atropelaria o canal)" % [who, m.id])
			m.recover = 0.0
		m.big = bool(row.get("big", m.rage or m.tele >= BIG_TELE))
		out.append(m)
		ids.append(m.id)
	# Passos do combo por índice. O id aponta para um golpe do mesmo kit: um `sub` (que nunca sai sozinho) ou um golpe de
	# topo (o Recolher termina sempre no Canhão de Espinhos).
	for j in rows.size():
		var steps: Array = (rows[j] as Dictionary).get("steps", [])
		for st: Dictionary in steps:
			var at := ids.find(str(st.get("use", "")))
			if at < 0 or at == j:
				push_error("kit %s: passo %s de %s não é outro golpe do kit" % [who, str(st.get("use", "")), out[j].id])
				continue
			out[j].steps_at.append(float(st.get("at", 0.0)))
			out[j].steps_use.append(at)
	return out


## Ids repetidos dentro do integrante `g` fora da lista intencional `repeat_ok` (o check da Liga exige vazio).
static func kit_repeats(g: Gym) -> PackedStringArray:
	var seen := PackedStringArray()
	var out := PackedStringArray()
	for m in g.team:
		var mine := PackedStringArray()
		for mv in m.kit:
			if mv.sub or mine.has(mv.id):
				continue
			mine.append(mv.id)
			if seen.has(mv.id) and not repeat_ok.has(mv.id) and not out.has(mv.id):
				out.append(mv.id)
			seen.append(mv.id)
	return out


## Golpes que o Pokémon `m` pode sortear: só dos tipos dele (Normal só entra para quem tem o tipo Normal).
static func pool_of(m: Member) -> Array[Move]:
	ensure()
	var out: Array[Move] = []
	for t in m.types:
		var arr: Array = move_pool.get(t, [])
		for mv: Move in arr:
			out.append(mv)
	return out


## Luta do líder do local (null: local sem luta própria, que segue com o Mewtwo de 15:00 até a fatia dele).
static func of(site_id: String) -> Gym:
	ensure()
	return _gyms.get(site_id) as Gym


## Final com lendário do local (null: não tem).
static func legend_of(site_id: String) -> Gym:
	ensure()
	return _legends.get(site_id) as Gym


## A luta em arena que encerra o local: a do líder ou a do lendário.
static func fight_of(site_id: String) -> Gym:
	var g := of(site_id)
	return g if g != null else legend_of(site_id)


static func has_fight(site_id: String) -> bool:
	return of(site_id) != null


## Cor dos tiros do líder do tipo `type`.
static func shot_color(type: String) -> Color:
	ensure()
	return Color(str(_shot_color.get(type, "#e0d0b0")))


## Dica de contra-tipo: os tipos que acertam o tipo do líder em cheio (data/mastery.json `weak_to`), por nome.
static func counter_types(type: String) -> Array[String]:
	var out: Array[String] = []
	var weak: Dictionary = Mastery.data().get("weak_to", {})
	for t: Variant in weak.get(type, []):
		out.append(str(t))
	return out


## "Água, Planta, Lutador, Terra e Aço".
static func counter_text(type: String) -> String:
	return types_text(counter_types(type))


## Nomes dos tipos em português, em lista ("Aço, Água e Planta").
static func types_text(types: Array[String]) -> String:
	var names: Array[String] = []
	for t in types:
		names.append(Mastery.type_name(t))
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, names.size() - 1)) + " e " + names[-1]
