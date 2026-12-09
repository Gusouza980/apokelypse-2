extends SceneTree

## Maestria (plano 2026-12-09-maestria): os bônus de nível 30 de cada tipo agem no combate de verdade, na horda e
## num nó de chefe. Um caso por tipo, comparando com a maestria neutra (Mastery.reset_run); mais os bônus gerais
## (dano e recarga do tipo, resistência às fraquezas, evolução antes, atributos) e o peso do tipo secundário.
## Os casos de dano zeram o crítico da maestria para o sorteio não mexer no número.

const BIG := 100000.0

var _scene: Node
var _horde: Node
var _player: Node2D
var _combat: Node
var _case := 0
var _wait := -1
var _t: Array[int] = []
var _keep: Array = []
var _boss: Node2D
var _prof := {}

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 4
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _place(n: int, max_hp: float = 1.0, hp_: float = BIG) -> void:
	for h in _t:
		var j := int(_horde.call("index_of", h))
		if j >= 0:
			_horde.call("hurt", j, 1.0e12, "teste")
	_t.clear()
	var sid := int(_horde.call("species_index", 19))
	for k in n:
		var h := int(_horde.call("spawn", sid, _player.global_position + Vector2(-80, 40 * k)))
		var i := int(_horde.call("index_of", h))
		var hp: PackedFloat64Array = _horde.get("hp")
		hp[i] = hp_
		_horde.set("hp", hp)
		var mh: PackedFloat64Array = _horde.get("max_hp")
		mh[i] = max_hp
		_horde.set("max_hp", mh)
		_horde.call("stun_for", i, 60.0)
		_t.append(h)

func _i(k: int) -> int:
	return int(_horde.call("index_of", _t[k]))

func _lost(k: int, from: float = BIG) -> float:
	return from - float((_horde.get("hp") as PackedFloat64Array)[_i(k)])

func _arr(name: String, k: int) -> Variant:
	return _horde.get(name)[_i(k)]

func _p(id: String, type: String, extra: Dictionary = {}) -> int:
	var move := {"id": "mast_" + id, "type": type, "kind": "projectile"}
	move.merge(extra, true)
	return int(_combat.call("profile", move))

## Nível 30 só do tipo `t` (principal), sem o crítico da maestria (casos de dano).
func _mast(t: String, keep_crit := false) -> Dictionary:
	var b: Dictionary = Mastery.apply(Mastery.bonus_for([t], {t: 30}), null)
	if not keep_crit:
		Mastery.crit_by.fill(0.0)
	return b

func _strike(k: int, dmg: float, prof: int) -> float:
	var before := float((_horde.get("hp") as PackedFloat64Array)[_i(k)])
	_combat.call("strike", _t[k], dmg, "teste", prof)
	return before - float((_horde.get("hp") as PackedFloat64Array)[_i(k)])

func _near(a: float, b: float, tol: float = 0.01) -> bool:
	return absf(a - b) <= tol

func _fail(msg: String) -> bool:
	Mastery.reset_run()
	push_error(msg)
	quit(1)
	return true

func _next() -> void:
	print("caso %d ok" % _case)
	Mastery.reset_run()
	_case += 1
	_wait = -1

func _physics_process(_delta: float) -> bool:
	if _horde == null:
		_wait += 1
		if _wait < 3:
			return false
		_horde = _scene.get_node("Horda")
		_player = _scene.get_node("Charmander")
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_player.set("dev_god", true)
		_scene.get_node("RunDirector").set("state", "stress")
		var easy := _scene.get_node_or_null("FaseFacil")
		if easy:
			easy.queue_free()
		_combat = root.get_node("Combat")
		_wait = -1
		return false
	_wait += 1
	match _case:
		0:
			# Gerais: Fogo 30 dá +15% de dano e −3% de recarga nos golpes de Fogo, −12% contra Água/Terra/Pedra,
			# evolução 3 níveis antes (nunca abaixo de 8), +4 de vida, +6% de ataque, +1 de defesas e velocidade.
			var base_atk := float(_combat.call("attack_mul", Stats.SPECIAL, "fire"))
			var base_cd := float(_player.call("kind_cd_mul", {"type": "fire", "kind": "projectile"}))
			_mast("fire", true)
			var atk := float(_combat.call("attack_mul", Stats.SPECIAL, "fire")) / base_atk
			var other := float(_combat.call("attack_mul", Stats.SPECIAL, "water")) / base_atk
			var cd := float(_player.call("kind_cd_mul", {"type": "fire", "kind": "projectile"})) / base_cd
			var water := Mastery.type_index("water")
			var grass := Mastery.type_index("grass")
			var st := Mastery.add_base({"hp": 88.0, "pa": 1.0, "sa": 1.0, "atk": 1.0, "df": 43.0, "sd": 50.0, "spd": 105.0})
			var fire_crit := Mastery.fire_crit()
			if not _near(atk, 1.15, 0.001) or not _near(other, 1.0, 0.001) or not _near(cd, 0.97, 0.001):
				return _fail("gerais: dano de Fogo ×%s (1,15), de Água ×%s (1), recarga ×%s (0,97)" % [atk, other, cd])
			if not _near(Mastery.se_cut[water], 0.12, 0.0001) or Mastery.se_cut[grass] != 0.0:
				return _fail("resistência: contra Água %s (0,12), contra Planta %s (0)" % [Mastery.se_cut[water], Mastery.se_cut[grass]])
			if Mastery.evo_at(16) != 13 or Mastery.evo_at(10) != 8 or Mastery.evo_at(0) != 0:
				return _fail("evolução: 16→%d (13), 10→%d (8), 0→%d" % [Mastery.evo_at(16), Mastery.evo_at(10), Mastery.evo_at(0)])
			if not _near(float(st["hp"]), 92.0) or not _near(float(st["pa"]), 1.06, 0.0001) or not _near(float(st["df"]), 44.0) or not _near(float(st["sd"]), 51.0) or not _near(float(st["spd"]), 106.0):
				return _fail("atributos: %s" % str(st))
			if not _near(fire_crit, 0.03, 0.0001):
				return _fail("crítico de Fogo sem perfil: %s (0,03)" % fire_crit)
			# A resistência age no dano que o jogador recebe: golpe de Água (índice no Journal) 12% menor.
			_player.set("dev_god", false)
			_player.set("max_hp", BIG)
			_player.set("hp", BIG)
			_player.set("_hurt_cd", 0.0)
			_player.call("hurt", 100.0, "teste", -1, water)
			var with_se := BIG - float(_player.get("hp"))
			Mastery.reset_run()
			_player.set("hp", BIG)
			_player.set("_hurt_cd", 0.0)
			_player.call("hurt", 100.0, "teste", -1, water)
			var without := BIG - float(_player.get("hp"))
			_player.set("dev_god", true)
			if (root.get_node("Journal").get("types") as Array) != Array(Mastery.TYPES):
				return _fail("ordem dos tipos difere da do Journal")
			if not _near(with_se / without, 0.88, 0.001):
				return _fail("resistência no dano recebido: %s / %s (0,88)" % [with_se, without])
			_next()
		1:
			# Normal (equilíbrio): +6 de vida nos perks; −4% de recarga e +4% de dano nos golpes Normais (somados aos gerais).
			var perks: RefCounted = root.get_node("Upgrades").call("perks_for", 4)
			var hp0 := float(perks.get("hp"))
			Mastery.apply(Mastery.bonus_for(["normal"], {"normal": 30}), perks)
			if not _near(float(perks.get("hp")) - hp0, 6.0) or not _near(Mastery.cd_mul("normal"), 0.97 * 0.96, 0.0001) \
					or not _near(Mastery.dmg_mul("normal"), 1.15 * 1.04, 0.0001) or Mastery.dmg_mul("fire") != 1.0:
				return _fail("normal: vida +%s, recarga %s, dano %s" % [float(perks.get("hp")) - hp0, Mastery.cd_mul("normal"), Mastery.dmg_mul("normal")])
			_next()
		2:
			# Fogo: Queimadura 4 fere 3 × (4 + 3 + 2 + 1) = 30 (a horda fere em inteiros); com a maestria ×1,2:
			# 14,4 + 10,8 + 7,2 + 3,6 = 36, e o tique vem a cada 0,55 × 0,92 = 0,506 s.
			if _wait == 0:
				_place(2)
				_horde.call("ignite", _i(0), 4)
			if _wait < 150:
				return false
			if _wait == 150:
				_keep = [_lost(0), int(_arr("burn_stacks", 0))]
				_mast("fire")
				_horde.call("ignite", _i(1), 4)
				return false
			if _wait < 300:
				return false
			var plain := float(_keep[0])
			var hot := _lost(1)
			if int(_keep[1]) != 0 or int(_arr("burn_stacks", 1)) != 0 or not _near(plain, 30.0, 1.0) or not _near(hot, 36.0, 2.0) or not _near(Mastery.burn_cd, 0.92, 0.0001):
				return _fail("fogo: queimadura %s (30) → %s (36), tique ×%s (0,92)" % [plain, hot, Mastery.burn_cd])
			_next()
		3:
			# Água: Encharcado dura 4 × 1,3 = 5,2 s; golpe de Água em quem tem 6 acúmulos bate ×(1 + 0,03 × 6) = 1,18.
			if _wait == 0:
				_place(1)
			if _wait < 2:
				return false
			_mast("water")
			var pw := _p("water", "water")
			_combat.call("soak", _t[0], 6)
			var left := float(_arr("soak_left", 0))
			var hit := _strike(0, 100.0, pw)
			if not _near(left, 5.2, 0.001) or not _near(hit, 118.0, 0.6):
				return _fail("água: encharcado %s s (5,2), acerto %s (118)" % [left, hit])
			_next()
		4:
			# Planta: Drenado 3 por 1,2 s fere 0,9 × 1,24 × 3 × (1 + 0,06 × nível) por tique (3 tiques) e cura 0,2 × 1,25 disso.
			if _wait == 0:
				_place(1)
				_player.set("hp", 20.0)
				_mast("grass")
			if _wait == 3:
				_combat.call("leech", _t[0], 3)
				_keep = [float(_player.get("hp")), int((_scene.get_tree().get_first_node_in_group("run")).get("level"))]
			if _wait < 3 + 70:
				return false
			var per := 0.9 * 1.24 * 3.0 * (1.0 + 0.06 * float(_keep[1]))
			var healed := float(_player.get("hp")) - float(_keep[0])
			var share := float(root.get_node("Balance").get("leech_heal")) * 1.25
			if _lost(0) != floorf(per * 3.0) or not _near(healed, per * 3.0 * share, 0.02):
				return _fail("planta: dano %s (%s), cura %s (%s)" % [_lost(0), floorf(per * 3.0), healed, per * 3.0 * share])
			_next()
		5:
			# Elétrico: trava da Paralisia 0,28 × 1,3 = 0,364 s (horda) e × 0,35 no chefe = 0,1274 s; crítico Elétrico +6%;
			# golpe Elétrico em alvo com Paralisia ×1,08 (o 1º acerto, sem Paralisia, não).
			if _wait == 0:
				_place(2)
				var stun: PackedFloat64Array = _horde.get("stun")
				stun[_i(0)] = 0.0
				_horde.set("stun", stun)
				_mast("electric", true)
				_boss = _make_boss()
			if _wait < 2:
				return false
			_combat.call("para", _t[0], 8)
			_boss.call("para_add", 8)
			var s := float(_arr("stun", 0))
			var sb := float(_boss.get("stun_t"))
			var crit := Mastery.crit_by[Mastery.type_index("electric")]
			Mastery.crit_by.fill(0.0)
			var pe := _p("electric", "electric")
			var first := _strike(1, 100.0, pe)
			var second := _strike(1, 100.0, pe)
			# No nó de chefe (Paralisia 8 do para_add acima): o mesmo acerto com e sem o temático.
			var bref := int(_combat.call("ref_of", _boss))
			var hp0 := float(_boss.get("hp"))
			_combat.call("strike", bref, 1000.0, "teste", pe)
			var hp1 := float(_boss.get("hp"))
			Mastery.state_hit.fill(0.0)
			_combat.call("strike", bref, 1000.0, "teste", pe)
			var boss_ratio := (hp0 - hp1) / maxf(0.001, hp1 - float(_boss.get("hp")))
			_boss.queue_free()
			if not _near(boss_ratio, 1.08, 0.01):
				return _fail("elétrico: chefe com Paralisia ×%s (1,08)" % boss_ratio)
			if not _near(s, 0.364, 0.001) or not _near(sb, 0.1274, 0.001) or not _near(crit, 0.06, 0.0001):
				return _fail("elétrico: trava %s (0,364), chefe %s (0,1274), crítico %s (0,06)" % [s, sb, crit])
			if not _near(first, 100.0, 0.6) or not _near(second, 108.0, 0.6):
				return _fail("elétrico: 1º acerto %s (100), com Paralisia %s (108)" % [first, second])
			_next()
		6:
			# Gelo: congela 0,45 × 1,3 = 0,585 s; o golpe físico que quebra o gelo bate ×1,35 (contra o mesmo golpe num
			# alvo sem gelo, que já leva a defesa física da espécie); golpe de Gelo em alvo com Frio ×1,08.
			if _wait == 0:
				_place(3)
				var stun: PackedFloat64Array = _horde.get("stun")
				stun[_i(0)] = 0.0
				_horde.set("stun", stun)
			if _wait < 2:
				return false
			_mast("ice")
			var pp := _p("phys", "normal", {"kind": "melee", "cat": "physical"})
			_combat.call("cold", _t[0], 8)
			var s := float(_arr("stun", 0))
			var hit := _strike(0, 100.0, pp)
			var base := _strike(1, 100.0, pp)
			var pc := _p("ice", "ice")
			var first := _strike(2, 100.0, pc)
			var second := _strike(2, 100.0, pc)
			if not _near(s, 0.585, 0.001) or not _near(hit / base, 1.35, 0.01):
				return _fail("gelo: congelado %s s (0,585), quebra %s / %s (×1,35)" % [s, hit, base])
			if not _near(first, 100.0, 0.6) or not _near(second, 108.0, 0.6):
				return _fail("gelo: 1º acerto %s (100), com Frio %s (108)" % [first, second])
			_next()
		7:
			# Lutador: Vulnerável 5 → +0,04 × 1,4 × 5 = +28% de dano recebido; +8% de alcance corpo a corpo.
			if _wait == 0:
				_place(1)
			if _wait < 2:
				return false
			var perks: RefCounted = root.get_node("Upgrades").call("perks_for", 4)
			Mastery.apply(Mastery.bonus_for(["fighting"], {"fighting": 30}), perks)
			Mastery.crit_by.fill(0.0)
			_combat.call("vuln_apply", _t[0], 5)
			var hit := _strike(0, 100.0, -1)
			if not _near(hit, 128.0, 0.6) or not _near(float(perks.get("melee_reach_mul")), 1.08, 0.0001):
				return _fail("lutador: acerto %s (128), alcance %s (1,08)" % [hit, perks.get("melee_reach_mul")])
			_next()
		8:
			# Veneno: dura 4 × 1,25 = 5 s; o tique fere ×1,2.
			if _wait == 0:
				_place(2, BIG)
			if _wait < 2:
				return false
			_combat.call("poison", _t[0], 4)
			_horde.call("_poison_hit", _i(0))
			var plain := _lost(0)
			_mast("poison")
			_combat.call("poison", _t[1], 4)
			var left := float(_arr("poison_left", 1))
			_horde.call("_poison_hit", _i(1))
			var hot := _lost(1)
			if not _near(left, 5.0, 0.001) or not _near(hot / plain, 1.2, 0.01):
				return _fail("veneno: dura %s (5), tique %s → %s (×1,2)" % [left, plain, hot])
			_next()
		9:
			# Terra: Ancorado 3 → golpe de Terra ×(1 + 0,05 × 1,4 × 3) = 1,21; −3% de dano recebido nos perks.
			if _wait == 0:
				_place(1)
			if _wait < 2:
				return false
			var perks: RefCounted = root.get_node("Upgrades").call("perks_for", 4)
			var red0 := float(perks.get("dmg_reduce"))
			Mastery.apply(Mastery.bonus_for(["ground"], {"ground": 30}), perks)
			Mastery.crit_by.fill(0.0)
			_combat.call("anchor", _t[0], 3)
			var hit := _strike(0, 100.0, _p("ground", "ground"))
			if not _near(hit, 121.0, 0.6) or not _near(float(perks.get("dmg_reduce")) - red0, 0.03, 0.0001):
				return _fail("terra: acerto %s (121), defesa +%s (0,03)" % [hit, float(perks.get("dmg_reduce")) - red0])
			_next()
		10:
			# Voador: +3% de velocidade; a Cegueira desvia os tiros ×1,3 (mesma sequência do Rng, sem o erro extra);
			# golpe Voador em alvo com Cegueira ×1,08.
			if _wait == 0:
				_place(1)
			if _wait < 2:
				return false
			var perks: RefCounted = root.get_node("Upgrades").call("perks_for", 4)
			var spd0 := float(perks.get("spd_mul"))
			var bal := root.get_node("Balance")
			var miss := float(bal.get("blind_miss"))
			bal.set("blind_miss", 0.0)
			_combat.call("blind", _t[0], 6)
			var rng: RandomNumberGenerator = root.get_node("Rng").get("horde")
			var st := rng.state
			var a0 := float(_horde.call("shot_angle", _i(0), 0.0))
			Mastery.apply(Mastery.bonus_for(["flying"], {"flying": 30}), perks)
			rng.state = st
			var a1 := float(_horde.call("shot_angle", _i(0), 0.0))
			bal.set("blind_miss", miss)
			Mastery.crit_by.fill(0.0)
			var hit := _strike(0, 100.0, _p("flying", "flying"))
			if absf(a0) < 0.001 or not _near(a1 / a0, 1.3, 0.001) or not _near(float(perks.get("spd_mul")) / spd0, 1.03, 0.0001):
				return _fail("voador: desvio %s → %s (×1,3), velocidade ×%s (1,03)" % [a0, a1, float(perks.get("spd_mul")) / spd0])
			if not _near(hit, 108.0, 0.6):
				return _fail("voador: acerto em alvo cego %s (108)" % hit)
			_next()
		11:
			# Psíquico: Confusão 4 → golpe Psíquico ×(1 + 0,04 × 1,4 × 4) = 1,224; Confusão dura 3,5 × 1,25 s.
			if _wait == 0:
				_place(1)
			if _wait < 2:
				return false
			_mast("psychic")
			_combat.call("confuse", _t[0], 4, 0.0)
			var left := float(_arr("conf_left", 0))
			var hit := _strike(0, 100.0, _p("psychic", "psychic"))
			if not _near(hit, 122.4, 0.6) or not _near(left, 4.375, 0.001):
				return _fail("psíquico: acerto %s (122,4), confusão %s s (4,375)" % [hit, left])
			_next()
		12:
			# Inseto: a Infestação reparte 0,6 + 0,16 = 76% e dura 5 × 1,25 = 6,25 s.
			if _wait == 0:
				_place(2)
			if _wait < 2:
				return false
			_mast("bug")
			var spread := float(_combat.call("infest_spread"))
			var pi := _p("bug", "bug", {"infest": 2})
			_strike(0, 0.0, pi)
			var inf: Object = _combat.get("infest")
			var g := int(inf.call("group_of", _t[0]))
			var left := float(inf.call("time_left", g)) if g > 0 else -1.0
			if not _near(spread, 0.76, 0.0001) or not _near(left, 6.25, 0.02):
				return _fail("inseto: reparte %s (0,76), dura %s (6,25)" % [spread, left])
			_next()
		13:
			# Pedra: Fragmentado junta 12% × 1,2 = 14,4% do dano no poço; o teto do estouro vai a 18% da vida.
			if _wait == 0:
				_place(1, BIG)
			if _wait < 2:
				return false
			_mast("rock")
			_strike(0, 0.0, _p("rock", "rock"))
			_strike(0, 100.0, -1)
			var pool := float(_arr("shat_pool", 0))
			if not _near(pool, 14.4, 0.05) or not _near(Mastery.shat_cap, 1.2, 0.0001):
				return _fail("pedra: poço %s (14,4), teto ×%s (1,2)" % [pool, Mastery.shat_cap])
			_next()
		14:
			# Fantasma: contra quem tem dano contínuo ×(1,22 + 0,10) = 1,32; crítico Fantasma +6%.
			if _wait == 0:
				_place(1)
			if _wait < 2:
				return false
			_combat.call("poison", _t[0], 1)
			var plain := _strike(0, 100.0, _p("ghost", "ghost"))
			_mast("ghost")
			var hot := _strike(0, 100.0, _p("ghost", "ghost"))
			if not _near(plain, 122.0, 0.6) or not _near(hot, 132.0, 0.6):
				return _fail("fantasma: %s (122) → %s (132)" % [plain, hot])
			_mast("ghost", true)
			if not _near(Mastery.crit_by[Mastery.type_index("ghost")], 0.06, 0.0001):
				return _fail("fantasma: crítico %s (0,06)" % Mastery.crit_by[Mastery.type_index("ghost")])
			_next()
		15:
			# Dragão: com metade da vida perdida, ×(1 + 0,75 × 1,24 × 0,5) = 1,465 (sem maestria 1,375).
			if _wait == 0:
				_place(1, 2000.0, 1000.0)
			if _wait < 2:
				return false
			var pd := _p("dragon", "dragon")
			var plain := _strike(0, 100.0, pd)
			var hp: PackedFloat64Array = _horde.get("hp")
			hp[_i(0)] = 1000.0
			_horde.set("hp", hp)
			_mast("dragon")
			var hot := _strike(0, 100.0, pd)
			if not _near(plain, 137.5, 0.6) or not _near(hot, 146.5, 0.6):
				return _fail("dragão: %s (137,5) → %s (146,5)" % [plain, hot])
			_next()
		16:
			# Sombrio: 6 de Anticura assustam por 1,5 × 1,25 s; crítico Sombrio 3% + 3% = 6%; golpe Sombrio em alvo com
			# Anticura ×1,08 (o 1º acerto num alvo limpo, não).
			if _wait == 0:
				_place(2)
			if _wait < 2:
				return false
			_mast("dark", true)
			_combat.call("curse_apply", _t[0], 6)
			var left := float(_arr("fear_left", 0))
			var crit := Mastery.crit_by[Mastery.type_index("dark")]
			Mastery.crit_by.fill(0.0)
			var pk := _p("dark", "dark")
			var cursed := _strike(0, 100.0, pk)
			var first := _strike(1, 100.0, pk)
			var second := _strike(1, 100.0, pk)
			if not _near(left, 1.875, 0.001) or not _near(crit, 0.06, 0.0001):
				return _fail("sombrio: medo %s s (1,875), crítico %s (0,06)" % [left, crit])
			if not _near(cursed, 108.0, 0.6) or not _near(first, 100.0, 0.6) or not _near(second, 108.0, 0.6):
				return _fail("sombrio: com Anticura %s (108), 1º acerto %s (100), 2º %s (108)" % [cursed, first, second])
			_next()
		17:
			# Aço: Ímã 2 com `magnetDmg` 0,1 → ×(1 + 0,2 × 1,25) = 1,25; −3% de dano recebido; o 2º acerto (alvo já com
			# Armadura rota do 1º) ×1,25 × 1,08 = 1,35.
			if _wait == 0:
				_place(1)
			if _wait < 2:
				return false
			var perks: RefCounted = root.get_node("Upgrades").call("perks_for", 4)
			var red0 := float(perks.get("dmg_reduce"))
			Mastery.apply(Mastery.bonus_for(["steel"], {"steel": 30}), perks)
			Mastery.crit_by.fill(0.0)
			_combat.call("magnet_apply", _t[0], 2)
			var ps := _p("steel", "steel", {"magnetDmg": 0.1})
			var hit := _strike(0, 100.0, ps)
			var broken := _strike(0, 100.0, ps)
			if not _near(hit, 125.0, 0.6) or not _near(float(perks.get("dmg_reduce")) - red0, 0.03, 0.0001):
				return _fail("aço: acerto %s (125), defesa +%s (0,03)" % [hit, float(perks.get("dmg_reduce")) - red0])
			if not _near(broken, 135.0, 0.6):
				return _fail("aço: acerto com Armadura rota %s (135)" % broken)
			_next()
		18:
			# Fada: Fraqueza 3 → o inimigo causa 1 − 0,08 × 1,2 × 3 = 71,2%; +0,3 de vida por segundo; golpe de Fada em
			# alvo com Fraqueza ×1,08.
			if _wait == 0:
				_place(1)
			if _wait < 2:
				return false
			var perks: RefCounted = root.get_node("Upgrades").call("perks_for", 4)
			var regen0 := float(perks.get("regen"))
			Mastery.apply(Mastery.bonus_for(["fairy"], {"fairy": 30}), perks)
			_combat.call("weak_apply", _t[0], 3)
			var w := float(_horde.call("weak_mul", _i(0)))
			Mastery.crit_by.fill(0.0)
			var hit := _strike(0, 100.0, _p("fairy", "fairy"))
			if not _near(w, 0.712, 0.0001) or not _near(float(perks.get("regen")) - regen0, 0.3, 0.0001):
				return _fail("fada: inimigo causa %s (0,712), regen +%s (0,3)" % [w, float(perks.get("regen")) - regen0])
			if not _near(hit, 108.0, 0.6):
				return _fail("fada: acerto em alvo com Fraqueza %s (108)" % hit)
			_next()
		19:
			# Dois tipos (Planta/Veneno, os dois no 30): o secundário vale 60% nos golpes e nos temáticos; os gerais 70% + 30%.
			var b := Mastery.apply(Mastery.bonus_for(["grass", "poison"], {"grass": 30, "poison": 30}), null)
			var g: Dictionary = b["global"]
			if not _near(Mastery.leech_dmg, 1.24, 0.0001) or not _near(Mastery.poison_dmg, 1.12, 0.0001) \
					or not _near(Mastery.dmg_mul("grass"), 1.15, 0.0001) or not _near(Mastery.dmg_mul("poison"), 1.09, 0.0001) \
					or not _near(float(g["atk"]), 0.06, 0.0001) or not _near(float(g["hp"]), 4.0, 0.0001) or int(g["evo"]) != 3:
				return _fail("dois tipos: dreno %s, veneno %s, dano %s/%s, gerais %s" % [Mastery.leech_dmg, Mastery.poison_dmg, Mastery.dmg_mul("grass"), Mastery.dmg_mul("poison"), str(g)])
			# Elétrico/Voador: o temático de dano do secundário vale 60% (0,08 → 0,048).
			Mastery.apply(Mastery.bonus_for(["electric", "flying"], {"electric": 30, "flying": 30}), null)
			if not _near(Mastery.state_hit[Mastery.ELECTRIC], 0.08, 0.0001) or not _near(Mastery.state_hit[Mastery.FLYING], 0.048, 0.0001):
				return _fail("dois tipos: dano por estado %s / %s (0,08 / 0,048)" % [Mastery.state_hit[Mastery.ELECTRIC], Mastery.state_hit[Mastery.FLYING]])
			# Sem nível nenhum: tudo neutro.
			Mastery.apply(Mastery.bonus_for(["fire"], {}), null)
			if Mastery.dmg_mul("fire") != 1.0 or Mastery.burn_dmg != 1.0 or Mastery.evo_drop != 0 or Mastery.state_hit.count(0.0) != Mastery.state_hit.size():
				return _fail("nível 0 deveria ser neutro")
			Mastery.reset_run()
			print("MASTERY_BONUS_OK")
			quit()
			return true
	return false

func _make_boss() -> Node2D:
	var boss := Node2D.new()
	boss.set_script(load("res://scripts/wild_enemy.gd"))
	boss.add_to_group("boss")
	_scene.get_tree().get_first_node_in_group("world").add_child(boss)
	boss.global_position = _player.global_position + Vector2(0, -300)
	var cast: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info: Dictionary = {}
	for item: Dictionary in cast:
		if int(item.get("dex", 19)) == 19:
			info = item.duplicate(true)
	info["name"] = "Chefe"
	info["hp"] = 100000
	info["spd"] = 0
	info["dmg"] = 0
	boss.call("setup", info)
	return boss
