class_name MegaRun
extends Node

## Megaevolução na run (plano 2026-12-08-megaevolucao, M1; js/data/mega.js ready/onKill, player.js refreshMega).
## Filho do Charmander. Acumula o vínculo da linha, conta os abates da forma final, sorteia megapedras e, pronto,
## espera o jogador disparar (`trigger`). A cinemática (M3) escuta `cine_requested`; sem ouvinte a mega entra seca.

## Tudo pronto para megaevoluir (a HUD acende o aviso) ou deixou de estar.
signal ready_changed(ready: bool)
## Uma megapedra caiu de um abate.
signal stone_found(dex: int, tier: String)
## O jogador disparou: a cinemática deve rodar e, no clarão, chamar `become_mega`.
signal cine_requested
## O Pokémon virou mega (depois do clarão da cinemática ou direto).
signal megaevolved

const GROUP := "mega_run"
const CHECK_EVERY := 0.25
## Botão de disparo (M3): registrado em código, como as abas do acampamento (camp_menu.gd), para não depender do project.godot.
const ACTION := "mega_evolve"
const ACTION_KEY := KEY_F
const ACTION_PAD := JOY_BUTTON_Y
const MegaAura := preload("res://scripts/mega_aura.gd")

var stone: Dictionary = {} ## {dex, tier} da pedra equipada nesta run, ou {}
var kills := 0 ## abates na forma final com a pedra equipada
var mega_kills := 0 ## abates já na forma mega (fim de run, M4)
var is_mega := false
var mul := 1.0 ## 1 + bônus de atributos da mega (1 antes de megaevoluir)
var armed := false ## pronto para disparar

var _check_t := 0.0
var _root := 0
var _tracked := 0 ## espécie do jogador da última leitura da linha

@onready var _player: Node = get_parent()


func _ready() -> void:
	add_to_group(GROUP)
	ensure_action()
	MegaEvo.ensure()
	MegaEvo.run_loot.clear()
	_root = MegaEvo.root_of(int(_player.get("species")))
	stone = MegaEvo.equipped(_root)


static func of(tree: SceneTree) -> MegaRun:
	return tree.get_first_node_in_group(GROUP) as MegaRun


## Ação "mega_evolve" (F / botão Y). Pode ser trocada no InputMap; a HUD mostra a tecla registrada.
static func ensure_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var k := InputEventKey.new()
	k.physical_keycode = ACTION_KEY
	InputMap.action_add_event(ACTION, k)
	var j := InputEventJoypadButton.new()
	j.button_index = ACTION_PAD
	InputMap.action_add_event(ACTION, j)


## Nome curto da tecla da ação (para a dica da HUD).
static func action_label() -> String:
	ensure_action()
	for ev in InputMap.action_get_events(ACTION):
		var k := ev as InputEventKey
		if k != null:
			var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return OS.get_keycode_string(code)
	return "F"


## O jogador apertou o botão (tecla ou clique na HUD): só com a partida correndo (nada de cartas, pausa ou outra cena).
func request() -> bool:
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("playing") and not bool(run.call("playing")):
		return false
	if get_tree().paused:
		return false
	return trigger()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_action_pressed(ACTION):
		return
	if request():
		get_viewport().set_input_as_handled()


## A pedra equipada serve a esta linha e o Pokémon está na forma final.
func stone_fits() -> bool:
	return not stone.is_empty() and MegaEvo.species_for_root(_root).has(int(stone["dex"])) and int(_player.get("species")) == MegaEvo.final_dex_of(_root)


func has_bracelet() -> bool:
	var p: Variant = _player.get("perks")
	return p != null and bool(p.get("mega_bracelet"))


func is_ready() -> bool:
	return not is_mega and has_bracelet() and stone_fits() and kills >= MegaEvo.kills_need and MegaEvo.bond01(_root) >= MegaEvo.bond_min


func _physics_process(delta: float) -> void:
	if is_mega or bool(_player.get("down")):
		return
	MegaEvo.add_bond(_root, delta)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = CHECK_EVERY
		_refresh_armed()


func _refresh_armed() -> void:
	var now := is_ready()
	if now != armed:
		armed = now
		ready_changed.emit(armed)


## Abate do jogador: sorteia a megapedra e conta o abate para a mega.
func on_kill(victim_dex: int, boss: bool) -> void:
	if victim_dex > 0:
		var opts := MegaEvo.stone_species_for_victim(victim_dex)
		if not opts.is_empty():
			var luck: int = int(_player.get("perks").get("mega_luck")) if _player.get("perks") != null else 0
			if Rng.mega.randf() < MegaEvo.drop_chance(luck, boss, victim_dex):
				var dex: int = opts[Rng.mega.randi() % opts.size()]
				var tier := MegaEvo.roll_tier(Rng.mega)
				MegaEvo.add(dex, tier, 1)
				MegaEvo.log_loot(dex, tier)
				stone_found.emit(dex, tier)
	if is_mega:
		mega_kills += 1
	elif stone_fits():
		kills += 1
		if kills == MegaEvo.kills_need:
			_refresh_armed()


## O jogador aperta o botão: com tudo pronto, pede a cinemática (ou entra seco se ninguém escuta).
func trigger() -> bool:
	if not is_ready():
		return false
	if cine_requested.get_connections().is_empty():
		become_mega()
	else:
		cine_requested.emit()
	return true


## Vira mega: bônus de vida, ataque e velocidade pelo vínculo e pela raridade; tipos novos quando mudam.
func become_mega() -> void:
	if is_mega or stone.is_empty():
		return
	is_mega = true
	mul = 1.0 + MegaEvo.bonus(MegaEvo.bond01(_root), str(stone["tier"]))
	_player.set("mega_types", MegaEvo.types_for(int(stone["dex"])))
	_player.set("mega_mul", mul)
	var hp_now := float(_player.get("hp"))
	var sprite := _player.get("body_sprite") as PmdSprite
	if sprite != null and MegaSprites.has(int(stone["dex"])):
		sprite.use_mega(int(stone["dex"]))
		# Skin na mega (web castLook): a folha mega da skin, e as cores do ataque só se ela tem folha mega própria.
		if _player.has_method("apply_skin"):
			_player.call("apply_skin", int(_player.get("species")))
		if MegaSprites.hovers(int(stone["dex"])):
			_player.set("hovers", true)
	_player.call("rebuild_stats")
	_player.set("hp", minf(float(_player.get("max_hp")), hp_now * mul))
	MegaAura.attach(_player as Node2D, int(stone["dex"]))
	armed = false
	ready_changed.emit(false)
	megaevolved.emit()
