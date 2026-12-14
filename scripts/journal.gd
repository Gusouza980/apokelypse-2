extends Node

## Diário: missões diárias e semanais e conquistas (plano docs/plans/2026-11-29-diario-missoes.md),
## como js/systems/progress.js. Modelos em data/missions.json e data/achievements.json; estado
## no save do SaveGame (missions, ach, stats, legends) com as chaves do web.
## O sorteio usa o mesmo gerador do web (FNV-1a + mulberry32), então a mesma semente sorteia as
## mesmas missões, exceto quando o web cairia numa missão que o port não sabe avançar.

## Missão concluída ou conquista ganha (para os avisos): título e linha de baixo.
signal notice(title: String, sub: String)

const U32 := 0xFFFFFFFF
const CampMenu := preload("res://scripts/camp_menu.gd")

var types: Array[String] = []
var _daily: Array = []
var _weekly: Array = []
var _by: Dictionary = {}
var _mission_port: Dictionary = {}
var _ach: Array = []
var _ach_port: Dictionary = {}
var cats: Array = []
var _dex_total := 0
## Tipos de cada espécie como índices em `types` (-1 = sem segundo tipo), lidos uma vez.
var _dex_types: Dictionary = {}

# Contadores da run (T2): abates contados no laço quente sem alocar; vão para as missões no
# máximo uma vez por segundo (como o checkAch do web durante a horda).
const FLUSH_EVERY := 1.0
var _kill_total := 0
var _kill_by_type := PackedInt32Array()
var _boss_new := 0
var _flush_t := 0.0

# Avisos na tela (progress.js notify/showNext): fila, 2,8 s cada.
const NOTICE_TIME := 2.8
var _toast_layer: CanvasLayer
var _toast_title: Label
var _toast_sub: Label
var _toast_icon: TextureRect ## ícone opcional (megapedra achada, plano megaevolucao M4)
var _toast_box: StyleBoxFlat
var _toast_queue: Array[PackedStringArray] = []
var _toast_left := 0.0
var _toast_held := false ## fim de run: avisos guardados (a fila e o tempo param) até sair da cena
## Dia fixo para testes ("" = hoje, pelo relógio local).
var today_override := ""


func _init() -> void:
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions.json"))
	if m is Dictionary:
		for t in m["types"]:
			types.append(str(t))
		_daily = m["daily"]
		_weekly = m["weekly"]
		for row in _daily + _weekly:
			_by[str(row["id"])] = row
		for id in m["port"]:
			_mission_port[str(id)] = true
	var a: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/achievements.json"))
	if a is Dictionary:
		_ach = a["list"]
		cats = a["cats"]
		for id in a["port"]:
			_ach_port[str(id)] = true
	var dex: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	if dex is Array:
		_dex_total = (dex as Array).size()
		for entry in dex:
			var tl: Array = (entry as Dictionary).get("types", [])
			var first := types.find(str(tl[0])) if tl.size() > 0 else -1
			var second := types.find(str(tl[1])) if tl.size() > 1 else -1
			_dex_types[int(entry["dex"])] = Vector2i(first, second)
	_kill_by_type.resize(types.size())
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_toast()
	notice.connect(_queue_toast)


func _process(delta: float) -> void:
	if _kill_total > 0:
		_flush_t += delta
		if _flush_t >= FLUSH_EVERY:
			flush()
	if _toast_left > 0.0 and not _toast_held:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_next_toast()


# ---------------------------------------------------------------- eventos da run (T2)

## Tipos da espécie como índices em `types` (x, y; -1 = nenhum).
func dex_types(dex: int) -> Vector2i:
	return _dex_types.get(dex, Vector2i(-1, -1))


## Começo da run: zera os contadores pendentes.
func begin_run() -> void:
	_kill_total = 0
	_kill_by_type.fill(0)
	_boss_new = 0
	_flush_t = 0.0


## Um inimigo caiu (progress.js kill). Chamado por abate no laço da horda: só inteiros, sem
## alocar. Chefe e lendário vão para as missões na hora, como no web.
func note_kill(type_a: int, type_b: int, boss: bool, legend_dex: int) -> void:
	_kill_total += 1
	if type_a >= 0:
		_kill_by_type[type_a] += 1
	if type_b >= 0 and type_b != type_a:
		_kill_by_type[type_b] += 1
	if boss:
		_boss_new += 1
	if legend_dex > 0:
		var legends: Dictionary = _data().get("legends", {})
		if not legends.has(str(legend_dex)):
			legends[str(legend_dex)] = int(Time.get_unix_time_from_system() * 1000.0)
			_data()["legends"] = legends
	if boss or legend_dex > 0:
		flush()


## Leva os abates pendentes às missões (`kill`: total, chefes ou do tipo sorteado), soma
## stats.bossesTotal e confere as conquistas.
func flush() -> void:
	_flush_t = 0.0
	if _kill_total == 0 and _boss_new == 0:
		return
	var mm := ensure()
	for list: Array in [mm["daily"], mm["weekly"]]:
		for m: Dictionary in list:
			var def: Dictionary = _by.get(str(m["id"]), {})
			if str(def.get("ev", "")) != "kill" or bool(m["claimed"]) or is_done(m):
				continue
			var add := _kill_total
			match str(def.get("match", "")):
				"boss":
					add = _boss_new
				"type":
					add = _kill_by_type[types.find(str(m["param"]))]
			if add <= 0:
				continue
			m["prog"] = int(m["prog"]) + add
			if is_done(m) and not bool(m["told"]):
				m["told"] = true
				notice.emit("Missão concluída: " + text_of(m), "Pegue o prêmio no Diário")
	if _boss_new > 0:
		var stats: Dictionary = _data()["stats"]
		stats["bossesTotal"] = int(stats.get("bossesTotal", 0)) + _boss_new
	_kill_total = 0
	_kill_by_type.fill(0)
	_boss_new = 0
	check_achievements()


## Luta de fenda vencida (progress.js event 'rift').
func note_rift() -> void:
	var stats: Dictionary = _data()["stats"]
	stats["riftWins"] = int(stats.get("riftWins", 0)) + 1
	advance("rift", {})
	check_achievements()


## Baú com cadeado aberto (progress.js event 'chest'; world.js destroyProp). Só avança missões.
func note_chest() -> void:
	advance("chest", {})


## Objeto equipável encontrado (progress.js event 'item').
func note_item() -> void:
	advance("item", {})


## Golpe evoluído (progress.js event 'evolve').
func note_evolve(move_id: String) -> void:
	var save := _data()
	var stats: Dictionary = save["stats"]
	stats["evolutions"] = int(stats.get("evolutions", 0)) + 1
	if not (save.get("evoMoves") is Dictionary):
		save["evoMoves"] = {}
	if not (save["evoMoves"] as Dictionary).has(move_id):
		save["evoMoves"][move_id] = int(Time.get_unix_time_from_system() * 1000.0)
	advance("evolve", {})
	check_achievements()


## Fim da run (progress.js event 'runEnd'): depois do pagamento, que já somou as estatísticas.
func run_end(seconds: float, level: int, coins: int, partner_types: Array) -> void:
	flush()
	advance("runEnd", {"minutes": int(floor(seconds / 60.0)), "level": level, "coins": coins, "types": partner_types})
	check_achievements()
	_save_now()


# ---------------------------------------------------------------- gerador do web

## js/systems/progress.js rng(seedStr): FNV-1a de 32 bits e depois um passo tipo mulberry32.
## No JS, `h` cresce como double (h += 0x6D2B79F5 sem |0) e as operações de bit o levam a int32;
## aqui tudo fica em uint32 com máscara, o que dá os mesmos bits.
class WebRng:
	extends RefCounted
	const U32 := 0xFFFFFFFF
	var h := 0

	func _init(seed_text: String) -> void:
		var x := 2166136261
		for i in seed_text.length():
			x = (x ^ seed_text.unicode_at(i)) & U32
			x = WebRng.imul(x, 16777619)
		h = x

	func next() -> float:
		h += 0x6D2B79F5
		var t := h & U32
		t = WebRng.imul(t ^ (t >> 15), t | 1)
		t = (t ^ ((t + WebRng.imul(t ^ (t >> 7), t | 61)) & U32)) & U32
		return float((t ^ (t >> 14)) & U32) / 4294967296.0

	## Math.imul em uint32: produto de 32 bits sem estourar o int64 do GDScript.
	static func imul(a: int, b: int) -> int:
		a &= U32
		b &= U32
		var al := a & 0xFFFF
		var ah := a >> 16
		var bl := b & 0xFFFF
		var bh := b >> 16
		return (al * bl + (((ah * bl + al * bh) & 0xFFFF) << 16)) & U32


## progress.js make(def, r): meta sorteada e, se `param: 'type'`, um tipo.
func _make(def: Dictionary, r: WebRng) -> Dictionary:
	var goals: Array = def["goals"]
	var goal := int(goals[int(floor(r.next() * goals.size()))])
	var param: Variant = null
	if str(def.get("param", "")) == "type":
		param = types[int(floor(r.next() * types.size()))]
	return {"id": def["id"], "goal": goal, "param": param, "prog": 0, "claimed": false, "told": false}


## progress.js pickSet: tira `n` modelos sem repetir. Modelo que o port não avança é descartado
## sem gastar sorteio de meta, e o laço segue (desvio documentado no plano).
func pick_set(defs: Array, n: int, r: WebRng, avoid: Array = []) -> Array:
	var pool: Array = []
	for d in defs:
		if not avoid.has(d["id"]):
			pool.append(d)
	var out: Array = []
	while out.size() < n and not pool.is_empty():
		var def: Dictionary = pool.pop_at(int(floor(r.next() * pool.size())))
		if not _mission_port.has(str(def["id"])):
			continue
		out.append(_make(def, r))
	return out


# ---------------------------------------------------------------- períodos

## ranking.js periodIds: no online o período segue Brasília, igual à loja e ao servidor.
func period_ids() -> Dictionary:
	var date: Dictionary
	if today_override != "":
		var p := today_override.split("-")
		date = {"year": int(p[0]), "month": int(p[1]), "day": int(p[2])}
	elif get_node("/root/SaveGame").get("sync") != null:
		KecleonShop.ensure()
		date = Time.get_date_dict_from_unix_time(int(Time.get_unix_time_from_system()) + KecleonShop.utc_offset_hours * 3600)
	else:
		date = Time.get_date_dict_from_system()
	var y := int(date["year"])
	var m := int(date["month"])
	var d := int(date["day"])
	var week := iso_week(y, m, d)
	return {"d": "d%04d%02d%02d" % [y, m, d], "w": "w%04d-%02d" % [week.x, week.y]}


## Semana ISO 8601 (ano da semana, número): a quinta-feira da semana decide o ano.
static func iso_week(y: int, m: int, d: int) -> Vector2i:
	var unix := Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d, "hour": 12})
	var weekday := int(Time.get_datetime_dict_from_unix_time(unix)["weekday"]) ## 0 = domingo
	var iso_day := 7 if weekday == 0 else weekday
	var thursday := unix + (4 - iso_day) * 86400
	var th := Time.get_datetime_dict_from_unix_time(thursday)
	var jan1 := Time.get_unix_time_from_datetime_dict({"year": int(th["year"]), "month": 1, "day": 1, "hour": 12})
	return Vector2i(int(th["year"]), int((thursday - jan1) / 86400 / 7) + 1)


# ---------------------------------------------------------------- missões

## progress.js ensure: sorteia as do dia e as da semana quando o período muda.
func ensure() -> Dictionary:
	var save := _data()
	var ids := period_ids()
	var key := str(int(save.get("created", 0)))
	if not (save.get("missions") is Dictionary):
		save["missions"] = {}
	var mm: Dictionary = save["missions"]
	if str(mm.get("day", "")) != str(ids["d"]):
		mm["day"] = ids["d"]
		mm["rerolled"] = false
		mm["daily"] = pick_set(_daily, 3, WebRng.new(str(ids["d"]) + key))
	if str(mm.get("week", "")) != str(ids["w"]):
		mm["week"] = ids["w"]
		mm["weekly"] = pick_set(_weekly, 2, WebRng.new(str(ids["w"]) + key))
	return mm


func daily() -> Array:
	return ensure()["daily"]


func weekly() -> Array:
	return ensure()["weekly"]


func is_done(m: Dictionary) -> bool:
	return int(m["prog"]) >= int(m["goal"])


func text_of(m: Dictionary) -> String:
	var def: Dictionary = _by.get(str(m["id"]), {})
	var goal := int(m["goal"])
	if goal == 1 and def.has("text_one"):
		return str(def["text_one"])
	var tname := ""
	if m["param"] != null:
		tname = CampMenu.type_name(str(m["param"]))
	return str(def.get("text", "")).replace("{n}", _thousands(goal)).replace("{t}", tname)


func reward_of(m: Dictionary) -> Dictionary:
	return _by.get(str(m["id"]), {}).get("reward", {})


## progress.js advance: soma (ou guarda o maior, com mode 'max') nas missões que casam.
## `data`: types (Array de tipos), boss, value (minutos/nível/moedas), daily, count (quantos eventos).
func advance(kind: String, data: Dictionary) -> void:
	var mm := ensure()
	for list: Array in [mm["daily"], mm["weekly"]]:
		for m: Dictionary in list:
			if bool(m["claimed"]) or is_done(m):
				continue
			var def: Dictionary = _by.get(str(m["id"]), {})
			if str(def.get("ev", "")) != kind:
				continue
			var match_kind := str(def.get("match", ""))
			if match_kind == "boss" and not bool(data.get("boss", false)):
				continue
			if match_kind == "daily" and not bool(data.get("daily", false)):
				continue
			if match_kind == "type" and not (data.get("types", []) as Array).has(m["param"]):
				continue
			var v := int(data.get("count", 1))
			if def.has("value"):
				v = int(data.get(str(def["value"]), 0))
			if str(def.get("mode", "")) == "max":
				m["prog"] = maxi(int(m["prog"]), v)
			else:
				m["prog"] = int(m["prog"]) + v
			if is_done(m) and not bool(m["told"]):
				m["told"] = true
				notice.emit("Missão concluída: " + text_of(m), "Pegue o prêmio no Diário")


## progress.js claim: paga o prêmio, conta missionsDone e avança a semanal de diárias.
func claim(m: Dictionary, is_weekly: bool) -> bool:
	if bool(m["claimed"]) or not is_done(m):
		return false
	m["claimed"] = true
	get_node("/root/SaveGame").call("economy_event", {"kind":"mission","id":m["id"],"weekly":is_weekly})
	_grant(reward_of(m))
	var stats: Dictionary = _data()["stats"]
	stats["missionsDone"] = int(stats.get("missionsDone", 0)) + 1
	advance("missionDone", {"daily": not is_weekly})
	check_achievements()
	_save_now()
	return true


## progress.js reroll: troca uma diária não pega, uma vez por dia, por outra que não está na lista.
func reroll(index: int) -> bool:
	var mm := ensure()
	var list: Array = mm["daily"]
	if bool(mm.get("rerolled", false)) or index < 0 or index >= list.size() or bool(list[index]["claimed"]):
		return false
	var avoid: Array = []
	for m in list:
		avoid.append(m["id"])
	# O web usa Date.now() na semente da troca; aqui, o momento também (a troca é do jogador).
	var fresh := pick_set(_daily, 1, WebRng.new(str(mm["day"]) + "cambio" + str(Time.get_ticks_usec())), avoid)
	if fresh.is_empty():
		return false
	list[index] = fresh[0]
	mm["rerolled"] = true
	_save_now()
	return true


## Prêmios de missões esperando para ser pegos (o aviso da aba).
func pending() -> int:
	var n := 0
	var mm := ensure()
	for list: Array in [mm["daily"], mm["weekly"]]:
		for m: Dictionary in list:
			if is_done(m) and not bool(m["claimed"]):
				n += 1
	return n


# ---------------------------------------------------------------- conquistas

func achievements() -> Array:
	var out: Array = []
	for a in _ach:
		if _ach_port.has(str(a["id"])):
			out.append(a)
	return out


func ach_goal(a: Dictionary) -> int:
	var g: Variant = a["goal"]
	if str(g) == "dex_total":
		return _dex_total
	return int(g)


## achievements.js value(save): progresso atual de uma conquista.
func ach_value(a: Dictionary) -> int:
	var save := _data()
	var spec: Dictionary = a["value"]
	var key := str(spec.get("key", ""))
	match str(spec["kind"]):
		"owned":
			return (save.get("owned", {}) as Dictionary).size()
		"shinies":
			return (save.get("shiny", {}) as Dictionary).size()
		"legends":
			return (save.get("legends", {}) as Dictionary).size()
		"stat":
			return int((save.get("stats", {}) as Dictionary).get(key, 0))
		"stat_minutes":
			return int(floor(float((save.get("stats", {}) as Dictionary).get(key, 0)) / 60.0))
		"count":
			return (save.get(key, {}) as Dictionary).size()
	return 0


func has_ach(id: String) -> bool:
	return (_data().get("ach", {}) as Dictionary).has(id)


## progress.js checkAch: dá as conquistas atingidas, uma vez, com o prêmio. Devolve quantas.
func check_achievements() -> int:
	var save := _data()
	if not (save.get("ach") is Dictionary):
		save["ach"] = {}
	var got := 0
	for a: Dictionary in achievements():
		var id := str(a["id"])
		if (save["ach"] as Dictionary).has(id) or ach_value(a) < ach_goal(a):
			continue
		save["ach"][id] = int(Time.get_unix_time_from_system() * 1000.0)
		get_node("/root/SaveGame").call("economy_event", {"kind":"achievement","id":id})
		_grant(a["reward"])
		got += 1
		var sub := "Novo título: " + str(a["title"]) if a.has("title") else str(a["desc"])
		notice.emit("Conquista: " + str(a["name"]), sub)
	if got > 0:
		_save_now()
	return got


# ---------------------------------------------------------------- avisos

func _build_toast() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "AvisosDiario"
	_toast_layer.layer = 95
	_toast_layer.visible = false
	add_child(_toast_layer)
	var box := PanelContainer.new()
	# Abaixo da barra de abas (64 px) e à esquerda do painel da aba (que começa em x 824).
	box.position = Vector2(170, 72)
	box.custom_minimum_size = Vector2(480, 0)
	var style := StyleBoxFlat.new()
	_toast_box = style
	style.bg_color = Color(0.09, 0.07, 0.05, 0.94)
	style.border_color = Color("ffd23f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	_toast_icon = TextureRect.new()
	_toast_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_toast_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_toast_icon.custom_minimum_size = Vector2(30, 30)
	_toast_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toast_icon.visible = false
	line.add_child(_toast_icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(col)
	_toast_title = Label.new()
	_toast_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_title.add_theme_font_override("font", load("res://assets/fonts/Silkscreen-Bold.ttf"))
	_toast_title.add_theme_font_size_override("font_size", 13)
	_toast_title.add_theme_color_override("font_color", Color("ffd23f"))
	col.add_child(_toast_title)
	_toast_sub = Label.new()
	_toast_sub.add_theme_font_size_override("font_size", 13)
	_toast_sub.add_theme_color_override("font_color", Color("f4ecd8"))
	col.add_child(_toast_sub)


func _queue_toast(title: String, sub: String) -> void:
	Sfx.ui(Sfx.LEVELUP) # missão concluída / conquista (plano 2026-12-10-correcoes-pos-release, item 8)
	_toast_queue.append(PackedStringArray([title, sub, "", ""]))
	if _toast_left <= 0.0:
		_next_toast()


## Aviso com ícone e cor de destaque (título e borda), na mesma fila dos avisos do diário: a megapedra achada na run
## (plano 2026-12-08-megaevolucao, M4) usa o ícone da pedra e a cor da raridade. `icon_path` é um arquivo ou
## "ui:<nome>" para um ícone procedural de UiIcons (o clima, plano 2026-12-08-clima W3).
func toast_item(title: String, sub: String, icon_path: String, accent: Color) -> void:
	_toast_queue.append(PackedStringArray([title, sub, icon_path, accent.to_html(false)]))
	if _toast_left <= 0.0:
		_next_toast()


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_layer.visible = false
		_toast_left = 0.0
		return
	var n: PackedStringArray = _toast_queue.pop_front()
	_toast_title.text = n[0]
	_toast_sub.text = n[1]
	var accent := Color(n[3]) if n.size() > 3 and n[3] != "" else Color("ffd23f")
	_toast_title.add_theme_color_override("font_color", accent)
	_toast_box.border_color = accent
	var icon := n[2] if n.size() > 2 else ""
	if icon.begins_with("ui:"):
		_toast_icon.texture = UiIcons.stat_icon(icon.substr(3)) # ícone procedural (UiIcons), ex.: "ui:wx_rain"
	else:
		_toast_icon.texture = load(icon) as Texture2D if icon != "" and ResourceLoader.exists(icon) else null
	_toast_icon.visible = _toast_icon.texture != null
	_toast_sub.visible = n[1] != ""
	_toast_layer.visible = not _toast_held
	_toast_left = NOTICE_TIME


## Fim de run (RunDirector.hide_for_end): o aviso some e a fila espera, sem perder tempo; `false` (ao sair da cena)
## mostra o que ficou guardado, já no acampamento ou na run nova.
func hold_toasts(on: bool) -> void:
	_toast_held = on
	_toast_layer.visible = not on and _toast_left > 0.0


## Aviso na tela agora (testes e telas que querem saber).
func toast_text() -> String:
	return _toast_title.text if _toast_layer.visible else ""


# ---------------------------------------------------------------- apoio

func _grant(reward: Dictionary) -> void:
	var save := _data()
	save["coins"] = int(save.get("coins", 0)) + int(reward.get("coins", 0))
	var cfg := get_node_or_null("/root/RunConfig")
	# Tickets vivem no RunConfig durante o jogo; o SaveGame copia de lá ao gravar.
	if cfg:
		cfg.tickets += int(reward.get("t1", 0))
		cfg.tickets_ten += int(reward.get("t10", 0))


func _save_now() -> void:
	var save := get_node_or_null("/root/SaveGame")
	if save:
		save.call("commit", "gacha")


func _data() -> Dictionary:
	var save := get_node_or_null("/root/SaveGame")
	return save.call("data") if save else {}


static func _thousands(n: int) -> String:
	return CampMenu._thousands(n)


static func reward_text(r: Dictionary) -> String:
	var parts: Array[String] = []
	if int(r.get("t10", 0)) > 0:
		parts.append("%d ticket ×10" % int(r["t10"]))
	if int(r.get("t1", 0)) > 0:
		parts.append("%d tickets" % int(r["t1"]))
	if int(r.get("coins", 0)) > 0:
		parts.append("%s moedas" % _thousands(int(r["coins"])))
	return " · ".join(parts)
