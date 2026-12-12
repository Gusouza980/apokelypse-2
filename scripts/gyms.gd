class_name Gyms
extends RefCounted

## Dados da luta do líder (plano docs/plans/2026-12-09-kanto.md, fatia K3). Lê data/gyms.json UMA vez e monta um `Gym`
## tipado por local de ginásio, juntando o que já está em data/regions.json (líder, tipo e nome da insígnia, equipe,
## duração da horda). Quem usa: SiteTheme (final "gym"), RunDirector/GymBattle (a luta), GymArena e a mecânica da arena,
## o cartão de apresentação (GymIntro) e o mapa regional (texto do painel). Nada aqui roda por quadro.

const PATH := "res://data/gyms.json"
const MOVES_PATH := "res://data/gym_moves.json"
const LEAGUE_PATH := "res://data/elite_four.json"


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


class Gym:
	var site := ""
	var league_stage := -1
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
static var _shot_color: Dictionary = {}
static var _gyms: Dictionary = {}
static var league: Array[Gym] = []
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


## A Liga é um único local. Cada câmara aproveita a mesma ficha de luta de um ginásio, sem conceder insígnia.
static func _load_league() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LEAGUE_PATH))
	var site_id := str(d["site"])
	var leaders: Array = d["leaders"]
	for i in leaders.size():
		var ld: Dictionary = leaders[i]
		var g := _gym_from(site_id, ld, {}, i)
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


static func _gym_from(site_id: String, ld: Dictionary, arenas: Dictionary, stage := -1) -> Gym:
	var s := Regions.site(site_id)
	if s == null or s.kind != (Regions.KIND_LEAGUE if stage >= 0 else Regions.KIND_GYM):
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
		m.slots = int(mv["slots"])
		m.every = float(mv["every"])
		m.dmg = float(mv["dmg"])
		for t: Variant in Stats.mon_of(m.dex).get("types", []):
			m.types.append(str(t))
		g.team.append(m)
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
			arr.append(m)
		move_pool[t] = arr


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
