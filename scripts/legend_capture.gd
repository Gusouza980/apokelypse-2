class_name LegendCapture
extends Node

## Captura de lendários (plano 2026-12-09-captura-de-lendarios; web js/systems/rift.js captureRate, tryCapture,
## captureOne). Ao vencer o lendário da fenda, rola a Pokébola: chance = min(teto, base + Caçador de fendas) + Isca
## Dourada; Master Ball (escolha antes da tirada) garante. O resultado é decidido aqui, com o RNG `Rng.legend`, e a cena
## da Pokébola (capture_cine.gd, `kind = "legend"`) só o encena. A captura entra em `AllyTeam.caught` (como a de um
## companheiro, sem time) e vai para a coleção no fim da run (`AllyTeam.settle`).
##
## Peça única: um nó por vitória, filho da fenda, criado em `rift_system._win` e liberado ao terminar. A árvore fica
## pausada (RunDirector "capture") da escolha da Master Ball até o jogador confirmar o resultado.

signal finished(captured: bool)

const PATH := "res://data/legend_capture.json"

static var _cfg: Dictionary = {}

var dex := 0
var mon_name := ""
var meta: AllyMeta
var chance_used := 0.0
var master_used := false
var _run: Node
var _prompt: Node
var _cine: Node
var _started := false
var _done := false


static func data() -> Dictionary:
	if _cfg.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_cfg = parsed
		else:
			push_error("LegendCapture: não leu %s" % PATH)
	return _cfg


## Caçador de fendas: chance somada por nível (trainer.js legCapture).
static func per_level() -> float:
	return float(data().get("legcap_per_level", 0.05))


## rift.js captureRate: min(teto, base + Caçador de fendas) + Isca Dourada (fora do teto).
static func chance(legcap_bonus: float, lure_bonus: float) -> float:
	var d := data()
	return minf(float(d["cap"]), float(d["base"]) + legcap_bonus) + lure_bonus


## Rola a Pokébola: {success, shakes}. Garantida (Master Ball) acerta sem gastar o RNG; a falha balança 1, 2 ou 3 vezes
## (34/33/33, rift.js cineFailShake); o sucesso sempre 3.
static func roll(rng: RandomNumberGenerator, p: float, guaranteed: bool) -> Dictionary:
	var success := guaranteed or rng.randf() < p
	var shakes := 3
	if not success:
		shakes = 1 + AllyRoll.pick_weighted(PackedFloat32Array(data()["fail_shake_weights"]), rng)
	return {"success": success, "shakes": shakes}


## O que a captura de `dex` rende: a raiz da linha com um IV sorteado (IVs.roll: cada atributo uniforme), sem vínculo,
## e a trait de espécie (30% de Poder Lendário; plano 2026-12-09-traits-captura), já concedida.
static func make_meta(dex_id: int, rng: RandomNumberGenerator, from: String) -> AllyMeta:
	var root := Upgrades.root_of(dex_id)
	var m := AllyMeta.new()
	m.dex = root
	m.mon_name = str(Stats.mon_of(root).get("name", ""))
	m.iv = Ivs.roll(rng)
	m.bond = -1
	m.legend = true
	m.from = from
	# Trait da captura (rift.js tryCapture: rollOnLegendary, também no Difícil): stream próprio, não muda Rng.legend.
	m.roll_emblem(Rng.trait_catch)
	return m


## Chance desta run: Caçador de fendas do treinador e a Isca Dourada, se estiver ativa.
static func chance_now(tree: SceneTree) -> float:
	var player := tree.get_first_node_in_group("player")
	var perks = Upgrades.perks_for(int(player.get("species")) if player else 4)
	var bag := ActiveBag.of(tree)
	return chance(perks.legend_capture, bag.legend_bonus() if bag != null else 0.0)


## Captura de lendários liberada (plano kanto, fatia K7): vencer a Caverna Cerúlea (Regions.legend_capture_open) ou um save
## que já tinha vencido o Difícil antes da K7. Sem ela, o lendário da fenda é vencido sem a Pokébola e o Mewtwo não é rolado.
static func unlocked(tree: SceneTree) -> bool:
	var save := tree.root.get_node_or_null("SaveGame") if tree != null else null
	return save != null and Regions.legend_capture_open(save.call("data"))


## Vitória no local final da região (Caverna Cerúlea, fatia K7; no web, tiers.js onWin no Difícil): rola a captura do chefe
## (Mewtwo), garantida se o jogador ainda não o tem, em qualquer dificuldade. Sem cena, como no web; entra no resumo do fim
## da run. Quem chama grava a vitória antes (a vitória é o que libera a captura). Devolve a captura ou null.
static func final_win(tree: SceneTree) -> AllyMeta:
	var hw: Dictionary = data()["final_win"]
	return _win_roll(tree, int(hw["dex"]), bool(hw["first_guaranteed"]), str(data()["from_final"]))


## O local cuja vitória rola a captura do Mewtwo (o final de outra região não rola).
static func final_site() -> String:
	return str(data()["final_win"]["site"])


## O lendário que é o chefe final do local; 0 = nenhum. Com mais de um possível (Torre Queimada), o que lutou nesta run.
static func site_boss(site_id: String) -> int:
	var v: Variant = (data()["site_win"]["sites"] as Dictionary).get(site_id, 0)
	if v is Array:
		var fight := Gyms.legend_of(site_id)
		var foe := fight.team[0].dex if fight != null else 0
		return foe if (v as Array).any(func(d: float) -> bool: return int(d) == foe) else 0
	return int(v)


## Vitória num mapa com lendário próprio: a mesma rolagem do Mewtwo, garantida se o jogador ainda não a tem.
static func site_win(tree: SceneTree, site_id: String) -> AllyMeta:
	var boss := site_boss(site_id)
	if boss == 0:
		return null
	return _win_roll(tree, boss, bool(data()["site_win"]["first_guaranteed"]), str(data()["site_win"]["from"]))


static func _win_roll(tree: SceneTree, boss: int, sure: bool, from: String) -> AllyMeta:
	var team := AllyTeam.of(tree)
	if team == null or not unlocked(tree):
		return null
	var cfg := tree.root.get_node_or_null("RunConfig")
	var owned := cfg != null and bool(cfg.call("owns", Upgrades.root_of(boss)))
	var out := roll(Rng.legend, chance_now(tree), sure and not owned)
	if not bool(out["success"]):
		return null
	var m := make_meta(boss, Rng.legend, from)
	team.register_capture(m)
	return m


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Começa a captura do lendário `dex` assim que a run estiver em "playing" (uma subida de nível pendente vem antes).
func begin(dex_id: int) -> void:
	dex = dex_id
	mon_name = str(Stats.mon_of(dex).get("name", ""))


func busy() -> bool:
	return not _done


func _process(_delta: float) -> void:
	if _started or _done or dex <= 0:
		return
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run")
	if _run == null or str(_run.get("state")) != "playing":
		return
	_started = true
	_run.call("begin_capture")
	var bag := ActiveBag.of(get_tree())
	if bag != null and bag.has_master():
		_prompt = (load("res://scripts/legend_ball_prompt.gd") as GDScript).new()
		_prompt.name = "MasterBallPrompt"
		_run.add_child(_prompt)
		_prompt.connect("chosen", _on_prompt)
		var cfg := get_node_or_null("/root/RunConfig")
		var owned := cfg != null and bool(cfg.call("owns", Upgrades.root_of(dex)))
		_prompt.call("open", mon_name, owned, chance_now(get_tree()))
		return
	_throw(false)


## Resposta da escolha da Master Ball: usar gasta a bola e garante; guardar faz a tirada normal.
func _on_prompt(use: bool) -> void:
	if _prompt != null:
		_prompt.queue_free()
		_prompt = null
	if use:
		var bag := ActiveBag.of(get_tree())
		use = bag != null and bag.consume_master()
	_throw(use)


## Escolha da Master Ball aberta (checks).
func prompt() -> Node:
	return _prompt


## Cena da Pokébola aberta (checks).
func cine() -> Node:
	return _cine


func _throw(master: bool) -> void:
	master_used = master
	chance_used = 1.0 if master else chance_now(get_tree())
	var out := roll(Rng.legend, chance_used, master)
	var success := bool(out["success"])
	meta = make_meta(dex, Rng.legend, str(data()["from_rift"])) if success else null
	var cfg := get_node_or_null("/root/RunConfig")
	var player := get_tree().get_first_node_in_group("player")
	var perks = Upgrades.perks_for(int(player.get("species")) if player else 4)
	var info := {
		"kind": "legend", "dex": dex, "name": mon_name, "success": success, "shakes": int(out["shakes"]),
		"bond": -1, "legendary": true, "speed": perks.catch_speed, "meta": meta, "types": Stats.mon_of(dex).get("types", []),
		"ball": "master" if master else "poke", "chance": chance_used,
		"owned": cfg != null and bool(cfg.call("owns", Upgrades.root_of(dex))),
	}
	_cine = (load("res://scripts/capture_cine.gd") as GDScript).new()
	_cine.name = "LegendCaptureCine"
	_run.add_child(_cine)
	_cine.connect("finished", _on_cine_finished)
	_cine.call("play", info)


func _on_cine_finished(success: bool) -> void:
	if _cine != null:
		_cine.queue_free()
		_cine = null
	if success and meta != null:
		AllyTeam.of(get_tree()).register_capture(meta)
	_done = true
	if _run != null and is_instance_valid(_run):
		_run.call("end_capture")
	finished.emit(success and meta != null)
