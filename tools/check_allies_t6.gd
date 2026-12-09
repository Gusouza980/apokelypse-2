extends SceneTree

## Fim de run e Pokédex dos companheiros (plano 2026-12-03-companheiros-captura, T6), a lógica: a forma inicial dos
## capturados vai para o jogador (novo entra com o IV; repetido fica pendente e o jogador mantém ou descarta), também
## soltos e também na derrota; capturas e evoluções entram na Pokédex (`seen`) e no save. A tela do resumo e a Pokédex
## colorida para "vistos" são conferidas em captura. Uso: godot --headless --path . --script res://tools/check_allies_t6.gd

var _fail := ""
var _frame := 0
var _scene: Node
var _run: Node
var _cfg: Node
var _team: Node


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame == 4:
		_checks()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("ALLIES_T6_OK")
			quit()
		return true
	return false


func _meta(dex: int, iv: PackedInt32Array) -> AllyMeta:
	var m: AllyMeta = _team.call("roll_meta", dex)
	m.iv = iv
	return m


func _iv(v: int) -> PackedInt32Array:
	var iv := Ivs.neutral()
	iv.fill(v)
	return iv


func _checks() -> void:
	_run = _scene.get_node("RunDirector")
	_cfg = root.get_node("RunConfig")
	_team = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	_scene.get_node("Charmander").set("dev_god", true)
	_check(_cfg.owns(4) and not _cfg.owns(1) and not _cfg.owns(7), "ponto de partida")
	# Capturas: Ivysaur (forma do meio, espécie nova), Squirtle (nova, solto), e um Charmander repetido.
	var ivy := _meta(2, _iv(30))
	var squirtle := _meta(7, _iv(10))
	var charmander := _meta(4, _iv(31))
	_team.call("resolve", ivy, "keep", -1)
	_team.call("resolve", squirtle, "release", -1)
	_team.call("resolve", charmander, "keep", -1)
	# Capturar já registra a forma capturada e a inicial na Pokédex, mesmo a solta.
	for id in [2, 1, 7, 4]:
		_check(_cfg.knows(id), "dex %d não foi registrada ao capturar" % id)
	_check(not _cfg.owns(1), "ganhou a coleção antes do fim da run")
	# Evolução de um companheiro registra a forma nova.
	var allies: Array = _team.get("allies")
	var ally: Node2D = allies[0]
	_check(int(ally.get("dex")) == 2, "o companheiro não é o Ivysaur")
	ally.set("level", 40)
	_check(int(ally.call("evolution_ready")) == 3, "Ivysaur não evolui no 40")
	ally.call("evolve_to", 3)
	_check(_cfg.knows(3) and not _cfg.owns(3), "Venusaur não foi registrado como visto")
	# Fim da run por derrota: o pagamento inclui os capturados.
	_run.set("won", false)
	_run.set("state", "over")
	_run.call("_show_end")
	var payout: Dictionary = _run.get("_payout")
	_check(payout.has("allies"), "o pagamento não trouxe os capturados")
	var entries: Array = payout["allies"]
	_check(entries.size() == 3, "entradas: %d" % entries.size())
	var by_dex := {}
	for e: Dictionary in entries:
		by_dex[int(e["captured_dex"])] = e
	_check(int(by_dex[2]["dex"]) == 1 and bool(by_dex[2]["new"]) and _cfg.owns(1), "a forma inicial (Bulbasaur) não entrou")
	_check(_cfg.iv_of(1) == _iv(30), "o IV da captura não ficou no Bulbasaur")
	_check(bool(by_dex[7]["new"]) and _cfg.owns(7) and not bool(by_dex[7]["in_team"]), "o solto não entrou na coleção")
	_check(not bool(by_dex[4]["new"]) and (by_dex[4]["owned_iv"] as PackedInt32Array) == _cfg.iv_of(4), "o repetido deveria ficar pendente com o IV de agora")
	_check(_cfg.iv_of(4) != _iv(31), "o IV repetido entrou sem o jogador escolher")
	_check(int(by_dex[2]["final_dex"]) == 3, "forma final do companheiro: %d" % int(by_dex[2]["final_dex"]))
	_check(int(by_dex[7]["final_dex"]) == 7, "o solto herdou a forma final de outra captura da mesma linha")
	# Descartar mantém o IV; manter troca; decidir de novo não faz nada.
	var before: PackedInt32Array = _cfg.iv_of(4)
	_team.call("keep_iv", by_dex[4], false)
	_check(_cfg.iv_of(4) == before and str(by_dex[4]["decision"]) == "discard", "descartar mexeu no IV")
	_team.call("keep_iv", by_dex[4], true)
	_check(_cfg.iv_of(4) == before, "decidiu duas vezes")
	var again: Dictionary = _run.get("_payout")
	_run.call("_show_end")
	_check(_run.get("_payout") == again, "pagou os capturados duas vezes")
	# Repetido com a escolha de manter.
	var dup := {"dex": 4, "iv": _iv(31), "decision": ""}
	_team.call("keep_iv", dup, true)
	_check(_cfg.iv_of(4) == _iv(31), "manter não trocou o IV")
	# Save: as formas vistas vão para o arquivo (aqui, só o dicionário em memória).
	var save: Node = root.get_node("SaveGame")
	save.call("pull_from_config", "teste")
	var seen: Dictionary = save.call("data")["seen"]
	for id in [1, 2, 3, 7]:
		_check(seen.has(str(id)) or _cfg.owns(id), "save sem a forma %d" % id)
	_check(seen.has("2") and seen.has("3"), "save sem as formas vistas (2 e 3)")
	save.call("apply_to_config")
	_check(_cfg.knows(2) and _cfg.knows(3), "a Pokédex não relê as formas vistas")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
