extends Node

## Online 04: a fila da conta é ativada somente após restaurar o progresso do servidor.
## O formato v4 e as rotinas de disco permanecem para migração e testes isolados.

signal saved

const VERSION := 4 ## db.js VERSION
const STARTER_DEX := 4 ## o port começa com o Charmander (o web sorteia no teste de personalidade)
const BACKUP_EVERY_MS := 600000 ## db.js backupOf: cópia .bak no máximo a cada 10 min
const STAT_KEYS: Array[String] = ["runs", "bestTime", "bestLevel", "totalKills", "pulls", "coinsEarned"]

## Arquivo principal; .tmp, .bak e .bad ficam ao lado. Os testes apontam para outro.
var path := "user://save.json"
## Apenas checks de persistência ativam arquivos isolados.
var enabled := false
var sync: Node
var _sync_script: Script = preload("res://scripts/online/progress_sync.gd")
## O que aconteceu na última carga: "new", "ok", "backup" (usou o .bak) ou "fresh_after_bad".
var last_load := ""

var _data: Dictionary = {}
var _last_backup_ms := -BACKUP_EVERY_MS
var _queued := false
## Quantas gravações de fato aconteceram (testes e medição).
var writes := 0


func _ready() -> void:
	_data = _memory_save()
	var cfg := _config()
	if cfg:
		cfg.connect("changed", _on_changed)


## Mudança no RunConfig: anota o que é só do save (pulls) e agenda UMA gravação no fim do quadro,
## para uma tirada de 10 (10 grants + pulls) gravar uma vez só.
func _on_changed(reason: String, amount: int) -> void:
	if reason == "ticket" and sync:
		sync.enqueue({"kind":"drop", "id":"t10" if amount == 10 else "t1"})
	if reason == "pulls":
		_data["stats"]["pulls"] = stat("pulls") + amount
	if _queued:
		return
	_queued = true
	_flush.call_deferred()


## Hoje só o gacha concede Pokémon, então os novos entram com `from: "gacha"`.
func _flush() -> void:
	if not _queued:
		return
	_queued = false
	commit("gacha")


## db.js newSave, só com as chaves que o port usa (as outras entram quando o port as tiver).
static func new_save() -> Dictionary:
	var now := _now_ms()
	return {
		"v": VERSION,
		"created": now,
		"updated": now,
		"coins": Balance.start_coins,
		"owned": {str(STARTER_DEX): {"at": now, "from": "starter"}},
		"partner": STARTER_DEX,
		"shiny": {},  # forma -> {at, from}: brilhantes que o jogador tem (plano shinies, S2)
		"shinyOff": {},  # raiz da linha -> true: linhas cujo brilhante o jogador escolheu NÃO usar (sem a chave, quem tem o brilhante joga com ele)
		"skins": {},  # forma -> {id da skin: {at}}: skins que o jogador tem (web save.skins; plano skins-e-shinies-do-web, F2)
		"skinPick": {},  # forma -> id da skin escolhida (web save.skinPick; só vale se o jogador a tem: Skins.selected)
		"seen": {},  # forma -> {at, from}: vistas na Pokédex sem possuir (capturas e evoluções de companheiros)
		"starter": STARTER_DEX,
		"tickets": {"t1": 0, "t10": 0},
		"pupg": {},  # raiz da linha -> {id: nível}: melhorias do Pokémon (plano melhorias)
		"tupg": {},  # id -> nível: melhorias do treinador
		"pstart": {},  # dex -> id do golpe: Golpe inicial escolhido (web pstart)
		"pstart2": {},  # dex -> id do golpe: Segundo golpe inicial escolhido (web pstart2)
		"pbond": {},  # raiz da linha -> segundos de vínculo (megaevolução)
		"mstones": {},  # dex -> {raridade: quantidade}: megapedras
		"mseq": {},  # raiz da linha -> {dex, tier}: megapedra equipada
		"pdiff": {},  # raiz da linha -> 0|1|2: dificuldade mais alta vencida
		"pmastery": {},  # raiz da linha -> {kills, done, doneSec, pm, sm}: medalhas de maestria (plano maestria)
		"pmasteryXp": {},  # tipo -> décimos de nível de maestria (10 = 1 nível, teto 300), refeito das medalhas
		"pmasteryOver": {},  # tipo -> abates da barra antiga do web (só lida, mastery.js consumeOver)
		"bag": {},  # Mochila: id -> quantos (mint; cap/caph do web ficam guardados) (plano loja-kecleon)
		"tms": {},  # MTs não usadas: golpe -> quantas
		"ptm": {},  # raiz da linha -> [golpes aprendidos por MT] (para sempre)
		"pnat": {},  # raiz da linha -> [natureza, data]: a trocada com Menta
		"ptraitOwn": {},  # raiz da linha -> {id da trait: true}: traits (Emblemas) ganhas no gacha (plano 2026-12-09-traits)
		"ptraitSel": {},  # raiz da linha -> [id ou null, ...]: trait equipada em cada vaga (hoje 1 vaga; Traits.slots_for)
		"tmbuy": {},  # {"AAAAMMDD": [golpes]}: MTs compradas no dia (limite de 1 por MT por dia; só o dia da última compra)
		"regions": {},  # região -> {sites: {local: {best, wins, at}}, badges: {tipo: {at, mode}}, done?: {at, mode}} (Regions; plano kanto, K0 e K7)
		"key_items": {},  # id -> {at}: itens-chave dos mapas secretos (KeyItems; plano 2026-12-22-kanto-mapas-secretos)
		"legend_legacy": false,  # captura de lendários herdada do Difícil vencido antes da K7 (Regions.freeze_legacy; save novo: não)
		"tcg": {"cards": {}, "chests_opened": 0},  # álbum TCG (plano 2026-12-09-album-tcg)
		"stats": {"runs": 0, "bestTime": 0, "bestLevel": 0, "totalKills": 0, "pulls": 0, "coinsEarned": 0, "shinies": 0},
	}


## db.js migrate: preenche o que faltar a partir de new_save, sem apagar nada.
static func migrate(save: Dictionary) -> Dictionary:
	# Antes de completar as chaves: só um save de antes da K7 (sem `legend_legacy`) é avaliado pelo Difícil vencido.
	Regions.freeze_legacy(save)
	var base := new_save()
	for key: String in base.keys():
		if not save.has(key) or save[key] == null:
			save[key] = base[key]
	for sub: String in ["tickets", "stats"]:
		if not (save[sub] is Dictionary):
			save[sub] = base[sub]
		for key: String in (base[sub] as Dictionary).keys():
			if not (save[sub] as Dictionary).has(key):
				save[sub][key] = base[sub][key]
	if not (save["owned"] is Dictionary) or (save["owned"] as Dictionary).is_empty():
		save["owned"] = base["owned"]
	# db.js migrate: quem tem uma forma evoluída tem a inicial, e o parceiro é sempre a inicial (a run começa por ela).
	for key: Variant in (save["owned"] as Dictionary).keys():
		_grant_root(save, int(str(key)))
	if save["partner"] == null or not (save["owned"] as Dictionary).has(str(int(save["partner"]))):
		save["partner"] = int(str((save["owned"] as Dictionary).keys()[0]))
	save["partner"] = ShinyCollection.root_of(int(save["partner"]))
	if not (save["shiny"] is Dictionary):
		save["shiny"] = {}
	for key: String in ["bag", "tms", "ptm", "pnat", "tmbuy"]:
		if not (save[key] is Dictionary):
			save[key] = {}
	if not (save["shinyOff"] is Dictionary):
		save["shinyOff"] = {}
	# `partnerShiny` (um só liga/desliga, falso por padrão) virou `shinyOff` por linha, com o brilhante ligado por padrão (plano
	# 2026-12-10-correcoes-pos-release, item 1: quem tirou um brilhante não o via em lugar nenhum além do gacha).
	save.erase("partnerShiny")
	# Como o web (db.js: backfillSave na leitura, sanitize no migrate): completa a linha antes de limpar.
	Skins.backfill(save)
	Skins.sanitize(save)
	MegaEvo.sanitize(save)
	Mastery.sanitize(save)
	Traits.sanitize(save)
	Regions.sanitize(save)
	KeyItems.sanitize(save)
	TcgCollection.sanitize(save)
	save["v"] = VERSION
	return save


## IV guardado na entrada de `owned` (formato do web); sem IV vale neutro (14), como db.js migrate.
static func _iv_of_entry(entry: Variant) -> PackedInt32Array:
	var iv := Ivs.from_dict((entry as Dictionary).get("iv") if entry is Dictionary else null)
	return Ivs.neutral() if iv.is_empty() else iv


func data() -> Dictionary:
	return _data


func coins() -> int:
	return int(_data.get("coins", 0))


## Gasta moedas, se houver. Não grava: quem compra grava depois de anotar o que comprou.
func spend_coins(amount: int) -> bool:
	if amount < 0 or coins() < amount:
		return false
	_data["coins"] = coins() - amount
	return true


## Soma moedas (reembolso do gacha). Não grava: o `changed` da tirada agenda a gravação.
func add_coins(amount: int) -> void:
	if amount > 0:
		_data["coins"] = coins() + amount


func stat(key: String) -> int:
	return int((_data.get("stats", {}) as Dictionary).get(key, 0))


## Só consulta os arquivos antigos quando o servidor confirma que a conta está vazia.
## Não chama migrate aqui: preencher created ou corrigir campos mudaria o recibo.
func legacy_candidate() -> Dictionary:
	var found := false
	for file: String in [path, _side("bak")]:
		if not FileAccess.file_exists(file):
			continue
		found = true
		var parsed: Variant = _parse(_read(file))
		if parsed is Dictionary and parsed.get("owned") is Dictionary and not parsed.owned.is_empty():
			if parsed.get("tcg", {}) is Dictionary and parsed.get("tcg", {}).get("cards", {}) is Dictionary:
				return {"state": _normalize(parsed), "backup": file != path}
	return {"unreadable": found}


func apply_online(state: Dictionary, cards: Dictionary, revision: int) -> void:
	enabled = false
	_data = migrate(_normalize(state))
	_data["tcg"]["cards"] = _normalize(cards)
	apply_to_config()
	sync = _sync_script.new()
	add_child(sync)
	sync.confirmed.connect(_confirmed)
	sync.start(_data, revision)


## Contagem de cartas vinda do servidor depois de uma troca. Não entra na gravação do progresso: a seção "tcg"
## não é enviada, então a revisão não muda e a sessão não entra em conflito.
func apply_online_cards(cards: Dictionary) -> void:
	if sync != null:
		_data["tcg"]["cards"] = _normalize(cards)


func normalize_online(payload: Dictionary) -> Dictionary:
	return _normalize(payload)


func economy_event(event: Dictionary) -> void:
	if sync:
		sync.enqueue(event)


func _confirmed() -> void:
	writes += 1
	saved.emit()


func disconnect_online() -> void:
	if sync != null:
		_queued = false
		sync.stop()
		sync = null
		use_memory_defaults()


func request_quit() -> void:
	if sync == null:
		get_tree().quit()
		return
	if _queued:
		_flush()
	sync.request_quit()


## Lê o arquivo (ou o .bak, se o principal estiver ilegível) e carrega no RunConfig.
func load_file() -> void:
	var text := _read(path)
	var parsed: Variant = _parse(text)
	if text == "":
		_data = new_save()
		last_load = "new"
	elif parsed is Dictionary:
		_data = migrate(_normalize(parsed))
		last_load = "ok"
	else:
		# db.js read: o registro ilegível é guardado à parte antes de qualquer gravação.
		_write_raw(_side("bad"), text)
		var backup: Variant = _parse(_read(_side("bak")))
		if backup is Dictionary:
			_data = migrate(_normalize(backup))
			last_load = "backup"
		else:
			_data = new_save()
			last_load = "fresh_after_bad"
		push_warning("save ilegível em %s; guardado em %s (%s)" % [path, _side("bad"), last_load])
	apply_to_config()


## Arquivo → RunConfig (o que o jogo consulta).
func apply_to_config() -> void:
	var cfg := _config()
	if cfg == null:
		return
	var owned: Array[int] = []
	for key in (_data["owned"] as Dictionary).keys():
		owned.append(int(str(key)))
	owned.sort()
	cfg.owned = owned
	cfg.ivs.clear()
	for id in owned:
		cfg.ivs[id] = _iv_of_entry((_data["owned"] as Dictionary)[str(id)])
	cfg.seen.clear()
	for key in (_data["seen"] as Dictionary).keys():
		cfg.seen.append(int(str(key)))
	cfg.dex = int(_data["partner"])
	cfg.tickets = int(_data["tickets"]["t1"])
	cfg.tickets_ten = int(_data["tickets"]["t10"])


## RunConfig → arquivo. Pokémon novos ganham `at` e `from`; os que já existiam ficam como estão.
func pull_from_config(from: String = "gacha") -> void:
	var cfg := _config()
	if cfg == null:
		return
	var owned: Dictionary = _data["owned"]
	for id: int in cfg.owned:
		if not owned.has(str(id)):
			owned[str(id)] = {"at": _now_ms(), "from": from}
		(owned[str(id)] as Dictionary)["iv"] = Ivs.to_dict(cfg.iv_of(id))
	var seen: Dictionary = _data["seen"]
	for id: int in cfg.seen:
		if not seen.has(str(id)):
			seen[str(id)] = {"at": _now_ms(), "from": from}
	_data["partner"] = int(cfg.dex)
	_data["tickets"]["t1"] = int(cfg.tickets)
	_data["tickets"]["t10"] = int(cfg.tickets_ten)


## Tem o brilhante de `dex`?
func owns_shiny(dex: int) -> bool:
	return ShinyCollection.owns(_data, dex)


## Dá o brilhante de `dex` e da linha dele (e a versão normal de `dex`, se não a tinha: o jogador a ganha junto, como no web).
## Devolve true se alguma forma brilhante nova entrou. Não grava: quem chama grava (commit).
func grant_shiny(dex: int, from: String) -> bool:
	var cfg := _config()
	if cfg:
		cfg.grant(dex)
	elif not (_data["owned"] as Dictionary).has(str(dex)):
		(_data["owned"] as Dictionary)[str(dex)] = {"at": _now_ms(), "from": from}
	var base_dex := ShinyCollection.root_of(dex)
	if cfg:
		cfg.grant(base_dex)
	else:
		_grant_root(_data, dex)
	var fresh := ShinyCollection.grant_line(_data, dex, from, _now_ms())
	if fresh:
		# Brilhante novo: a linha volta a jogar com ele, mesmo que antes o jogador tivesse escolhido a versão normal.
		(_data.get("shinyOff", {}) as Dictionary).erase(str(ShinyCollection.root_of(dex)))
	return fresh


## O parceiro de agora (o RunConfig pode ter trocado antes de o save gravar).
func partner_dex() -> int:
	return _partner_dex()


func _partner_dex() -> int:
	var cfg := _config()
	return int(cfg.dex) if cfg else int(_data["partner"])


## `dex` aparece brilhante quando é jogado ou visto? Ponto único da decisão (partida, acampamento, HUD, Pokédex): sim se o jogador
## tem o brilhante da forma e não escolheu a versão normal para a linha (`shinyOff`).
func plays_shiny(dex: int) -> bool:
	return owns_shiny(dex) and not (_data.get("shinyOff", {}) as Dictionary).has(str(ShinyCollection.root_of(dex)))


## O parceiro joga com a versão brilhante? Só vale se ele tem o brilhante da forma atual.
func partner_shiny() -> bool:
	return plays_shiny(_partner_dex())


## Escolhe jogar com o brilhante do parceiro ou com a versão normal (vale para a linha toda). Não grava.
func set_partner_shiny(on: bool) -> void:
	set_plays_shiny(_partner_dex(), on)


## Versão (brilhante ou normal) com que a linha de `dex` aparece. Sem o brilhante, nada muda. Não grava.
func set_plays_shiny(dex: int, on: bool) -> void:
	if not owns_shiny(dex):
		return
	if not (_data.get("shinyOff") is Dictionary):
		_data["shinyOff"] = {}
	var off: Dictionary = _data["shinyOff"]
	if on:
		off.erase(str(ShinyCollection.root_of(dex)))
	else:
		off[str(ShinyCollection.root_of(dex))] = true


## Dá a forma inicial da linha de `dex` a quem só tem a evoluída, com a mesma data e IV.
static func _grant_root(save: Dictionary, dex: int) -> void:
	var owned: Dictionary = save["owned"]
	var base_dex := ShinyCollection.root_of(dex)
	if base_dex == dex or owned.has(str(base_dex)) or not owned.has(str(dex)):
		return
	var entry: Variant = owned[str(dex)]
	var copy: Dictionary = (entry as Dictionary).duplicate(true) if entry is Dictionary else {}
	copy["from"] = copy.get("from", "evo")
	owned[str(base_dex)] = copy


## Tem a skin `id` na forma `dex`?
func owns_skin(dex: int, id: String) -> bool:
	return Skins.owns(_data, dex, id)


## Skin com que `dex` aparece fora da run (acampamento, Pokédex, telas): a escolhida (`skinPick`), se o jogador a tem e se
## ela vale com a versão em uso (a variante do brilhante some quando a linha usa a normal). Ponto único, como plays_shiny.
func plays_skin(dex: int) -> String:
	return Skins.effective(Skins.selected(_data, dex), plays_shiny(dex))


## Skin do parceiro de agora.
func partner_skin() -> String:
	return plays_skin(_partner_dex())


## Escolhe a aparência de `dex` (plano skins-e-shinies-do-web, F3): versão brilhante ou normal (`shinyOff`) e a skin
## ("" = sem skin; `skinPick`), as duas para a linha toda. Recusa o que o jogador não tem (brilhante, skin, ou a
## variante do brilhante na versão normal) sem mudar nada. Não grava: quem chama grava (save_file).
func set_appearance(dex: int, shiny: bool, skin: String) -> bool:
	if shiny and not owns_shiny(dex):
		return false
	if skin != "" and (not Skins.owns(_data, dex, skin) or (Skins.shiny_only(skin) and not shiny)):
		return false
	if owns_shiny(dex):
		set_plays_shiny(dex, shiny)
	# A run começa na forma inicial e evolui: a escolha vale para a linha toda (as formas sem essa skin ficam sem nenhuma).
	for d: int in ShinyCollection.family(dex):
		Skins.select(_data, d, skin if Skins.owns(_data, d, skin) else "")
	return true


## Como se ganha um brilhante no Godot (gacha_roll.gd e shiny_wild.gd).
const SHINY_HOW := "Tire o brilhante no gacha ou derrote um selvagem brilhante numa run."


## Aparências de `dex` para a ficha da Pokédex (plano skins-e-shinies-do-web, F3), na ordem da ficha: normal, brilhante, cada
## skin e a versão brilhante dela, e as variantes do brilhante. Cada uma: {shiny, skin, own, how}. Só entra o que o jogador
## pode ter: sem brilhante possível (legendários, espécie sem folha brilhante) não há versões brilhantes; a variante do
## brilhante só aparece para quem tem o brilhante ou já a tem (o web só a lista com o Pokémon brilhante). `how` explica a
## trancada sem mostrar o desenho.
func appearances(dex: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"shiny": false, "skin": "", "own": true, "how": ""}]
	var lit_ok := ShinyCollection.can_hold(dex)
	var lit := owns_shiny(dex)
	if lit_ok:
		out.append({"shiny": true, "skin": "", "own": lit, "how": "" if lit else SHINY_HOW})
	var variants: Array[Dictionary] = []
	for sk in Skins.of(dex):
		var got := Skins.owns(_data, dex, sk.id)
		var how := Skins.how_text(sk.id)
		if sk.shiny:
			if lit_ok and (lit or got):
				variants.append({"shiny": true, "skin": sk.id, "own": got and lit, "how": how if not got else ("Precisa do brilhante: " + SHINY_HOW)})
			continue
		out.append({"shiny": false, "skin": sk.id, "own": got, "how": "" if got else how})
		if lit_ok:
			var why := ""
			if not got:
				why = how
			elif not lit:
				why = "Precisa do brilhante: " + SHINY_HOW
			out.append({"shiny": true, "skin": sk.id, "own": got and lit, "how": why})
	out.append_array(variants)
	return out


## A aparência que `dex` usa agora: {shiny, skin}.
func appearance(dex: int) -> Dictionary:
	return {"shiny": plays_shiny(dex), "skin": plays_skin(dex)}


## Online, true indica inclusão na fila. Só saved confirma a gravação.
func commit(from: String = "gacha") -> bool:
	pull_from_config(from)
	return save_file()


func save_file() -> bool:
	_data["updated"] = _now_ms()
	if sync != null:
		sync.mark_dirty()
		return true
	if not enabled:
		return false
	var text := JSON.stringify(_data, "\t", false, true)
	var tmp := _side("tmp")
	if not _write_raw(tmp, text):
		push_error("não gravou %s" % tmp)
		return false
	var now := Time.get_ticks_msec()
	if FileAccess.file_exists(path) and now - _last_backup_ms >= BACKUP_EVERY_MS:
		_last_backup_ms = now
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(_side("bak")))
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err != OK:
		push_error("não trocou %s por %s (%d)" % [tmp, path, err])
		return false
	writes += 1
	saved.emit()
	return true


## Fim da run: js/game.js applyPayout. `seconds` é o tempo da run (o `ranked` do web), `bosses`
## os chefes derrotados. Soma estatísticas, moedas e o ticket de quem passou de 60 s, grava e
## devolve o resumo para o painel de resultado. `ally_coin_mul`: Vínculo da Fortuna dos companheiros (AllyBonus.coins;
## ally-traits.js apply: pl.coinMul *= 1 + v, que entra no coinMul do snapshot).
## `mode_coin_mul` e `run_tickets`: da dificuldade (data/difficulty.json reward.coins e reward.run_tickets; plano
## dificuldades). Os padrões (1 e 1) são os de antes, para quem chama sem run (testes).
func record_run(seconds: float, level: int, kills: int, bosses: int, pickup_coins := 0, ally_coin_mul := 1.0, mode_coin_mul := 1.0, run_tickets := 1) -> Dictionary:
	var ranked := int(seconds)
	# Treinador: "Arranque" entra como moedas pegas na run; "Fortuna" multiplica o total
	# (game.js: recogidas = pl.coins, que começa com startCoins; coins = round(soma · coinMul)).
	var coin_mul := 1.0
	var start := 0
	var up := get_node_or_null("/root/Upgrades")
	var cfg_dex := int(_config().dex) if _config() else STARTER_DEX
	if up:
		var p: RefCounted = up.call("perks_for", cfg_dex)
		coin_mul = p.coin_mul * float(up.get("run_held_coin"))
		start = p.start_coins
	coin_mul *= Traits.coin # Emblema da Fortuna (traits.js apply: pl.coinMul)
	coin_mul *= ally_coin_mul
	coin_mul *= mode_coin_mul
	var parts := {
		"time": int(floor(float(ranked) / Balance.payout_seconds_per_coin)),
		"kills": int(floor(float(kills) * Balance.payout_coins_per_kill)),
		"bosses": bosses * Balance.payout_coins_per_boss,
		"start": start,
		"pickup": pickup_coins,
	}
	var earned := int(round(float(int(parts["time"]) + int(parts["kills"]) + int(parts["bosses"]) + start + pickup_coins) * coin_mul))
	var stats: Dictionary = _data["stats"]
	var record := ranked > int(stats.get("bestTime", 0))
	stats["runs"] = int(stats.get("runs", 0)) + 1
	stats["totalKills"] = int(stats.get("totalKills", 0)) + kills
	stats["bestTime"] = maxi(int(stats.get("bestTime", 0)), ranked)
	stats["bestLevel"] = maxi(int(stats.get("bestLevel", 0)), level)
	stats["coinsEarned"] = int(stats.get("coinsEarned", 0)) + earned
	_data["coins"] = coins() + earned
	var ticket := 0
	var cfg := _config()
	if float(ranked) > Balance.payout_ticket_after and cfg and run_tickets > 0:
		# Direto no RunConfig, sem o sinal: o commit logo abaixo já grava.
		cfg.tickets += run_tickets
		ticket = run_tickets
	commit("gacha")
	return {"coins": earned, "parts": parts, "record": record, "ticket": ticket, "total_coins": coins()}


## Começa do zero na memória (cena de estresse, testes): RunConfig com os padrões, sem disco.
func use_memory_defaults() -> void:
	enabled = false
	_data = _memory_save()
	apply_to_config()


## Save só na memória: `created` 0, para o que sai dele (naturezas, Natures.rolled) não mudar com a hora do teste.
static func _memory_save() -> Dictionary:
	var out := new_save()
	out["created"] = 0
	return out


## Caminho irmão: save.json → save.bak.json, save.tmp.json, save.bad.json.
func _side(kind: String) -> String:
	return path.get_basename() + "." + kind + "." + path.get_extension()


func _config() -> Node:
	return get_node_or_null("/root/RunConfig")


## JSON.parse_string imprime erro a cada arquivo ruim; aqui o arquivo ruim é esperado e tratado.
static func _parse(text: String) -> Variant:
	if text == "":
		return null
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


static func _read(file: String) -> String:
	if not FileAccess.file_exists(file):
		return ""
	return FileAccess.get_file_as_string(file)


static func _write_raw(file: String, text: String) -> bool:
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true


## O JSON do Godot lê todo número como float; inteiros voltam a ser int para o arquivo regravado
## sair igual ao do web (sem "500.0" nem notação científica em datas).
static func _normalize(value: Variant) -> Variant:
	if value is float and is_equal_approx(value, round(value)) and absf(value) < 9.0e15:
		return int(value)
	if value is Dictionary:
		var out := {}
		for key in (value as Dictionary).keys():
			out[key] = _normalize(value[key])
		return out
	if value is Array:
		var arr := []
		for item in value:
			arr.append(_normalize(item))
		return arr
	return value


static func _now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)
