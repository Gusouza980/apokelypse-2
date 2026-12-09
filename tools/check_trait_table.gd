extends SceneTree

## Tabela e sorteio das traits (plano 2026-12-09-traits). Uso: godot --headless --path . --script res://tools/check_trait_table.gd
## Confere: data/traits.json com os números do web (traits.js:6-38: chance 30%, pesos 58/26/12/4/1, 23 famílias com o
## mínimo de raridade e os valores por raridade; `vals` = `web`), ids do web (parse/make_id, inválidos recusados), textos
## (nome com tipo, descrição com o número), pool por raridade (sem legpow), sorteio com seed (mesma seed = mesma
## sequência) e a distribuição em 200 000 tiradas: ~30% com trait e as raridades nos pesos (±1 ponto).

var _fail := ""

## traits.js:14-37 (id, min, vals) — cópia do web para conferir o JSON.
const WEB := {
	"hp": [0, [6, 10, 16, 24, 36]], "atk": [0, [0.04, 0.06, 0.09, 0.13, 0.20]], "spd": [0, [0.03, 0.05, 0.07, 0.10, 0.15]],
	"typeAtk": [0, [0.08, 0.12, 0.16, 0.22, 0.32]], "typeDef": [0, [0.08, 0.12, 0.16, 0.22, 0.32]],
	"cdr": [1, [null, 0.04, 0.06, 0.09, 0.14]], "area": [1, [null, 0.06, 0.10, 0.15, 0.22]],
	"xp": [2, [null, null, 0.10, 0.15, 0.22]], "coins": [2, [null, null, 0.10, 0.15, 0.22]], "dr": [2, [null, null, 0.04, 0.06, 0.10]],
	"shotSlow": [2, [null, null, 0.08, 0.12, 0.18]], "tickets": [3, [null, null, null, 0.12, 0.20]],
	"tokens": [3, [null, null, null, 0.08, 0.12]], "double": [3, [null, null, null, 0.05, 0.10]], "crit": [3, [null, null, null, 0.04, 0.08]],
	"slotDmg": [4, [null, null, null, null, 1]], "slotBuf": [4, [null, null, null, null, 1]], "slotStat": [4, [null, null, null, null, 1]],
	"shots": [4, [null, null, null, null, 1]], "shiny": [4, [null, null, null, null, 0.2 / 4096.0]], "reflect": [4, [null, null, null, null, 0.08]],
	"homing": [4, [null, null, null, null, 2.2]], "legpow": [0, [0.20]],
}


func _initialize() -> void:
	Traits.ensure()
	_check(is_equal_approx(Traits.chance, 0.30), "chance %s" % Traits.chance)
	_check(Array(Traits.rarity_weights) == [58.0, 26.0, 12.0, 4.0, 1.0], "pesos %s" % Traits.rarity_weights)
	_check(Traits.rarity_names == ["Comum", "Incomum", "Rara", "Épica", "Lendária"], "nomes %s" % [Traits.rarity_names])
	_check(Traits.families.size() == WEB.size(), "famílias: %d" % Traits.families.size())
	for fam: String in WEB.keys():
		var f := Traits.family(fam)
		var row: Array = WEB[fam]
		_check(not f.is_empty(), "falta %s" % fam)
		_check(int(f.get("min", -1)) == int(row[0]), "%s min %s" % [fam, f.get("min")])
		var vals: Array = f.get("vals", [])
		var web: Array = f.get("web", [])
		var want: Array = row[1]
		_check(vals.size() == want.size() and web.size() == want.size(), "%s tamanho" % fam)
		for r in want.size():
			if want[r] == null:
				_check(vals[r] == null and web[r] == null, "%s[%d] devia ser null" % [fam, r])
			else:
				_check(absf(float(web[r]) - float(want[r])) < 1e-9 and absf(float(vals[r]) - float(want[r])) < 1e-9, "%s[%d] %s/%s ≠ web %s" % [fam, r, vals[r], web[r], want[r]])
	# Slots: 1 hoje; o gancho obedece ao override (testes) e ao teto.
	_check(Traits.slots_for(4) == 1, "vagas hoje: %d" % Traits.slots_for(4))
	Traits.slots_override = 3
	_check(Traits.slots_for(4) == 3, "override 3")
	Traits.slots_override = 99
	_check(Traits.slots_for(4) == Traits.slots_max, "teto %d" % Traits.slots_for(4))
	Traits.slots_override = 0
	# Ids do web.
	_check(Traits.make_id("atk", "", 2) == "atk:2" and Traits.make_id("typeAtk", "fire", 3) == "typeAtk:fire:3", "make_id")
	var t := Traits.parse("typeAtk:fire:3")
	_check(str(t.get("fam")) == "typeAtk" and str(t.get("type")) == "fire" and int(t.get("r")) == 3 and is_equal_approx(float(t.get("v")), 0.22), "parse typeAtk %s" % t)
	for bad: String in ["atk:9", "cdr:0", "xp:1", "typeAtk:3", "atk:fire:2", "typeAtk:lava:2", "nada:1", "", "atk", "slotDmg:3", "atk:x"]:
		_check(Traits.parse(bad).is_empty(), "devia recusar %s" % bad)
	_check(Traits.name_of("typeAtk:fire:3") == "Emblema de Fogo", "nome %s" % Traits.name_of("typeAtk:fire:3"))
	_check(Traits.full_name("atk:2") == "Emblema do Punho · Rara", "nome completo %s" % Traits.full_name("atk:2"))
	_check(Traits.desc("atk:2") == "+9% de dano.", "desc %s" % Traits.desc("atk:2"))
	_check(Traits.desc("hp:4") == "+36 de vida.", "desc vida %s" % Traits.desc("hp:4"))
	_check(Traits.desc("typeDef:water:0") == "-8% de dano recebido de Água.", "desc tipo %s" % Traits.desc("typeDef:water:0"))
	# Pool por raridade: Comum só as 5 de min 0 (sem legpow); Lendária todas menos legpow.
	_check(Traits.pool(0) == ["hp", "atk", "spd", "typeAtk", "typeDef"], "pool comum %s" % [Traits.pool(0)])
	_check(Traits.pool(4).size() == 22 and not Traits.pool(4).has("legpow"), "pool lendária %d" % Traits.pool(4).size())
	_check(Traits.pool(2).size() == 11, "pool rara %d" % Traits.pool(2).size())
	# Mesma seed, mesma sequência.
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 77
	b.seed = 77
	var seq_a: Array[String] = []
	var seq_b: Array[String] = []
	for i in 200:
		seq_a.append(Traits.roll(a))
		seq_b.append(Traits.roll(b))
	_check(seq_a == seq_b, "mesma seed deu sequências diferentes")
	# Distribuição.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var n := 200000
	var got := 0
	var by_r := PackedInt32Array([0, 0, 0, 0, 0])
	var fams := {}
	var types := {}
	for i in n:
		var id := Traits.roll(rng)
		if id == "":
			continue
		got += 1
		var p := Traits.parse(id)
		_check(not p.is_empty(), "sorteio deu id inválido %s" % id)
		by_r[int(p["r"])] += 1
		fams[str(p["fam"])] = true
		if str(p["type"]) != "":
			types[str(p["type"])] = true
	var frac := float(got) / float(n)
	_check(absf(frac - 0.30) < 0.005, "chance de trait %.4f" % frac)
	var lines: Array[String] = []
	for r in 5:
		var share := float(by_r[r]) / float(got)
		var want := Traits.rarity_weights[r] / 101.0
		lines.append("%s %.2f%% (web %.2f%%)" % [Traits.rarity_names[r], share * 100.0, want * 100.0])
		_check(absf(share - want) < 0.01, "raridade %d: %.4f, esperado %.4f" % [r, share, want])
	_check(fams.size() == 22, "famílias sorteadas: %d" % fams.size())
	_check(types.size() == 18, "tipos sorteados: %d" % types.size())
	# force_next (testes): a próxima tirada traz a trait pedida.
	Traits.force_next = "crit:4"
	_check(Traits.roll(rng) == "crit:4" and Traits.force_next == "", "force_next")
	print("distribuição (%d tiradas, %.2f%% com trait): %s" % [n, frac * 100.0, ", ".join(lines)])
	if _fail == "":
		print("check_trait_table: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
