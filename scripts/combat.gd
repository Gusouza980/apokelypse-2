extends Node

## Autoload `Combat` (plano horda-em-lote, T7): a única porta para achar e ferir alvos.
## Alvos são de dois tipos, atrás de uma referência inteira (`ref`):
## - horda em lote (HordeSystem): ref >= 0, o próprio handle (slot + geração);
## - nós (wild_enemy de chefe/lendário/finale): ref <= -2, slot + geração numa
##   lista pequena, registrada no _ready e removida no _exit_tree.
## NONE (-1) = nenhum. Uma ref guardada continua segura: is_alive() diz se ela ainda vale.
##
## As consultas devolvem *candidatos*: alvos cujo círculo (centro + raio do alvo) encosta no
## círculo pedido. Cada golpe aplica o próprio teste exato (cone, anel, retângulo), como antes.
## Ordem: nós na ordem de registro (a mesma do antigo grupo "enemy": ordem de spawn), depois a
## horda na ordem da grade. A ordem decide quem um golpe de alvo único acerta primeiro.

const NONE := -1
## Tamanho de buffer que cabe todos os alvos (horda + nós). Quem consulta aloca uma vez.
const MAX_REFS := 4096 + 1024
const SLOT_BITS := 10  # até 1024 nós registrados
const SLOT_MASK := (1 << SLOT_BITS) - 1
const GEN_MASK := 0xFFFFF

## Raio de corpo de quem não declara `radius` (wild_enemy.RADIUS antigo).
const DEFAULT_RADIUS := 14.0

var _nodes: Array[Node2D] = []
var _gen := PackedInt32Array()
var _free := PackedInt32Array()
## 1 = o nó é um objeto do mapa (baú), não um inimigo: os golpes o acertam, mas mira, contagens e escolhas o ignoram.
var _prop := PackedByteArray()
## Slots na ordem de registro (os slots livres são reaproveitados, a ordem não).
var _order := PackedInt32Array()
var _slot_of := {}  # instance_id -> slot, só para unregister

var _horde: HordeSystem
var _horde_checked_frame := -1
var _grid_out := PackedInt32Array()
var _scratch := PackedInt32Array()
const PREY_MAX := 8
var _mag_buf := PackedInt32Array() ## candidatos do ímã (escolha e puxão)
var _prey_buf := PackedInt32Array() ## candidatos da mira `prey`
var _prey_lost := PackedFloat64Array() ## 64 bits: o empate compara com o valor calculado em double
var _prey_d2 := PackedFloat64Array()

var _mul_frame := -1
var _mul := 1.0

## Visual da Combustão (visual das evoluções): estouro em lote no FireFx, no máximo COMBUST_FX_CAP por quadro de
## física (o Superaquecimento evoluído pode estourar dezenas de alvos de uma vez); o resto só leva o dano.
const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
const COMBUST_FX_CAP := 8
const COMBUST_EMBER := Color(1.0, 0.6, 0.18)
const Infestation := preload("res://scripts/infestation.gd")
const GroundTerrain := preload("res://scripts/ground_terrain.gd")
## Grupos da Infestação (golpes de Inseto).
var infest: Infestation
var terrain: GroundTerrain
var _combust_frame := -1
var _combust_fx_n := 0

# ---------------------------------------------------------------- estados de tipo (plano
# golpes-psiquico-veneno, T1). Cada golpe vira um "perfil" registrado uma vez por lançamento:
# veneno, Gravemente envenenado, Corroído, confusão por golpe, Colheita, k da Ressonância e se é
# Psíquico. strike() usa o perfil sem consultar Dictionary no acerto.
var _prof_of: Dictionary = {} ## id do golpe -> índice
var _p_poison := PackedInt32Array()
var _p_bad := PackedInt32Array()
var _p_corrode := PackedFloat32Array()
var _p_conf := PackedInt32Array()
var _p_dragon := PackedByteArray()
var _p_curse := PackedInt32Array() ## Sombrio: acúmulos de Anticura por acerto (campo `curse`, padrão 1)
var _p_fear := PackedFloat32Array() ## Sombrio: segundos de Medo direto por acerto (campo `fear`)
var _p_ghost := PackedInt32Array() ## Fantasma: 1 = golpe do tipo (×1,22 contra dano contínuo)
var _p_slowdur := PackedFloat32Array() ## segundos da lentidão do golpe (campo `slowDur`; padrão `slow_dur`)
var _p_hex := PackedFloat32Array() ## Fantasma: o dano × `hex` contra quem tem dano contínuo ou lentidão (Feitiço)
var _p_hexc := PackedFloat32Array() ## Fantasma: segundos de Maldição que o acerto deixa (campo `curse`)
var _prof_name := PackedStringArray() ## nome do golpe de cada perfil (resumo do dano contínuo)
var _p_pair := PackedInt32Array() ## Sombrio: par do golpe (1 Mordida+Rosnado, 2 Soco+Pulso, 3 Ladrão+Sombra, 4 Derrubar+Sombra)
var _p_strip := PackedInt32Array() ## Sombrio (Derrubar): tira o escudo de quem acerta
var _p_thief := PackedFloat32Array() ## Sombrio (Ladrão): chance de o acerto soltar uma gema extra
var _p_fearat := PackedInt32Array() ## Sombrio: Anticura mínima que o alvo já tinha para o golpe assustar (campo `fearAt`)
var _p_fearsecs := PackedFloat32Array() ## e os segundos de Medo (`fearSecs`)
var _p_chase := PackedFloat32Array() ## Sombrio: o dano × `chase` contra quem foge de medo (Perseguição)
var _p_break := PackedInt32Array() ## Aço: Armadura rota por acerto (todo golpe de Aço que não é buff: 1)
var _p_magnet := PackedInt32Array() ## Aço: acúmulos de Ímã por acerto (campo `magnet`)
var _p_magdmg := PackedFloat32Array() ## Aço: +dano por Ímã que o alvo já tinha (`magnetDmg`)
var _p_magcap := PackedFloat32Array() ## e o teto desse bônus (`magnetDmgCap`, padrão 4 × `magnetDmg`)
var _p_weak := PackedInt32Array() ## Fada: acúmulos de Fraqueza por acerto (campo `weak`, padrão 1)
var _p_wound := PackedByteArray() ## Dragão: o acerto aplica Ferida (campo `wound` do golpe)
var _p_woundk := PackedFloat32Array() ## Dragão: k da regra do tipo (`woundK` do golpe; padrão 1)
## Fração de Confusão extra guardada entre golpes (Meditação).
var _conf_frac := 0.0
var _p_reap := PackedInt32Array()
var _p_mindk := PackedFloat32Array()
## Categoria do golpe (Stats.PHYSICAL, Stats.SPECIAL ou Stats.NONE), para a defesa do alvo.
var _p_cat := PackedInt32Array()
var _p_psychic := PackedByteArray()
## Golpe crítico (plano golpes-voador, T1; combat.js isCrit): chance do golpe e a extra contra envenenados.
var _p_crit := PackedFloat32Array()
var _p_crit_wound := PackedFloat32Array() ## Dragão (Garra): chance de crítico extra contra quem perdeu metade da vida
var _p_tix := PackedInt32Array() ## índice do tipo do golpe em Mastery.TYPES (crítico da maestria; -1 sem tipo)
var _p_crit_poison := PackedFloat32Array()
## Ligado enquanto o dano é de um companheiro: a chance de crítico do jogador não vale para ele (web: critChance 0).
var by_ally := false
## Com `by_ally`: as melhorias da Infestação de quem está causando o dano (kit_of).
var ally_kit := 0
const KIT_SHIFT := 4
const KIT_MASK := (1 << KIT_SHIFT) - 1
const KIT_ROOT_SHIFT := 8 ## 16 bits: Ancorado extra por acerto do companheiro, em centésimos
const KIT_SRC_SHIFT := 24 ## vaga do companheiro + 1, para as reações saberem quem acertou (0 = jogador)
## Reações com companheiros (reactions.gd); null sem companheiro no time.
var reactions: Reactions
## Ligado durante o `hurt` de um acerto crítico, para o número de dano; quem desenha consome com take_crit().
var crit_now := false
## Ligado durante o `hurt` de um acerto de Terra que o Ancorado multiplicou acima de ×ROOT_NUM_AT: o número sai marrom
## (type-status.js; plano golpes-terra, T5). Só o desenho; quem desenha consome com take_root_hit().
var root_hit_now := false
const ROOT_NUM_AT := 1.15
const ROOT_NUM_COLOR := Color("b8864e")
## Estados de Água, Elétrico e Planta (estados-de-tipo, T1): acúmulos por acerto (statusK = 1).
var _p_soak := PackedInt32Array()
var _p_para := PackedInt32Array()
## Gelo (golpes-gelo T1): Frio por acerto de golpe de Gelo, e se o golpe quebra um alvo quebradiço (físico ou de Pedra).
var _p_cold := PackedInt32Array()
var _p_coldcrit := PackedByteArray() ## Sopro Gélido: crítico garantido em quem já tem Frio
var _p_chill := PackedFloat32Array() ## Avalanche: multiplicador do dano contra quem está congelado (Frio no teto); 0 = não lê
var _p_brit := PackedInt32Array()
var _p_leech := PackedInt32Array()
## Cegueira dos golpes Voadores e empurrão dos Voadores (plano golpes-voador, T2) e de Inseto (golpes-inseto, T3).
var _p_blind := PackedInt32Array()
var _p_push := PackedFloat32Array()
var _p_slow := PackedFloat32Array() ## lentidão no acerto (combat.js:2310), T3
## Quantos o golpe liga na Infestação, contando o atingido (0 = não infesta).
var _p_root := PackedInt32Array() ## Ancorado por acerto de golpe de Terra (0 = outro tipo)
var _p_edge := PackedInt32Array() ## Gume de Pedra: crítico garantido contra quem tem esta quantidade de Astilhas (0 = não lê)
var _p_shard := PackedInt32Array() ## Fragmentado por acerto de golpe de Pedra (0 = outro tipo)
var _p_group := PackedFloat32Array() ## Lutador: dano × isto contra Agrupados (0 = não lê)
var _p_stuncrit := PackedByteArray() ## Quebra-Telha: crítico garantido em quem está atordoado
var _p_eat := PackedFloat32Array() ## Lutador: dano a mais por Vulnerável consumido (0 = não consome)
var _p_vuln := PackedInt32Array() ## Vulnerável por acerto de golpe de Lutador (0 = outro tipo)
var _p_seism := PackedFloat32Array() ## `seismK`: peso do Ancorado no dano (2 = golpe sísmico)
## Ancorado que o alvo do último acerto tinha antes dele (o web empurra com o valor de antes).
var _pre_ref := -1
var _pre_root := 0
## Frações do Ancorado extra da Lama Esportiva: a do jogador e a dos companheiros.
var _root_frac := 0.0
var _ally_root_frac := 0.0
var _anchor_out := PackedInt32Array()
var _shat_a := PackedInt32Array() ## alvos do estouro do Fragmentado (um buffer por nível da cadeia)
var _shat_b := PackedInt32Array()
var shat_depth := 0 ## nível da cadeia de estouros em curso
var _p_infest := PackedInt32Array()
## Perfil do estalo do Desvarío (Psíquico, 1 de confusão; combat-psychic.js DESV_M).
var desv_prof := -1
var _desv_active := 0


func _physics_process(delta: float) -> void:
	infest.tick(delta)
	terrain.tick(delta)


func _ready() -> void:
	infest = Infestation.new()
	terrain = GroundTerrain.new()
	desv_prof = profile({"id": "desvario", "type": "psychic", "conf": 1})
	_grid_out.resize(4096)
	_anchor_out.resize(MAX_REFS)
	_shat_a.resize(MAX_REFS)
	_shat_b.resize(MAX_REFS)
	_scratch.resize(MAX_REFS)
	_prey_buf.resize(MAX_REFS)
	_mag_buf.resize(MAX_REFS)
	_prey_lost.resize(PREY_MAX)
	_prey_d2.resize(PREY_MAX)


# --- Registro de alvos que são nós ----------------------------------------------------------

func register(node: Node2D) -> void:
	if _slot_of.has(node.get_instance_id()):
		return
	var slot: int
	if _free.is_empty():
		slot = _nodes.size()
		_nodes.append(node)
		_gen.append(0)
		_prop.append(0)
	else:
		slot = _free[_free.size() - 1]
		_free.resize(_free.size() - 1)
		_nodes[slot] = node
	_slot_of[node.get_instance_id()] = slot
	_prop[slot] = 1 if node.is_in_group("prop") else 0
	_order.append(slot)


func unregister(node: Node2D) -> void:
	var id := node.get_instance_id()
	if not _slot_of.has(id):
		return
	var slot: int = _slot_of[id]
	var group: Variant = node.get("infest")
	if group != null and int(group) > 0:
		infest.leave(_node_ref(slot), int(group))
		node.set("infest", 0)
	_slot_of.erase(id)
	_order.remove_at(_order.find(slot))
	_nodes[slot] = null
	_gen[slot] = (_gen[slot] + 1) & GEN_MASK
	_free.append(slot)


# --- Consultas -------------------------------------------------------------------------------

## Candidatos a até `radius` (+ raio do alvo) de `center`. Escreve refs em `out`, devolve quantas.
func each_in_circle(center: Vector2, radius: float, out: PackedInt32Array, props := true) -> int:
	var cap := out.size()
	var n := 0
	for slot in _order:
		if _prop[slot] == 1 and not props:
			continue
		var node := _nodes[slot]
		if not node.is_inside_tree() or not node.visible:
			continue
		var reach := radius + _node_radius(node)
		if center.distance_squared_to(node.global_position) <= reach * reach:
			if n >= cap:
				return n
			out[n] = _node_ref(slot)
			n += 1
	var h := _get_horde()
	if h == null:
		return n
	var found := h.grid.query_circle(center, radius + Balance.horde_radius, _grid_out)
	var flags := h.flags
	var handle := h.handle
	for k in found:
		var i := _grid_out[k]
		if i >= h.count or (flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		if n >= cap:
			return n
		out[n] = handle[i]
		n += 1
	return n


## Todos os alvos vivos (nós e horda).
func all(out: PackedInt32Array) -> int:
	return each_in_circle(Vector2.ZERO, 1.0e7, out, false)


## O primeiro alvo com o centro a até `reach` + raio dele. NONE se nenhum.
func first_in_circle(center: Vector2, reach: float) -> int:
	var n := each_in_circle(center, reach, _scratch, false)
	for k in n:
		var ref := _scratch[k]
		var r := reach + radius(ref)
		if center.distance_squared_to(pos(ref)) <= r * r:
			return ref
	return NONE


## Fere todo alvo com o centro a até `radius` + raio dele. Devolve quantos acertou.
func hit_circle(center: Vector2, radius_: float, dmg: float, nome: String, burn: int = 0, cat: int = Stats.NONE) -> int:
	var n := each_in_circle(center, radius_, _scratch)
	var hits := 0
	for k in n:
		var ref := _scratch[k]
		var r := radius_ + radius(ref)
		if center.distance_squared_to(pos(ref)) > r * r:
			continue
		hurt(ref, dmg, nome, cat)
		if burn > 0:
			ignite(ref, burn)
		hits += 1
	return hits


## O inimigo mais próximo, ou NONE.
func nearest_ref(at: Vector2, max_dist: float = INF) -> int:
	var best := NONE
	var best_d := max_dist * max_dist if max_dist < INF else INF
	for slot in _order:
		if _prop[slot] == 1:
			continue
		var node := _nodes[slot]
		if not node.is_inside_tree() or not node.visible:
			continue
		var d := at.distance_squared_to(node.global_position)
		if d < best_d:
			best_d = d
			best = _node_ref(slot)
	var h := _get_horde()
	if h != null:
		var p := h.pos
		var flags := h.flags
		for i in h.count:
			if (flags[i] & HordeSystem.FLAG_DEAD) != 0:
				continue
			var d := at.distance_squared_to(p[i])
			if d < best_d:
				best_d = d
				best = h.handle[i]
	return best


## Posição do inimigo mais próximo; `at` se não houver nenhum.
func nearest(at: Vector2, max_dist: float = INF) -> Vector2:
	var ref := nearest_ref(at, max_dist)
	return pos(ref) if ref != NONE else at


## Inimigos comuns vivos: a horda mais os nós inimigos fora do grupo "boss".
func common_alive() -> int:
	var total := 0
	for slot in _order:
		var node := _nodes[slot]
		if _prop[slot] == 0 and node.is_inside_tree() and not node.is_in_group("boss"):
			total += 1
	var h := _get_horde()
	if h != null:
		total += h.alive_count()
	return total


## Há algum nó inimigo vivo no grupo `kind` ("milestone", "finale", "boss", "legend")?
## Percorre só a lista curta de nós registrados.
func boss_alive(kind: StringName) -> bool:
	for slot in _order:
		var node := _nodes[slot]
		if node.is_inside_tree() and node.is_in_group(kind):
			return true
	return false


## Nós inimigos registrados (cópia; uso raro, como varrer a tela).
func enemy_nodes() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for slot in _order:
		if _prop[slot] == 0:
			out.append(_nodes[slot])
	return out


## A horda da cena, mesmo guardada pela fenda (para soltá-la depois).
func horde() -> HordeSystem:
	_get_horde()
	return _horde if _horde != null and is_instance_valid(_horde) else null


# --- Acesso por ref --------------------------------------------------------------------------

func is_alive(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		return h != null and h.index_of(ref) >= 0
	var node := node_of(ref)
	return node != null and node.is_inside_tree()


## Ref de um nó registrado, ou NONE.
func ref_of(node: Node2D) -> int:
	var slot: Variant = _slot_of.get(node.get_instance_id())
	return _node_ref(int(slot)) if slot != null else NONE


## O nó por trás da ref, ou null (horda ou ref vencida).
func node_of(ref: int) -> Node2D:
	if ref >= 0 or ref == NONE:
		return null
	var code := -2 - ref
	var slot := code & SLOT_MASK
	if slot >= _nodes.size() or (code >> SLOT_BITS) != _gen[slot]:
		return null
	var node := _nodes[slot]
	return node if node != null and is_instance_valid(node) else null


func pos(ref: int) -> Vector2:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.pos[i] if i >= 0 else Vector2.ZERO
	var node := node_of(ref)
	return node.global_position if node else Vector2.ZERO


## Fator de área do jogador para `move` (plano fator-de-area; js/systems/combat.js:122-149, `rad`,
## `wid` e `sz`): `radius_mul` se o golpe tem a marca de área do web (sem `no_area` em moves.json,
## gravado por tools/export_area.js), senão 1. Lido no lançamento do golpe, nunca por entidade.
func area_of(player: Node, move: Dictionary) -> float:
	return 1.0 if bool(move.get("no_area", false)) else area_mul(player)


## `radius_mul` do jogador sem olhar o golpe (`radMul` do web), para os efeitos que o web aumenta
## sempre, como o comprimento do jato.
func area_mul(player: Node) -> float:
	if player == null:
		return 1.0
	var m: Variant = player.get("radius_mul")
	return float(m) if m != null and float(m) > 0.0 else 1.0


## Fator do alcance (`radius`): o de área e, nos golpes `melee`, Braços Longos (`meleeReachMul`).
func reach_of(player: Node, move: Dictionary) -> float:
	var k := area_of(player, move)
	if player != null and str(move.get("kind", "")) == "melee":
		var m: Variant = player.get("melee_reach_mul")
		if m != null and float(m) > 0.0:
			k *= float(m)
	if player != null:
		var kind := str(move.get("kind", ""))
		var up: Variant = player.get("mine_size") if kind == "mine" else (player.get("aura_size") if kind == "aura" or kind == "trail" else null)
		if up != null:
			k *= float(up)
	return k


func radius(ref: int) -> float:
	if ref >= 0:
		return Balance.horde_radius
	var node := node_of(ref)
	return _node_radius(node) if node else 0.0


## Empurra o alvo `delta` px (puxão do Redemoinho e do Chicote de Vinha; plano
## golpes-agua-planta, T2). Horda: na posição do lote; nó: na posição global.
func displace(ref: int, delta: Vector2) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.pos[i] += delta
		return
	var node := node_of(ref)
	if node:
		node.global_position += delta


## Chefe (grupo "boss"): o web puxa com 25% da força (e.boss || e.judge ? 0.25 : 1).
func is_heavy(ref: int) -> bool:
	if ref >= 0:
		return false
	var node := node_of(ref)
	return node != null and node.is_in_group("boss")


## Paralisa o alvo por `s` s (Onda de Trovão; plano golpes-eletrico-normal, T1).
func stun(ref: int, s: float) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.stun_for(i, s)
		return
	var node := node_of(ref)
	if node and node.has_method("stun"):
		node.call("stun", s)


## Perfil de estados do golpe `move` (registra na primeira vez; atualiza os números a cada chamada,
## porque o golpe pode ter subido de nível). Chamado no lançamento, nunca no acerto.
func profile(move: Dictionary) -> int:
	var id := str(move.get("id", ""))
	var k: int
	if _prof_of.has(id):
		k = int(_prof_of[id])
	else:
		k = _p_poison.size()
		_prof_of[id] = k
		_p_poison.append(0)
		_p_bad.append(0)
		_p_corrode.append(0.0)
		_p_conf.append(0)
		_p_reap.append(0)
		_p_mindk.append(1.0)
		_p_cat.append(Stats.NONE)
		_p_psychic.append(0)
		_p_soak.append(0)
		_p_para.append(0)
		_p_cold.append(0)
		_p_coldcrit.append(0)
		_p_chill.append(0.0)
		_p_brit.append(0)
		_p_leech.append(0)
		_p_blind.append(0)
		_p_push.append(0.0)
		_p_slow.append(0.0)
		_p_infest.append(0)
		_p_root.append(0)
		_p_vuln.append(0)
		_p_eat.append(0.0)
		_p_group.append(0.0)
		_p_shard.append(0)
		_p_edge.append(0)
		_p_stuncrit.append(0)
		_p_seism.append(1.0)
		_p_dragon.append(0)
		_p_wound.append(0)
		_p_weak.append(0)
		_p_magnet.append(0)
		_p_magdmg.append(0.0)
		_p_magcap.append(0.0)
		_p_break.append(0)
		_p_chase.append(0.0)
		_p_fearat.append(0)
		_p_strip.append(0)
		_p_pair.append(0)
		_p_ghost.append(0)
		_p_hex.append(0.0)
		_p_slowdur.append(0.0)
		_p_hexc.append(0.0)
		_prof_name.append("")
		_p_thief.append(0.0)
		_p_fearsecs.append(0.0)
		_p_curse.append(0)
		_p_fear.append(0.0)
		_p_woundk.append(1.0)
		_p_crit.append(0.0)
		_p_crit_poison.append(0.0)
		_p_crit_wound.append(0.0)
		_p_tix.append(-1)
	_p_crit[k] = float(move.get("crit", 0.0))
	_p_tix[k] = Mastery.type_index(str(move.get("type", "")))
	_p_crit_poison[k] = float(move.get("critVsPoison", 0.0))
	_p_crit_wound[k] = float(move.get("critVsWound", 0.0))
	_p_dragon[k] = 1 if str(move.get("type", "")) == "dragon" and str(move.get("kind", "")) != "buff" else 0
	_p_wound[k] = 1 if _p_dragon[k] == 1 and int(move.get("wound", 0)) > 0 else 0
	var typ_ := str(move.get("type", ""))
	var attack_ := str(move.get("kind", "")) != "buff"
	var wk := float(move.get("woundK", 1.0))
	_p_woundk[k] = wk if wk > 0.0 else 1.0
	# type-status.js onHit: todo golpe de Fada deixa Fraqueza (`weak` acúmulos, padrão 1).
	_p_weak[k] = maxi(0, int(move.get("weak", 1))) if attack_ and typ_ == "fairy" else (maxi(0, int(move.get("weak", 0))) if attack_ and typ_ == "ice" else 0)
	# type-status.js onHit: todo golpe de Aço que não é buff deixa 1 acúmulo de Armadura rota.
	_p_break[k] = 1 if attack_ and typ_ == "steel" else 0
	# type-status.js onHit: todo golpe de Sombrio que não é buff deixa Anticura (`curse` acúmulos, padrão 1).
	_p_curse[k] = maxi(0, int(move.get("curse", 1))) if attack_ and typ_ == "dark" else 0
	_p_fear[k] = float(move.get("fear", 0.0)) if attack_ and typ_ == "dark" else 0.0
	_p_chase[k] = float(move.get("chase", 0.0)) if attack_ and typ_ == "dark" else 0.0
	_p_fearat[k] = int(move.get("fearAt", 0)) if attack_ and typ_ == "dark" else 0
	_p_fearsecs[k] = float(move.get("fearSecs", 1.0))
	_p_ghost[k] = 1 if attack_ and typ_ == "ghost" else 0
	_p_slowdur[k] = float(move.get("slowDur", 0.0))
	_p_hex[k] = float(move.get("hex", 0.0)) if attack_ and typ_ == "ghost" else 0.0
	_p_hexc[k] = float(move.get("curse", 0.0)) if attack_ and typ_ == "ghost" else 0.0
	_prof_name[k] = str(move.get("name", ""))
	match str(move.get("id", "")):
		"bite": _p_pair[k] = 1
		"sucker-punch": _p_pair[k] = 2
		"thief": _p_pair[k] = 3
		"knock-off": _p_pair[k] = 4
		"hex": _p_pair[k] = 5
		"shadow-ball": _p_pair[k] = 6
		"ice-beam": _p_pair[k] = 21
		"frost-breath": _p_pair[k] = 25
		_: _p_pair[k] = 0
	_p_strip[k] = int(move.get("strip", 0)) if attack_ and typ_ == "dark" else 0
	_p_thief[k] = float(move.get("thief", 0.0)) if attack_ and typ_ == "dark" else 0.0
	_p_magnet[k] = maxi(0, int(move.get("magnet", 0))) if attack_ and typ_ == "steel" else 0
	var mdmg := float(move.get("magnetDmg", 0.0)) if attack_ and typ_ == "steel" else 0.0
	_p_magdmg[k] = mdmg
	_p_magcap[k] = float(move.get("magnetDmgCap", mdmg * float(Balance.magnet_cap)))
	_p_slow[k] = float(move.get("slow", 0.0))
	var psychic := str(move.get("type", "")) == "psychic"
	_p_psychic[k] = 1 if psychic else 0
	# type-status.js onHit: todo acerto de golpe do tipo (menos buff) aplica statusK = 1 acúmulo.
	var typ := str(move.get("type", ""))
	var attack := str(move.get("kind", "")) != "buff"
	_p_soak[k] = 1 if attack and typ == "water" else 0
	_p_para[k] = 1 if attack and typ == "electric" else 0
	_p_cold[k] = maxi(0, int(move.get("cold", 1))) if attack and typ == "ice" else 0
	_p_coldcrit[k] = 1 if attack and typ == "ice" and float(move.get("coldCrit", 0.0)) > 0.0 else 0
	_p_chill[k] = float(move.get("chillMul", 0.0)) if attack and typ == "ice" else 0.0
	_p_brit[k] = 1 if attack and (typ == "rock" or cat_of(move) == Stats.PHYSICAL) else 0
	_p_leech[k] = 1 if attack and typ == "grass" else 0
	_p_blind[k] = 1 if attack and typ == "flying" else 0
	_p_infest[k] = int(move.get("infest", 0)) if attack else 0
	# type-status.js onHit: todo golpe de Terra ancora (`root` acúmulos, padrão 1).
	_p_root[k] = maxi(1, int(move.get("root", 1))) if attack and typ == "ground" else 0
	# type-status.js onHit: todo golpe de Lutador deixa Vulnerável (`vuln` acúmulos, padrão 1).
	_p_vuln[k] = maxi(0, int(move.get("vuln", 1))) if attack and typ == "fighting" else 0
	_p_eat[k] = float(move.get("eat", 0.0)) if attack and typ == "fighting" else 0.0
	# type-status.js onHit: todo golpe de Pedra deixa Astilhas (`shard` acúmulos, padrão 1).
	_p_shard[k] = maxi(0, int(move.get("shard", 1))) if attack and typ == "rock" else 0
	_p_edge[k] = maxi(0, int(move.get("edge", 0))) if attack and typ == "rock" else 0
	_p_group[k] = float(move.get("grouped", 0.0)) if attack and typ == "fighting" else 0.0
	_p_stuncrit[k] = 1 if attack and typ == "fighting" and float(move.get("stunCrit", 0.0)) > 0.0 else 0
	var seism := float(move.get("seismK", 1.0))
	_p_seism[k] = seism if seism > 0.0 else 1.0
	_p_push[k] = float(move.get("knock", 0.0)) / AreaSystem.KNOCK_DECAY if attack and (typ == "flying" or typ == "bug" or typ == "ground") else 0.0
	_p_poison[k] = int(move.get("poison", 0))
	_p_bad[k] = int(move.get("badPoison", 0))
	_p_corrode[k] = float(move.get("corrode", 0.0))
	# type-status.js onHit: Psíquico põe `conf` acúmulos por golpe (padrão 1; 0 não põe).
	_p_conf[k] = int(move.get("conf", 1)) if psychic else 0
	_p_reap[k] = int(move.get("reap", 0)) if psychic else 0
	var mk := float(move.get("mindK", 1.0))
	_p_mindk[k] = mk if mk > 0.0 else 1.0
	_p_cat[k] = cat_of(move)
	return k


## Acerto de golpe com estados (combat.js hit): Ressonância e Colheita nos Psíquicos, o dano, e depois
## veneno, Gravemente envenenado, Corroído e confusão. `prof` < 0 = só o dano. Devolve true se o acerto foi crítico.
## `root_` > 0 troca o Ancorado que este acerto de Terra aplica (terreno).
func strike(ref: int, dmg: float, nome: String, prof: int, sure_crit := false, root_ := 0) -> bool:
	# Reações com companheiros: lido antes do dano (o alvo ainda está vivo).
	if reactions != null and prof >= 0 and _p_tix[prof] >= 0:
		reactions.on_hit(ref, _p_tix[prof], (ally_kit >> KIT_SRC_SHIFT) & 3 if by_ally else 0)
	var base_dmg := dmg # o dano de cada acúmulo da Maldição não leva os multiplicadores do acerto (combat.js updateCurses)
	# A chance contra envenenados é lida antes de este acerto aplicar o veneno dele.
	# Quebra-Telha: quem está atordoado leva crítico garantido e acorda (lido antes do golpe).
	var woke := prof >= 0 and _p_stuncrit[prof] == 1 and is_stunned(ref)
	# Sopro Gélido: quem já tem Frio leva crítico garantido (lido antes de este acerto somar o dele).
	var chilled := prof >= 0 and _p_coldcrit[prof] == 1 and cold_stacks(ref) > 0
	var was_frozen := prof >= 0 and _p_pair[prof] == 25 and cold_stacks(ref) >= Balance.cold_cap
	# Avalanche: ×`chillMul` contra quem está congelado (Frio no teto).
	if prof >= 0 and _p_chill[prof] > 0.0 and cold_stacks(ref) >= Balance.cold_cap:
		dmg *= _p_chill[prof]
	var edged := prof >= 0 and _p_edge[prof] > 0 and shatter_stacks(ref) >= _p_edge[prof]
	var crit := sure_crit or woke or chilled or edged or (prof >= 0 and _roll_crit(crit_chance(ref, prof)))
	var held := _held if not by_ally and _held != null and _held.active else null
	if crit:
		dmg *= Balance.crit_mul * (1.0 + held.crit_dmg if held != null else 1.0)
	if held != null:
		dmg *= held.elite_mul(ref)
	# Frenesi (Dragão): +dano por acúmulo; acertar quem está quase morto sobe um acúmulo.
	if prof >= 0 and _p_dragon[prof] == 1 and hero_int("frenzy_on") == 1:
		dmg *= 1.0 + float(Balance.syn["frenzy_dmg"]) * float(hero_int("frenzy_n"))
		if hp_ratio(ref) < float(Balance.syn["frenzy_below"]):
			_hero.call("frenzy_hit")
	# Dragão (type-status.js dragonMul): dano × (1 + 0,75 × k × vida perdida); a Ferida soma 0,25 à vida perdida.
	if prof >= 0 and _p_dragon[prof] == 1:
		dmg *= dragon_mul(ref, _p_woundk[prof])
	if prof >= 0 and _p_psychic[prof] == 1:
		var c := conf_stacks(ref)
		if c > 0:
			dmg *= 1.0 + Balance.resonance_per * (Mastery.reso_mul if not by_ally else 1.0) * (_p_mindk[prof] + (_buffs.mind_k_add if _buffs != null else 0.0)) * float(c)
			if _p_reap[prof] > 0:
				var sp := conf_spend(ref, _p_reap[prof])
				dmg *= 1.0 + Balance.reap_per * float(sp)
	# Maestria de Água (plano maestria): golpes de Água batem + `soak_hit` por acúmulo de Encharcado que o alvo já tinha.
	if prof >= 0 and _p_soak[prof] > 0 and Mastery.soak_hit > 0.0 and not by_ally:
		dmg *= 1.0 + Mastery.soak_hit * float(soak_stacks(ref))
	# Encharcado: dano Elétrico × (1 + mín(0,48; 0,08 × acúmulos)) (combat.js dressHit:222).
	if prof >= 0 and _p_para[prof] > 0:
		dmg *= soak_mul(ref)
	# Aço (combat-steel.js magnetMul): + `magnetDmg` por Ímã que o alvo já tinha (teto `magnetDmgCap`), lido antes de este acerto marcar.
	if prof >= 0 and _p_magdmg[prof] > 0.0:
		dmg *= 1.0 + minf(_p_magcap[prof], _p_magdmg[prof] * float(magnet_stacks(ref))) * (Mastery.magnet_mul if not by_ally else 1.0)
	# Fantasma (type-status.js ghostDotMul e hexStrike): ×1,22 contra quem tem dano contínuo; o Feitiço (`hex`) ×1,7 também contra lentidão.
	if prof >= 0 and _p_ghost[prof] == 1:
		var dotted := has_dot(ref)
		# Par Laço Espiritual + Feitiço: com os dois equipados, quem está preso conta como "com dano contínuo" para todo golpe de Fantasma.
		if not dotted and is_slowed(ref) and owns("spirit-shackle") and owns("hex"):
			dotted = true
		# Par Vento Sinistro + Bola Sombria: quem está dentro do redemoinho leva ×1,5 da Bola.
		if _p_pair[prof] == 6 and owns("ominous-wind"):
			var wind := AreaSystem.of(get_tree())
			if wind != null and wind.call("in_wind", pos(ref)):
				dmg *= float(Balance.ghost["pair_ball_wind"])
		if dotted:
			dmg *= float(Balance.ghost["dot_mul"]) + (Mastery.ghost_dot if not by_ally else 0.0)
		if _p_hex[prof] > 0.0 and (dotted or is_slowed(ref)):
			dmg *= _p_hex[prof]
	# Sombrio: a Anticura que o alvo já tinha (lida antes de este acerto somar a dele).
	var prior_curse := curse_stacks(ref) if prof >= 0 and _p_fearat[prof] > 0 else 0
	# Sombrio (Perseguição): quem está fugindo de medo leva × `chase`.
	if prof >= 0 and _p_chase[prof] > 0.0 and is_afraid(ref):
		# Par Mordida + Rosnado: com o Rosnado equipado a Mordida bate mais forte em quem foge.
		dmg *= float(Balance.dark["pair_bite_snarl_chase"]) if _p_pair[prof] == 1 and owns("snarl") else _p_chase[prof]
	# Par Soco Enganador + Pulso Sombrio: com o Pulso equipado o Soco bate ×1,5 em quem foge.
	if prof >= 0 and _p_pair[prof] == 2 and is_afraid(ref) and owns("dark-pulse"):
		dmg *= float(Balance.dark["pair_punch_pulse_mul"])
	# Terra: dano × (1 + 0,05 × k × Ancorado), lido antes de este acerto ancorar (combat.js dressHit).
	var was_root := root_stacks(ref)
	var root_mul := 1.0
	if prof >= 0 and _p_root[prof] > 0 and was_root > 0:
		root_mul = 1.0 + Balance.root_dmg_per * (Mastery.root_mul if not by_ally else 1.0) * _p_seism[prof] * float(was_root)
		dmg *= root_mul
	# Lutador: golpes de área batem ×`grouped` em quem a Onda de Vácuo juntou.
	if prof >= 0 and _p_group[prof] > 0.0 and is_grouped(ref):
		dmg *= _p_group[prof]
	# Lutador (Quebra-Telha, Último Soco): consome todo o Vulnerável do alvo e ganha `eat` de dano por acúmulo gasto.
	var eaten := 0
	if prof >= 0 and _p_eat[prof] > 0.0:
		eaten = vuln_stacks(ref)
		if eaten > 0:
			dmg *= 1.0 + _p_eat[prof] * float(eaten)
	# Quebradiço (type-status.js damageTakenMul): o próximo golpe físico ou de Pedra bate ×1,25 e gasta o estado.
	# Par Liofilização + Raio de Gelo: com a Liofilização equipada, o Raio (especial) também quebra o quebradiço.
	if prof >= 0 and (_p_brit[prof] == 1 or (_p_pair[prof] == 21 and owns("freeze-dry"))) and brittle_take(ref):
		dmg *= Balance.brittle_mul + (Mastery.brittle_add if not by_ally else 0.0)
	# Maestria (temático de dano direto): golpe do tipo em alvo que já tinha o estado do tipo (lido antes de este
	# acerto aplicar o dele). Sem maestria do tipo, só a comparação com 0.
	if prof >= 0 and not by_ally:
		var tix := _p_tix[prof]
		if tix >= 0 and tix < Mastery.state_hit.size() and Mastery.state_hit[tix] > 0.0 and _mastery_state_on(ref, tix):
			dmg *= 1.0 + Mastery.state_hit[tix]
	# Liga antes do dano: o primeiro acerto já se reparte (combat.js hit).
	if prof >= 0 and _p_infest[prof] > 0:
		infest.apply(ref, _p_infest[prof] + infest_add())
	crit_now = crit
	root_hit_now = root_mul > ROOT_NUM_AT
	hurt(ref, dmg, nome, _p_cat[prof] if prof >= 0 else Stats.NONE)
	if AlphWords.echo_on: # palavra ECO das Ruínas de Alph
		AlphWords.note(ref, dmg)
	# Par Sopro Gélido + Avalanche: o Sopro em quem está congelado solta uma avalanche menor ali.
	if was_frozen and owns("avalanche"):
		var area := AreaSystem.of(get_tree())
		var av := _move_of("avalanche")
		if area != null and not av.is_empty():
			area.call("blast_later", av, pos(ref), float(Balance.ice["pair_breath_avalanche_r"]), dmg * float(Balance.ice["pair_breath_avalanche_dmg"]), 0.0)
	crit_now = false
	root_hit_now = false
	if held != null:
		held.on_hit(ref, dmg, crit)
	_pre_ref = ref
	_pre_root = was_root
	if eaten > 0:
		vuln_clear(ref)
	if woke:
		unstun(ref)
	if prof < 0 or not is_alive(ref):
		return crit
	if _p_root[prof] > 0:
		anchor(ref, (root_ if root_ > 0 else _p_root[prof]) + _root_extra())
	if _p_vuln[prof] > 0:
		vuln_apply(ref, _p_vuln[prof])
	if _p_wound[prof] == 1:
		wound_apply(ref)
	if _p_weak[prof] > 0:
		weak_apply(ref, _p_weak[prof])
	if _p_break[prof] > 0:
		break_apply(ref, _p_break[prof])
	if _p_hexc[prof] > 0.0:
		hexc_apply(ref, _p_hexc[prof], base_dmg, prof)
	elif _p_pair[prof] == 5 and owns("grudge"):
		# Par Rancor + Feitiço: com o Rancor equipado, o Feitiço deixa Maldição (2 s) mesmo sem a evolução.
		hexc_apply(ref, float(Balance.ghost["pair_hex_grudge_secs"]), base_dmg, prof)
	if _p_strip[prof] > 0:
		# Par Derrubar + Sombra Noturna: quem perde o escudo com a Sombra equipada ganha 3 de Anticura de uma vez.
		if strip_shield(ref) and _p_pair[prof] == 4 and owns("night-shade"):
			curse_apply(ref, int(Balance.dark["pair_knock_shade"]))
	if _p_thief[prof] > 0.0 and Rng.combat.randf() < _p_thief[prof] + (float(Balance.dark["pair_thief_shade"]) if _p_pair[prof] == 3 and owns("night-shade") else 0.0):
		steal_gem(ref)
	if _p_fearat[prof] > 0 and prior_curse >= _p_fearat[prof]:
		fear_apply(ref, _p_fearsecs[prof])
	if _p_curse[prof] > 0:
		curse_apply(ref, _p_curse[prof])
	if _p_fear[prof] > 0.0:
		fear_apply(ref, _p_fear[prof])
	if _p_magnet[prof] > 0:
		magnet_apply(ref, _p_magnet[prof])
	if _p_shard[prof] > 0:
		shatter_apply(ref, _p_shard[prof])
	if _p_soak[prof] > 0:
		soak(ref, _p_soak[prof])
	if _p_para[prof] > 0:
		para(ref, _p_para[prof])
	if _p_cold[prof] > 0:
		cold(ref, _p_cold[prof])
	if _p_leech[prof] > 0:
		leech(ref, _p_leech[prof])
	if _p_blind[prof] > 0:
		blind(ref, _p_blind[prof])
	if _p_poison[prof] > 0:
		poison(ref, _p_poison[prof])
		if _p_bad[prof] > 0:
			bad_poison(ref, _p_bad[prof])
	if _p_corrode[prof] > 0.0:
		corrode(ref, _p_corrode[prof])
	if _p_slow[prof] > 0.0:
		slow(ref, minf(Balance.slow_hit_cap, _p_slow[prof]), _p_slowdur[prof] if _p_slowdur[prof] > 0.0 else Balance.slow_dur)
	if _p_conf[prof] > 0:
		var extra := 0
		var dur_add := 0.0
		if _buffs != null:
			# Meditação (confAdd por acúmulo, em frações guardadas) e Poder Cósmico (+s de Confusão): combat-psychic.js.
			_conf_frac += _buffs.conf_add_rate
			extra = floori(_conf_frac)
			_conf_frac -= float(extra)
			dur_add = _buffs.conf_dur_add
		dur_add += float(Balance.syn["mind_dur"]) * float(hero_int("mind_open"))
		confuse(ref, _p_conf[prof] + extra, dmg, dur_add)
	return crit


## Melhorias da Infestação de um companheiro num inteiro, para o golpe levar as de quem lançou.
func kit_of(host: Node) -> int:
	if host == null:
		return 0
	var add: Variant = host.get("infest_add")
	var link: Variant = host.get("infest_link")
	var kit := (int(add) if add != null else 0) | ((int(link) if link != null else 0) << KIT_SHIFT)
	var own: Variant = host.get("buffs")
	if own is Buffs:
		kit |= (roundi((own as Buffs).root_add_rate * 100.0) & 0xFFFF) << KIT_ROOT_SHIFT
	var slot: Variant = host.get("slot_index")
	if slot != null:
		kit |= (int(slot) + 1) << KIT_SRC_SHIFT
	return kit


## Enxame de quem está causando o dano: vagas a mais no grupo.
func infest_add() -> int:
	return ally_kit & KIT_MASK if by_ally else hero_int("infest_add")


## Fração repartida pela Infestação (Elo) de quem está causando o dano; queimadura, veneno e o resto sem dono
## usam a do jogador (enemy.js infestSpreadMul).
func infest_spread() -> float:
	var link := (ally_kit >> KIT_SHIFT) & KIT_MASK if by_ally else hero_int("infest_link")
	return minf(1.0, Balance.infest_spread + Balance.infest_spread_per * float(link) + (0.0 if by_ally else Mastery.infest_spread))


## Chance de crítico de um acerto em `ref`: a do jogador (melhoria de acampamento e traits; não vale para
## companheiro) mais a do golpe e, contra envenenados, a extra do golpe.
func crit_chance(ref: int, prof: int) -> float:
	var p := 0.0
	if not by_ally:
		player_mul()
		if is_instance_valid(_hero):
			var v: Variant = _hero.get("crit_chance")
			if v != null:
				p = float(v)
	if prof >= 0:
		p += _p_crit[prof]
		# Maestria: crítico dos golpes do tipo (mastery.js typed 'crit'), só do jogador.
		if not by_ally and _p_tix[prof] >= 0 and _p_tix[prof] < Mastery.crit_by.size():
			p += Mastery.crit_by[_p_tix[prof]]
		if _p_crit_poison[prof] > 0.0 and poison_stacks(ref) > 0:
			p += _p_crit_poison[prof]
		if _p_crit_wound[prof] > 0.0 and dragon_lost(ref) >= Balance.dragon_crit_below:
			p += _p_crit_wound[prof]
	return p


## Só sorteia quando há chance: quem não tem crítico não mexe na sequência do Rng.
func _roll_crit(chance: float) -> bool:
	return chance > 0.0 and Rng.combat.randf() < chance


## Dano direto de golpe do jogador que não passa por perfil (nós do Fogo): sorteia o crítico dele.
func crit_hurt(ref: int, dmg: float, nome: String, cat: int = Stats.NONE) -> bool:
	var crit := _roll_crit(crit_chance(ref, -1) + (0.0 if by_ally else Mastery.fire_crit()))
	crit_now = crit
	hurt(ref, dmg * Balance.crit_mul if crit else dmg, nome, cat)
	crit_now = false
	return crit


## O acerto que está sendo aplicado é crítico? Consome a marca (uma morte em cadeia não a herda).
func take_crit() -> bool:
	var c := crit_now
	crit_now = false
	return c


## O acerto que está sendo aplicado foi multiplicado pelo Ancorado acima de ×ROOT_NUM_AT? Consome a marca.
func take_root_hit() -> bool:
	var r := root_hit_now
	root_hit_now = false
	return r

func poison(ref: int, n: int) -> void:
	if n > 0:
		n += hero_int("tox_add") # Virulência
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.poison_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("poison_add"):
		node.call("poison_add", n)


func bad_poison(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.bad_poison_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("bad_poison_add"):
		node.call("bad_poison_add", n)


func corrode(ref: int, s: float) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.corrode(i, s)
		return
	var node := node_of(ref)
	if node and node.has_method("corrode"):
		node.call("corrode", s)


func confuse(ref: int, n: int, dmg: float, dur_add := 0.0) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.conf_add(i, n, dmg, dur_add)
		return
	var node := node_of(ref)
	if node and node.has_method("conf_add"):
		node.call("conf_add", n, dmg, dur_add)


func slow(ref: int, factor: float, s: float) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.slow_add(i, factor, s)
		return
	var node := node_of(ref)
	if node and node.has_method("slow_add"):
		node.call("slow_add", factor, s)


func hold_conf(ref: int, s: float) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.hold_conf(i, s)
		return
	var node := node_of(ref)
	if node and node.has_method("hold_conf"):
		node.call("hold_conf", s)


## Velocidade base do alvo, já com a lentidão (Visão do Futuro prevê onde ele vai estar).
func speed_of(ref: int) -> float:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.speed[i] * (1.0 - minf(Balance.slow_cap, h.slow[i])) if i >= 0 else 0.0
	var node := node_of(ref)
	if node and node.get("speed") != null:
		return float(node.get("speed")) * (1.0 - minf(Balance.slow_cap, float(node.get("slow"))))
	return 0.0


## Ancorado (Terra): `n` acúmulos no alvo (o terreno usa direto, sem golpe).
func anchor(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.root_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("root_add"):
		node.call("root_add", n)


## Vulnerável (Lutador): `n` acúmulos no alvo.
func vuln_apply(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.vuln_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("vuln_add"):
		node.call("vuln_add", n)


## Ferida (Dragão): 4 s no alvo; não acumula e não renova enquanto sobra mais de 3,4 s.
func wound_apply(ref: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.wound_add(i)
		return
	var node := node_of(ref)
	if node and node.has_method("wound_add"):
		node.call("wound_add")


## Fraqueza (Fada): soma `n` acúmulos (teto 6, 4 s; Fada recebe metade).
func weak_apply(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.weak_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("weak_add"):
		node.call("weak_add", n)


func weak_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.weak[i] if i >= 0 else 0
	var node := node_of(ref)
	if node == null:
		return 0
	var v: Variant = node.get("weak")
	return int(v) if v != null else 0


## Aço (combat-steel.js magnetAim): quem tem mais Ímã dentro de `reach_`; empate, o mais perto; sem ninguém imantado, o mais perto.
func magnet_most(at: Vector2, reach_: float) -> int:
	var best := NONE
	var best_m := -1
	var best_d := INF
	var n := each_in_circle(at, reach_, _mag_buf, false)
	for k in n:
		var ref := _mag_buf[k]
		var d2 := at.distance_squared_to(pos(ref))
		if d2 > reach_ * reach_:
			continue
		var m := magnet_stacks(ref)
		if m > best_m or (m == best_m and d2 < best_d):
			best_m = m
			best_d = d2
			best = ref
	return best


## Aço (combat-steel.js pullMagnets/crush): puxa para `center` quem tem Ímã dentro de `radius` até `cap` px (chefes 25%; não passa do centro).
## Devolve quantos puxou. Sem alocar.
func magnet_pull(center: Vector2, radius: float, cap: float) -> int:
	var moved := 0
	var n := each_in_circle(center, radius, _mag_buf, false)
	for k in n:
		var ref := _mag_buf[k]
		if magnet_stacks(ref) < 1:
			continue
		var to := center - pos(ref)
		var dist := to.length()
		if dist < 4.0:
			continue
		var step := minf(dist - 3.0, cap * (0.25 if is_heavy(ref) else 1.0))
		if step <= 0.0:
			continue
		displace(ref, to / dist * step)
		moved += 1
	return moved


## O jogador tem o golpe `id` equipado? (pares do Sombrio)
## O golpe `id` equipado do jogador ({} se não tem).
func _move_of(id: String) -> Dictionary:
	var bag: Node = _hero.get_node_or_null("MoveBag") if _hero != null else null
	if bag == null:
		return {}
	for m: Dictionary in bag.get("moves"):
		if str(m.get("id", "")) == id:
			return m
	return {}


## Gelo (par Estilhaço + Nevasca): o inimigo com Frio mais perto de `at` dentro de `reach_`, ou NONE.
func cold_pick(at: Vector2, reach_: float) -> int:
	var best := NONE
	var best_d := INF
	var n := each_in_circle(at, reach_, _mag_buf, false)
	for k in n:
		var ref := _mag_buf[k]
		if cold_stacks(ref) <= 0:
			continue
		var d2 := at.distance_squared_to(pos(ref))
		if d2 <= reach_ * reach_ and d2 < best_d:
			best_d = d2
			best = ref
	return best


func owns(id: String) -> bool:
	var bag: Node = _hero.get_node_or_null("MoveBag") if _hero != null else null
	return bag != null and bool(bag.call("has", id))


## Sombrio (Derrubar): arranca o escudo do inimigo da horda (os nós não têm escudo).
func strip_shield(ref: int) -> bool:
	if ref < 0:
		return false
	var h := _get_horde()
	var i := h.index_of(ref) if h else -1
	if i < 0:
		return false
	var had: bool = h.shield[i] > 0.0
	h.shield[i] = 0.0
	h.shield_t[i] = 0.0
	return had


## Sombrio (Ladrão): o inimigo da horda solta uma gema extra (metade do XP dele).
func steal_gem(ref: int) -> void:
	if ref < 0:
		return
	var h := _get_horde()
	var i := h.index_of(ref) if h else -1
	if i >= 0:
		h.drop_stolen_gem(i)


## Dano que o jogador sofreu nos últimos `window` s (Retaliação): anel de 32 acertos, sem alocar.
const HURT_RING := 32
var _hurt_t := PackedFloat32Array()
var _hurt_a := PackedFloat32Array()
var _hurt_n := 0


func note_hurt(amount: float) -> void:
	if _hurt_t.size() != HURT_RING:
		_hurt_t.resize(HURT_RING)
		_hurt_a.resize(HURT_RING)
	var k := _hurt_n % HURT_RING
	_hurt_t[k] = float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
	_hurt_a[k] = amount
	_hurt_n += 1


func recent_hurt(window: float) -> float:
	if _hurt_t.size() != HURT_RING:
		return 0.0
	var now := float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
	var sum := 0.0
	for k in mini(_hurt_n, HURT_RING):
		if now - _hurt_t[k] <= window:
			sum += _hurt_a[k]
	return sum


## Sombrio: o inimigo assustado mais perto de `at` dentro de `reach_`, ou NONE (o Soco Enganador caça quem foge).
func afraid_pick(at: Vector2, reach_: float) -> int:
	var best := NONE
	var best_d := INF
	var n := each_in_circle(at, reach_, _mag_buf, false)
	for k in n:
		var ref := _mag_buf[k]
		if not is_afraid(ref):
			continue
		var d2 := at.distance_squared_to(pos(ref))
		if d2 <= reach_ * reach_ and d2 < best_d:
			best_d = d2
			best = ref
	return best


## Lastro = acúmulos vivos da Defesa de Ferro; marcha = os da Troca de Marcha (teto 6). Lidos por id do buff, nunca do canal fundido
## de defesa/velocidade: Rizo Defensa e Vento Afim não contam (combat-steel.js stacks).
func steel_lastro() -> int:
	return mini(int(Balance.steel["stack_cap"]), _buffs.stacks_of(&"iron-defense")) if _buffs != null else 0


func steel_marcha() -> int:
	return mini(int(Balance.steel["stack_cap"]), _buffs.stacks_of(&"shift-gear")) if _buffs != null else 0


## Girobola: (1 + 0,10 × lastro) × (1 − 0,08 × marcha), entre 0,50 e 1,70.
func steel_giro_mul() -> float:
	var s := Balance.steel
	return clampf((1.0 + float(s["giro_per"]) * steel_lastro()) * (1.0 - float(s["giro_marcha"]) * steel_marcha()), float(s["giro_min"]), float(s["giro_max"]))


## Cabeçada: (1 + `up` × marcha) × (1 − `pen` × lastro), entre 0,70 e 1,55 (`up` e `pen` vêm do golpe).
func steel_head_mul(up: float, pen: float) -> float:
	var s := Balance.steel
	return clampf((1.0 + up * steel_marcha()) * (1.0 - pen * steel_lastro()), float(s["head_min"]), float(s["head_max"]))


## Raio das minas: 1 + `per` × lastro.
func steel_spike_mul(per: float) -> float:
	return 1.0 + per * steel_lastro()


## Maldição (Fantasma): soma 1 acúmulo (teto 4) que arde `secs` s com `dmg` por acúmulo por segundo.
func hexc_apply(ref: int, secs: float, dmg: float, prof: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.hexc_add(i, secs, dmg, prof)
		return
	var node := node_of(ref)
	if node and node.has_method("hexc_add"):
		node.call("hexc_add", secs, dmg, prof)


func hexc_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.hexc[i] if i >= 0 else 0
	var node := node_of(ref)
	if node == null:
		return 0
	var v: Variant = node.get("hexc")
	return int(v) if v != null else 0


## Tem dano contínuo (Queimadura, Veneno, Dreno ou Maldição)?
func has_dot(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return i >= 0 and h.has_dot(i)
	var node := node_of(ref)
	return node != null and node.has_method("has_dot") and bool(node.call("has_dot"))


## Está lento (Lentidão de golpe ou de estado)?
func is_slowed(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return i >= 0 and h.slow[i] > 0.0
	var node := node_of(ref)
	if node == null:
		return false
	var v: Variant = node.get("slow")
	return v != null and float(v) > 0.0


func prof_name(prof: int) -> String:
	return _prof_name[prof] if prof >= 0 and prof < _prof_name.size() else "Maldição"


## Anticura (Sombrio): soma `n` acúmulos (teto 8, 5 s; Sombrio recebe metade); com 6 acúmulos o inimigo se assusta.
func curse_apply(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.curse_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("curse_add"):
		node.call("curse_add", n)


func curse_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.curse[i] if i >= 0 else 0
	var node := node_of(ref)
	if node == null:
		return 0
	var v: Variant = node.get("curse")
	return int(v) if v != null else 0


## Medo direto de `secs` s (fora da carência de 4 s). Chefes só ficam mais lentos.
func fear_apply(ref: int, secs: float) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.fear_add(i, secs)
		return
	var node := node_of(ref)
	if node and node.has_method("fear_add"):
		node.call("fear_add", secs)


## Está fugindo de medo agora?
func is_afraid(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return i >= 0 and h.fear_left[i] > 0.0
	var node := node_of(ref)
	if node == null:
		return false
	var v: Variant = node.get("_fear_left")
	return v != null and float(v) > 0.0


## Armadura rota (Aço): soma `n` acúmulos (teto 6, 4 s; Aço é imune).
func break_apply(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.brk_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("brk_add"):
		node.call("brk_add", n)


## Ímã (Aço): soma `n` acúmulos (teto 4, 5 s); `n` negativo gasta.
func magnet_apply(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.magnet_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("magnet_add"):
		node.call("magnet_add", n)


func magnet_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.magnet[i] if i >= 0 else 0
	var node := node_of(ref)
	if node == null:
		return 0
	var v: Variant = node.get("magnet")
	return int(v) if v != null else 0


func is_wounded(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return i >= 0 and h.wound_left[i] > 0.0
	var node := node_of(ref)
	if node == null:
		return false
	var v: Variant = node.get("wound_left")
	return v != null and float(v) > 0.0


## Vida perdida do alvo para a regra do Dragão, 0 a 1 (a Ferida soma `wound_lost`, com teto 1). 0 se o alvo não existe.
func dragon_lost(ref: int) -> float:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i < 0:
			return 0.0
		var lost_h := 1.0 - h.hp[i] / maxf(h.max_hp[i], 1.0)
		if h.wound_left[i] > 0.0:
			lost_h += Balance.wound_lost + (0.0 if by_ally else Mastery.wound_add)
		return clampf(lost_h, 0.0, 1.0)
	var node := node_of(ref)
	if node == null or node.get("hp") == null or node.get("max_hp") == null:
		return 0.0
	var lost := 1.0 - float(node.get("hp")) / maxf(float(node.get("max_hp")), 1.0)
	var w: Variant = node.get("wound_left")
	if w != null and float(w) > 0.0:
		lost += Balance.wound_lost + (0.0 if by_ally else Mastery.wound_add)
	return clampf(lost, 0.0, 1.0)


## Mira `prey` (combat-dragon.js preyPick): os até `n` alvos com MAIOR vida perdida (a Ferida conta) a até `r` de `center`,
## desempate pelo mais perto. Escreve os refs em `out` (do mais ferido ao menos) e devolve quantos achou. Ignora os `skip_n`
## primeiros refs de `skip`. Sem alocar: usa buffers próprios e `n` deve caber em PREY_MAX.
func prey_pick(center: Vector2, r: float, n: int, out: PackedInt32Array, skip: PackedInt32Array = PackedInt32Array(), skip_n := 0) -> int:
	n = mini(n, PREY_MAX)
	var got := 0
	var m := each_in_circle(center, r, _prey_buf, false)
	for k in m:
		var ref := _prey_buf[k]
		var excluded := false
		for s in skip_n:
			if skip[s] == ref:
				excluded = true
				break
		if excluded:
			continue
		var lost := dragon_lost(ref)
		var d2 := center.distance_squared_to(pos(ref))
		# Insere em ordem (lost desc, d2 asc), sem passar de `n`.
		var at := got
		while at > 0 and (lost > _prey_lost[at - 1] or (lost == _prey_lost[at - 1] and d2 < _prey_d2[at - 1])):
			at -= 1
		if at >= n:
			continue
		var last := mini(got, n - 1)
		var j := last
		while j > at:
			_prey_lost[j] = _prey_lost[j - 1]
			_prey_d2[j] = _prey_d2[j - 1]
			out[j] = out[j - 1]
			j -= 1
		_prey_lost[at] = lost
		_prey_d2[at] = d2
		out[at] = ref
		if got < n:
			got += 1
	return got


## Encanto (combat-fairy.js charm): os `n` alvos de maior vida atual a até `r` de `center` (empate: o mais perto), fora `skip`.
## Devolve quantos achou em `out` (ordem de força).
func strongest_pick(center: Vector2, r: float, n: int, out: PackedInt32Array, skip: int = NONE) -> int:
	n = mini(n, PREY_MAX)
	var got := 0
	var m := each_in_circle(center, r, _prey_buf, false)
	for k in m:
		var ref := _prey_buf[k]
		if ref == skip or not is_alive(ref):
			continue
		var life := hp(ref)
		var d2 := center.distance_squared_to(pos(ref))
		var at := got
		while at > 0 and (life > _prey_lost[at - 1] or (life == _prey_lost[at - 1] and d2 < _prey_d2[at - 1])):
			at -= 1
		if at >= n:
			continue
		var j := mini(got, n - 1)
		while j > at:
			_prey_lost[j] = _prey_lost[j - 1]
			_prey_d2[j] = _prey_d2[j - 1]
			out[j] = out[j - 1]
			j -= 1
		_prey_lost[at] = life
		_prey_d2[at] = d2
		out[at] = ref
		if got < n:
			got += 1
	return got


## Regra do Dragão: dano × (1 + 0,75 × k × vida perdida) (type-status.js dragonMul). `k` = woundK do golpe.
func dragon_mul(ref: int, k: float) -> float:
	return 1.0 + Balance.dragon_lost_k * (Mastery.dragon_k if not by_ally else 1.0) * k * dragon_lost(ref)


## Fragmentado (Pedra): `n` acúmulos no alvo.
func shatter_apply(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.shat_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("shat_add"):
		node.call("shat_add", n)


## Detonação Rochosa: estoura o poço do alvo agora (qualquer tamanho) e zera o estado. Devolve os acúmulos que ele tinha.
func shatter_detonate(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.shat_force(i) if i >= 0 else 0
	var node := node_of(ref)
	if node and node.has_method("shat_force"):
		return int(node.call("shat_force"))
	return 0


## Pedras cravadas (Rajada de Pedras): soma `n` até `cap` e devolve quantas há.
func stick_add(ref: int, n: int, cap: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i < 0:
			return 0
		h.stuck[i] = mini(cap, h.stuck[i] + n)
		return h.stuck[i]
	var node := node_of(ref)
	if node == null or node.get("stuck") == null:
		return 0
	node.set("stuck", mini(cap, int(node.get("stuck")) + n))
	return int(node.get("stuck"))


## Arranca as pedras cravadas e devolve quantas eram.
func stick_take(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i < 0:
			return 0
		var c: int = h.stuck[i]
		h.stuck[i] = 0
		return c
	var node := node_of(ref)
	if node == null or node.get("stuck") == null:
		return 0
	var c := int(node.get("stuck"))
	node.set("stuck", 0)
	return c


func shatter_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.shat[i] if i >= 0 else 0
	var node := node_of(ref)
	if node == null:
		return 0
	var v: Variant = node.get("shat")
	return int(v) if v != null else 0


## Estouro do Fragmentado (type-status.js tryShatter): fere todos a `shat_radius` de `at`, menos `own`, com `dmg`. A cadeia
## tem no máximo `shat_depth` níveis; quem chama já conferiu a profundidade.
func shatter_burst(at: Vector2, own: int, dmg: float) -> void:
	# Par Tempestade de Areia: cada acúmulo do potenciador soma `sand_per` ao dano do estouro.
	if _buffs != null:
		dmg *= 1.0 + float(Balance.rock["sand_per"]) * float(_buffs.stacks_of(&"sandstorm"))
	var out := _shat_a if shat_depth == 0 else _shat_b
	shat_depth += 1
	var r := Balance.shat_radius
	var n := each_in_circle(at, r, out)
	for k in n:
		var ref := out[k]
		if ref == own:
			continue
		var rr := r + radius(ref)
		if at.distance_squared_to(pos(ref)) > rr * rr:
			continue
		hurt(ref, dmg, "Astilhas")
	shat_depth -= 1


## Agrupados (Onda de Vácuo evoluída): marca o alvo por `secs` s.
func group_mark(ref: int, secs: float) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.group_add(i, secs)
		return
	var node := node_of(ref)
	if node and node.has_method("group_add"):
		node.call("group_add", secs)


func is_grouped(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.group_t[i] > 0.0 if i >= 0 else false
	var node := node_of(ref)
	if node == null:
		return false
	var v: Variant = node.get("group_t")
	return v != null and float(v) > 0.0


## Atordoado agora?
func is_stunned(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.stun[i] > 0.0 if i >= 0 else false
	var node := node_of(ref)
	if node == null:
		return false
	var v: Variant = node.get("stun_t")
	return v != null and float(v) > 0.0


func unstun(ref: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.stun[i] = 0.0
		return
	var node := node_of(ref)
	if node and node.get("stun_t") != null:
		node.set("stun_t", 0.0)


## Zera o Vulnerável do alvo (o golpe que o consumiu).
func vuln_clear(ref: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.vuln[i] = 0
		return
	var node := node_of(ref)
	if node and node.get("vuln") != null:
		node.set("vuln", 0)


func vuln_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.vuln[i] if i >= 0 else 0
	var node := node_of(ref)
	if node == null:
		return 0
	var v: Variant = node.get("vuln")
	return int(v) if v != null else 0


func root_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.rooted[i] if i >= 0 else 0
	var node := node_of(ref)
	if node == null:
		return 0
	var v: Variant = node.get("rooted")
	return int(v) if v != null else 0


## Quantos alvos ancorados há no círculo, até `cap` (Reforçar).
func rooted_near(center: Vector2, r: float, cap: int) -> int:
	var total := each_in_circle(center, r, _anchor_out)
	var n := 0
	for k in total:
		if root_stacks(_anchor_out[k]) > 0:
			n += 1
			if n >= cap:
				break
	return n


## Reforçar de uma unidade: conta os ancorados perto de `at` quando é hora e ajusta a regeneração dela.
func read_anchor(buffs: Buffs, delta: float, at: Vector2) -> void:
	var cap := buffs.anchor_due(delta, Balance.root_anchor_every)
	if cap > 0:
		buffs.set_anchored(rooted_near(at, Balance.root_anchor_radius, cap))


## Empurrão recebido × (1 + 0,12 × Ancorado) (enemy.js; type-status.js knockMul).
func knock_mul(ref: int) -> float:
	var c := _pre_root if ref == _pre_ref else root_stacks(ref)
	return 1.0 + Balance.root_knock_per * float(c)


## Lama Esportiva: +0,25 de Ancorado por acúmulo em cada acerto de Terra; as frações se somam (combat-ground.js rootAdd).
func _root_extra() -> int:
	var rate := 0.0
	if by_ally:
		rate = float((ally_kit >> KIT_ROOT_SHIFT) & 0xFFFF) * 0.01
		_ally_root_frac += rate
		var whole := floori(_ally_root_frac)
		_ally_root_frac -= float(whole)
		return whole
	player_mul()
	if _buffs != null:
		rate = _buffs.root_add_rate
	_root_frac += rate
	var n := floori(_root_frac)
	_root_frac -= float(n)
	return n


func blind(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.blind_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("blind_add"):
		node.call("blind_add", n)


func blind_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.blind[i] if i >= 0 else 0
	var node := node_of(ref)
	return int(node.get("blind")) if node and node.get("blind") != null else 0


## Remate do Pássaro Bravo (combat-flying.js execute): mata o inimigo comum de uma vez, com escudo e tudo. Nós
## (chefes, lendários, campeões e capturáveis) nunca são rematados. Devolve true se morreu.
func execute(ref: int, nome: String) -> bool:
	if ref < 0:
		return false
	var h := _get_horde()
	var i := h.index_of(ref) if h else -1
	if i < 0:
		return false
	h.shield[i] = 0.0
	h.hurt(i, ceilf(h.hp[i]) + 1.0, nome)
	return not is_alive(ref)


## Desfaz os tiros inimigos comuns (EnemyShots, só da horda) no círculo. Devolve quantos.
func clear_shots(center: Vector2, r: float) -> int:
	var h := _get_horde()
	return h.shots.clear_circle(center, r) if h and h.shots else 0


## Empurrão dos golpes Voadores, de Inseto e de Terra: `dir` é o sentido do golpe; o deslocamento amortecido do web vai de uma vez, como no
## Remoinho (chefe não se move). Chamado por quem sabe o sentido, depois do strike.
func push_hit(ref: int, dir: Vector2, prof: int) -> void:
	if prof < 0 or _p_push[prof] <= 0.0 or dir.length_squared() < 0.0001 or not is_alive(ref) or is_heavy(ref):
		return
	displace(ref, dir.normalized() * _p_push[prof] * knock_mul(ref))


func soak(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.soak_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("soak_add"):
		node.call("soak_add", n)


func para(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.para_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("para_add"):
		node.call("para_add", n)


## Frio (Gelo): +n acúmulos; ao chegar a 8 congela e deixa quebradiço (type-status.js applyLocal).
func cold(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.cold_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("cold_add"):
		node.call("cold_add", n)


func cold_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.cold[i] if i >= 0 else 0
	var node := node_of(ref)
	if node and node.get("cold") != null:
		return int(node.get("cold"))
	return 0


func para_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.para[i] if i >= 0 else 0
	var node := node_of(ref)
	var v: Variant = node.get("para") if node else null
	return int(v) if v != null else 0


## Armadura rota (Aço): acúmulos.
func break_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.brk[i] if i >= 0 else 0
	var node := node_of(ref)
	var v: Variant = node.get("brk") if node else null
	return int(v) if v != null else 0


## O alvo tem o estado do tipo `tix` (Mastery.TYPES) que o temático de dano direto da maestria pede?
func _mastery_state_on(ref: int, tix: int) -> bool:
	match tix:
		Mastery.ELECTRIC:
			return para_stacks(ref) > 0
		Mastery.ICE:
			return cold_stacks(ref) > 0
		Mastery.FLYING:
			return blind_stacks(ref) > 0
		Mastery.DARK:
			return curse_stacks(ref) > 0 or is_afraid(ref)
		Mastery.STEEL:
			return break_stacks(ref) > 0
		Mastery.FAIRY:
			return weak_stacks(ref) > 0
	return false


## Quebradiço: gasta o estado do alvo e diz se havia.
func brittle_take(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return i >= 0 and h.brittle_take(i)
	var node := node_of(ref)
	if node and node.has_method("brittle_take"):
		return bool(node.call("brittle_take"))
	return false


func leech(ref: int, n: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.leech_add(i, n)
		return
	var node := node_of(ref)
	if node and node.has_method("leech_add"):
		node.call("leech_add", n)


## Acúmulos de Encharcado do alvo (maestria de Água).
func soak_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.soak[i] if i >= 0 else 0
	var node := node_of(ref)
	if node and node.get("soak") != null:
		return int(node.get("soak"))
	return 0


func soak_mul(ref: int) -> float:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.soak_mul(i) if i >= 0 else 1.0
	var node := node_of(ref)
	if node and node.has_method("soak_mul"):
		return float(node.call("soak_mul"))
	return 1.0


## Corroído (Spray Ácido): o rebote prefere quem ainda não está.
func is_corroded(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.corrode_left[i] > 0.0 if i >= 0 else false
	var node := node_of(ref)
	if node and node.get("_corrode_left") != null:
		return float(node.get("_corrode_left")) > 0.0
	return false


func poison_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.poison[i] if i >= 0 else 0
	var node := node_of(ref)
	if node and node.get("poison") != null:
		return int(node.get("poison"))
	return 0


func conf_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.conf[i] if i >= 0 else 0
	var node := node_of(ref)
	if node and node.get("conf") != null:
		return int(node.get("conf"))
	return 0


func conf_spend(ref: int, n: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.conf_spend(i, n) if i >= 0 else 0
	var node := node_of(ref)
	if node and node.has_method("conf_spend"):
		return int(node.call("conf_spend", n))
	return 0


## O mais confuso a até `reach` (empate: o mais perto; sem confuso, o mais perto). `refs` é o buffer de quem chama.
func most_confused(center: Vector2, reach: float, refs: PackedInt32Array) -> int:
	var n := each_in_circle(center, reach, refs)
	var best := NONE
	var bc := -1
	var bd := INF
	for k in n:
		var ref := refs[k]
		var c := conf_stacks(ref)
		var d := center.distance_squared_to(pos(ref))
		if c > bc or (c == bc and d < bd):
			bc = c
			bd = d
			best = ref
	return best


## O alvo está em Desvarío? (chefes nunca ficam: levam um estalo só).
func in_desv(ref: int) -> bool:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.desv_left[i] > 0.0 if i >= 0 else false
	var node := node_of(ref)
	if node and node.get("_desv_left") != null:
		return float(node.get("_desv_left")) > 0.0
	return false


## Desvarío na hora, sem o teto de acúmulos, de vítimas nem a carência (Psicocolisão evoluída).
func force_desv(ref: int, dmg: float) -> void:
	if conf_stacks(ref) <= 0:
		confuse(ref, 1, dmg)
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.desv_force(i, dmg)
		return
	var node := node_of(ref)
	if node and node.has_method("desv_force"):
		node.call("desv_force", dmg)


## Desvarío: no máximo `desv_max` ao mesmo tempo por jogador (combat-psychic.js:175).
func desv_count() -> int:
	return _desv_active


func desv_begin() -> void:
	_desv_active += 1


func desv_end() -> void:
	_desv_active = maxi(0, _desv_active - 1)


## Começo de partida (HordeSystem._ready): zera a contagem.
func desv_reset() -> void:
	_desv_active = 0


## `cat`: a categoria do golpe do jogador (Stats.PHYSICAL ou Stats.SPECIAL). O alvo se defende com a
## Defesa ou a Def. Esp. da espécie (fator pré-calculado por espécie, stats.js guard); sem categoria
## (bomba, estados), o dano passa inteiro.
func hurt(ref: int, amount: float, nome: String, cat: int = Stats.NONE) -> void:
	if Elite.watch > 0:
		Elite.note(nome, amount)
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			if cat >= 0:
				amount *= h.species_guard[h.species[i] * 2 + cat]
			Sfx.at(Sfx.HIT, h.pos[i])
			h.hurt(i, amount, nome)
		return
	var node := node_of(ref)
	if node and node.has_method("hurt"):
		Sfx.at(Sfx.HIT, node.global_position)
		if cat >= 0 and node.get("guard") != null:
			amount *= (node.get("guard") as PackedFloat32Array)[cat]
		node.call("hurt", amount, nome)


func ignite(ref: int, stacks: int) -> void:
	if stacks > 0:
		stacks += hero_int("tox_add") # Virulência
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.ignite(i, stacks)
		return
	var node := node_of(ref)
	if node and node.has_method("ignite"):
		node.call("ignite", stacks)


## Combustão (combat-fire.js combustNow): consome todas as queimaduras do alvo e fere de uma vez, ×`k`; chefes têm
## teto de uma fração da vida máxima. Devolve o dano (0 se não estava queimando).
func combust(ref: int, k: float) -> float:
	var n := burn_stacks(ref)
	if n <= 0:
		return 0.0
	var run := get_tree().get_first_node_in_group("run")
	var level := maxi(1, int(run.get("level")) if run and run.get("level") != null else 1)
	var e: Dictionary = Balance.evo
	var dmg := float(n) * float(e["combust_per_stack"]) * (1.0 + float(level) * float(e["combust_level"])) * float(e["combust_mul"]) * k
	var node := node_of(ref)
	if node != null and is_heavy(ref) and node.get("max_hp") != null:
		dmg = minf(dmg, float(node.get("max_hp")) * float(e["combust_boss_cap"]))
	_combust_fx(pos(ref), n)
	set_burn_stacks(ref, 0)
	hurt(ref, dmg, "Combustão")
	return dmg


## Só desenho: estouro do tamanho das queimaduras consumidas, luz e brasas nos primeiros do quadro.
func _combust_fx(at: Vector2, stacks: int) -> void:
	var frame := Engine.get_physics_frames()
	if frame != _combust_frame:
		_combust_frame = frame
		_combust_fx_n = 0
	if _combust_fx_n >= COMBUST_FX_CAP:
		return
	_combust_fx_n += 1
	var side := clampf(44.0 + 7.0 * float(stacks), 50.0, 96.0)
	var tree := get_tree()
	Fx.spawn(tree, Fx.E_COMBUST, at - Vector2(0, side * 0.12), Vector2(side, side), 0.45)
	if _combust_fx_n <= 4:
		Fx.spawn(tree, Fx.L_FLASH, at - Vector2(0, 10), Vector2.ONE * side * 1.3, 0.25, Fx.LIGHT_HYPER)
		Parts.burst(tree, Parts.EMBER, at - Vector2(0, 12), 3, 90.0, -PI * 0.5, 2.4, COMBUST_EMBER, 2.0, 0.6)


## Só desenho (visual das evoluções): ergue o sprite de um inimigo da horda `h` px (o voo da tocha do Soco de Fogo).
## O campo `lift` do HordeSystem só é lido pelo HordeRender; nós e chefes ficam como estão.
func lift_to(ref: int, h: float) -> void:
	if ref < 0:
		return
	var horde_ := _get_horde()
	var i := horde_.index_of(ref) if horde_ else -1
	if i >= 0:
		horde_.lift[i] = h


## Centros experimentados por `densest_center`: com a horda cheia, comparar todos com todos custaria dezenas de
## milissegundos num tick; uma amostra espalhada acha o mesmo grupo.
const DENSE_TRIES := 48
var _dense := PackedVector2Array()


## Centro do grupo mais denso de `refs[0..n)`: o alvo (de uma amostra) com mais vizinhos a até `radius`, e a média
## deles (Tocha lançada e Erupção gigante). `skip` fica de fora. Vector2.INF sem candidatos.
func densest_center(refs: PackedInt32Array, n: int, radius_: float, skip: int = NONE) -> Vector2:
	if _dense.size() < n:
		_dense.resize(MAX_REFS)
	var total := 0
	for k in n:
		if refs[k] != skip:
			_dense[total] = pos(refs[k])
			total += 1
	var r2 := radius_ * radius_
	var best := Vector2.INF
	var best_n := 0
	for k in range(0, total, maxi(1, ceili(float(total) / float(DENSE_TRIES)))):
		var at := _dense[k]
		var sum := Vector2.ZERO
		var count := 0
		for q in total:
			if at.distance_squared_to(_dense[q]) <= r2:
				sum += _dense[q]
				count += 1
		if count > best_n:
			best_n = count
			best = sum / float(count)
	return best


## combat.js cancelFoe: interrompe o golpe preparado de um inimigo comum (chefes não).
func cancel_foe(ref: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.cancel_special(i)
		return
	var node := node_of(ref)
	if node and not is_heavy(ref) and node.has_method("cancel_attack"):
		node.call("cancel_attack")


## Vida atual do alvo (0 se não existe ou não tem vida): o pedaço que o Superdente arranca.
func hp(ref: int) -> float:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return maxf(0.0, h.hp[i]) if i >= 0 else 0.0
	var node := node_of(ref)
	return maxf(0.0, float(node.get("hp"))) if node and node.get("hp") != null else 0.0


## Fração de vida do alvo (1 se não existe).
func hp_ratio(ref: int) -> float:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.hp[i] / maxf(h.max_hp[i], 1.0) if i >= 0 else 1.0
	var node := node_of(ref)
	if node == null or node.get("hp") == null or node.get("max_hp") == null:
		return 1.0
	return float(node.get("hp")) / maxf(float(node.get("max_hp")), 1.0)


func burn_stacks(ref: int) -> int:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		return h.burn_stacks[i] if i >= 0 else 0
	var node := node_of(ref)
	if node and node.get("burn_stacks") != null:
		return int(node.get("burn_stacks"))
	return 0


func set_burn_stacks(ref: int, value: int) -> void:
	if ref >= 0:
		var h := _get_horde()
		var i := h.index_of(ref) if h else -1
		if i >= 0:
			h.burn_stacks[i] = value
		return
	var node := node_of(ref)
	if node and node.get("burn_stacks") != null:
		node.set("burn_stacks", value)


## Ataque da espécie do parceiro (Stats.play_stats: pa e sa já com o IV): no web o dano de um golpe é
## `atk × fit(cat)`, que dá `pa` para os físicos e `sa` para os especiais (player.js atkFor, stats.js fit).
var _species_atk := PackedFloat32Array([1.0, 1.0])
## Potenciadores do jogador (Buffs), relidos junto com o multiplicador do quadro.
var _buffs: Buffs
## Traits dos companheiros do jogador (dano extra por tipo).
var _bonus: AllyBonus
## Jogador do quadro (melhorias especiais: Cobertura, Virulência, Mente aberta, Frenesi).
var _hero: Node
var _mega: MegaRun ## megaevolução do jogador (null sem jogador)
var _held: HeldBag ## objetos equipáveis do jogador (null sem jogador)


func set_species_attack(pa: float, sa: float) -> void:
	_species_atk[Stats.PHYSICAL] = pa
	_species_atk[Stats.SPECIAL] = sa


## Categoria do golpe (Stats.PHYSICAL, Stats.SPECIAL ou Stats.NONE).
func cat_of(move: Dictionary) -> int:
	return Stats.cat_index(str(move.get("cat", "")))


## Multiplicador do dano de um golpe da categoria `cat`: o do jogador (player_mul), o ataque da espécie, o potenciador
## de ataque físico ou especial e o bônus de tipo do potenciador (`type` é o tipo do golpe; "" = sem bônus de tipo).
func attack_mul(cat: int, type: String = "") -> float:
	var m := player_mul() * (_species_atk[cat] if cat >= 0 else 1.0)
	if _buffs != null:
		if cat >= 0:
			m *= _buffs.cat_factor[cat]
		if type != "" and not _buffs.type_boost.is_empty():
			m *= 1.0 + float(_buffs.type_boost.get(type, 0.0))
	if type != "" and Weather.kind != "":
		m *= Weather.mult(type)
	if type != "":
		m *= Mastery.dmg_mul(type) # maestria: dano dos golpes do tipo (mastery.js typed 'dmg')
	if type != "" and _bonus != null and not _bonus.type_atk.is_empty():
		m *= 1.0 + float(_bonus.type_atk.get(type, 0.0))
	if type != "" and Traits.has_type_atk and not by_ally:
		m *= Traits.type_atk_mul(type) # trait de espécie do parceiro (combat.js typeK: traitAtkType)
	if is_instance_valid(_hero) and _hero.has_method("cover_mul"):
		m *= float(_hero.call("cover_mul", type))
	if _held != null and _held.active:
		m *= _held.cast_mul(cat, type)
	# Insígnia do tipo (plano kanto, K3): multiplicador separado, depois dos tetos de maestria e traits (decisão do dono:
	# ignora o teto); vale para o jogador e para os companheiros (estes também em RunAlly.attack_factor).
	if type != "":
		m *= Regions.badge_mul(type) * (1.0 if by_ally else Regions.set_dmg)
		m *= SiteBoon.mul(type) # bênção de evento de local (Dança da Lua, Marowak fantasma; plano kanto K6)
	return m


## Valor inteiro de uma melhoria especial do jogador (0 sem jogador).
func hero_int(prop: String) -> int:
	player_mul()
	if not is_instance_valid(_hero):
		return 0
	var v: Variant = _hero.get(prop)
	return int(v) if v != null else 0


## Multiplicador de dano de `host` (jogador ou companheiro): o companheiro tem o `attack_factor` dele (espécie, nível,
## traits, eficiência e potenciadores que ele recebe); o jogador usa o `attack_mul` de sempre.
func attack_mul_of(host: Node, cat: int, type: String) -> float:
	if host != null and host.has_method("attack_factor"):
		return float(host.call("attack_factor", cat, type))
	return attack_mul(cat, type)


## Abate do jogador para a megaevolução: queda de megapedra e contagem de abates (`dex` 0 = desconhecido).
func note_mega_kill(dex: int, boss: bool) -> void:
	if _mega != null:
		_mega.on_kill(dex, boss)


## Abate do jogador (objetos equipáveis: Metrônomo, Sino de Cristal).
func note_held_kill(big: bool) -> void:
	if _held != null and _held.active:
		_held.on_kill(big)


## Multiplicador de dano do jogador (FireVfx.player_mul), calculado uma vez por quadro.
func player_mul() -> float:
	var frame := Engine.get_process_frames()
	if frame != _mul_frame:
		_mul_frame = frame
		_mul = FireVfx.player_mul(get_tree())
		var player := get_tree().get_first_node_in_group("player")
		_buffs = player.get("buffs") if player != null else null
		_bonus = player.get("bonus") if player != null else null
		_hero = player
		_held = player.get_node_or_null("HeldBag") as HeldBag if player != null else null
		_mega = player.get_node_or_null("MegaRun") as MegaRun if player != null else null
	return _mul


# --- Interno ---------------------------------------------------------------------------------

func _node_ref(slot: int) -> int:
	return -2 - ((_gen[slot] << SLOT_BITS) | slot)


func _node_radius(node: Node2D) -> float:
	var r: Variant = node.get("radius")
	return float(r) if r != null else DEFAULT_RADIUS


## A horda da cena atual, ou null se não há ou se está guardada (fenda). A busca no grupo
## acontece no máximo uma vez por quadro.
## A horda em lote (modo Defensor dos companheiros consulta quem feriu o jogador).
func get_horde() -> HordeSystem:
	return _get_horde()


func _get_horde() -> HordeSystem:
	if _horde != null and is_instance_valid(_horde) and _horde.is_inside_tree():
		return null if _horde.stashed else _horde
	var frame := Engine.get_process_frames()
	if frame == _horde_checked_frame:
		return null
	_horde_checked_frame = frame
	_horde = get_tree().get_first_node_in_group("horde") as HordeSystem
	if _horde == null or _horde.stashed:
		return null
	return _horde
