class_name KeyItems
extends RefCounted

## Itens-chave dos mapas secretos (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, seção 5; dados em
## data/key_items.json). O item vale na hora em que é achado, mesmo que a run seja perdida, e fica em
## `save.key_items = {id: {at}}`. As consultas recebem o save; só `find` mexe na run e grava.

const PATH := "res://data/key_items.json"
const SAVE_KEY := "key_items"
## Runs no local de origem sem achar o item, com o boato: `stats["clue_<id>"]`.
const CLUE_PREFIX := "clue_"

class Item:
	var id := ""
	var name := ""
	var text := ""
	var source := ""
	var opens := ""
	var needs_sites: Array[String] = []
	var min_s := 0.0
	var rumor_after: Array[String] = []
	var rumor := ""
	var rumor_clear := ""
	## A vitória no local de origem o entrega (as penas das aves): sem boato, sem destino e sem peça no chão.
	var on_win := false
	## Item enterrado (KeySpot): tile fixo no local de origem, raio do brilho, raio do anel e s para cavar. dig_s 0 = não tem.
	var spot_tile := Vector2i.ZERO
	var glow_r := 0.0
	var ring := 0.0
	var dig_s := 0.0
	## Redemoinho (TideWhirl): segundos em que abre (vazio = não tem), quanto dura, distância do jogador e raio da margem.
	var whirl_at := PackedFloat32Array()
	var whirl_open_s := 0.0
	var whirl_dist := Vector2.ZERO
	var whirl_ring := 0.0


static var items: Array[Item] = []
static var clear_after_runs := 3
static var _by_id: Dictionary = {}
## Boato do mapa-múndi com todos os itens de `hint_needs` (as três penas): texto e a geração do marcador.
static var hint_needs: Array[String] = []
static var hint_text := ""
static var hint_gen := 0


static func ensure() -> void:
	if not items.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		push_error("key_items.json ilegível")
		return
	clear_after_runs = int(parsed["clear_after_runs"])
	for s in parsed["hint"]["needs"]:
		hint_needs.append(str(s))
	hint_text = str(parsed["hint"]["text"])
	hint_gen = int(parsed["hint"]["gen"])
	for d: Dictionary in parsed["items"]:
		var it := Item.new()
		it.id = str(d["id"])
		it.name = str(d["name"])
		it.text = str(d["text"])
		it.source = str(d["source"])
		it.on_win = bool(d.get("on_win", false))
		it.opens = str(d.get("opens", ""))
		for s in d.get("needs_sites", []):
			it.needs_sites.append(str(s))
		it.min_s = float(d.get("min_s", 0))
		for s in d.get("rumor_after", []):
			it.rumor_after.append(str(s))
		it.rumor = str(d.get("rumor", ""))
		it.rumor_clear = str(d.get("rumor_clear", ""))
		if d.has("spot"):
			var sp: Dictionary = d["spot"]
			it.spot_tile = Vector2i(int(sp["tile"][0]), int(sp["tile"][1]))
			it.glow_r = float(sp["glow_r"])
			it.ring = float(sp["ring"])
			it.dig_s = float(sp["dig_s"])
		if d.has("whirl"):
			var wh: Dictionary = d["whirl"]
			for s in wh["at"]:
				it.whirl_at.append(float(s))
			it.whirl_open_s = float(wh["open_s"])
			it.whirl_dist = Vector2(float(wh["dist"][0]), float(wh["dist"][1]))
			it.whirl_ring = float(wh["ring"])
		items.append(it)
		_by_id[it.id] = it


static func of(id: String) -> Item:
	ensure()
	return _by_id.get(id) as Item


# ---------------------------------------------------------------- progresso (save)

## Garante o formato. Item que este build não conhece fica (um save mais novo não perde progresso).
static func sanitize(save: Dictionary) -> void:
	if not (save.get(SAVE_KEY) is Dictionary):
		save[SAVE_KEY] = {}
	var all: Dictionary = save[SAVE_KEY]
	for id in all.keys():
		if not (all[id] is Dictionary):
			all.erase(id)
			continue
		(all[id] as Dictionary)["at"] = int((all[id] as Dictionary).get("at", 0))


static func has(save: Dictionary, id: String) -> bool:
	return save.get(SAVE_KEY) is Dictionary and (save[SAVE_KEY] as Dictionary).has(id)


static func rumor_heard(save: Dictionary, it: Item) -> bool:
	for s in it.rumor_after:
		if Regions.site_won(save, s):
			return true
	return false


static func clue_runs(save: Dictionary, it: Item) -> int:
	return int((save.get("stats", {}) as Dictionary).get(CLUE_PREFIX + it.id, 0))


## A pista do item para este save: "" sem boato; enigmática; ou direta depois de `clear_after_runs` runs sem achar.
static func rumor_text(save: Dictionary, it: Item) -> String:
	if not rumor_heard(save, it):
		return ""
	return it.rumor_clear if clue_runs(save, it) >= clear_after_runs else it.rumor


## O item pode ser achado agora: ainda não é do jogador, a run é no local de origem, passou do tempo mínimo e os
## locais que ele exige foram vencidos. O boato não é exigido (achar por acaso vale). O servidor confere o mesmo.
static func can_find(save: Dictionary, id: String, site_id: String, t: float) -> bool:
	var it := of(id)
	if it == null or it.on_win or has(save, id) or site_id != it.source or t < it.min_s:
		return false
	for s in it.needs_sites:
		if not Regions.site_won(save, s):
			return false
	return true


## Põe o item no save (não grava em disco). False se ele já era do jogador ou não existe.
static func grant(save: Dictionary, id: String, now_ms: int) -> bool:
	if of(id) == null or has(save, id):
		return false
	if not (save.get(SAVE_KEY) is Dictionary):
		save[SAVE_KEY] = {}
	(save[SAVE_KEY] as Dictionary)[id] = {"at": now_ms}
	return true


## Itens que a vitória em `site_id` entrega e o jogador ainda não tem (não grava em disco). `at`: a data do local vencido,
## a mesma que o servidor usa.
static func grant_win(save: Dictionary, site_id: String, at: int) -> Array[String]:
	ensure()
	var out: Array[String] = []
	for it in items:
		if it.on_win and it.source == site_id and grant(save, it.id, at):
			out.append(it.id)
	return out


## Boato do mapa-múndi: "" enquanto falta algum item.
static func world_hint(save: Dictionary) -> String:
	ensure()
	for id in hint_needs:
		if not has(save, id):
			return ""
	return hint_text


## Fim de uma run no local `site_id` com `t` segundos: conta a tentativa de cada item daqui que tinha boato e não foi achado.
static func note_run(save: Dictionary, site_id: String, t: float) -> void:
	ensure()
	for it in items:
		if it.source == site_id and t >= it.min_s and not has(save, it.id) and rumor_heard(save, it):
			var stats: Dictionary = save["stats"]
			stats[CLUE_PREFIX + it.id] = clue_runs(save, it) + 1


## A primeira vitória em `site_id` acabou de liberar algum boato que ainda serve.
static func rumor_from(save: Dictionary, site_id: String) -> bool:
	ensure()
	for it in items:
		if not it.rumor_after.has(site_id) or has(save, it.id):
			continue
		var before := false
		for s in it.rumor_after:
			before = before or (s != site_id and Regions.site_won(save, s))
		if not before:
			return true
	return false


# ---------------------------------------------------------------- na run

## can_find com o save e a run atuais.
static func available(tree: SceneTree, id: String) -> bool:
	var save := tree.root.get_node_or_null("SaveGame")
	var cfg := tree.root.get_node_or_null("RunConfig")
	var run := tree.get_first_node_in_group("run")
	if save == null or cfg == null or run == null:
		return false
	return can_find(save.call("data"), id, str(cfg.get("site")), float(run.get("time")))


## Deixa o item no chão em `at` (um de cada por vez; ele fica até o fim da run).
static func drop(tree: SceneTree, id: String, at: Vector2) -> Node2D:
	var host := tree.get_first_node_in_group("world")
	if host == null or not available(tree, id):
		return null
	for n in tree.get_nodes_in_group("key_item"):
		if str(n.get("key_id")) == id and not n.is_queued_for_deletion():
			return n as Node2D
	var p := Node2D.new()
	# load e não preload: pickups.gd usa os autoloads, e esta classe é lida antes deles (Regions, SaveGame.migrate).
	p.set_script(load("res://scripts/pickups.gd"))
	p.set("key_id", id)
	host.add_child(p)
	p.global_position = at
	p.call("setup", "key")
	p.add_to_group("key_item")
	return p


## O jogador achou o item: entra no save, avisa o servidor, grava e anuncia. A run segue sem pausa.
static func find(tree: SceneTree, id: String) -> bool:
	if not available(tree, id):
		return false
	var save := tree.root.get_node("SaveGame")
	if not grant(save.call("data"), id, int(Time.get_unix_time_from_system() * 1000.0)):
		return false
	save.call("economy_event", {"kind": "key", "id": id})
	save.call("commit", "key_item")
	var run := tree.get_first_node_in_group("run")
	(run.get("found_keys") as Array[String]).append(id)
	run.call("announce", "%s! Algo mudou no mapa de Kanto" % of(id).name, 4.0, "shiny")
	return true
