class_name UpgradeText
extends RefCounted

## Texto das melhorias permanentes (plano hud-melhorias, T1). Os dados guardam o `unit` do web, o efeito
## de UM nível ("+8 de vida", "-3% de recarga", "+0,2 de vida/s", "+40 moedas ao começar"). Daqui sai o valor por
## nível, o total de um nível ("+24 de vida" no nível 3) e o do próximo, para a tela mostrar "agora → próximo"
## e o "seu bônus" sem texto novo nos dados. Cada `unit` é analisado uma vez.

static var _re: RegEx
static var _cache: Dictionary = {}


## {"ok": bool, "per": valor por nível com sinal, "pct": se é %, "rest": o resto da frase, com o espaço}.
## Frase que não começa com número: ok = false e o texto vai inteiro em `rest`.
static func parse(unit: String) -> Dictionary:
	if _cache.has(unit):
		return _cache[unit]
	if _re == null:
		_re = RegEx.create_from_string("^\\s*([+\\-−]?)\\s*(\\d+(?:[.,]\\d+)?)(%?)(.*)$")
	var out := {"ok": false, "per": 0.0, "pct": false, "rest": unit}
	var m := _re.search(unit)
	if m:
		var num := float(m.get_string(2).replace(",", "."))
		var neg := m.get_string(1) == "-" or m.get_string(1) == "−"
		out = {"ok": true, "per": -num if neg else num, "pct": m.get_string(3) == "%", "rest": m.get_string(4)}
	_cache[unit] = out
	return out


## Valor do efeito no `level` (valor por nível × nível), com sinal.
static func value(unit: String, level: int) -> float:
	return float(parse(unit)["per"]) * float(level)


## O valor do efeito no `level` em texto, sem o resto da frase: "+24", "-6%", "+0,6".
static func amount(unit: String, level: int) -> String:
	var p := parse(unit)
	if not bool(p["ok"]):
		return unit
	var v := float(p["per"]) * float(level)
	var num := "%d" % roundi(absf(v)) if is_equal_approx(roundf(v), v) else ("%.1f" % absf(v)).replace(".", ",")
	return "%s%s%s" % ["-" if v < 0.0 else "+", num, "%" if bool(p["pct"]) else ""]


## O efeito no `level` em texto: "+24 de vida", "-6% de recarga", "+0,6 de vida/s".
static func total(unit: String, level: int) -> String:
	var p := parse(unit)
	return unit if not bool(p["ok"]) else amount(unit, level) + str(p["rest"])


## O próximo nível em texto, ou "" se já está no máximo.
static func next(unit: String, level: int, max_level: int) -> String:
	return total(unit, level + 1) if level < max_level else ""
