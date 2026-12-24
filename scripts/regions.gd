class_name Regions
extends RefCounted

## Regiões, locais e progresso (planos docs/plans/2026-12-09-regioes-estrutura.md e 2026-12-09-kanto.md, K0).
## Os dados de data/regions.json viram estruturas tipadas UMA vez (`ensure`); o mapa e a run só leem daqui.
## Pronto para N regiões: a primeira da lista está sempre aberta e cada uma seguinte abre ao vencer o local final
## (`final_site`) da anterior. Hoje só Kanto existe.
##
## Save (aditivo; saves antigos ganham o campo vazio no migrate e começam do zero, decisão do dono 2026-12-09):
## `regions`: id da região -> {
##   "sites": id do local -> {"best": 0|1|2 (melhor dificuldade vencida, como pdiff), "wins": n, "at": ms da 1ª},
##   "badges": tipo da insígnia -> {"at": ms, "mode": 0|1|2 (dificuldade da vitória que a deu)},
##   "done": {"at": ms, "mode": 0|1|2} quando o local final da região foi vencido (fatia K7; a região está concluída) }.
## `legend_legacy` (fatia K7, no topo do save): o save já tinha vencido o Difícil antes da K7 (algum `pdiff` = 2), então a
## captura de lendários segue liberada por compatibilidade. Calculado UMA vez, no primeiro migrate de um save sem a chave
## (freeze_legacy); saves novos nascem com false (decisão do dono: começam do zero em Kanto).
## Derrota não grava nada. A insígnia vale em qualquer dificuldade (decisão do dono).

const PATH := "res://data/regions.json"
## Índice da dificuldade no save (o mesmo de `pdiff` e Upgrades.MODES).
const MODES: Array[String] = ["easy", "normal", "hard"]
const KIND_GYM := "gym"
const KIND_FINAL := "final"
const KIND_LEAGUE := "league"
## Veredito do termômetro de poder.
const RISKY := 0
const EVEN := 1
const COMFORTABLE := 2
## Ids dos bônus de conjunto que o código conhece (fatia K4).
const SET_SECOND_WIND := "second_wind"
const SET_CHAMPION := "champion"
## Mecânica que a captura de lendários espera (regions.json `unlocks`, fatia K7).
const UNLOCK_LEGEND := "legend_capture"
## Chave do save com a liberação herdada do Difícil vencido antes da K7.
const LEGACY_KEY := "legend_legacy"


class Site:
	var id := ""
	var region := ""
	var name := ""
	var kind := ""
	var order := 0
	var theme := ""
	var types: Array[String] = []
	var threat := 1.0
	var duration_s := 0
	var pos := Vector2.ZERO
	var req_sites: Array[String] = []
	var req_badges := 0
	## Itens-chave exigidos (KeyItems). Com algum, o local é secreto: "???" no mapa até o jogador ter todos.
	var req_keys: Array[String] = []
	## Fase ainda em obras: revelada, mas não abre (nem no modo debug).
	var wip := false
	var reward := ""
	## Recompensa única da primeira vitória (fatia K2): MT (id do golpe) e moedas. Vazio/0 = só o texto `reward`.
	var reward_tm := ""
	var reward_coins := 0
	## Tickets ×10 do gacha na primeira vitória (fatia K6: Esconderijo Rocket).
	var reward_t10 := 0
	## Visual exclusivo (Skins) e uma forma da linha que o ganha; "" = nenhum.
	var reward_skin := ""
	var reward_skin_dex := 0
	## Visual extra (Skins) de vencer no Difícil, na primeira vez ou depois (`hard_skin`); "" = nenhum.
	var hard_skin := ""
	var hard_skin_dex := 0
	var boss_name := ""
	## Ginásio (vazio nos outros).
	var leader := ""
	var badge_type := ""
	var badge_name := ""
	var team := PackedInt32Array()
	var arena := ""
	## Bônus de tipo da insígnia (fatia K3): +fração no dano dos golpes do jogador e dos companheiros do tipo `badge_type`, fora do teto.
	var badge_bonus := 0.0
	## Retrato do líder (fatia K4, painel de insígnias); "" sem retrato.
	var portrait := ""
	## Derivados de `requires` no carregamento (plano mapa-kanto): os locais que exigem este, e se ele é opcional
	## (não é o final, nenhum local o exige e, sendo ginásio, a região não cobra insígnias de ninguém).
	var unlocks: Array[String] = []
	var optional := false


## Bônus de conjunto da região (fatia K4): vale com `need` insígnias dela no save (qualquer dificuldade), só para o
## jogador. Os números de cada efeito vêm de `badge_sets` em data/regions.json; os que o efeito não usa ficam em 0.
class BadgeSet:
	var id := ""
	var region := ""
	var need := 0
	var name := ""
	var text := ""
	## Segundo Fôlego: fração da vida máxima ao levantar, segundos sem apanhar e a onda (raio, empurrão, duração, atordoar).
	var revive_hp := 0.0
	var grace_s := 0.0
	var wave_r := 0.0
	var wave_push := 0.0
	var wave_time := 0.0
	var wave_stun := 0.0
	## Campeão: vagas de ataque a mais na run.
	var slot_dmg := 0
	## Johto: fração a mais de vida máxima e de dano dos golpes do jogador.
	var hp_k := 0.0
	var dmg_k := 0.0


class Region:
	var id := ""
	var gen := 0
	var name := ""
	var final_site := ""
	var unlock_text := ""
	var map_size := Vector2.ZERO
	var world_pos := Vector2.ZERO
	var sites: Array[Site] = []
	## Pares de índices em `sites` (rotas do mapa).
	var links: Array[Vector2i] = []
	## Bônus de conjunto (fatia K4), do menor `need` para o maior.
	var sets: Array[BadgeSet] = []
	## Final da região (fatia K7): selo do campeão, mecânica liberada, linha do fim de run e aviso da região seguinte.
	var champion_title := ""
	var unlocks := ""
	var done_text := ""
	var next_text := ""

	func gyms() -> int:
		var n := 0
		for s in sites:
			if s.kind == KIND_GYM:
				n += 1
		return n


## O que o jogador sabe de um local: nada ("???"), só o boato, ou tudo.
enum { HIDDEN, RUMOR, REVEALED }

static var regions: Array[Region] = []
## Regiões que ainda não existem (só o nome no mapa-múndi): [gen, nome].
static var upcoming: Array[Array] = []
static var _site_by: Dictionary = {}
static var _region_by: Dictionary = {}
static var _power_base := 100.0
static var _per_upgrade := 0.0
static var _per_mastery := 0.0
static var _per_badge := 0.0
static var _threat_exp := 1.0
static var _mode_mul: Dictionary = {}
static var _comfortable := 1.0
static var _even := 1.0
## Bônus de tipo das insígnias na run (fatia K3), por índice de Mastery.TYPES: × no dano dos golpes do jogador daquele tipo.
## Resolvido UMA vez no começo da run (begin_run); o combate só lê (Combat.attack_mul, depois dos tetos de maestria e traits).
static var badge_by := PackedFloat32Array()
## Bônus de conjunto da run (fatia K4), resolvidos em begin_run: os ativos, o Segundo Fôlego (null sem ele) e se já foi
## gasto nesta run, e as vagas de ataque a mais do Campeão (charmander._rebuild_slots soma, dentro do teto).
static var run_sets: Array[BadgeSet] = []
static var second_wind: BadgeSet = null
static var second_wind_used := false
static var slot_dmg := 0
static var set_hp := 1.0 ## fator da vida máxima (Fibra de Johto)
static var set_dmg := 1.0 ## fator do dano dos golpes do jogador (Punho de Lenda)


static func ensure() -> void:
	if not regions.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		push_error("regions.json ilegível")
		return
	var d: Dictionary = parsed
	var p: Dictionary = d["power"]
	_power_base = float(p["base"])
	_per_upgrade = float(p["per_upgrade_point"])
	_per_mastery = float(p["per_mastery_level"])
	_per_badge = float(p["per_badge"])
	_threat_exp = float(p["threat_exp"])
	for m: String in MODES:
		_mode_mul[m] = float((p["mode_mul"] as Dictionary)[m])
	_comfortable = float(p["comfortable"])
	_even = float(p["even"])
	for rd: Dictionary in d["regions"]:
		var r := Region.new()
		r.id = str(rd["id"])
		r.gen = int(rd["gen"])
		r.name = str(rd["name"])
		r.final_site = str(rd["final_site"])
		r.unlock_text = str(rd.get("unlock_text", ""))
		r.champion_title = str(rd.get("champion_title", ""))
		r.unlocks = str(rd.get("unlocks", ""))
		r.done_text = str(rd.get("done_text", ""))
		r.next_text = str(rd.get("next_text", ""))
		r.map_size = Vector2(float(rd["map_size"][0]), float(rd["map_size"][1]))
		if rd.has("world_pos"):
			r.world_pos = Vector2(float(rd["world_pos"][0]), float(rd["world_pos"][1]))
		var index := {}
		for sd: Dictionary in rd["sites"]:
			var s := _site_from(sd, r.id)
			index[s.id] = r.sites.size()
			r.sites.append(s)
			_site_by[s.id] = s
		var counts_badges := false
		for s in r.sites:
			counts_badges = counts_badges or s.req_badges > 0
			if not s.req_keys.is_empty():
				continue # secreto: não aparece em "Libera" nem torna obrigatório o local que ele exige
			for need in s.req_sites:
				if index.has(need):
					r.sites[int(index[need])].unlocks.append(s.id)
		for s in r.sites:
			s.optional = s.id != r.final_site and s.unlocks.is_empty() and not (s.kind == KIND_GYM and counts_badges)
		for pair: Array in rd["links"]:
			r.links.append(Vector2i(int(index[str(pair[0])]), int(index[str(pair[1])])))
		for bd: Dictionary in rd.get("badge_sets", []):
			r.sets.append(_set_from(bd, r.id))
		r.sets.sort_custom(func(a: BadgeSet, b: BadgeSet) -> bool: return a.need < b.need)
		regions.append(r)
		_region_by[r.id] = r
	for ud: Dictionary in d.get("upcoming", []):
		var wp := Vector2.ZERO
		if ud.has("world_pos"):
			wp = Vector2(float(ud["world_pos"][0]), float(ud["world_pos"][1]))
		upcoming.append([int(ud["gen"]), str(ud["name"]), wp])


static func _site_from(sd: Dictionary, region_id: String) -> Site:
	var s := Site.new()
	s.id = str(sd["id"])
	s.region = region_id
	s.name = str(sd["name"])
	s.kind = str(sd["kind"])
	s.order = int(sd["order"])
	s.theme = str(sd["theme"])
	for t in sd["types"]:
		s.types.append(str(t))
	s.threat = float(sd["threat"])
	s.duration_s = int(sd["duration_s"])
	s.pos = Vector2(float(sd["pos"][0]), float(sd["pos"][1]))
	var req: Dictionary = sd["requires"]
	for id in req.get("sites", []):
		s.req_sites.append(str(id))
	s.req_badges = int(req.get("badges", 0))
	for id in req.get("keys", []):
		s.req_keys.append(str(id))
	s.wip = bool(sd.get("wip", false))
	s.reward = str(sd["reward"])
	var gift: Dictionary = sd.get("first_reward", {})
	s.reward_tm = str(gift.get("tm", ""))
	s.reward_coins = int(gift.get("coins", 0))
	s.reward_t10 = int(gift.get("ticket10", 0))
	if gift.has("skin"):
		s.reward_skin = str(gift["skin"]["id"])
		s.reward_skin_dex = int(gift["skin"]["dex"])
	if sd.has("hard_skin"):
		s.hard_skin = str(sd["hard_skin"]["id"])
		s.hard_skin_dex = int(sd["hard_skin"]["dex"])
	s.boss_name = str(sd.get("boss_name", ""))
	s.team = PackedInt32Array(sd.get("team", [])) # final com treinador sem ginásio (Monte Prateado)
	if sd.has("gym"):
		var g: Dictionary = sd["gym"]
		s.leader = str(g["leader"])
		s.badge_type = str(g["badge_type"])
		s.badge_name = str(g["badge_name"])
		s.team = PackedInt32Array(g["team"])
		s.arena = str(g["arena"])
		s.badge_bonus = float(g.get("badge_bonus", 0.0))
		s.portrait = str(g.get("portrait", ""))
	return s


static func _set_from(bd: Dictionary, region_id: String) -> BadgeSet:
	var b := BadgeSet.new()
	b.id = str(bd["id"])
	b.region = region_id
	b.need = int(bd["need"])
	b.name = str(bd["name"])
	b.text = str(bd["text"])
	b.revive_hp = float(bd.get("revive_hp", 0.0))
	b.grace_s = float(bd.get("grace_s", 0.0))
	b.wave_r = float(bd.get("wave_r", 0.0))
	b.wave_push = float(bd.get("wave_push", 0.0))
	b.wave_time = float(bd.get("wave_time", 0.0))
	b.wave_stun = float(bd.get("wave_stun", 0.0))
	b.slot_dmg = int(bd.get("slot_dmg", 0))
	b.hp_k = float(bd.get("hp_k", 0.0))
	b.dmg_k = float(bd.get("dmg_k", 0.0))
	return b


static func region(id: String) -> Region:
	ensure()
	return _region_by.get(id) as Region


static func site(id: String) -> Site:
	ensure()
	return _site_by.get(id) as Site


## Ameaça do local (multiplica vida e dano da horda); 1 sem local (run avulsa dos testes).
static func threat_of(site_id: String) -> float:
	var s := site(site_id)
	return s.threat if s else 1.0


static func mode_index(mode: String) -> int:
	return maxi(0, MODES.find(mode))


# ---------------------------------------------------------------- progresso (save)

## Garante `regions` e o formato de cada registro; o que não for reconhecível sai. Regiões e locais que este
## build não conhece ficam (um save de uma versão mais nova não perde progresso).
static func sanitize(save: Dictionary) -> void:
	if not (save.get("regions") is Dictionary):
		save["regions"] = {}
	var all: Dictionary = save["regions"]
	for rid in all.keys():
		if not (all[rid] is Dictionary):
			all.erase(rid)
			continue
		var rec: Dictionary = all[rid]
		for key: String in ["sites", "badges"]:
			if not (rec.get(key) is Dictionary):
				rec[key] = {}
		var sites: Dictionary = rec["sites"]
		for sid in sites.keys():
			var e: Variant = sites[sid]
			if not (e is Dictionary):
				sites.erase(sid)
				continue
			var ed: Dictionary = e
			ed["best"] = clampi(int(ed.get("best", 0)), 0, MODES.size() - 1)
			ed["wins"] = maxi(1, int(ed.get("wins", 1)))
			ed["at"] = int(ed.get("at", 0))
		var badges: Dictionary = rec["badges"]
		for bid in badges.keys():
			var b: Variant = badges[bid]
			if not (b is Dictionary):
				badges.erase(bid)
				continue
			(b as Dictionary)["at"] = int((b as Dictionary).get("at", 0))
			(b as Dictionary)["mode"] = clampi(int((b as Dictionary).get("mode", 0)), 0, MODES.size() - 1)
		if rec.has("done"):
			if rec["done"] is Dictionary:
				var dn: Dictionary = rec["done"]
				dn["at"] = int(dn.get("at", 0))
				dn["mode"] = clampi(int(dn.get("mode", 0)), 0, MODES.size() - 1)
			else:
				rec.erase("done")
	# Região cujo final já foi vencido (num build de antes da K7, pela prévia de 15:00) e sem `done`: conclui com a data e a
	# melhor dificuldade do local final.
	ensure()
	for r in regions:
		if not (all.get(r.id) is Dictionary):
			continue
		var rec2: Dictionary = all[r.id]
		var fin: Variant = (rec2["sites"] as Dictionary).get(r.final_site)
		if fin is Dictionary and not rec2.has("done"):
			rec2["done"] = {"at": int((fin as Dictionary)["at"]), "mode": int((fin as Dictionary)["best"])}
	save[LEGACY_KEY] = bool(save.get(LEGACY_KEY, false))


## Liberação herdada (fatia K7): num save que ainda não tem a chave (de antes da K7), grava se algum `pdiff` (melhor
## dificuldade vencida por linha) já era o Difícil. SaveGame.migrate chama ANTES de completar as chaves do new_save (que
## nasce com false), então só o save antigo é avaliado, uma vez; depois disso vencer o Difícil não libera mais nada.
static func freeze_legacy(save: Dictionary) -> void:
	if save.has(LEGACY_KEY):
		return
	var hard := false
	var pdiff: Variant = save.get("pdiff", {})
	if pdiff is Dictionary:
		for k in (pdiff as Dictionary).keys():
			if int((pdiff as Dictionary)[k]) >= MODES.size() - 1:
				hard = true
				break
	save[LEGACY_KEY] = hard


static func _rec(save: Dictionary, region_id: String, create: bool) -> Dictionary:
	if not (save.get("regions") is Dictionary):
		if not create:
			return {}
		save["regions"] = {}
	var all: Dictionary = save["regions"]
	if not all.has(region_id):
		if not create:
			return {}
		all[region_id] = {"sites": {}, "badges": {}}
	return all[region_id]


## Melhor dificuldade vencida no local: -1 nunca venceu, 0 Fácil, 1 Normal, 2 Difícil.
static func site_best(save: Dictionary, site_id: String) -> int:
	var s := site(site_id)
	if s == null:
		return -1
	var sites: Dictionary = _rec(save, s.region, false).get("sites", {})
	return int((sites[site_id] as Dictionary)["best"]) if sites.get(site_id) is Dictionary else -1


static func site_won(save: Dictionary, site_id: String) -> bool:
	return site_best(save, site_id) >= 0


static func sites_won(save: Dictionary, region_id: String) -> int:
	var r := region(region_id)
	if r == null:
		return 0
	var n := 0
	for s in r.sites:
		if site_won(save, s.id):
			n += 1
	return n


## Quantos locais a região tem para este save: o secreto só conta depois de revelado, e o que está em obras não conta.
static func sites_total(save: Dictionary, region_id: String) -> int:
	var r := region(region_id)
	if r == null:
		return 0
	var n := 0
	for s in r.sites:
		if not s.wip and knowledge(save, s.id) == REVEALED:
			n += 1
	return n


## HIDDEN, RUMOR ou REVEALED. Local comum é sempre revelado; o secreto, quando o jogador tem todos os itens-chave.
static func knowledge(save: Dictionary, site_id: String) -> int:
	var s := site(site_id)
	if s == null or s.req_keys.is_empty() or debug_open() or site_won(save, site_id):
		return REVEALED
	var missing := false
	var rumor := false
	for id in s.req_keys:
		if KeyItems.has(save, id):
			rumor = true
			continue
		missing = true
		var it := KeyItems.of(id)
		rumor = rumor or (it != null and KeyItems.rumor_heard(save, it))
	if not missing:
		return REVEALED
	return RUMOR if rumor else HIDDEN


## As pistas do local secreto que ainda servem, uma por item que falta e já tem boato.
static func rumors(save: Dictionary, site_id: String) -> Array[String]:
	var out: Array[String] = []
	var s := site(site_id)
	if s == null:
		return out
	for id in s.req_keys:
		var it := KeyItems.of(id)
		if it == null or KeyItems.has(save, id):
			continue
		var text := KeyItems.rumor_text(save, it)
		if text != "":
			out.append(text)
	return out


## A região está concluída (o local final dela foi vencido; fatia K7).
static func region_done(save: Dictionary, region_id: String) -> bool:
	return _rec(save, region_id, false).get("done") is Dictionary


## Captura de lendários liberada (fatia K7): alguma região que a libera (`unlocks`) foi concluída, ou o save herdou a
## liberação do Difícil vencido antes da K7 (`legend_legacy`).
static func legend_capture_open(save: Dictionary) -> bool:
	if bool(save.get(LEGACY_KEY, false)):
		return true
	ensure()
	for r in regions:
		if r.unlocks == UNLOCK_LEGEND and region_done(save, r.id):
			return true
	return false


## Selos de campeão das regiões concluídas ("Campeão de Kanto"), na ordem das regiões.
static func champion_titles(save: Dictionary) -> Array[String]:
	ensure()
	var out: Array[String] = []
	for r in regions:
		if r.champion_title != "" and region_done(save, r.id):
			out.append(r.champion_title)
	return out


## O que vem depois da região: o nome da seguinte, se existe, ou o aviso dos dados ("Johto: em breve.").
static func next_region_text(region_id: String) -> String:
	ensure()
	for i in regions.size():
		if regions[i].id == region_id:
			if i + 1 < regions.size():
				return "%s aberta." % regions[i + 1].name
			return regions[i].next_text
	return ""


static func has_badge(save: Dictionary, region_id: String, badge_type: String) -> bool:
	return (_rec(save, region_id, false).get("badges", {}) as Dictionary).has(badge_type)


## Insígnias de uma região (só as dos ginásios que este build conhece).
static func badge_count(save: Dictionary, region_id: String) -> int:
	var r := region(region_id)
	if r == null:
		return 0
	var n := 0
	for s in r.sites:
		if s.kind == KIND_GYM and has_badge(save, region_id, s.badge_type):
			n += 1
	return n


## Insígnias de todas as regiões (termômetro de poder).
static func badge_total(save: Dictionary) -> int:
	ensure()
	var n := 0
	for r in regions:
		n += badge_count(save, r.id)
	return n


## Modo debug (build de desenvolvimento com janela, F5 no editor): todas as regiões e todos os locais abertos, sem insígnias
## nem vitórias. Fora disso (release, checks em --headless) valem as regras normais. Com a conta online ligada também
## valem as normais: o servidor confere os requisitos ao começar a run e recusa a gravação de um local que o save online
## não abriu (a Caverna Cerúlea e a Liga, por exemplo, travavam o progresso).
static func debug_open() -> bool:
	if not OS.is_debug_build() or DisplayServer.get_name() == "headless":
		return false
	var tree := Engine.get_main_loop() as SceneTree
	var save := tree.root.get_node_or_null("SaveGame") if tree != null else null
	return save == null or save.get("sync") == null


## A primeira região está sempre aberta; as outras, ao vencer o local final da anterior.
static func region_open(save: Dictionary, region_id: String) -> bool:
	ensure()
	for i in regions.size():
		if regions[i].id == region_id:
			return i == 0 or debug_open() or site_won(save, regions[i - 1].final_site)
	return false


## A região em que o jogador está: a última aberta (a primeira, enquanto a final dela não for vencida). O modo debug abre
## todas, e aí vale a primeira ainda não concluída.
static func current_region(save: Dictionary) -> String:
	ensure()
	var out := regions[0].id
	for r in regions:
		if not region_open(save, r.id):
			break
		out = r.id
		if not region_done(save, r.id):
			break
	return out


## Por que o local está fechado ("" = aberto). Ordem livre: só os requisitos de `requires` travam. As insígnias vêm
## antes dos locais no motivo (dizem mais: "Exige 8 insígnias" em vez de "vença a Floresta" num save novo).
static func lock_reason(save: Dictionary, site_id: String) -> String:
	var s := site(site_id)
	if s == null:
		return "Local desconhecido."
	if s.wip and knowledge(save, site_id) == REVEALED:
		return "Em obras. Abre em uma próxima versão."
	if debug_open():
		return ""
	if not region_open(save, s.region):
		return "Região fechada."
	if knowledge(save, site_id) != REVEALED:
		return "Ninguém sabe como chegar lá."
	var have := badge_count(save, s.region)
	if have < s.req_badges:
		return "Exige %d insígnias (você tem %d)." % [s.req_badges, have]
	for need in s.req_sites:
		if not site_won(save, need):
			var other := site(need)
			return "Antes, vença: %s." % (other.name if other else need)
	return ""


static func is_open(save: Dictionary, site_id: String) -> bool:
	return lock_reason(save, site_id) == ""


## Vitória no local `site_id` na dificuldade `mode`: grava a melhor dificuldade, conta a vitória, no ginásio dá a
## insígnia (só na primeira) e entrega a recompensa única do local (`first_reward`: MT na Mochila e moedas no save) uma
## vez só, marcada em `gift` no registro do local (vitórias seguintes não repetem). Não grava em disco (quem chama
## grava). Devolve o resumo para o fim da run: {"site", "name", "first", "best_up", "badge", "tm", "tm_name", "coins", "ticket10"}
## (`badge` = nome da insígnia nova, ou ""; `tm`/`coins` = o que a recompensa única deu agora, ou ""/0; `gift_held` = a
## dificuldade não entrega o prêmio do local e ele ficou guardado, plano dificuldades; `sets_new` = nomes
## dos bônus de conjunto que esta insígnia acabou de liberar, fatia K4; `champion`, `done_text` e `next_text` = o selo, a
## mecânica liberada e o aviso da região seguinte quando esta vitória concluiu a região agora, fatia K7, senão "").
static func record_win(save: Dictionary, site_id: String, mode: String, now_ms: int) -> Dictionary:
	var s := site(site_id)
	if s == null:
		return {}
	var idx := mode_index(mode)
	var rec := _rec(save, s.region, true)
	var sites: Dictionary = rec["sites"]
	var first := not (sites.get(site_id) is Dictionary)
	var best_up := first
	if first:
		sites[site_id] = {"best": idx, "wins": 1, "at": now_ms}
	else:
		var e: Dictionary = sites[site_id]
		best_up = idx > int(e["best"])
		e["best"] = maxi(int(e["best"]), idx)
		e["wins"] = int(e["wins"]) + 1
	var rumor := first and KeyItems.rumor_from(save, site_id)
	var badge := ""
	var had := badge_count(save, s.region)
	if s.kind == KIND_GYM and not (rec["badges"] as Dictionary).has(s.badge_type):
		(rec["badges"] as Dictionary)[s.badge_type] = {"at": now_ms, "mode": idx}
		badge = s.badge_name
	var out := {"site": site_id, "name": s.name, "first": first, "best_up": best_up, "badge": badge, "tm": "", "tm_name": "", "coins": 0, "ticket10": 0,
		"badge_type": s.badge_type if badge != "" else "", "badge_bonus": badge_bonus_text(site_id) if badge != "" else "",
		"sets_new": sets_reached(s.region, had, badge_count(save, s.region))}
	out["rumor"] = rumor
	out["champion"] = ""
	out["done_text"] = ""
	out["next_text"] = ""
	var r := region(s.region)
	if s.kind == KIND_FINAL and r != null and r.final_site == site_id and not rec.has("done"):
		rec["done"] = {"at": now_ms, "mode": idx}
		out["champion"] = r.champion_title
		out["done_text"] = r.done_text
		out["next_text"] = next_region_text(r.id)
	var entry: Dictionary = sites[site_id]
	out["keys"] = KeyItems.grant_win(save, site_id, int(entry["at"]))
	out["world_hint"] = KeyItems.world_hint(save) != ""
	# O visual não depende da marca `gift`: quem venceu antes de ele existir o ganha na próxima vitória que dá prêmio.
	out["skin"] = ""
	if s.reward_skin != "" and Difficulty.of(mode).site_gift and Skins.grant_line(save, s.reward_skin_dex, s.reward_skin, now_ms):
		out["skin"] = s.reward_skin
		out["skin_dex"] = s.reward_skin_dex
	out["hard_skin"] = ""
	if s.hard_skin != "" and mode == "hard" and Skins.grant_line(save, s.hard_skin_dex, s.hard_skin, now_ms):
		out["hard_skin"] = s.hard_skin
		out["hard_skin_dex"] = s.hard_skin_dex
	var has_gift := (s.reward_tm != "" or s.reward_coins > 0 or s.reward_t10 > 0) and not bool(entry.get("gift", false))
	# Dificuldade sem prêmio do local (o Fácil; data/difficulty.json reward.site_gift, plano dificuldades): a vitória conta,
	# mas o prêmio fica guardado para a 1ª vitória numa dificuldade que o entrega.
	out["gift_held"] = has_gift and not Difficulty.of(mode).site_gift
	if has_gift and not bool(out["gift_held"]):
		entry["gift"] = true
		if s.reward_tm != "":
			KecleonShop.grant_tm(save, s.reward_tm)
			out["tm"] = s.reward_tm
			out["tm_name"] = tm_name(s.reward_tm)
		if s.reward_coins > 0:
			save["coins"] = int(save.get("coins", 0)) + s.reward_coins
			out["coins"] = s.reward_coins
		if s.reward_t10 > 0:
			_grant_t10(save, s.reward_t10)
			out["ticket10"] = s.reward_t10
	return out


## Tickets ×10 no save e no RunConfig: o commit do fim de run (SaveGame.pull_from_config) grava o contador do RunConfig
## por cima do save, então os dois sobem juntos (com um save de teste à parte, o RunConfig ganha à toa, só em memória).
static func _grant_t10(save: Dictionary, n: int) -> void:
	var tickets: Dictionary = save.get("tickets", {})
	tickets["t10"] = int(tickets.get("t10", 0)) + n
	save["tickets"] = tickets
	var tree := Engine.get_main_loop() as SceneTree
	var cfg := tree.root.get_node_or_null("RunConfig") if tree != null else null
	if cfg != null:
		cfg.set("tickets_ten", int(cfg.get("tickets_ten")) + n)


## Nome do golpe da MT ("Zumbido"), ou o id se o port não o conhece.
static func tm_name(move_id: String) -> String:
	return str(KecleonShop.move_info(move_id).get("name", move_id))


## Dica de tipos de um local especial (fatia K6): os tipos de golpe que acertam em cheio o elenco do local, pelos
## `weak_to` de data/mastery.json, com peso pela ordem dos tipos do local (1; 0,8; 0,6; ...: o primeiro é o mais comum). Os
## `n` de mais peso; empate fica na ordem em que apareceram.
static func counter_types(site_id: String, n := 3) -> Array[String]:
	var s := site(site_id)
	var order: Array[String] = []
	var score: Dictionary = {}
	if s == null:
		return order
	for i in s.types.size():
		var w := maxf(0.2, 1.0 - 0.2 * float(i))
		for t in Gyms.counter_types(s.types[i]):
			if not score.has(t):
				score[t] = 0.0
				order.append(t)
			score[t] = float(score[t]) + w
	var ranked := order.duplicate()
	ranked.sort_custom(func(a: String, b: String) -> bool:
		return float(score[a]) > float(score[b]) or (is_equal_approx(float(score[a]), float(score[b])) and order.find(a) < order.find(b)))
	return ranked.slice(0, mini(n, ranked.size()))


## Texto da recompensa única para o painel: a de `first_reward` quando existe ("MT Zumbido (Inseto) e 600 moedas"),
## senão o texto livre `reward` (locais que ainda não têm a recompensa ligada).
static func reward_text(site_id: String) -> String:
	var s := site(site_id)
	if s == null:
		return ""
	if s.reward_tm == "" and s.reward_coins <= 0 and s.reward_t10 <= 0:
		return s.reward
	var parts: Array[String] = []
	if s.kind == KIND_GYM and s.badge_name != "":
		parts.append(s.badge_name)
	var r := region(s.region)
	if s.kind == KIND_FINAL and r != null and r.final_site == s.id:
		# Final da região (fatia K7): a mecânica liberada e o selo vêm antes dos prêmios.
		if r.unlocks == UNLOCK_LEGEND:
			parts.append("a captura de lendários")
		if r.champion_title != "":
			parts.append("o selo %s" % r.champion_title)
	if s.reward_skin != "":
		parts.append(_skin_text(s.reward_skin, s.reward_skin_dex))
	if s.reward_tm != "":
		var info := KecleonShop.move_info(s.reward_tm)
		parts.append("MT %s (%s)" % [str(info.get("name", s.reward_tm)), Mastery.type_name(str(info.get("type", "")))])
	if s.reward_coins > 0:
		parts.append("%d moedas" % s.reward_coins)
	if s.reward_t10 > 0:
		parts.append("%d ticket ×10" % s.reward_t10 if s.reward_t10 == 1 else "%d tickets ×10" % s.reward_t10)
	if parts.size() > 2:
		return ", ".join(parts.slice(0, parts.size() - 1)) + " e " + parts[-1]
	return " e ".join(parts)


static func _skin_text(id: String, dex: int) -> String:
	return "Visual %s (%s)" % [Skins.display_name(id), str(Stats.mon_of(dex).get("name", ""))]


## Visual extra do Difícil, para o painel do local; "" se o local não tem.
static func hard_reward_text(site_id: String) -> String:
	var s := site(site_id)
	return _skin_text(s.hard_skin, s.hard_skin_dex) if s != null and s.hard_skin != "" else ""


# ---------------------------------------------------------------- bônus de tipo das insígnias (K3)

## Começo da run: monta o fator de cada tipo com as insígnias do save (cada insígnia soma o `badge_bonus` dela no tipo
## dela; duas insígnias do mesmo tipo, em regiões diferentes, somam). Decisão do dono: ignora o teto de bônus.
static func begin_run(save: Dictionary) -> void:
	ensure()
	var n := Mastery.TYPES.size()
	badge_by.resize(n)
	badge_by.fill(1.0)
	for r in regions:
		for s in r.sites:
			if s.kind != KIND_GYM or s.badge_bonus <= 0.0 or not has_badge(save, r.id, s.badge_type):
				continue
			var i := Mastery.TYPES.find(s.badge_type)
			if i >= 0:
				badge_by[i] += s.badge_bonus
	# Bônus de conjunto (fatia K4): o Segundo Fôlego volta a valer a cada run; as vagas do Campeão somam.
	run_sets = active_sets(save)
	second_wind = null
	second_wind_used = false
	slot_dmg = 0
	set_hp = 1.0
	set_dmg = 1.0
	for b in run_sets:
		set_hp += b.hp_k
		set_dmg += b.dmg_k
		if b.id == SET_SECOND_WIND and second_wind == null:
			second_wind = b
		elif b.id == SET_CHAMPION:
			slot_dmg += b.slot_dmg


## Fator das insígnias nos golpes do tipo `type` (1 sem insígnia ou fora da run). Uma busca por lançamento.
static func badge_mul(type: String) -> float:
	if badge_by.is_empty():
		return 1.0
	var i := Mastery.type_index(type)
	return badge_by[i] if i >= 0 and i < badge_by.size() else 1.0


## Bônus da insígnia do ginásio `site_id` como texto ("+8% no dano de golpes de Pedra"), ou "".
static func badge_bonus_text(site_id: String) -> String:
	var s := site(site_id)
	if s == null or s.badge_bonus <= 0.0:
		return ""
	return "+%d%% no dano de golpes de %s" % [roundi(s.badge_bonus * 100.0), Mastery.type_name(s.badge_type)]


# ---------------------------------------------------------------- bônus de conjunto (K4)

## Bônus de conjunto ativos no save (todas as regiões), na ordem da região e do `need`.
static func active_sets(save: Dictionary) -> Array[BadgeSet]:
	ensure()
	var out: Array[BadgeSet] = []
	for r in regions:
		var have := badge_count(save, r.id)
		for b in r.sets:
			if have >= b.need:
				out.append(b)
	return out


static func set_active(save: Dictionary, b: BadgeSet) -> bool:
	return b != null and badge_count(save, b.region) >= b.need


## Nomes dos bônus da região `region_id` que passam a valer quando a contagem vai de `before` para `after`.
static func sets_reached(region_id: String, before: int, after: int) -> Array[String]:
	var out: Array[String] = []
	var r := region(region_id)
	if r == null:
		return out
	for b in r.sets:
		if before < b.need and after >= b.need:
			out.append(b.name)
	return out


## Segundo Fôlego na hora da queda (RunDirector.player_fell): devolve o bônus e o marca como gasto, ou null se a run não
## tem o bônus ou já o gastou. Uma vez por run.
static func take_second_wind() -> BadgeSet:
	if second_wind == null or second_wind_used:
		return null
	second_wind_used = true
	return second_wind


## Deixa o save com as `count` primeiras insígnias da região `region_id` (na ordem dos ginásios nos dados) e sem as outras,
## e com os locais da cadeia (Floresta e os ginásios dados) marcados como vencidos, senão a trava de ordem fecharia os seguintes.
## Só para checks e capturas; nada no jogo chama isto.
static func grant_badges_for_test(save: Dictionary, region_id: String, count: int) -> void:
	var r := region(region_id)
	if r == null:
		return
	var badges: Dictionary = _rec(save, region_id, true)["badges"]
	var sites: Dictionary = _rec(save, region_id, true)["sites"]
	var n := 0
	for s in r.sites:
		if s.kind == "special" and s.req_sites.is_empty() and count > 0 and not sites.has(s.id):
			sites[s.id] = {"best": 1, "wins": 1, "at": 1}
		if s.kind != KIND_GYM:
			continue
		if n >= count:
			badges.erase(s.badge_type)
		else:
			if not badges.has(s.badge_type):
				badges[s.badge_type] = {"at": 1, "mode": 1}
			if not sites.has(s.id):
				sites[s.id] = {"best": 1, "wins": 1, "at": 1}
		n += 1


# ---------------------------------------------------------------- termômetro de poder

## Poder estimado do jogador (fórmula em data/regions.json, power._doc): barato, só soma números que já existem.
static func player_power(upgrade_points: int, mastery_level: int, badges: int) -> int:
	ensure()
	return roundi(_power_base + _per_upgrade * float(upgrade_points) + _per_mastery * float(mastery_level) + _per_badge * float(badges))


## Poder recomendado do local na dificuldade `mode`.
static func recommended_power(site_id: String, mode: String) -> int:
	ensure()
	return roundi(_power_base * pow(threat_of(site_id), _threat_exp) * float(_mode_mul.get(mode, 1.0)))


## RISKY, EVEN ou COMFORTABLE.
static func verdict(player: int, recommended: int) -> int:
	ensure()
	var ratio := float(player) / maxf(1.0, float(recommended))
	if ratio >= _comfortable:
		return COMFORTABLE
	if ratio >= _even:
		return EVEN
	return RISKY
