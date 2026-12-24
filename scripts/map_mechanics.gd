extends Node

## Aplica as mecânicas do chão do local (MapFx; plano docs/plans/2026-12-11-mapas-interativos.md) ao jogador e à horda.
## Criado pelo ClearingMap quando o local tem algum efeito de chão. Um _physics_process para tudo:
## - Jogador: a cada tique, o código do chão sob os pés (MapFx.code_at) vira lentidão/nado (`ground_speed`), Envenenado
##   (`map_poison`), dano de lava/choque (`hurt_area`, no ritmo do líquido), cura (azaleia) e correnteza. Quem está no ar
##   (Voador ou Levitação, MapFx.is_airborne) não sente o chão. Os tipos do jogador viram máscara uma vez por espécie/forma.
## - Horda: cada inimigo é visto a cada MapFx.foe_check tiques (escalonado pelo índice, ~1/8 da horda por tique), com a
##   consulta da grade escrita em linha (sem chamada por inimigo, sem alocação): veneno, dano de lava/choque (taxa por s ×
##   intervalo da checagem), Confusão, Ancorado e lentidão das peças. A lentidão e a correnteza do líquido da horda ficam no
##   WildEnemy.free_step (já roda por inimigo por tique). Só roda se o local tem algo para a horda (MapFx.foe_any).
## Dentro de arena de ginásio ou de fenda (disco do ClearingMap) nada vale: o chão de lá é outro.
## Desenho: MapStatusView (ícone sobre a cabeça, tinta e partículas), criado aqui no grupo "world".

const ViewScript := preload("res://scripts/map_status_view.gd")
const BODY_R := 12.0 ## charmander.gd BODY_R

var _player: Node2D
var _map: Node2D
var _view: Node2D
var _tick := 0
var _burn_t := 0.0
var _tmask := 0
var _tm_species := -1
var _tm_mega := -1
## Último código do chão sob o jogador e se ele sente (para o desenho e os checks).
var player_code := 0
var player_hit := false
var player_swim := false
## Checks e medição: quantas vezes cada efeito pegou um selvagem.
var foe_poisoned := 0
var foe_burned := 0
var foe_confused := 0
var foe_rooted := 0
var foe_slowed := 0
## Medição (stress_horde): µs gastos no _physics_process e tiques medidos.
var usec_total := 0
## O Pokémon do jogador está no ar (Voador ou Levitação): o chão não o afeta. Refeito com a máscara de tipos.
var _player_air := false
var ticks_timed := 0


func _ready() -> void:
	_map = get_parent() as Node2D
	var world := _map.get_parent() if _map != null else null
	if world != null:
		_view = Node2D.new()
		_view.name = "MapStatusView"
		_view.set_script(ViewScript)
		_view.set("mech", self)
		world.add_child.call_deferred(_view)


func _exit_tree() -> void:
	if is_instance_valid(_view):
		_view.queue_free()


func _physics_process(delta: float) -> void:
	if not MapFx.active:
		return
	_tick += 1
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var veil := _map.call("veil") as Vector3 if _map != null else Vector3(0, 0, -1)
	if ArenaGrid.active:
		player_code = 0
		player_hit = false
		return
	var t0 := Time.get_ticks_usec()
	if _player != null:
		_player_tick(delta, veil)
	if MapFx.foe_any:
		_horde_tick(delta, veil)
	usec_total += Time.get_ticks_usec() - t0
	ticks_timed += 1


func _inside_veil(p: Vector2, veil: Vector3) -> bool:
	return veil.z > 0.0 and p.distance_squared_to(Vector2(veil.x, veil.y)) < veil.z * veil.z


func _player_tick(delta: float, veil: Vector3) -> void:
	var p := _player.global_position
	var code := 0
	var tm := _types_mask()
	if not _player_air and not bool(_player.get("down")) and not _inside_veil(p, veil):
		code = MapFx.code_at(p)
	player_code = code
	player_hit = false
	player_swim = false
	if code == 0:
		_burn_t = 0.0
		return
	if MapFx.slow_k[code] != 1.0 and (tm & MapFx.slow_imm[code]) == 0:
		_player.call("ground_speed", MapFx.slow_k[code], MapFx.slow_hold[code])
		player_hit = true
	elif MapFx.swim_k[code] != 1.0 and (tm & MapFx.swim_types[code]) != 0:
		_player.call("ground_speed", MapFx.swim_k[code], 0.1)
		player_swim = true
	if MapFx.slip_s[code] > 0.0 and (tm & MapFx.slip_imm[code]) == 0:
		_player.call("ground_slip", MapFx.slip_s[code])
		player_hit = true
	var max_hp := float(_player.get("max_hp"))
	if MapFx.psn_secs[code] > 0.0 and (tm & MapFx.psn_imm[code]) == 0:
		_player.call("map_poison", maxf(MapFx.psn_flat[code], MapFx.psn_pct[code] * max_hp), MapFx.psn_every[code], MapFx.psn_secs[code])
		player_hit = true
	if (MapFx.burn_flat[code] > 0.0 or MapFx.burn_pct[code] > 0.0) and (tm & MapFx.burn_imm[code]) == 0:
		# web player.js:686-690: no tique do líquido, max(flat, vida máx. × dmg × 0,5); `pct` já é o dmg × 0,5.
		_burn_t -= delta
		if _burn_t <= 0.0:
			_burn_t = MapFx.burn_every[code]
			_player.call("hurt_area", maxf(MapFx.burn_flat[code], MapFx.burn_pct[code] * max_hp), MapFx.names[code])
		player_hit = true
	else:
		_burn_t = 0.0
	if MapFx.heal_pct[code] > 0.0:
		_player.set("hp", minf(max_hp, float(_player.get("hp")) + MapFx.heal_pct[code] * max_hp * delta))
		player_hit = true
	var pu := MapFx.push[code]
	if pu != Vector2.ZERO:
		var to := p + pu * delta
		if _map != null:
			to = _map.call("push_out", to, BODY_R)
		_player.global_position = to
		player_hit = true


## Máscara dos tipos do jogador, refeita quando a espécie ou a forma mega mudam.
func _types_mask() -> int:
	var sp := int(_player.get("species"))
	var mega := (_player.get("mega_types") as Array).size()
	if sp != _tm_species or mega != _tm_mega:
		_tm_species = sp
		_tm_mega = mega
		_tmask = MapFx.type_mask(_player.call("types_now") as Array)
		_player_air = MapFx.is_airborne(sp, _player.call("types_now") as Array)
	return _tmask


func _horde_tick(delta: float, veil: Vector3) -> void:
	var h := Combat.horde()
	if h == null or h.count == 0:
		return
	var k := MapFx.foe_check
	var period := delta * float(k)
	var grid := MapFx.grid
	var scx := MapFx.slot_cx
	var scy := MapFx.slot_cy
	var liquid := MapFx.liquid_code
	var has_veil := veil.z > 0.0
	var vc := Vector2(veil.x, veil.y)
	var vr2 := veil.z * veil.z
	var skip := HordeSystem.FLAG_DEAD | HordeSystem.FLAG_AIRBORNE
	var i := _tick % k
	var n := h.count
	while i < n:
		var at := h.pos[i]
		var f := h.flags[i]
		if (f & skip) != 0 or (has_veil and at.distance_squared_to(vc) < vr2):
			i += k
			continue
		# MapFx.code_at em linha.
		var tx := int(floor(at.x / 32.0))
		var ty := int(floor(at.y / 32.0))
		var s := ((tx >> 4) & (MapFx.WIN_CW - 1)) + posmod(ty >> 4, MapFx.WIN_CH) * MapFx.WIN_CW
		if scx[s] != (tx >> 4) or scy[s] != (ty >> 4):
			i += k
			continue
		var v := grid[posmod(ty, MapFx.WIN_TH) * MapFx.WIN_TW + (tx & (MapFx.WIN_TW - 1))]
		if v == 0 or (v & (1 << ((((int(floor(at.y)) - ty * 32) >> 3) << 2) | ((int(floor(at.x)) - tx * 32) >> 3)))) == 0:
			i += k
			continue
		var code := v >> 16
		if MapFx.foe_has[code] == 0:
			i += k
			continue
		var tm := h.species_tmask[h.species[i]]
		if code != liquid and MapFx.slow_foe[code] < 1.0 and (tm & MapFx.slow_imm[code]) == 0:
			h.slow_add(i, 1.0 - MapFx.slow_foe[code], maxf(MapFx.slow_hold[code], period * 1.5))
			foe_slowed += 1
		if MapFx.psn_foe_n[code] > 0 and (tm & MapFx.psn_imm[code]) == 0:
			if h.poison[i] < MapFx.psn_foe_max[code]:
				h.poison_add(i, mini(MapFx.psn_foe_n[code], MapFx.psn_foe_max[code] - h.poison[i]))
			else:
				h.poison_left[i] = maxf(h.poison_left[i], Balance.poison_dur)
			foe_poisoned += 1
		if MapFx.conf_foe_n[code] > 0 and (tm & MapFx.conf_imm[code]) == 0 and h.conf[i] < MapFx.conf_foe_max[code]:
			h.conf_add(i, mini(MapFx.conf_foe_n[code], MapFx.conf_foe_max[code] - h.conf[i]), 0.0)
			foe_confused += 1
		if MapFx.root_foe_n[code] > 0 and (tm & MapFx.root_imm[code]) == 0:
			if h.rooted[i] < MapFx.root_foe_max[code]:
				h.root_add(i, mini(MapFx.root_foe_n[code], MapFx.root_foe_max[code] - h.rooted[i]))
			else:
				h.rooted_left[i] = maxf(h.rooted_left[i], Balance.root_dur)
			foe_rooted += 1
		if (MapFx.burn_foe_flat[code] > 0.0 or MapFx.burn_foe_pct[code] > 0.0) and (tm & MapFx.burn_imm[code]) == 0:
			# web enemy.js:675-676: 6 + 4% da vida máx. a cada `every` s; aqui a taxa × o intervalo da checagem.
			h.hurt(i, (MapFx.burn_foe_flat[code] + MapFx.burn_foe_pct[code] * float(h.max_hp[i])) * period / MapFx.burn_every[code], MapFx.names[code])
			foe_burned += 1
		i += k
