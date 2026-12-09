class_name Weather
extends RefCounted

## Clima da run (plano 2026-12-08-clima; js/systems/weather.js). Estado estático lido pelos sistemas de massa: nada de
## nó nem alocação no laço quente. Quem avança o relógio e sorteia é o `WeatherRun` (weather_run.gd).

static var _loaded := false
static var cfg: Dictionary = {}
static var kinds: Dictionary = {}
static var order: Array[String] = []

static var kind := "" ## "" = sem clima
static var t := 0.0
static var dur := 0.0
static var lvl := 0.0 ## intensidade 0..1 (entra e sai em `fade` s)
## Por índice de tipo (Journal.types): multiplicador do clima atual e 1 = sofre o dano de areia e neve.
static var mult_idx := PackedFloat32Array()
static var hurt_idx := PackedByteArray()
static var slow_snow := false
## Tempestade de Areia lançada (golpe sandstorm-ground; web combat-ground.js:184 `sandT`): s restantes do +10% de andar
## para Terra/Pedra/Aço do time. Independe do clima sorteado e não zera quando o clima acaba (só no começo da run).
static var sand_boost_t := 0.0
static var _sand_idx := PackedByteArray() ## por índice de tipo: 1 = ganha o +10% (sand_speed_types)
static var _type_names: Array[String] = []
static var _by_name: Dictionary = {}


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/weather.json"))
	if not parsed is Dictionary:
		push_error("Weather: data/weather.json inválido")
		return
	cfg = parsed
	kinds = cfg["kinds"]
	for k: Variant in kinds:
		order.append(str(k))
	var loop := Engine.get_main_loop() as SceneTree
	if loop != null and loop.root.has_node("Journal"):
		for ty: Variant in loop.root.get_node("Journal").get("types"):
			_type_names.append(str(ty))
	mult_idx.resize(_type_names.size())
	hurt_idx.resize(_type_names.size())
	_sand_idx.resize(_type_names.size())
	var fast: Array = cfg.get("sand_speed_types", [])
	for i in _type_names.size():
		_sand_idx[i] = 1 if fast.has(_type_names[i]) else 0
	reset()


static func reset() -> void:
	kind = ""
	t = 0.0
	dur = 0.0
	lvl = 0.0
	slow_snow = false
	mult_idx.fill(1.0)
	hurt_idx.fill(0)


static func f(key: String) -> float:
	ensure()
	return float(cfg[key])


## Põe o clima `k` por `d` s (a intensidade começa em 0 e sobe em `fade` s). `full`: já no máximo.
static func start(k: String, d: float, full := false) -> void:
	ensure()
	if not kinds.has(k):
		return
	kind = k
	dur = d
	t = f("fade") if full else 0.0
	lvl = 1.0 if full else 0.0
	var def: Dictionary = kinds[k]
	var m: Dictionary = def["mult"]
	var safe: Array = def["safe"]
	slow_snow = bool(def["slow"])
	for i in _type_names.size():
		var name := _type_names[i]
		mult_idx[i] = float(m.get(name, 1.0))
		hurt_idx[i] = 1 if not safe.is_empty() and not safe.has(name) else 0


## Já há esse clima: alarga até `d` s a partir de agora e devolve false; senão põe e devolve true.
static func ensure_kind(k: String, d: float) -> bool:
	if kind == k:
		dur = maxf(dur, t + d)
		return false
	start(k, d)
	return true


## Deixa o clima sumir em `fade` s.
static func stop() -> void:
	if kind != "":
		dur = minf(dur, t + f("fade"))


static func clear() -> void:
	reset()


## Avança o relógio; devolve true quando o clima acabou neste passo.
static func advance(delta: float) -> bool:
	if kind == "":
		return false
	t += delta
	if t >= dur:
		reset()
		return true
	var fade := f("fade")
	lvl = minf(1.0, minf(t / fade, (dur - t) / fade))
	return false


## Multiplicador de dano de um golpe de tipo `type` (nome) com o clima atual.
static func mult(type: String) -> float:
	if kind == "":
		return 1.0
	var m: Dictionary = (kinds[kind] as Dictionary)["mult"]
	return 1.0 + (float(m.get(type, 1.0)) - 1.0) * lvl


## Mesmo, com o tipo como índice em Journal.types (-1 = sem tipo).
static func mult_of(type_idx: int) -> float:
	if kind == "" or type_idx < 0 or type_idx >= mult_idx.size():
		return 1.0
	return 1.0 + (mult_idx[type_idx] - 1.0) * lvl


## Areia e neve ferem quem não é imune (tipos como índices; -1 = nenhum).
static func hurts(a: int, b: int) -> bool:
	if kind == "" or hurt_idx.is_empty():
		return false
	if a < 0 or hurt_idx[a] == 0:
		return false
	return b < 0 or hurt_idx[b] != 0


## Fator de velocidade (nevada: −10% × intensidade para quem não é Gelo).
static func speed_of(a: int, b: int) -> float:
	if not slow_snow or not hurts(a, b):
		return 1.0
	return 1.0 - f("slow") * lvl


## Tempestade de Areia lançada: liga (ou alarga) o +10% de andar por `d` s (Math.max do web).
static func boost_sand(d: float) -> void:
	ensure()
	sand_boost_t = maxf(sand_boost_t, d)


## Fator de andar da Tempestade de Areia lançada: 1 + sand_speed se um dos tipos é Terra, Pedra ou Aço (player.js:237).
static func sand_speed_of(a: int, b: int) -> float:
	if sand_boost_t <= 0.0 or _sand_idx.is_empty():
		return 1.0
	if (a >= 0 and a < _sand_idx.size() and _sand_idx[a] != 0) or (b >= 0 and b < _sand_idx.size() and _sand_idx[b] != 0):
		return 1.0 + float(cfg["sand_speed"])
	return 1.0


static func is_active() -> bool:
	return kind != "" and lvl > 0.0


static func left() -> float:
	return maxf(0.0, dur - t) if kind != "" else 0.0
