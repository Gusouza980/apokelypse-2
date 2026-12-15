class_name AllyTeam
extends Node

## Time de companheiros da run (plano companheiros-captura, T2): no máximo `capture.max_allies` (2), sorteio do
## vínculo e traits na adoção, ligação dos potenciadores entre jogador e companheiros e as traits somadas no jogador.
## Um por mundo, criado sob demanda (como o AreaSystem).

const BagScript := preload("res://scripts/move_bag.gd")
static var _inst: AllyTeam

## Capturas da run, na ordem (cada AllyMeta com `kept`): o resumo do fim da run e a coleção leem daqui (T6).
var caught: Array[AllyMeta] = []

var allies: Array[RunAlly] = []
var _player: Node2D


static func of(tree: SceneTree) -> AllyTeam:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return null
	var team := AllyTeam.new()
	team.name = "AllyTeam"
	world.add_child(team)
	_inst = team
	return team


static func max_allies() -> int:
	return int(AllyRoll.data()["capture"]["max_allies"])


func is_full() -> bool:
	return allies.size() >= max_allies()


## Sorteia o que uma captura de `dex` rende: IV, vínculo (com `allytier`) e traits (com `allytrait`).
func roll_meta(dex: int) -> AllyMeta:
	var rng := Rng.ally
	var perks = Upgrades.perks_for(dex)
	var mon := Stats.mon_of(dex)
	var meta := AllyMeta.new()
	meta.dex = dex
	meta.mon_name = str(mon.get("name", ""))
	meta.iv = Ivs.roll(rng)
	meta.bond = AllyRoll.roll_bond(rng, perks.ally_tier)
	var player := get_tree().get_first_node_in_group("player")
	var player_types: Array = Stats.mon_of(int(player.get("species"))).get("types", []) if player else []
	meta.traits = AllyRoll.roll_traits(rng, AllyRoll.trait_count(meta.bond), mon.get("types", []), player_types, perks.ally_trait)
	var load_out := AllyRoll.roll_loadout(rng, mon.get("types", []), BagScript.MAX_DMG, Balance.buff_max_slots)
	meta.attacks = load_out["attacks"]
	meta.buffs = load_out["buffs"]
	return meta


## Entrega uma captura sem tela (testes e painel DEV): entra se há vaga, senão troca o companheiro mais antigo. O jogo
## usa a tela de comparação (AllyCapture.present), que chama `resolve`.
func offer(meta: AllyMeta) -> void:
	resolve(meta, "keep" if not is_full() else "replace", 0)


## Aplica a escolha do jogador sobre uma captura: "keep" (vaga livre), "replace" (`index` sai) ou "release" (solta o
## novo). Registra a captura para o fim da run. Devolve o companheiro que entrou, ou null.
func resolve(meta: AllyMeta, action: String, index := -1) -> RunAlly:
	var ally: RunAlly = null
	if action == "keep" and not is_full():
		ally = adopt_meta(meta, -1)
	elif action == "replace" and is_full():
		ally = adopt_meta(meta, index)
	meta.kept = ally != null
	meta.ally = ally
	caught.append(meta)
	# Capturar já registra a forma capturada e a inicial da linha na Pokédex (companheiros-captura, T6).
	var cfg := get_node("/root/RunConfig")
	cfg.note_seen(meta.dex)
	cfg.note_seen(Upgrades.root_of(meta.dex))
	return ally


## Fim da run (vitória, derrota ou abandono): a forma INICIAL de cada Pokémon capturado vai para o jogador com o IV
## sorteado. Espécie nova entra na hora; repetida fica pendente (`new: false`, com o `owned_iv` de agora) para o jogador
## escolher manter ou descartar o IV novo (`keep_iv`). Os companheiros no time também registram a forma final na
## Pokédex. Devolve uma entrada por captura, na ordem: {dex (inicial), captured_dex, name, bond, traits, iv, new,
## owned_iv, in_team, final_dex, decision, legend, from, emblem, emblem_new} (emblem: trait de espécie da captura).
func settle() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cfg := get_node("/root/RunConfig")
	for meta in caught:
		var root := Upgrades.root_of(meta.dex)
		var entry := {
			"dex": root, "captured_dex": meta.dex, "name": str(Stats.mon_of(root).get("name", "")), "bond": meta.bond,
			"traits": meta.traits, "iv": meta.iv, "new": not cfg.owns(root), "owned_iv": PackedInt32Array(),
			"in_team": meta.kept, "final_dex": meta.dex, "decision": "", "legend": meta.legend, "from": meta.from,
			"emblem": meta.emblem, "emblem_new": meta.emblem_new,
		}
		if bool(entry["new"]):
			cfg.grant(root, meta.iv)
			entry["decision"] = "new"
		else:
			entry["owned_iv"] = cfg.iv_of(root)
		out.append(entry)
	for ally in allies:
		cfg.note_seen(ally.dex)
	for k in caught.size():
		var unit := caught[k].ally
		if unit != null and is_instance_valid(unit) and allies.has(unit):
			out[k]["final_dex"] = int(unit.get("dex"))
	_commit_by_origin()
	return out


## Grava. As espécies novas entram com `from: "ally"`; a de um lendário fica com a origem dele ("rift", "cave" ou, em saves antigos, "hard", como
## o web grava em `save.owned[root].from`).
func _commit_by_origin() -> void:
	var save := get_node("/root/SaveGame")
	save.call("pull_from_config", "ally")
	var owned: Dictionary = (save.call("data") as Dictionary)["owned"]
	for meta in caught:
		var key := str(Upgrades.root_of(meta.dex))
		if meta.legend and owned.has(key) and str((owned[key] as Dictionary).get("from", "")) == "ally":
			(owned[key] as Dictionary)["from"] = meta.from
	save.call("save_file")


## Lendário capturado (LegendCapture; web RunAllies.registerCapture): entra na lista do fim da run como as capturas de
## companheiro, sem time. A forma fica vista na Pokédex na hora; a coleção recebe no `settle`.
func register_capture(meta: AllyMeta) -> void:
	caught.append(meta)
	get_node("/root/RunConfig").note_seen(meta.dex)


## O jogador escolheu o IV de uma espécie repetida: `keep_new` troca o IV da coleção pelo da captura. Grava.
func keep_iv(entry: Dictionary, keep_new: bool) -> void:
	if str(entry["decision"]) != "":
		return
	var cfg := get_node("/root/RunConfig")
	if keep_new:
		cfg.set_iv(int(entry["dex"]), entry["iv"])
		get_node("/root/SaveGame").call("commit", "ally")
	entry["decision"] = "keep" if keep_new else "discard"


## Como ficariam as traits no jogador se `meta` entrasse (trocando `replace`, -1 = numa vaga livre): para a tela de
## comparação mostrar o que muda.
func preview_bonus(meta: AllyMeta, replace := -1) -> AllyBonus:
	var out := AllyBonus.new()
	for k in allies.size():
		if k == replace:
			continue
		for t in allies[k].traits:
			out.add(t)
	for t in meta.traits:
		out.add(t)
	return out


## Põe a captura no time (`replace` = quem sai quando cheio).
func adopt_meta(meta: AllyMeta, replace := -1) -> RunAlly:
	return adopt(meta.dex, meta.iv, meta.bond, meta.traits, replace, {"attacks": meta.attacks, "buffs": meta.buffs})


## Companheiro novo da espécie `dex`: sorteia vínculo e traits (se não vierem) e o põe ao lado do jogador. Com o
## time cheio, `replace` (0 ou 1) diz quem sai; -1 recusa. Devolve o companheiro ou null.
func adopt(dex: int, iv: PackedInt32Array, bond := -1, trait_list: Array[AllyTrait] = [], replace := -1, loadout := {}) -> RunAlly:
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return null
	if is_full():
		if replace < 0 or replace >= allies.size():
			return null
		release(replace)
	var rng := Rng.ally
	var perks = Upgrades.perks_for(dex)
	var types: Array = Stats.mon_of(dex).get("types", [])
	var rolled_bond := bond if bond >= 0 else AllyRoll.roll_bond(rng, perks.ally_tier)
	var rolled: Array[AllyTrait] = trait_list
	if bond < 0 and trait_list.is_empty():
		var player_types: Array = Stats.mon_of(int(_player.get("species"))).get("types", [])
		rolled = AllyRoll.roll_traits(rng, AllyRoll.trait_count(rolled_bond), types, player_types, perks.ally_trait)
	var ally := RunAlly.new()
	ally.name = "Companheiro%d" % (allies.size() + 1)
	get_parent().add_child(ally)
	ally.global_position = _player.global_position + Vector2(0.0, 24.0)
	if loadout.is_empty():
		loadout = AllyRoll.roll_loadout(rng, types, BagScript.MAX_DMG, Balance.buff_max_slots)
	ally.setup(dex, iv, rolled_bond, rolled, loadout)
	ally.slot_index = allies.size()
	allies.append(ally)
	_changed()
	return ally


## O jogador ganhou `amount` de XP (já com modo e Aprendizado): cada companheiro recebe o mesmo, ×3 se estiver em nível
## menor que o do jogador (run-allies.js onPlayerXp). Se algum subiu de nível, a run vê se alguém evolui.
func share_xp(amount: float, player_level: int) -> void:
	var leveled := false
	for a in allies:
		var share := amount * float(AllyRoll.data()["level"]["xp_catch_up"]) if a.level < player_level else amount
		if a.gain_xp(share) > 0:
			leveled = true
	if leveled:
		var run := get_tree().get_first_node_in_group("run")
		if run != null:
			run.call("check_ally_evolution")


## Passa o companheiro `index` para o próximo modo (Agressivo, Defensor, Suporte) e devolve o novo modo.
func cycle_mode(index: int) -> int:
	if index < 0 or index >= allies.size():
		return -1
	var ally := allies[index]
	ally.set_mode((ally.mode + 1) % RunAlly.MODE_NAMES.size())
	return ally.mode


## R troca o modo do companheiro 1 e T o do companheiro 2 (plano, Q4).
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or get_tree().paused:
		return
	if key.keycode == KEY_R:
		cycle_mode(0)
	elif key.keycode == KEY_T:
		cycle_mode(1)


## Tira o companheiro `index` do time (as traits dele saem do jogador).
func release(index: int) -> void:
	if index < 0 or index >= allies.size():
		return
	var gone := allies[index]
	allies.remove_at(index)
	gone.queue_free()
	for i in allies.size():
		allies[i].slot_index = i
	_changed(true)


func clear() -> void:
	while not allies.is_empty():
		release(allies.size() - 1)


## Refaz o que depende do time: as traits no jogador e a rede de potenciadores (quem se buffa dentro da aura).
func _changed(lost := false) -> void:
	if _player == null:
		return
	var reactions := Reactions.of(get_tree())
	if reactions != null:
		reactions.set_team(self, lost)
	_player.call("set_bonus", AllyBonus.total(allies))
	var player_buffs: Buffs = _player.get("buffs")
	player_buffs.aura_radius = float(AllyRoll.data()["aura_radius"])
	var every: Array[Buffs] = [player_buffs]
	var nodes: Array[Node2D] = [_player]
	for a in allies:
		every.append(a.buffs)
		nodes.append(a)
	for k in allies.size():
		allies[k].mate = allies[1 - k] if allies.size() == 2 else null
	# Cada unidade se liga a todas as outras.
	for k in every.size():
		var others: Array[Buffs] = []
		var casters: Array[Node2D] = []
		for j in every.size():
			if j != k:
				others.append(every[j])
				casters.append(nodes[j])
		every[k].set_links(nodes[k], others, casters)
