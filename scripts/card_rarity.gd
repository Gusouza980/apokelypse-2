class_name CardRarity
extends RefCounted

## Raridade (tier) das cartas de nível: Comum a Lendário, que multiplica os números do golpe ou da melhoria (plano
## raridade-das-cartas; web js/data/rarity.js). A Sorte da Tenda multiplica o peso da raridade `i` por `luck_step^(luck·i)`.
## Os números vêm de balance.json (`rarity`), lidos uma vez.

const MAX_TIER := 4


static func info(tier: int) -> Dictionary:
	var t := clampi(tier, 0, MAX_TIER)
	return {
		"tier": t,
		"name": str((Balance.rarity["names"] as Array)[t]),
		"mult": float((Balance.rarity["mult"] as Array)[t]),
		"color": Color(str((Balance.rarity["color"] as Array)[t])),
	}


## Multiplicador do tier (×1,0 a ×1,4).
static func mult(tier: int) -> float:
	return float((Balance.rarity["mult"] as Array)[clampi(tier, 0, MAX_TIER)])


## Chance (0..1) de cada raridade para a Sorte `luck` (rarity.js odds).
static func odds(luck: int) -> PackedFloat64Array:
	var weights: Array = Balance.rarity["weight"]
	var k := pow(float(Balance.rarity["luck_step"]), float(maxi(0, luck)))
	var out := PackedFloat64Array()
	var total := 0.0
	for i in weights.size():
		var w := float(weights[i]) * pow(k, float(i))
		out.append(w)
		total += w
	for i in out.size():
		out[i] /= total
	return out


## Sorteia a raridade (0 a 4) no stream `Rng.rarity`.
static func roll(luck: int) -> int:
	var p := odds(luck)
	var r := Rng.rarity.randf()
	for i in p.size():
		r -= p[i]
		if r <= 0.0:
			return i
	return 0


# ---------------------------------------------------------------- textos (plano raridade-das-cartas, R4)

## Número com uma casa e vírgula, sem ",0" (moves.js tierText / levelup.js statDesc `fmt`): 9.6 → "9,6", 14.0 → "14".
static func num(v: float) -> String:
	var r := roundf(v * 10.0) / 10.0
	if is_equal_approx(r, roundf(r)):
		return "%d" % roundi(r)
	return ("%.1f" % r).replace(".", ",")


## Multiplicador da raridade com uma casa e vírgula, sempre com a casa: "×1,0", "×1,4" (selo das cartas).
static func mult_text(tier: int) -> String:
	return "×" + ("%.1f" % mult(tier)).replace(".", ",")


## Nome e multiplicador: "Lendário ×1,4".
static func label(tier: int) -> String:
	return "%s %s" % [str(info(tier)["name"]), mult_text(tier)]


static var _re_lead: RegEx
static var _re_pct: RegEx
static var _re_signed_pct: RegEx
static var _re_times: RegEx
static var _no_tier: Array = []


static func _regexes() -> void:
	if _re_lead != null:
		return
	# levelup.js statDesc: o número com sinal no começo que não é porcentagem ("+20 de vida", "+0,9 de vida").
	_re_lead = RegEx.create_from_string("^([+-])(\\d+(?:[.,]\\d+)?)(?!\\d|[.,]?\\d|\\s?%)")
	_re_pct = RegEx.create_from_string("(\\d+(?:[.,]\\d+)?)(\\s?%)")
	# moves.js tierText: "+45% de dano" e "×1,8".
	_re_signed_pct = RegEx.create_from_string("([+-])(\\d+(?:[.,]\\d+)?)(\\s?%)")
	_re_times = RegEx.create_from_string("×(\\d+(?:,\\d+)?)")
	var offer: GDScript = load("res://scripts/level_offer.gd")
	_no_tier = offer.get_script_constant_map().get("NO_TIER", [])


static func _parse(n: String) -> float:
	return float(n.replace(",", "."))


## Texto de uma melhoria de atributo com os números × `m` (levelup.js statDesc): o número com sinal do começo e cada
## "N%". As melhorias sem raridade (LevelOffer.NO_TIER) e ×1 voltam como vieram. "+10% de dano" ×1,4 → "+14% de dano".
static func stat_desc(id: String, text: String, m: float) -> String:
	_regexes()
	if text == "" or is_equal_approx(m, 1.0) or _no_tier.has(id):
		return text
	var out := text
	var lead := _re_lead.search(out)
	if lead != null:
		out = lead.get_string(1) + num(_parse(lead.get_string(2)) * m) + out.substr(lead.get_end())
	var built := ""
	var at := 0
	for hit in _re_pct.search_all(out):
		built += out.substr(at, hit.get_start() - at) + num(_parse(hit.get_string(1)) * m) + hit.get_string(2)
		at = hit.get_end()
	return built + out.substr(at)


## Texto de um passo de golpe ou da evolução com a raridade (moves.js tierText): "+45% de dano" vira +N·T% e "×1,8"
## vira ×(1+(x−1)·T), a mesma conta de MoveBag._tiered. "+45% de dano" ×1,4 → "+63% de dano"; "×1,8" ×1,4 → "×2,1".
static func tier_text(text: String, m: float) -> String:
	_regexes()
	if text == "" or is_equal_approx(m, 1.0):
		return text
	var built := ""
	var at := 0
	for hit in _re_signed_pct.search_all(text):
		built += text.substr(at, hit.get_start() - at) + hit.get_string(1) + num(_parse(hit.get_string(2)) * m) + hit.get_string(3)
		at = hit.get_end()
	var out := built + text.substr(at)
	built = ""
	at = 0
	for hit in _re_times.search_all(out):
		built += out.substr(at, hit.get_start() - at) + "×" + num(1.0 + (_parse(hit.get_string(1)) - 1.0) * m)
		at = hit.get_end()
	return built + out.substr(at)


static var _re_amount: RegEx


## O primeiro número do texto com sinal e "%" ("+10% de dano…" → "+10%"; "Recupera 45%…" → "45%"), para a ficha
## mostrar "Efeito: +10% → +14%". "" se o texto não tem número.
static func first_amount(text: String) -> String:
	if _re_amount == null:
		_re_amount = RegEx.create_from_string("[+-]?\\d+(?:[.,]\\d+)?\\s?%?")
	var hit := _re_amount.search(text)
	return hit.get_string().strip_edges() if hit != null else ""
