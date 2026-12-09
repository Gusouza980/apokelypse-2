class_name ActiveBag
extends Node

## Bolsa de itens ativos da run (plano 2026-12-08-itens, A2; js/systems/actives.js). Espaços fixos: a tecla 2 é sempre o
## espaço 2. Não vai para o save e nasce vazia a cada run (a cena é recarregada). Filha do Charmander; o catálogo está em
## active_items.gd e os números em data/actives.json. Peça única por run, sem laço quente (só tique de 3 timers).

## Algo mudou na bolsa ou nos efeitos (a HUD redesenha).
signal changed
## Um item foi usado: índice do item e se tinha efeito (a HUD e os sons ouvem).
signal used(item: int)
## O Doce Raro pede um golpe: espaço, ids dos golpes e potenciadores que aceitam subir (a tela de escolha responde com `candy_pick`).
signal candy_requested(slot: int, move_ids: Array[String])
## A bolsa está cheia e chegou um item: a tela de troca responde com `swap_pick(slot)` ou `swap_pick(-1)` (descarta o novo).
signal swap_requested(item: int)

const GROUP := "active_bag"

## Item em cada espaço (ActiveItems.NONE = vazio). O tamanho segue os espaços da run.
var slots: Array[int] = []
var lure_t := 0.0
var _pending_swap := ActiveItems.NONE
var _queued: Array[int] = []

@onready var _player: Node2D = get_parent() as Node2D


func _ready() -> void:
	add_to_group(GROUP)
	ActiveItems.ensure()
	_fit()


static func of(tree: SceneTree) -> ActiveBag:
	return tree.get_first_node_in_group(GROUP) as ActiveBag


## Espaços desta run (Bolsa grande já somada em Upgrades.run_bag_slots).
func capacity() -> int:
	return clampi(Upgrades.run_bag_slots, 1, ActiveItems.max_slots)


func _fit() -> void:
	var n := capacity()
	while slots.size() < n:
		slots.append(ActiveItems.NONE)
	if slots.size() > n:
		slots.resize(n)


func is_full() -> bool:
	_fit()
	return slots.find(ActiveItems.NONE) < 0


func has_item(item: int) -> bool:
	return slots.has(item)


## Quantos espaços estão ocupados.
func filled() -> int:
	var n := 0
	for s in slots:
		if s != ActiveItems.NONE:
			n += 1
	return n


## Coloca `item` no primeiro espaço livre. Cheia: false (quem chamou abre a troca com `offer`).
func grant(item: int) -> bool:
	_fit()
	var i := slots.find(ActiveItems.NONE)
	if i < 0:
		return false
	slots[i] = item
	changed.emit()
	return true


## Pega um item do chão: guarda ou, com a bolsa cheia, pede a troca à tela. Devolve true se guardou na hora.
## Vários itens pegos com a bolsa cheia entram numa fila: a tela de troca abre um de cada vez.
func offer(item: int) -> bool:
	if grant(item):
		return true
	if _pending_swap != ActiveItems.NONE:
		_queued.append(item)
		return false
	_pending_swap = item
	swap_requested.emit(item)
	return false


## Resposta da tela de troca: `slot` recebe o item novo (o antigo some); -1 descarta o novo.
func swap_pick(slot: int) -> void:
	if _pending_swap == ActiveItems.NONE:
		return
	var item := _pending_swap
	_pending_swap = ActiveItems.NONE
	if slot >= 0 and slot < slots.size():
		slots[slot] = item
		changed.emit()
	if not _queued.is_empty():
		_pending_swap = _queued.pop_front()
		swap_requested.emit(_pending_swap)


func discard(slot: int) -> void:
	if slot >= 0 and slot < slots.size() and slots[slot] != ActiveItems.NONE:
		slots[slot] = ActiveItems.NONE
		changed.emit()


## Usa o item do espaço `slot`. Devolve true se usou e gastou; sem efeito agora (vida cheia, nada para atrair) não gasta.
## O Doce Raro não gasta aqui: pede o golpe e só `candy_pick` gasta.
func use(slot: int) -> bool:
	_fit()
	if slot < 0 or slot >= slots.size() or slots[slot] == ActiveItems.NONE or _player == null:
		return false
	if bool(_player.get("down")):
		return false
	var item := slots[slot]
	var id: String = ActiveItems.ids[item]
	if id == "rarecandy":
		var ids := rankable_ids()
		if ids.is_empty():
			_say("Sem efeito agora")
			return false
		candy_requested.emit(slot, ids)
		return true
	if ActiveItems.kinds[item] == "special":
		# Master Ball: não se usa pela tecla; a escolha aparece ao vencer um lendário da fenda (legend_capture.gd).
		_say("Use ao vencer um lendário na fenda")
		return false
	if not _apply(id):
		_say("Sem efeito agora")
		return false
	slots[slot] = ActiveItems.NONE
	used.emit(item)
	changed.emit()
	return true


func _apply(id: String) -> bool:
	match id:
		"potion":
			var max_hp := float(_player.get("max_hp"))
			var hp := float(_player.get("hp"))
			if hp >= max_hp - 0.5:
				return false
			_player.set("hp", minf(max_hp, hp + max_hp * ActiveItems.potion_heal))
			return true
		"vacuum":
			var gone := get_tree().get_nodes_in_group("pickup")
			if gone.is_empty():
				return false
			for n in gone:
				n.set("pulled", true)
			return true
		"shield":
			_player.call("add_shield", ActiveItems.durs[ActiveItems.index_of("shield")])
			return true
		"xspeed":
			_player.call("add_xspeed", ActiveItems.durs[ActiveItems.index_of("xspeed")])
			return true
		"lure":
			lure_t = ActiveItems.durs[ActiveItems.index_of("lure")]
			return true
		"flash":
			return flash()
		"rock_sun", "rock_rain", "rock_sand", "rock_snow":
			var wr := get_tree().get_first_node_in_group(WeatherRun.GROUP) as WeatherRun
			if wr == null:
				return false
			wr.begin(ActiveItems.weathers[ActiveItems.index_of(id)], ActiveItems.durs[ActiveItems.index_of(id)])
			return true
	return false


## Bomba de Clarão: atordoa o que a câmera vê, menos chefes e lendários (EXEMPT do web). Devolve quantos atordoou.
func flash() -> bool:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	var out := PackedInt32Array()
	out.resize(Combat.MAX_REFS)
	var n := Combat.each_in_circle(view.get_center(), view.size.length() * 0.5, out, false)
	var hit := 0
	for k in n:
		var ref := out[k]
		if not view.grow(80.0).has_point(Combat.pos(ref)):
			continue
		if ref < 0:
			var node := Combat.node_of(ref)
			if node == null or node.is_in_group("boss") or node.is_in_group("legend") or node.is_in_group("milestone"):
				continue
		Combat.stun(ref, ActiveItems.flash_stun)
		hit += 1
	return true


## Golpes e potenciadores que o Doce Raro ainda pode subir (raridade < CardRarity.MAX_TIER).
func rankable_ids() -> Array[String]:
	var out: Array[String] = []
	var bag: Node = _player.get_node_or_null("MoveBag") if _player else null
	if bag == null:
		return out
	for m: Dictionary in (bag.get("moves") as Array) + (bag.get("buffs") as Array):
		if int(m.get("tier", 0)) < CardRarity.MAX_TIER:
			out.append(str(m["id"]))
	return out


## Resposta da escolha do Doce Raro: sobe a raridade do golpe `move_id` e gasta o item do espaço `slot`.
func candy_pick(slot: int, move_id: String) -> bool:
	if slot < 0 or slot >= slots.size() or slots[slot] != ActiveItems.index_of("rarecandy"):
		return false
	var bag: Node = _player.get_node_or_null("MoveBag")
	if bag == null or not bool(bag.call("rank_up", move_id)):
		return false
	_player.call("rebuild_stats")
	slots[slot] = ActiveItems.NONE
	used.emit(ActiveItems.index_of("rarecandy"))
	changed.emit()
	return true


func _physics_process(delta: float) -> void:
	if lure_t > 0.0:
		lure_t = maxf(0.0, lure_t - delta)
		if lure_t == 0.0:
			changed.emit()


## Isca Dourada: × na chance de atordoar aliados e bônus de captura (ally_capture.gd).
func stun_mul() -> float:
	return ActiveItems.lure_stun_mul if lure_t > 0.0 else 1.0


func capture_bonus() -> float:
	return ActiveItems.lure_capture if lure_t > 0.0 else 0.0


## Isca Dourada: + na captura de lendário (actives.js legendBonus).
func legend_bonus() -> float:
	return ActiveItems.lure_legend if lure_t > 0.0 else 0.0


## Leva uma Master Ball?
func has_master() -> bool:
	return has_item(ActiveItems.index_of("masterball"))


## Gasta a Master Ball (a captura de lendário a usou). Devolve se havia uma.
func consume_master() -> bool:
	var i := slots.find(ActiveItems.index_of("masterball"))
	if i < 0:
		return false
	slots[i] = ActiveItems.NONE
	changed.emit() # sem `used`: o efeito de uso no jogador não cabe aqui (a cena da Pokébola já mostra a bola)
	return true


## Efeitos com tempo para as fichas da HUD: [{item, left, dur}].
func effects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _player == null:
		return out
	_chip(out, "shield", float(_player.get("shield_t")))
	_chip(out, "xspeed", float(_player.get("xspeed_t")))
	_chip(out, "lure", lure_t)
	return out


func _chip(out: Array[Dictionary], id: String, left: float) -> void:
	if left > 0.0:
		var i := ActiveItems.index_of(id)
		out.append({"item": i, "left": left, "dur": ActiveItems.durs[i]})


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var slot := -1
	if key.keycode >= KEY_1 and key.keycode <= KEY_6:
		slot = int(key.keycode - KEY_1)
	elif key.keycode >= KEY_KP_1 and key.keycode <= KEY_KP_6:
		slot = int(key.keycode - KEY_KP_1)
	if slot >= 0 and slot < capacity() and use(slot):
		get_viewport().set_input_as_handled()


func _say(text: String) -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("announce"):
		run.call("announce", text, 1.8, "bad")
