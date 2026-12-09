extends SceneTree

## Traits nas capturas (plano 2026-12-09-traits-captura; web run-allies.js:548-553 metaFromEnemy, rift.js:663-671
## tryCapture, traits.js:7-8, 104-121, 143-150, 152-163). Uso:
## godot --headless --path . --script res://tools/check_trait_capture.gd
## Confere, com o Charmander na clareira:
## (1) sorteio do lendário: linha lendária sem o Poder Lendário dá ~30% de legpow e ~21% de outra trait (0,7 × 0,30);
##     com ele já na coleção, nunca mais legpow e ~30% de outra; linha comum nunca legpow; nada de legpow no gacha;
## (2) o Poder Lendário só entra em linha lendária (grant recusa no Charmander) e aparece como Lendária;
## (3) captura de companheiro (AllyCapture.roll_outcome): ~30% das capturas trazem trait, concedida na hora à RAIZ do
##     capturado, repetida sem efeito; o stream Rng.ally (sucesso, balanços, IV, vínculo, golpes) sai IGUAL ao de uma
##     rodada sem traits; mesma seed = mesmas traits;
## (4) captura de lendário (LegendCapture.make_meta, fenda e Difícil): trait concedida, IVs do Rng.legend iguais aos de
##     sem traits; o fim da run (`settle`) leva a trait;
## (5) na run: o Poder Lendário equipado num lendário parceiro dá ×1,20 nos atributos da espécie (vida, ataques,
##     defesas, velocidade), sobrevive ao rebuild_stats;
## (6) a cena da Pokébola mostra a trait ("TRAIT LENDÁRIA · NOVA!  PODER LENDÁRIO" e o efeito; repetida "JÁ TINHA") e o
##     cartão do fim da run mostra a linha da trait; nada sai da tela de 1280×720.

const LEGEND := 145 # Zapdos
const CATCH := 25 # Pikachu (raiz: Pichu, se a linha tem)

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 5)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _data() -> Dictionary:
	return root.get_node("SaveGame").call("data")


func _reset_save() -> void:
	var d := _data()
	d["ptraitOwn"] = {}
	d["ptraitSel"] = {}


func _run() -> void:
	for k in 5:
		await physics_frame
	Traits.ensure()
	_legend_roll()
	_legpow_grant()
	_ally_capture()
	_legend_capture()
	_legpow_run()
	await _cine()
	await _run_end()
	Traits.slots_override = 0
	if _fail == "":
		print("check_trait_capture: OK")
	_done = true
	quit(0 if _fail == "" else 1)


# (1)
func _legend_roll() -> void:
	_reset_save()
	var d := _data()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var n := 20000
	var leg := 0
	var other := 0
	for i in n:
		var id := Traits.roll_on_legend(d, LEGEND, rng)
		if id == Traits.legpow_id:
			leg += 1
		elif id != "":
			other += 1
	var fl := float(leg) / n
	var fo := float(other) / n
	print("check_trait_capture: lendário sem Poder Lendário: %.2f%% legpow, %.2f%% outra (web 30%% e 21%%)" % [fl * 100.0, fo * 100.0])
	_check(absf(fl - 0.30) < 0.015 and absf(fo - 0.21) < 0.015, "lendário: legpow %.3f, outra %.3f" % [fl, fo])
	_check(Traits.grant(d, LEGEND, Traits.legpow_id), "Poder Lendário devia entrar no Zapdos")
	leg = 0
	other = 0
	for i in n:
		var id := Traits.roll_on_legend(d, LEGEND, rng)
		if id == Traits.legpow_id:
			leg += 1
		elif id != "":
			other += 1
	_check(leg == 0 and absf(float(other) / n - 0.30) < 0.015, "lendário com legpow: %d legpow, %.3f outra" % [leg, float(other) / n])
	leg = 0
	for i in n:
		if Traits.roll_on_legend(d, 4, rng) == Traits.legpow_id:
			leg += 1
	_check(leg == 0, "linha comum tirou Poder Lendário %d vezes" % leg)
	for r in Traits.RARITIES:
		_check(not Traits.pool(r).has("legpow"), "legpow no pool do gacha (raridade %d)" % r)


# (2)
func _legpow_grant() -> void:
	_reset_save()
	var d := _data()
	_check(Traits.is_valid(Traits.legpow_id), "legpow:0 devia valer")
	_check(not Traits.grant(d, 4, Traits.legpow_id), "Poder Lendário não pode entrar no Charmander")
	_check(Traits.rarity_of(Traits.legpow_id) == 4, "Poder Lendário devia aparecer como Lendária: %d" % Traits.rarity_of(Traits.legpow_id))
	_check(Traits.desc(Traits.legpow_id) == "+20% nos atributos da espécie. Só lendários.", "texto: %s" % Traits.desc(Traits.legpow_id))
	_check(Traits.grant(d, LEGEND, Traits.legpow_id) and Traits.equipped(d, LEGEND) == [Traits.legpow_id], "legpow devia ir para a vaga do Zapdos")
	_check(Traits.owned(d, LEGEND)[0] == Traits.legpow_id, "legpow devia vir primeiro na coleção")


func _outcomes(n: int, chance_on: bool) -> Array:
	var rng: Node = root.get_node("Rng")
	rng.ally.seed = 77
	rng.trait_catch.seed = 99
	Traits.chance = 0.30 if chance_on else 0.0
	_reset_save()
	var cap: Node = (load("res://scripts/ally_capture.gd") as GDScript).call("of", self)
	var out: Array = []
	for i in n:
		out.append(cap.call("roll_outcome", CATCH, 0.0))
	Traits.chance = 0.30
	return out


# (3)
func _ally_capture() -> void:
	var n := 1500
	var with := _outcomes(n, true)
	var d := _data()
	var got := 0
	var wins := 0
	var dups := 0
	var root_key := str(Mastery.root_of(CATCH))
	for o: Dictionary in with:
		if not bool(o["success"]):
			_check(o["meta"] == null, "falha com meta")
			continue
		wins += 1
		var m: AllyMeta = o["meta"]
		if m.emblem == "":
			_check(not m.emblem_new, "sem trait não pode ser nova")
			continue
		got += 1
		_check(m.emblem != Traits.legpow_id, "companheiro não tira Poder Lendário")
		_check(Traits.owns(d, CATCH, m.emblem), "trait %s não foi para a linha" % m.emblem)
		if not m.emblem_new:
			dups += 1
	_check((d["ptraitOwn"] as Dictionary).keys() == [root_key], "devia guardar só na raiz %s: %s" % [root_key, (d["ptraitOwn"] as Dictionary).keys()])
	var frac := float(got) / float(maxi(1, wins))
	print("check_trait_capture: %d capturas, %d com trait (%.1f%%), %d repetidas" % [wins, got, frac * 100.0, dups])
	_check(wins > 400 and absf(frac - 0.30) < 0.05, "traits em %.3f das %d capturas" % [frac, wins])
	_check(Traits.owned_total(d) == got - dups, "coleção %d, esperado %d" % [Traits.owned_total(d), got - dups])
	# O stream da captura não muda.
	var without := _outcomes(n, false)
	var same := true
	for i in n:
		var a: Dictionary = with[i]
		var b: Dictionary = without[i]
		if bool(a["success"]) != bool(b["success"]) or int(a["shakes"]) != int(b["shakes"]):
			same = false
		elif a["meta"] != null:
			var ma: AllyMeta = a["meta"]
			var mb: AllyMeta = b["meta"]
			if Array(ma.iv) != Array(mb.iv) or ma.bond != mb.bond or ma.attacks != mb.attacks or ma.traits.size() != mb.traits.size():
				same = false
			if mb.emblem != "":
				same = false
	_check(same, "as traits mudaram o sorteio da captura (Rng.ally)")
	# Mesma seed, mesmas traits.
	var again := _outcomes(n, true)
	var same_traits := true
	for i in n:
		var a: Dictionary = with[i]
		var b: Dictionary = again[i]
		if a["meta"] != null and (a["meta"] as AllyMeta).emblem != (b["meta"] as AllyMeta).emblem:
			same_traits = false
	_check(same_traits, "mesma seed deu traits diferentes")
	# Repetida: forçar a mesma duas vezes.
	_reset_save()
	var cap: Node = (load("res://scripts/ally_capture.gd") as GDScript).call("of", self)
	var forced: Array[AllyMeta] = []
	while forced.size() < 2:
		Traits.force_next = "hp:2"
		var o: Dictionary = cap.call("roll_outcome", CATCH, 5.0)
		if o["meta"] != null:
			forced.append(o["meta"])
		else:
			Traits.force_next = ""
	_check(forced[0].emblem == "hp:2" and forced[0].emblem_new and forced[1].emblem == "hp:2" and not forced[1].emblem_new, "repetida: %s %s / %s %s" % [forced[0].emblem, forced[0].emblem_new, forced[1].emblem, forced[1].emblem_new])
	_check(Traits.owned(d, CATCH) == ["hp:2"], "repetida mudou a coleção")


# (4)
func _legend_capture() -> void:
	var lc: GDScript = load("res://scripts/legend_capture.gd")
	var rng: Node = root.get_node("Rng")
	var n := 400
	var runs: Array = []
	for on in [true, false]:
		_reset_save()
		rng.legend.seed = 3
		rng.trait_catch.seed = 4
		Traits.chance = 0.30 if on else 0.0
		var saved := Traits.legpow_chance
		if not on:
			Traits.legpow_chance = 0.0
		var metas: Array = []
		for i in n:
			metas.append(lc.call("make_meta", LEGEND, rng.legend, "rift"))
		Traits.chance = 0.30
		Traits.legpow_chance = saved
		runs.append(metas)
	var same := true
	var legs := 0
	var got := 0
	for i in n:
		var a: AllyMeta = runs[0][i]
		var b: AllyMeta = runs[1][i]
		if Array(a.iv) != Array(b.iv) or b.emblem != "":
			same = false
		if a.emblem == Traits.legpow_id:
			legs += 1
		if a.emblem != "":
			got += 1
	_check(same, "as traits mudaram os IVs da captura de lendário (Rng.legend)")
	_check(legs == 1, "Poder Lendário devia sair uma vez só (sai e fica na coleção): %d" % legs)
	_check(absf(float(got - legs) / n - 0.30) < 0.07, "outras traits em %.3f das capturas" % (float(got - legs) / n))
	# O fim da run leva a trait da captura.
	_reset_save()
	Traits.force_next = Traits.legpow_id
	var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	var m: AllyMeta = lc.call("make_meta", LEGEND, rng.legend, "rift")
	_check(m.emblem == Traits.legpow_id and m.emblem_new and Traits.owns(_data(), LEGEND, Traits.legpow_id), "legpow forçado: %s" % m.emblem)
	team.call("register_capture", m)
	var entries: Array = team.call("settle")
	var last: Dictionary = entries[entries.size() - 1]
	_check(str(last.get("emblem", "")) == Traits.legpow_id and bool(last.get("emblem_new", false)), "settle sem a trait: %s" % last)


# (5)
func _legpow_run() -> void:
	var cfg: Node = root.get_node("RunConfig")
	var player: Node = _scene.get_node("Charmander")
	var old_dex := int(cfg.dex)
	cfg.dex = LEGEND
	_reset_save()
	player.call("_apply_species")
	var hp0 := float(player.get("base_hp"))
	var spd0 := float(player.get("speed_base"))
	var side0: PackedFloat32Array = player.get("_side_st")
	var max0 := float(player.get("max_hp"))
	Traits.grant(_data(), LEGEND, Traits.legpow_id)
	player.call("_apply_species")
	_check(is_equal_approx(Traits.legpow, 0.20), "legpow na run: %s" % Traits.legpow)
	var hp1 := float(player.get("base_hp"))
	var spd1 := float(player.get("speed_base"))
	var side1: PackedFloat32Array = player.get("_side_st")
	_check(absf(hp1 / hp0 - 1.2) < 0.02 and absf(spd1 / spd0 - 1.2) < 0.02, "vida %s→%s, velocidade %s→%s" % [hp0, hp1, spd0, spd1])
	for k in 4:
		_check(absf(side1[k] / side0[k] - 1.2) < 0.02, "atributo %d: %s→%s" % [k, side0[k], side1[k]])
	player.call("rebuild_stats")
	_check(float(player.get("max_hp")) > max0 * 1.15, "vida máxima não sobreviveu ao rebuild: %s (antes %s)" % [player.get("max_hp"), max0])
	print("check_trait_capture: Zapdos vida %d→%d, ataque esp. %.2f→%.2f, velocidade %d→%d" % [hp0, hp1, side0[1], side1[1], spd0, spd1])
	cfg.dex = old_dex
	_reset_save()
	player.call("_apply_species")
	_check(Traits.legpow == 0.0, "legpow devia zerar sem a trait")


func _inside(r: Rect2, msg: String) -> void:
	_check(Rect2(0, 0, 1280, 720).encloses(r), "%s fora da tela: %s" % [msg, r])


# (6)
func _cine() -> void:
	var lc: GDScript = load("res://scripts/legend_capture.gd")
	for fresh in [true, false]:
		_reset_save()
		if not fresh:
			Traits.grant(_data(), LEGEND, Traits.legpow_id)
		Traits.force_next = Traits.legpow_id
		var m: AllyMeta = lc.call("make_meta", LEGEND, root.get_node("Rng").legend, "rift")
		var c: CanvasLayer = (load("res://scripts/capture_cine.gd") as GDScript).new()
		root.add_child(c)
		c.call("play", {"kind": "legend", "dex": LEGEND, "name": "Zapdos", "success": true, "shakes": 3, "bond": -1,
			"legendary": true, "speed": 1.0, "types": [], "ball": "poke", "chance": 0.4, "owned": false, "meta": m})
		await _frames(2)
		var t := str(c.call("emblem_text"))
		var want := "TRAIT LENDÁRIA  ·  %s  PODER LENDÁRIO" % ("NOVA!" if fresh else "JÁ TINHA")
		_check(t == want, "linha da trait na cena: '%s'" % t)
		_check(HudKit.text_width(UiStyle.bold, t, 12) < 560.0 - 24.0, "linha da trait larga")
		c.set("_t", float(c.get("_tr")) + float(c.get("_t_panel")) + 1.0)
		await _frames(3)
		var h := 132.0 + 28.0 + 20.0 + 36.0
		_inside(Rect2(roundf((1280.0 - 560.0) * 0.5), roundf(720.0 * 0.62), 560.0, h), "placa do resultado com trait")
		_inside(c.get("_btn_rect"), "botão do resultado com trait")
		c.free()
	# A linha mais longa possível cabe (nome e efeito).
	var longest := 0.0
	for f: Dictionary in Traits.families:
		for r in Traits.RARITIES:
			var fam := str(f["id"])
			var id := Traits.make_id(fam, "electric" if bool(f.get("type", false)) else "", r)
			if not Traits.is_valid(id):
				continue
			var line := "TRAIT %s  ·  JÁ TINHA  %s" % [Traits.rarity_name(Traits.rarity_of(id)).to_upper(), Traits.name_of(id).to_upper()]
			longest = maxf(longest, HudKit.text_width(UiStyle.bold, line, 12))
			longest = maxf(longest, HudKit.text_width(UiStyle.regular, Traits.desc(id), 11))
	_check(longest < 560.0 - 24.0, "a trait mais longa não cabe na placa: %.0f px" % longest)
	# Cena de companheiro sem trait: nada muda.
	var c2: CanvasLayer = (load("res://scripts/capture_cine.gd") as GDScript).new()
	root.add_child(c2)
	c2.call("play", {"dex": CATCH, "name": "Pikachu", "success": true, "shakes": 3, "bond": 0, "legendary": false, "speed": 1.0, "types": []})
	_check(str(c2.call("emblem_text")) == "", "sem meta não devia ter trait")
	c2.free()


func _run_end() -> void:
	var end: Node = _scene.get_node("RunEnd")
	var entries: Array = []
	entries.append({"dex": LEGEND, "captured_dex": LEGEND, "final_dex": LEGEND, "name": "Zapdos", "bond": -1, "traits": [],
		"iv": Ivs.neutral(), "owned_iv": PackedInt32Array(), "new": true, "in_team": false, "decision": "new",
		"legend": true, "from": "rift", "emblem": Traits.legpow_id, "emblem_new": true})
	entries.append({"dex": CATCH, "captured_dex": CATCH, "final_dex": CATCH, "name": "Pikachu", "bond": 0, "traits": [],
		"iv": Ivs.neutral(), "owned_iv": PackedInt32Array(), "new": true, "in_team": true, "decision": "new",
		"legend": false, "from": "ally", "emblem": "typeAtk:electric:2", "emblem_new": false})
	end.call("show_result", true, "15:00", 12, 300, {"coins": 5, "total_coins": 5, "allies": entries})
	await _frames(4)
	var labels := end.find_children("TraitDaCaptura", "Label", true, false)
	_check(labels.size() == 2, "linhas de trait no fim: %d" % labels.size())
	if labels.size() == 2:
		_check((labels[0] as Label).text == "Trait Lendária: Poder Lendário", "fim: %s" % (labels[0] as Label).text)
		_check((labels[1] as Label).text == "Trait Rara: Emblema de Elétrico (já tinha)", "fim: %s" % (labels[1] as Label).text)
		for l: Label in labels:
			_inside(l.get_global_rect(), "linha da trait no fim")
	end.call("hide")
