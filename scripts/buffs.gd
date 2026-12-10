class_name Buffs
extends RefCounted

## Potenciadores do jogador (plano 2026-12-03-potenciadores, T1; web: js/systems/buffs.js). Cada golpe de buff é uma
## fonte com acúmulos e validade: cada lançamento soma 1 acúmulo (até `stacks`) e renova a duração (`dur`); passada a
## duração, os acúmulos zeram. O valor que vale por canal (ataque, ataque físico, ataque especial, velocidade, defesa,
## regeneração) é o da MELHOR fonte, não a soma: dois golpes de defesa não empilham, mas canais diferentes convivem.
## O bônus de tipo (`typeBoost`) e a defesa por tipo (`defType`) seguem a mesma regra por tipo.
## Duas fontes no máximo em jogo (as vagas), então tudo aqui é vetor pequeno e fixo, sem Dictionary por fonte no laço.

const ATK := 0
const PATK := 1
const SATK := 2
const SPD := 3
const DEF := 4
const REGEN := 5
const CHANNELS := 6
const CHANNEL_OF := {"atk": ATK, "patk": PATK, "satk": SATK, "spd": SPD, "def": DEF, "regen": REGEN}
const MAX_SOURCES := 4

# Fontes: o golpe que as lançou e o estado de cada uma (índice = fonte).
var _id: Array[StringName] = []
var _n := PackedInt32Array()
var _t := PackedFloat32Array()
var _type: Array[StringName] = []
## Quantia por acúmulo de cada canal, por fonte: índice = fonte * CHANNELS + canal.
var _amount := PackedFloat32Array()
var _type_boost: Array[Dictionary] = []
var _def_type: Array[Dictionary] = []
## Por fonte: idade desde que ligou (s), atraso do efeito de regeneração, arrasto de andar por acúmulo e os extras
## psíquicos por acúmulo (Meditação: confAdd; Poder Cósmico: mindAdd, confDur).
var _age := PackedFloat32Array()
var _delay := PackedFloat32Array()
var _drag := PackedFloat32Array()
## Terra (golpes-terra T1): Ancorado extra por acúmulo (Lama Esportiva) e o bônus de regeneração por inimigo
## ancorado perto (Reforçar: `anchorRegen` até `anchorCap`), com o fator lido por último.
var _root_add := PackedFloat32Array()
var _anchor_per := PackedFloat32Array()
var _anchor_cap := PackedInt32Array()
var _anchor_mul := PackedFloat32Array()
var _anchor_left := 0.0
## Ancorado extra por acerto de Terra de quem lançou (fração).
var root_add_rate := 0.0
var _conf_add := PackedFloat32Array()
var _mind_add := PackedFloat32Array()
var _conf_dur := PackedFloat32Array()
var _cap := PackedInt32Array() ## acúmulos máximos de cada fonte
var _dur := PackedFloat32Array() ## duração cheia de cada fonte (o painel de buffs da HUD mostra o fio do tempo)
var _name: Array[String] = [] ## nome do golpe de cada fonte (painel de buffs da HUD)
var _wx: Array[Dictionary] = [] ## `wx` do golpe: multiplicador dos atributos por clima (buffs.js wxMul)
var _wx_seen := "" ## clima visto no último recálculo
var _has_wx := false
var _count := 0
## Ligações a potenciadores de outras unidades (companheiros): ver set_links.
var _me: Node2D
var _links: Array[Buffs] = []
var _link_nodes: Array[Node2D] = []
var _link_in := PackedByteArray()
var _link_ver := PackedInt32Array()
## Sobe a cada recálculo: quem está ligado a esta unidade sabe quando reler.
var version := 0
## Alcance da aura de quem lança (buffs.js RADIUS; data/allies.json aura_radius).
var aura_radius := 200.0

# Valor efetivo por canal (a melhor fonte): acúmulos, quantia e tempo que resta.
var eff_n := PackedInt32Array()
var eff_amount := PackedFloat32Array()
var eff_t := PackedFloat32Array()
## Bônus de dano por tipo de golpe e redução de dano recebido por tipo (a melhor fonte por tipo).
var type_boost: Dictionary = {}
var def_type: Dictionary = {}
## Fatores prontos para o jogador ler sem conta por quadro: 1 + n × quantia.
var atk_factor := 1.0
var spd_factor := 1.0
var cat_factor := PackedFloat32Array([1.0, 1.0]) # [físico, especial]: patk e satk
var def_reduce := 0.0
var regen_add := 0.0
## Multiplicador de andar dos potenciadores com arrasto (Defesa de Ferro, Lama Esportiva: 1 − drag × mín(6; acúmulos)).
var drag_factor := 1.0
## Psíquicos: acúmulos de Confusão extra por golpe (fração, soma por golpe), + k da Ressonância, + s de Confusão.
var conf_add_rate := 0.0
var mind_k_add := 0.0
var conf_dur_add := 0.0


func _init() -> void:
	eff_n.resize(CHANNELS)
	eff_amount.resize(CHANNELS)
	eff_t.resize(CHANNELS)


## Há alguma fonte ativa (acúmulo > 0)?
func active() -> bool:
	for i in _count:
		if _n[i] > 0:
			return true
	return false


## Soma dos acúmulos das fontes que valem para esta unidade: as próprias e as ligadas no alcance (Poder Armazenado).
func total_stacks() -> int:
	var sum := 0
	for i in _count:
		sum += _n[i]
	for k in _links.size():
		if _link_in[k] == 1:
			for i in _links[k]._count:
				sum += _links[k]._n[i]
	return sum


## Número de acúmulos da fonte `id` (0 se não há).
func stacks_of(id: StringName) -> int:
	var i := _find(id)
	return _n[i] if i >= 0 else 0


## Acúmulos somados das fontes ativas do tipo `type` (Combate Corpo a Corpo: cada um alivia a perda de defesa).
func stacks_of_type(type: StringName) -> int:
	var sum := 0
	for i in _count:
		if _type[i] == type and _n[i] > 0:
			sum += _n[i]
	return sum


## Soco Crescente: soma `add_n` acúmulos (até o teto de cada uma) e `add_t` s de duração às fontes ativas do tipo `type`.
## Devolve true se alguma fonte recebeu.
func boost_type(type: StringName, add_n: int, add_t: float) -> bool:
	var fed := false
	for i in _count:
		if _type[i] == type and _n[i] > 0:
			_n[i] = mini(_cap[i], _n[i] + add_n)
			_t[i] += add_t
			fed = true
	if fed:
		_recompute()
	return fed


## Tempo que falta para a fonte `id` expirar (0 se não está ativa).
func time_left(id: StringName) -> float:
	var i := _find(id)
	return _t[i] if i >= 0 and _n[i] > 0 else 0.0


## Lança o potenciador `move` (uma instância de data/moves.json com os níveis aplicados): +1 acúmulo até `stacks`,
## duração renovada (buffs.js cast). `potency` multiplica as quantias (a eficiência dos companheiros: 0,5 + 0,1 por
## nível de "Treino de ajudantes"; o jogador usa 1).
func cast(move: Dictionary, potency := 1.0) -> void:
	if move.has("weather"):
		# Tempestade de Areia (combat.js:723): põe o clima em vez de somar atributos.
		if str(move["weather"]) == "sand":
			Weather.boost_sand(float(move.get("dur", 20.0))) # +10% de andar a Terra/Pedra/Aço (combat-ground.js:184)
		var wr: Node = (Engine.get_main_loop() as SceneTree).get_first_node_in_group("weather_run") # sem tipo: o check carrega este script sem autoloads
		if wr != null:
			wr.call("ensure_kind", str(move["weather"]), float(move.get("dur", 20.0)))
		return
	var id := StringName(str(move.get("id", "")))
	var i := _find(id)
	if i < 0:
		if _count >= MAX_SOURCES:
			return
		i = _count
		_count += 1
		_id.append(id)
		_n.append(0)
		_t.append(0.0)
		_type.append(&"")
		_amount.resize(_count * CHANNELS)
		_type_boost.append({})
		_def_type.append({})
		_age.append(0.0)
		_delay.append(0.0)
		_drag.append(0.0)
		_root_add.append(0.0)
		_anchor_per.append(0.0)
		_anchor_cap.append(0)
		_anchor_mul.append(1.0)
		_conf_add.append(0.0)
		_mind_add.append(0.0)
		_conf_dur.append(0.0)
		_cap.append(1)
		_dur.append(0.0)
		_name.append("")
		_wx.append({})
	if _n[i] <= 0:
		_age[i] = 0.0 # volta a ligar: o atraso do Desejo conta de novo (buffs.js: wasOff)
	_cap[i] = int(move.get("stacks", 1))
	_wx[i] = move.get("wx", {})
	_has_wx = _has_wx or not (_wx[i] as Dictionary).is_empty()
	_n[i] = mini(_cap[i], _n[i] + 1)
	_t[i] = float(move.get("dur", 7.0))
	_dur[i] = _t[i]
	_name[i] = str(move.get("name", id))
	_type[i] = StringName(str(move.get("type", "")))
	_delay[i] = float(move.get("delay", 0.0))
	_drag[i] = float(move.get("drag", 0.0))
	_root_add[i] = float(move.get("rootAdd", 0.0))
	_anchor_per[i] = float(move.get("anchorRegen", 0.0))
	_anchor_cap[i] = int(move.get("anchorCap", 0))
	_conf_add[i] = float(move.get("confAdd", 0.0))
	_mind_add[i] = float(move.get("mindAdd", 0.0))
	_conf_dur[i] = float(move.get("confDur", 0.0))
	for c in CHANNELS:
		_amount[i * CHANNELS + c] = 0.0
	if move.has("stats"):
		var stats: Dictionary = move["stats"]
		for key: Variant in stats:
			_amount[i * CHANNELS + int(CHANNEL_OF[str(key)])] = float(stats[key]) * potency
	elif move.has("stat"):
		_amount[i * CHANNELS + int(CHANNEL_OF[str(move["stat"])])] = float(move.get("amount", 0.0)) * potency
	_type_boost[i] = _scaled(move.get("typeBoost", {}), potency)
	_def_type[i] = _scaled(move.get("defType", {}), potency)
	_recompute()


static func _scaled(map: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key: Variant in map:
		out[key] = float(map[key]) * k
	return out


## Liga esta unidade aos potenciadores de outras (jogador e companheiros se buffam dentro da aura: buffs.js
## bestSources). `casters[k]` é o nó de `others[k]`; vale o que estiver a `aura_radius × radius_mul` dele.
func set_links(me: Node2D, others: Array[Buffs], casters: Array[Node2D]) -> void:
	_me = me
	_links = others
	_link_nodes = casters
	_link_in.resize(others.size())
	_link_in.fill(0)
	_link_ver.resize(others.size())
	_link_ver.fill(-1)
	_recompute()


## A unidade `k` ligada está dentro do alcance do potenciador dela?
func _linked_in_range(k: int) -> bool:
	var caster := _link_nodes[k]
	if _me == null or caster == null or not is_instance_valid(caster) or not is_instance_valid(_me):
		return false
	var rm: Variant = caster.get("radius_mul")
	var r := aura_radius * (float(rm) if rm != null and float(rm) > 0.0 else 1.0)
	return _me.global_position.distance_squared_to(caster.global_position) <= r * r


## Passa o tempo: as fontes envelhecem e expiram (buffs.js tickPersonal). Só recalcula quando algo expira.
func tick(delta: float) -> void:
	var changed := false
	for i in _count:
		if _n[i] <= 0:
			continue
		var was_delayed := _age[i] < _delay[i]
		_age[i] += delta
		if was_delayed and _age[i] >= _delay[i]:
			changed = true # o atraso acabou: a regeneração do Desejo entra
		_t[i] -= delta
		if _t[i] <= 0.0:
			_n[i] = 0
			changed = true
	for k in _links.size():
		var inside := _linked_in_range(k)
		if (1 if inside else 0) != _link_in[k] or _links[k].version != _link_ver[k]:
			changed = true
	if _has_wx and Weather.kind != _wx_seen:
		changed = true # o clima mudou: os potenciadores com `wx` valem outro número
	if changed:
		_recompute()


## Reforçar (combat-ground.js groundTick): a cada `every` s devolve o teto de inimigos ancorados a contar, ou 0
## se não há o que ler agora. Quem conta é o Combat (read_anchor); este script não conhece os autoloads.
func anchor_due(delta: float, every: float) -> int:
	var src := _anchor_source()
	if src < 0:
		_anchor_left = 0.0
		return 0
	_anchor_left -= delta
	if _anchor_left > 0.0:
		return 0
	_anchor_left = every
	return _anchor_cap[src]


## Ajusta a regeneração do Reforçar para `n` inimigos ancorados perto (buffs.js anchorMul).
func set_anchored(n: int) -> void:
	var src := _anchor_source()
	if src < 0:
		return
	var mul := 1.0 + _anchor_per[src] * float(n)
	if not is_equal_approx(mul, _anchor_mul[src]):
		_anchor_mul[src] = mul
		_recompute()


## Fonte ativa com bônus por ancorado (-1 = nenhuma); as expiradas voltam ao fator 1.
func _anchor_source() -> int:
	var src := -1
	for i in _count:
		if _anchor_per[i] > 0.0 and _n[i] > 0:
			src = i
		elif _anchor_mul[i] != 1.0:
			_anchor_mul[i] = 1.0
	return src


## Zera tudo (começo da run).
func clear() -> void:
	_id.clear()
	_n.clear()
	_t.clear()
	_type.clear()
	_amount.clear()
	_type_boost.clear()
	_def_type.clear()
	_age.clear()
	_delay.clear()
	_drag.clear()
	_root_add.clear()
	_anchor_per.clear()
	_anchor_cap.clear()
	_wx.clear()
	_has_wx = false
	_anchor_mul.clear()
	_anchor_left = 0.0
	_conf_add.clear()
	_mind_add.clear()
	_conf_dur.clear()
	_cap.clear()
	_dur.clear()
	_name.clear()
	_count = 0
	_recompute()


# ---------------------------------------------------------------- leitura das fontes (painel de buffs da HUD)
# Plano 2026-12-11-correcoes-2, item 3: a HUD lista cada fonte ativa (acúmulos, tempo e o efeito dela). Só leitura, sem
# alocar; os índices são estáveis na run (fontes só entram no fim; `clear` zera tudo).

func source_count() -> int:
	return _count


func source_id(i: int) -> StringName:
	return _id[i]


func source_name(i: int) -> String:
	return _name[i]


func source_type(i: int) -> StringName:
	return _type[i]


func source_stacks(i: int) -> int:
	return _n[i]


func source_cap(i: int) -> int:
	return _cap[i]


func source_time(i: int) -> float:
	return _t[i] if _n[i] > 0 else 0.0


func source_dur(i: int) -> float:
	return _dur[i]


## Quantia por acúmulo da fonte `i` no canal `c`, já com o fator do clima de agora (`wx`) e o do Reforçar.
func source_amount(i: int, c: int) -> float:
	var amount := _amount[i * CHANNELS + c]
	if amount == 0.0:
		return 0.0
	if c == REGEN:
		amount *= _anchor_mul[i]
	if not _wx[i].is_empty():
		amount *= float(_wx[i].get(Weather.kind, 1.0))
	return amount


## Bônus de dano por tipo e redução de dano por tipo da fonte `i`, por acúmulo (tipo → fração). Não copiar no laço.
func source_type_boost(i: int) -> Dictionary:
	return _type_boost[i]


func source_def_type(i: int) -> Dictionary:
	return _def_type[i]


## Unidades ligadas (companheiros): quantas, e a `k`-ésima se o potenciador dela alcança esta unidade agora (senão null).
func link_count() -> int:
	return _links.size()


func linked(k: int) -> Buffs:
	return _links[k] if k < _link_in.size() and _link_in[k] == 1 else null


func _find(id: StringName) -> int:
	for i in _count:
		if _id[i] == id:
			return i
	return -1


## Canal a canal vale a melhor fonte (n × quantia); bônus por tipo, o melhor por tipo (buffs.js recompute). Entram
## as fontes da própria unidade e as das ligadas que estão no alcance.
func _recompute() -> void:
	for c in CHANNELS:
		eff_n[c] = 0
		eff_amount[c] = 0.0
		eff_t[c] = 0.0
	type_boost = {}
	def_type = {}
	drag_factor = 1.0
	root_add_rate = 0.0
	conf_add_rate = 0.0
	mind_k_add = 0.0
	conf_dur_add = 0.0
	_fold(self, true)
	for k in _links.size():
		var inside := _linked_in_range(k)
		_link_in[k] = 1 if inside else 0
		_link_ver[k] = _links[k].version
		if inside:
			_fold(_links[k], false)
	atk_factor = 1.0 + float(eff_n[ATK]) * eff_amount[ATK]
	spd_factor = 1.0 + float(eff_n[SPD]) * eff_amount[SPD]
	cat_factor[0] = 1.0 + float(eff_n[PATK]) * eff_amount[PATK]
	cat_factor[1] = 1.0 + float(eff_n[SATK]) * eff_amount[SATK]
	def_reduce = float(eff_n[DEF]) * eff_amount[DEF]
	regen_add = float(eff_n[REGEN]) * eff_amount[REGEN]
	_wx_seen = Weather.kind
	version += 1


## Soma ao efetivo as fontes de `src`. Arrasto, Confusão e Ressonância só valem para quem lançou (`own`).
func _fold(src: Buffs, own: bool) -> void:
	for i in src._count:
		if src._n[i] <= 0:
			continue
		if own:
			drag_factor *= 1.0 - src._drag[i] * float(mini(6, src._n[i]))
			root_add_rate += src._root_add[i] * float(src._n[i])
			conf_add_rate += src._conf_add[i] * float(src._n[i])
			mind_k_add += src._mind_add[i] * float(src._n[i])
			conf_dur_add += src._conf_dur[i] * float(src._n[i])
		var delayed := src._age[i] < src._delay[i]
		for c in CHANNELS:
			var amount := src._amount[i * CHANNELS + c]
			if amount == 0.0 or (delayed and c == REGEN):
				continue
			if c == REGEN:
				amount *= src._anchor_mul[i]
			if not src._wx[i].is_empty():
				amount *= float(src._wx[i].get(Weather.kind, 1.0))
			if float(src._n[i]) * amount > float(eff_n[c]) * eff_amount[c]:
				eff_n[c] = src._n[i]
				eff_amount[c] = amount
				eff_t[c] = src._t[i]
		for t: Variant in src._type_boost[i]:
			var v := float(src._n[i]) * float(src._type_boost[i][t])
			if v > float(type_boost.get(t, 0.0)):
				type_boost[t] = v
		for t: Variant in src._def_type[i]:
			var v := float(src._n[i]) * float(src._def_type[i][t])
			if v > float(def_type.get(t, 0.0)):
				def_type[t] = v
