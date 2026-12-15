class_name Reactions
extends Node

## Reações com companheiros e Barra de Sintonia (plano 2026-12-14-reacoes-implementacao).
## Cada acerto de golpe deixa uma marca no alvo (família do tipo + quem acertou). Outro membro do time, com um golpe de
## outra família, a detona: a reação entra numa fila de capacidade fixa e é resolvida no _physics_process. A barra enche
## com as reações e, cheia, solta o golpe combinado (Espaço / ombro direito / botão da HUD).
## Um por mundo, criado pelo AllyTeam. Sem companheiro, `Combat.reactions` é null e o acerto não paga nada.
## Marcas por slot do alvo (horda ou nó), validadas pela ref: nada é alocado por inimigo nem por tick.

signal combo_fired

const DATA_PATH := "res://data/reactions.json"
const Fx := preload("res://scripts/reaction_fx.gd")
const NAME_PREFIX := "Reação: "
const COMBO_NAME := "Golpe combinado"
const HORDE_SLOTS := HordeSystem.SLOT_MASK + 1
const SLOTS := HORDE_SLOTS + Combat.SLOT_MASK + 1
const QUEUE_CAP := 64
const PULSE_CAP := 32
const TARGET_CAP := 24 ## alvos por reação (o golpe combinado pega todos)
const KEY := KEY_SPACE
const PAD := JOY_BUTTON_RIGHT_SHOULDER

enum { CONDUCAO, VAPOR, BROTACAO, ESTILHACO, NEVOA, SOBRECARGA, CURTO, COLAPSO, PESADELO, INCENDIO, FRATURA, PRAGA,
	SOTERRAMENTO, COLHEITA, EXECUCAO, IMPACTO }
enum { P_CURTO, P_PRAGA, P_COMBO, P_LAYER }

static var _data: Dictionary = {}
static var _inst: Reactions

## Barra de Sintonia (0 a `meter_max`). A HUD lê; não escreva de fora.
var meter := 0.0
var meter_max := 100.0
## Reações resolvidas, por id (checks e painel DEV).
var fired := PackedInt32Array()
var fx: Fx

var _clock := 0.0
var _team: AllyTeam
var _player: Node2D

var _fam_of := PackedInt32Array() ## índice em Mastery.TYPES -> família; -1 = coringa
var _pair := PackedInt32Array() ## fam_a * 6 + fam_b -> id da reação; -1 = mesma família
var _ids := PackedStringArray()
var _names := PackedStringArray() ## nome no resumo do dano
var _radius := PackedFloat32Array()
var _dmg := PackedFloat32Array()
var _stacks := PackedInt32Array()
var _last_of := PackedFloat32Array() ## quando cada reação saiu por último

var _mref := PackedInt32Array()
var _mfam := PackedByteArray()
var _msrc := PackedByteArray()
var _muntil := PackedFloat32Array()
var _cduntil := PackedFloat32Array()

var _qn := 0
var _qid := PackedByteArray()
var _qref := PackedInt32Array()
var _qat := PackedVector2Array()
var _qpair := PackedByteArray()

var _pn := 0
var _pkind := PackedByteArray()
var _parg := PackedInt32Array()
var _ptime := PackedFloat32Array()
var _pleft := PackedInt32Array()
var _pref := PackedInt32Array()
var _pat := PackedVector2Array()

var _buf := PackedInt32Array()
var _budget := 0.0
var _last_pair := -1
var _heal_wait := 0.0
var _enemy_cd := 1.5
var _mark_secs := 4.0
var _global_gap := 0.2
var _per_tick := 6

# Golpe combinado em andamento (um por vez).
var _combo_shape := 0
var _combo_at := Vector2.ZERO
var _combo_aim := 0.0
var _combo_dmg := 0.0
var _combo_types := PackedInt32Array()


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = parsed if parsed is Dictionary else {}
	return _data


static func of(tree: SceneTree) -> Reactions:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return null
	var sys := Reactions.new()
	sys.name = "Reactions"
	world.add_child(sys)
	_inst = sys
	return sys


## Família (índice em data.families) do tipo `type_id`; -1 = coringa (Normal) ou desconhecido.
static func family_of(type_id: String) -> int:
	var families: Array = data().get("families", [])
	for f in families.size():
		if ((families[f] as Dictionary)["types"] as Array).has(type_id):
			return f
	return -1


## A reação (dicionário de data/reactions.json) entre golpes dos tipos `a` e `b`, ou {} se não reagem.
static func pair_info(a: String, b: String) -> Dictionary:
	var fa := family_of(a)
	var fb := family_of(b)
	var list: Array = data().get("reactions", [])
	var wild := str(data().get("wildcard", "normal"))
	if a == wild or b == wild:
		return {} if a == b else list[IMPACTO]
	if fa < 0 or fb < 0 or fa == fb:
		return {}
	var families: Array = data()["families"]
	var ida := str((families[fa] as Dictionary)["id"])
	var idb := str((families[fb] as Dictionary)["id"])
	for r: Dictionary in list:
		if (r["a"] == ida and r["b"] == idb) or (r["a"] == idb and r["b"] == ida):
			return r
	return {}


## Reações possíveis num time, para as telas: `members` = um Array de ids de tipo de golpe por membro (jogador primeiro).
## Sem repetição, na ordem de data.reactions.
static func team_reactions(members: Array) -> Array[Dictionary]:
	var found := {}
	for i in members.size():
		for j in range(i + 1, members.size()):
			for a: String in (members[i] as Array):
				for b: String in (members[j] as Array):
					var info := pair_info(a, b)
					if not info.is_empty():
						found[info["id"]] = true
	var out: Array[Dictionary] = []
	for r: Dictionary in data().get("reactions", []):
		if found.has(r["id"]):
			out.append(r)
	return out


func _ready() -> void:
	var d := data()
	var tune: Dictionary = d["tune"]
	meter_max = float(tune["max"])
	_enemy_cd = float(d["enemy_cd"])
	_mark_secs = float(d["mark_secs"])
	_global_gap = float(d["global_gap"])
	_per_tick = int(d["per_tick"])
	var families: Array = d["families"]
	_fam_of.resize(Mastery.TYPES.size())
	for t in Mastery.TYPES.size():
		_fam_of[t] = family_of(Mastery.TYPES[t])
	_pair.resize(families.size() * families.size())
	_pair.fill(-1)
	var index := {}
	for f in families.size():
		index[str((families[f] as Dictionary)["id"])] = f
	var list: Array = d["reactions"]
	for k in list.size():
		var r: Dictionary = list[k]
		_ids.append(str(r["id"]))
		_names.append(NAME_PREFIX + str(r["name"]))
		_radius.append(float(r["radius"]))
		_dmg.append(float(r["dmg"]))
		_stacks.append(int(r.get("stacks", 0)))
		if index.has(r["a"]) and index.has(r["b"]):
			var a: int = index[r["a"]]
			var b: int = index[r["b"]]
			_pair[a * families.size() + b] = k
			_pair[b * families.size() + a] = k
	fired.resize(list.size())
	_last_of.resize(list.size())
	_last_of.fill(-10.0)
	_mref.resize(SLOTS)
	_mref.fill(Combat.NONE)
	_mfam.resize(SLOTS)
	_msrc.resize(SLOTS)
	_muntil.resize(SLOTS)
	_cduntil.resize(SLOTS)
	_qid.resize(QUEUE_CAP)
	_qref.resize(QUEUE_CAP)
	_qat.resize(QUEUE_CAP)
	_qpair.resize(QUEUE_CAP)
	_pkind.resize(PULSE_CAP)
	_parg.resize(PULSE_CAP)
	_ptime.resize(PULSE_CAP)
	_pleft.resize(PULSE_CAP)
	_pref.resize(PULSE_CAP)
	_pat.resize(PULSE_CAP)
	_buf.resize(Combat.MAX_REFS)
	fx = Fx.new()
	fx.name = "ReactionFx"
	add_child(fx)


func _exit_tree() -> void:
	if Combat.reactions == self:
		Combat.reactions = null


## O time mudou (AllyTeam): liga o gancho do acerto só com companheiro; perder um deixa a barra pela metade.
func set_team(team: AllyTeam, lost: bool) -> void:
	_team = team
	if lost:
		meter *= float(data()["tune"]["keep_on_swap"])
	Combat.reactions = self if not team.allies.is_empty() else null


func ready_to_fire() -> bool:
	return meter >= meter_max and _team != null and not _team.allies.is_empty()


## Acerto de um golpe do tipo `tix` (Mastery.TYPES) em `ref` pelo membro `src` (0 jogador, 1 e 2 companheiros).
## Chamado por Combat.strike antes do dano: só lê e escreve a marca.
func on_hit(ref: int, tix: int, src: int) -> void:
	var i := (ref & HordeSystem.SLOT_MASK) if ref >= 0 else HORDE_SLOTS + ((-ref - 2) & Combat.SLOT_MASK)
	var fam := _fam_of[tix]
	var same := _mref[i] == ref
	if same and _muntil[i] > _clock and _msrc[i] != src and _clock >= _cduntil[i]:
		var other := int(_mfam[i])
		var id := IMPACTO if fam < 0 else _pair[other * 6 + fam]
		if id >= 0:
			if _clock - _last_of[id] < _global_gap or _qn >= QUEUE_CAP:
				return # a marca fica: o próximo acerto tenta de novo
			_last_of[id] = _clock
			_qid[_qn] = id
			_qref[_qn] = ref
			_qat[_qn] = Combat.pos(ref)
			_qpair[_qn] = mini(src, _msrc[i]) * 3 + maxi(src, _msrc[i])
			_qn += 1
			_muntil[i] = 0.0
			_cduntil[i] = _clock + _enemy_cd
			return
	if fam < 0:
		return
	if not same:
		_mref[i] = ref
		_cduntil[i] = 0.0
	_mfam[i] = fam
	_msrc[i] = src
	_muntil[i] = _clock + _mark_secs


func _physics_process(delta: float) -> void:
	_clock += delta
	var tune: Dictionary = data()["tune"]
	_budget = minf(float(tune["burst"]), _budget + float(tune["per_second"]) * delta)
	_heal_wait = maxf(0.0, _heal_wait - delta)
	if _qn > 0:
		_resolve_queue()
	if _pn > 0:
		_tick_pulses()


func _resolve_queue() -> void:
	var n := mini(_qn, _per_tick)
	for k in n:
		_resolve(_qid[k], _qref[k], _qat[k])
		_charge(int(_qpair[k]))
	for k in range(n, _qn):
		_qid[k - n] = _qid[k]
		_qref[k - n] = _qref[k]
		_qat[k - n] = _qat[k]
		_qpair[k - n] = _qpair[k]
	_qn -= n


## Enche a barra: repetir a dupla vale menos; o orçamento por segundo segura a horda grande.
func _charge(pair: int) -> void:
	var tune: Dictionary = data()["tune"]
	var want := float(tune["same_pair"] if pair == _last_pair else tune["new_pair"])
	var got := minf(want, _budget)
	_last_pair = pair
	_budget -= got
	meter = minf(meter_max, meter + got)


func _level() -> int:
	var run := get_tree().get_first_node_in_group("run")
	var lvl: Variant = run.get("level") if run != null else null
	return maxi(1, int(lvl)) if lvl != null else 1


func _base_dmg(id: int) -> float:
	var d := data()
	return float(d["dmg_base"]) * (1.0 + float(_level()) * float(d["dmg_level"])) * _dmg[id]


func _resolve(id: int, ref: int, at: Vector2) -> void:
	fired[id] += 1
	if Combat.is_alive(ref):
		at = Combat.pos(ref)
	var def: Dictionary = data()["reactions"][id]
	var radius := _radius[id]
	var dmg := _base_dmg(id)
	var nome := _names[id]
	var st := _stacks[id]
	fx.reaction(id, at, radius)
	var found := mini(Combat.each_in_circle(at, radius, _buf, false), TARGET_CAP)
	match id:
		CONDUCAO:
			var from := at
			var jumps := int(def["jumps"])
			for k in found:
				if jumps <= 0:
					break
				var t := _buf[k]
				if t == ref or not Combat.is_alive(t):
					continue
				var to := Combat.pos(t)
				fx.chain(from, to)
				from = to
				jumps -= 1
				Combat.hurt(t, dmg, nome)
			Combat.hurt(ref, dmg, nome)
			return
		SOTERRAMENTO:
			Combat.hurt(ref, dmg, nome)
		EXECUCAO:
			var below := float(def["below"])
			for k in found:
				var t := _buf[k]
				if not Combat.is_alive(t):
					continue
				if not Combat.is_heavy(t) and Combat.hp_ratio(t) < below:
					fx.execute(Combat.pos(t))
					Combat.hurt(t, _hp_left(t) * 2.0 + 1.0, nome)
				else:
					Combat.hurt(t, dmg, nome)
			return
		COLHEITA:
			_heal(float(def["heal"]), float(def["heal_gap"]))
		CURTO:
			_pulse(P_CURTO, id, float(def["every"]), int(def["pulses"]) - 1, Combat.NONE, at)
		PRAGA:
			_pulse(P_PRAGA, id, 0.25, int(float(def["secs"]) / 0.25), ref, at)
	for k in found:
		var t := _buf[k]
		if not Combat.is_alive(t):
			continue
		# Soterramento já bateu forte no alvo: os vizinhos levam metade.
		var hit := dmg * 0.5 if id == SOTERRAMENTO else dmg
		match id:
			VAPOR:
				Combat.blind(t, st)
			BROTACAO:
				Combat.anchor(t, st)
			ESTILHACO:
				Combat.cold(t, st)
			NEVOA:
				Combat.weak_apply(t, st)
			SOBRECARGA:
				if not Combat.is_heavy(t):
					var away := Combat.pos(t) - at
					if away.length_squared() > 0.01:
						Combat.displace(t, away.normalized() * float(def["knock"]) * Combat.knock_mul(t))
			CURTO:
				Combat.para(t, 1)
			COLAPSO:
				Combat.stun(t, float(def["secs"]) * (0.35 if Combat.is_heavy(t) else 1.0))
			PESADELO:
				Combat.confuse(t, st, hit)
			INCENDIO:
				Combat.ignite(t, st)
			FRATURA:
				Combat.vuln_apply(t, st)
				Combat.break_apply(t, st)
			PRAGA:
				Combat.poison(t, st)
			SOTERRAMENTO:
				Combat.anchor(t, st)
				if t == ref:
					continue
		Combat.hurt(t, hit, nome)


func _hp_left(ref: int) -> float:
	if ref >= 0:
		var h := Combat.horde()
		var i := h.index_of(ref) if h else -1
		return h.hp[i] + h.shield[i] if i >= 0 else 0.0
	var node := Combat.node_of(ref)
	return float(node.get("hp")) if node != null and node.get("hp") != null else 0.0


func _max_hp(ref: int) -> float:
	if ref >= 0:
		var h := Combat.horde()
		var i := h.index_of(ref) if h else -1
		return h.max_hp[i] if i >= 0 else 0.0
	var node := Combat.node_of(ref)
	return float(node.get("max_hp")) if node != null and node.get("max_hp") != null else 0.0


func _find_player() -> Node2D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	return _player


func _heal(share: float, gap: float) -> void:
	var p := _find_player()
	if p == null or _heal_wait > 0.0:
		return
	var hp := float(p.get("hp"))
	if hp <= 0.0:
		return
	_heal_wait = gap
	p.set("hp", minf(float(p.get("max_hp")), hp + float(p.get("max_hp")) * share))
	fx.heal(p.global_position)


func _pulse(kind: int, arg: int, wait: float, times: int, ref: int, at: Vector2) -> void:
	if _pn >= PULSE_CAP or times <= 0:
		return
	_pkind[_pn] = kind
	_parg[_pn] = arg
	_ptime[_pn] = _clock + wait
	_pleft[_pn] = times
	_pref[_pn] = ref
	_pat[_pn] = at
	_pn += 1


func _tick_pulses() -> void:
	var i := _pn - 1
	while i >= 0:
		if _clock >= _ptime[i] and _step_pulse(i):
			var last := _pn - 1
			_pkind[i] = _pkind[last]
			_parg[i] = _parg[last]
			_ptime[i] = _ptime[last]
			_pleft[i] = _pleft[last]
			_pref[i] = _pref[last]
			_pat[i] = _pat[last]
			_pn = last
		i -= 1


## Roda o pulso `i`; true = acabou.
func _step_pulse(i: int) -> bool:
	_pleft[i] -= 1
	match _pkind[i]:
		P_CURTO:
			var id := _parg[i]
			fx.pulse(id, _pat[i], _radius[id])
			var found := mini(Combat.each_in_circle(_pat[i], _radius[id], _buf, false), TARGET_CAP)
			var dmg := _base_dmg(id)
			for k in found:
				if Combat.is_alive(_buf[k]):
					Combat.hurt(_buf[k], dmg, _names[id])
			_ptime[i] += float((data()["reactions"][id] as Dictionary)["every"])
		P_PRAGA:
			var id := _parg[i]
			if Combat.is_alive(_pref[i]):
				_pat[i] = Combat.pos(_pref[i])
				_ptime[i] += 0.25
			else:
				fx.plague(_pat[i], _radius[id])
				var found := mini(Combat.each_in_circle(_pat[i], _radius[id], _buf, false), TARGET_CAP)
				for k in found:
					if Combat.is_alive(_buf[k]):
						Combat.poison(_buf[k], _stacks[id])
				return true
		P_COMBO:
			_combo_hit(_parg[i])
			_ptime[i] += 0.16
		P_LAYER:
			_combo_layer(_parg[i])
	return _pleft[i] <= 0


# ---------------------------------------------------------------- golpe combinado

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var pressed := (key != null and key.pressed and not key.echo and key.keycode == KEY) \
		or (pad != null and pad.pressed and pad.button_index == PAD)
	if pressed and fire_combo():
		get_viewport().set_input_as_handled()


## Forma do golpe combinado (índice em data.combo.shapes) para o tipo `type_id` do jogador.
static func shape_of(type_id: String) -> int:
	var shapes: Array = data()["combo"]["shapes"]
	for k in shapes.size():
		if ((shapes[k] as Dictionary)["types"] as Array).has(type_id):
			return k
	return 0


## Solta o golpe combinado, se a barra estiver cheia. Devolve true se saiu.
func fire_combo() -> bool:
	var p := _find_player()
	if not ready_to_fire() or p == null or get_tree().paused or float(p.get("hp")) <= 0.0:
		return false
	var combo: Dictionary = data()["combo"]
	var types: Array = Stats.mon_of(int(p.get("species"))).get("types", ["normal"])
	_combo_types.resize(0)
	_combo_types.append(Mastery.type_index(str(types[0])))
	for a in _team.allies:
		var t: Array = Stats.mon_of(a.dex).get("types", ["normal"])
		_combo_types.append(Mastery.type_index(str(t[0])))
	_combo_shape = shape_of(str(types[0]))
	var shape: Dictionary = combo["shapes"][_combo_shape]
	_combo_at = p.global_position
	_combo_aim = float(p.get("aim"))
	var full := 1.0 if _team.allies.size() >= 2 else float(combo["duo"])
	var hits := int(shape["hits"])
	_combo_dmg = float(combo["dmg_base"]) * (1.0 + float(_level()) * float(combo["dmg_level"])) * float(shape["dmg"]) * full / float(hits)
	meter = 0.0
	fx.combo(_combo_shape, _combo_at, _combo_aim, float(shape["size"]), _combo_types)
	var delay := float(combo["delay"])
	_pulse(P_COMBO, _combo_shape, delay, hits, Combat.NONE, _combo_at)
	for k in _team.allies.size():
		_pulse(P_LAYER, k + 1, delay + float(combo["layer_gap"]) * float(k + 1), 1, Combat.NONE, _combo_at)
	combo_fired.emit()
	return true


## Alvos da forma do golpe combinado, em `_buf`. Devolve quantos.
func _combo_targets() -> int:
	var shape: Dictionary = data()["combo"]["shapes"][_combo_shape]
	var size := float(shape["size"])
	var found := Combat.each_in_circle(_combo_at, size, _buf, false)
	var half := float(shape["width"])
	if half <= 0.0:
		return found
	var dir := Vector2.from_angle(_combo_aim)
	var n := 0
	for k in found:
		var d := Combat.pos(_buf[k]) - _combo_at
		var along := d.dot(dir)
		if along >= -half * 0.5 and absf(d.cross(dir)) <= half + Combat.radius(_buf[k]):
			_buf[n] = _buf[k]
			n += 1
	return n


func _combo_damage(ref: int, dmg: float) -> void:
	if Combat.is_heavy(ref):
		dmg = minf(dmg, _max_hp(ref) * float(data()["combo"]["boss_cap"]))
	Combat.hurt(ref, dmg, COMBO_NAME)


func _combo_hit(_shape: int) -> void:
	var n := _combo_targets()
	for k in n:
		if Combat.is_alive(_buf[k]):
			_combo_damage(_buf[k], _combo_dmg)


## A camada do companheiro `slot` (1 ou 2): efeito pela família do tipo dele, na área da forma.
func _combo_layer(slot: int) -> void:
	if slot >= _combo_types.size():
		return
	var combo: Dictionary = data()["combo"]
	var shape: Dictionary = combo["shapes"][_combo_shape]
	var type_i := _combo_types[slot]
	fx.combo_layer(slot, type_i, _combo_shape, _combo_at, _combo_aim, float(shape["size"]))
	var fam := _fam_of[type_i] if type_i >= 0 else -1
	var fid := "" if fam < 0 else str((data()["families"][fam] as Dictionary)["id"])
	var dmg := _combo_dmg * float(shape["hits"]) * float(combo["layer_dmg"])
	var n := _combo_targets()
	for k in n:
		var t := _buf[k]
		if not Combat.is_alive(t):
			continue
		var part := dmg
		match fid:
			"water":
				Combat.cold(t, 3)
				Combat.slow(t, 0.4, 3.0)
			"shock":
				Combat.stun(t, 0.4 if Combat.is_heavy(t) else 1.4)
			"wound":
				Combat.ignite(t, 5)
			"trap":
				Combat.anchor(t, 6)
				Combat.slow(t, 0.55, 3.0)
			"break":
				Combat.vuln_apply(t, 6)
				Combat.break_apply(t, 3)
			"shade":
				Combat.weak_apply(t, 6)
			_:
				part *= 2.0 # Normal: só força
		_combo_damage(t, part)
