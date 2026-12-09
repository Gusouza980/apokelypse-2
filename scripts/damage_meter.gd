class_name DamageMeter
extends RefCounted

## Dano real da run por nome de golpe ou estado (plano hud-fim-de-run, T2): soma o que de fato saiu
## da vida dos inimigos (sem o excesso que mata). Alimentado por HordeSystem.hurt e WildEnemy.hurt;
## zerado pelo RunDirector no começo de cada run; lido pela tela de fim de run.
## Laço quente: uma busca em dicionário por acerto ou tique de DoT, sem alocar depois que o nome já
## apareceu (medido no T2).

static var names := PackedStringArray()
static var totals := PackedFloat64Array()
static var _index: Dictionary = {}


static func reset() -> void:
	names.clear()
	totals.clear()
	_index.clear()


static func add(nome: String, amount: float) -> void:
	if amount <= 0.0:
		return
	var i: int = _index.get(nome, -1)
	if i < 0:
		i = names.size()
		_index[nome] = i
		names.append(nome)
		totals.append(0.0)
	totals[i] += amount


static func total() -> float:
	var sum := 0.0
	for v in totals:
		sum += v
	return sum


static func of(nome: String) -> float:
	var i: int = _index.get(nome, -1)
	return totals[i] if i >= 0 else 0.0
