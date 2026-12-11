extends SceneTree

## Dificuldades (plano docs/plans/2026-12-10-dificuldades.md), sem UI.
## Uso: godot --headless --path . --script res://tools/check_difficulty.gd
## Confere: data/difficulty.json vira blocos tipados (Difficulty.of) com os números do plano; RunConfig troca o bloco
## ao trocar o modo e lê dele (jogador, selvagens, chefes); a ordem Fácil < Normal < Difícil vale para a horda, os chefes
## e os prêmios; RunCast multiplica vida e dano da horda pela dificuldade; record_win no Fácil guarda o prêmio do local
## (gift_held) e a 1ª vitória no Normal entrega; record_run aplica × moedas e os tickets por sobreviver; os resumos do
## painel (summary/rewards) saem dos números.

var _fail := ""
var _step := 0


func _initialize() -> void:
	_check_data()
	_check_config()
	_check_cast()
	_check_site_gift()
	_check_summary()


## O record_run lê o RunConfig por caminho absoluto: só com os autoloads já na árvore.
func _process(_delta: float) -> bool:
	_step += 1
	if _step < 2:
		return false
	_check_payout()
	if _fail == "":
		print("check_difficulty: OK")
	else:
		print("check_difficulty: FALHOU\n" + _fail)
	quit(0 if _fail == "" else 1)
	return true


func _check_data() -> void:
	var e := Difficulty.of("easy")
	var n := Difficulty.of("normal")
	var h := Difficulty.of("hard")
	_check(Difficulty.of("nada") == e, "modo desconhecido cai no Fácil")
	# Fácil como antes da fatia (run_config.gd, balance.json easy_speed_mul, enemies.json easy_ramp e roles).
	_check(is_equal_approx(e.player_spd, 1.20) and is_equal_approx(e.player_atk, 1.15) and is_equal_approx(e.player_xp, 1.25), "jogador no Fácil")
	_check(is_equal_approx(e.wild_spd, 0.85) and is_equal_approx(e.wild_hp, 1.0) and is_equal_approx(e.wild_dmg, 1.0) and is_equal_approx(e.spawn, 1.0)
		and e.alive_cap == 96, "selvagens no Fácil como antes")
	_check(is_equal_approx(e.ramp_hp, 0.5) and is_equal_approx(e.ramp_dmg, 0.25) and is_equal_approx(e.ramp_secs, 600.0) and e.fan_one
		and is_equal_approx(e.support_mul, 0.6) and e.support_extra == 0, "rampa, leque e apoios do Fácil")
	_check(is_equal_approx(e.boss_hp, 0.75) and is_equal_approx(e.boss_dmg, 0.80) and is_equal_approx(e.boss_spd, 0.88) and is_equal_approx(e.boss_cd, 1.20), "chefes no Fácil")
	_check(n.ramp_secs == 0.0 and h.ramp_secs == 0.0 and not n.fan_one and not h.fan_one and h.support_extra == 1, "Normal e Difícil sem rampa; Difícil +1 apoio")
	# Ordem: cada dificuldade é mais dura que a anterior.
	_check(e.wild_hp < n.wild_hp and n.wild_hp < h.wild_hp, "vida dos selvagens cresce")
	_check(e.wild_dmg < n.wild_dmg and n.wild_dmg < h.wild_dmg, "dano dos selvagens cresce")
	_check(e.wild_spd < n.wild_spd and n.wild_spd < h.wild_spd, "velocidade dos selvagens cresce")
	_check(e.spawn < n.spawn and n.spawn < h.spawn and e.alive_cap < n.alive_cap and n.alive_cap < h.alive_cap, "quantidade cresce")
	_check(e.boss_hp < n.boss_hp and n.boss_hp < h.boss_hp and e.boss_dmg < n.boss_dmg and n.boss_dmg < h.boss_dmg and h.boss_cd < n.boss_cd, "chefes crescem")
	# Prêmios: Fácil dá menos e não dá o do local; Difícil dá mais.
	_check(e.coins < n.coins and n.coins < h.coins and e.tickets < n.tickets and n.tickets < h.tickets, "moedas e tickets crescem")
	_check(e.run_tickets < n.run_tickets and n.run_tickets < h.run_tickets, "tickets por sobreviver crescem")
	_check(e.win_ticket10 == 0 and n.win_ticket10 == 0 and h.win_ticket10 == 1, "ticket ×10 só no Difícil")
	_check(not e.site_gift and n.site_gift and h.site_gift, "prêmio do local fora do Fácil")
	# tiers.js: Difícil +60% de tickets (ticketMul 1,60).
	_check(is_equal_approx(h.tickets, 1.6), "Difícil × 1,6 tickets (tiers.js)")


func _check_config() -> void:
	var cfg: Node = root.get_node("RunConfig")
	var keep := str(cfg.get("mode"))
	for m: String in Difficulty.MODES:
		cfg.set("mode", m)
		var d := Difficulty.of(m)
		_check(cfg.get("diff") == d, "%s: RunConfig.diff troca com o modo" % m)
		_check(is_equal_approx(float(cfg.call("spd_mul")), d.player_spd) and is_equal_approx(float(cfg.call("atk_mul")), d.player_atk)
			and is_equal_approx(float(cfg.call("xp_mul")), d.player_xp) and is_equal_approx(float(cfg.call("enemy_spd_mul")), d.wild_spd), "%s: jogador e velocidade" % m)
		_check(is_equal_approx(float(cfg.call("boss_hp_mul")), d.boss_hp) and is_equal_approx(float(cfg.call("boss_dmg_mul")), d.boss_dmg)
			and is_equal_approx(float(cfg.call("boss_spd_mul")), d.boss_spd) and is_equal_approx(float(cfg.call("boss_cd_mul")), d.boss_cd), "%s: chefes" % m)
		_check(int(cfg.call("finale_hp")) == int(35.0 * 900.0 * d.boss_hp * float(cfg.get("threat"))), "%s: vida do Mewtwo" % m)
	cfg.set("mode", keep)


func _check_cast() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var e := RunCast.roll(rng, -1, "easy")
	rng.seed = 7
	var n := RunCast.roll(rng, -1, "normal")
	rng.seed = 7
	var h := RunCast.roll(rng, -1, "hard")
	var t := 700.0 # depois da rampa do Fácil
	var dn := Difficulty.of("normal")
	var dh := Difficulty.of("hard")
	_near(n.hp_mul(t), e.hp_mul(t) * dn.wild_hp, "Normal × wild.hp")
	_near(h.hp_mul(t), e.hp_mul(t) * dh.wild_hp, "Difícil × wild.hp")
	_near(h.dmg_mul(t), e.dmg_mul(t) * dh.wild_dmg, "Difícil × wild.dmg")
	_near(h.scale_dmg(t), e.scale_dmg(t) * dh.wild_dmg, "Difícil × wild.dmg na cria do invocador")
	_check(h.support_extra == 1 and is_equal_approx(e.support_mul, 0.6), "apoios pela dificuldade")


func _check_site_gift() -> void:
	var sv: Node = root.get_node("SaveGame")
	var site := "pewter_gym"
	var save: Dictionary = sv.call("migrate", sv.call("new_save"))
	var coins0 := int(save.get("coins", 0))
	var out := Regions.record_win(save, site, "easy", 1000)
	_check(bool(out["gift_held"]) and str(out["tm"]) == "" and int(out["coins"]) == 0 and int(out["ticket10"]) == 0, "Fácil guarda o prêmio: %s" % out)
	_check(int(save.get("coins", 0)) == coins0 and KecleonShop.tm_count(save, "rock-tomb") == 0, "Fácil não pôs nada no save")
	_check(str(out["badge"]) != "" and Regions.site_best(save, site) == 0, "Fácil ainda conta a vitória e a insígnia")
	out = Regions.record_win(save, site, "easy", 1500)
	_check(bool(out["gift_held"]) and str(out["tm"]) == "", "repetir no Fácil segue guardando")
	out = Regions.record_win(save, site, "normal", 2000)
	_check(not bool(out["gift_held"]) and str(out["tm"]) == "rock-tomb" and KecleonShop.tm_count(save, "rock-tomb") == 1, "1ª no Normal entrega: %s" % out)
	out = Regions.record_win(save, site, "easy", 3000)
	_check(not bool(out["gift_held"]) and str(out["tm"]) == "", "depois de entregue, o Fácil não acusa prêmio guardado")
	var hard_save: Dictionary = sv.call("migrate", sv.call("new_save"))
	out = Regions.record_win(hard_save, site, "hard", 1000)
	_check(not bool(out["gift_held"]) and str(out["tm"]) == "rock-tomb", "1ª no Difícil entrega")
	# Local sem prêmio: nada a guardar.
	var plain: Dictionary = sv.call("migrate", sv.call("new_save"))
	for id: String in ["viridian_forest", "mt_moon", "rocket_hideout", "pokemon_tower"]:
		var r := Regions.record_win(plain, id, "easy", 1)
		var has_reward := Regions.reward_text(id) != ""
		_check(not bool(r["gift_held"]) or has_reward, "%s: gift_held sem prêmio" % id)


func _check_payout() -> void:
	var sv: Node = root.get_node("SaveGame")
	sv.call("use_memory_defaults")
	var cfg: Node = root.get_node("RunConfig")
	var t0 := int(cfg.get("tickets"))
	var base: Dictionary = sv.call("record_run", 600.0, 10, 100, 1, 37)
	var t1 := int(cfg.get("tickets"))
	_check(int(base["ticket"]) == 1 and t1 == t0 + 1, "padrão: 1 ticket por sobreviver")
	for m: String in Difficulty.MODES:
		var d := Difficulty.of(m)
		var before := int(cfg.get("tickets"))
		var p: Dictionary = sv.call("record_run", 600.0, 10, 100, 1, 37, 1.0, d.coins, d.run_tickets)
		_check(int(p["coins"]) == int(round(float(int(base["coins"])) * d.coins)), "%s: moedas × %s (%d contra %d)" % [m, d.coins, int(p["coins"]), int(base["coins"])])
		_check(int(p["ticket"]) == d.run_tickets and int(cfg.get("tickets")) == before + d.run_tickets, "%s: %d tickets por sobreviver" % [m, d.run_tickets])
	# Run curta (até 60 s) não dá ticket em nenhuma dificuldade.
	var short: Dictionary = sv.call("record_run", 30.0, 1, 5, 0, 0, 1.0, 1.5, 2)
	_check(int(short["ticket"]) == 0, "run curta sem ticket")


func _check_summary() -> void:
	_check(Difficulty.of("normal").summary().is_empty(), "Normal é a referência: resumo vazio")
	var easy_lines := _texts(Difficulty.of("easy").summary())
	_check(easy_lines.has("+20% velocidade sua") and easy_lines.has("-15% velocidade dos selvagens") and easy_lines.has("Selvagens atiram 1 projétil por vez"),
		"resumo do Fácil: %s" % [easy_lines])
	var hard := Difficulty.of("hard").summary()
	var hard_lines := _texts(hard)
	_check(hard_lines.has("+36% vida dos selvagens") and hard_lines.has("+80% vida de chefes e líderes"), "resumo do Difícil: %s" % [hard_lines])
	for line: Array in hard:
		_check(int(line[1]) == -1, "Difícil só tem efeitos ruins para o jogador: %s" % [line])
	var er := _texts(Difficulty.of("easy").rewards())
	_check(er.has("Prêmio da 1ª vitória do local: não") and er.has("Moedas: ×0,6") and er.has("Tickets por sobreviver: 0"), "prêmios do Fácil: %s" % [er])
	var hr := _texts(Difficulty.of("hard").rewards())
	_check(hr.has("+1 ticket ×10 por vitória") and hr.has("Tickets por abate: ×1,6"), "prêmios do Difícil: %s" % [hr])


func _texts(lines: Array) -> Array[String]:
	var out: Array[String] = []
	for line: Array in lines:
		out.append(str(line[0]))
	return out


func _near(a: float, b: float, msg: String) -> void:
	_check(absf(a - b) <= maxf(1e-4, absf(b) * 1e-5), "%s: %s contra %s" % [msg, a, b])


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += "  - " + msg + "\n"
