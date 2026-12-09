class_name Ivs
extends RefCounted

## Valores individuais (IVs) de cada Pokémon que o jogador tem (js/data/ivs.js): seis atributos de 0 a 31
## na ordem de KEYS. O 0 vale 70 % do atributo base e o 31, 135 % (Balance.iv_*). Um IV é um
## PackedInt32Array de 6 posições; cópia sem IV vale neutro (14). Aqui moram o sorteio, a nota total e o
## sorteio do gacha para repetidos; quem aplica o IV nos atributos é o `stats.gd` (plano ivs-e-bolas, T6).
## Todo sorteio usa uma RandomNumberGenerator recebida (seed: CLAUDE.md, seção 3).

const KEYS: Array[String] = ["hp", "atk", "spa", "def", "sdf", "spd"]
const HP := 0
const ATK := 1
const SPA := 2
const DEF := 3
const SDF := 4
const SPD := 5
## Tentativas dos sorteios por condição, como no web, antes de montar a soma à mão.
const TRIES := 200

enum Outcome { WORSE, EQUAL, BETTER }


## Busca pelo nó, não pelo nome global `Balance`: scripts -s que dão load neste arquivo compilam.
static func _bal() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Balance")


static func max_value() -> int:
	return int(_bal().get("iv_max"))


static func neutral() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(KEYS.size())
	out.fill(int(_bal().get("iv_neutral")))
	return out


## Seis IVs uniformes de 0 a 31 (um Pokémon novo).
static func roll(rng: RandomNumberGenerator) -> PackedInt32Array:
	var top := max_value()
	var out := PackedInt32Array()
	out.resize(KEYS.size())
	for i in KEYS.size():
		out[i] = rng.randi_range(0, top)
	return out


static func total(iv: PackedInt32Array) -> int:
	var sum := 0
	for v in iv:
		sum += v
	return sum


static func max_total() -> int:
	return max_value() * KEYS.size()


## Nota total em % (soma / 186), arredondada.
static func pct(iv: PackedInt32Array) -> int:
	return roundi(float(total(iv)) / float(max_total()) * 100.0)


## Multiplicador do atributo para um IV `n`: 0,70 (IV 0) a 1,35 (IV 31).
static func mul(n: int) -> float:
	var bal := _bal()
	var lo: float = bal.get("iv_min_mul")
	var hi: float = bal.get("iv_max_mul")
	return lo + float(clampi(n, 0, max_value())) / float(max_value()) * (hi - lo)


## Do save (dicionário do web) para o vetor. Save só com hp/atk/spd: `spa` copia `atk` e as defesas
## valem neutro (14), para não mudar o dano que a cópia já fazia. Sem IV nenhum: devolve vazio.
static func from_dict(d: Variant) -> PackedInt32Array:
	if not (d is Dictionary):
		return PackedInt32Array()
	var src: Dictionary = d
	var top := max_value()
	var base := int(_bal().get("iv_neutral"))
	var atk := clampi(int(src.get("atk", 0)), 0, top)
	var out := PackedInt32Array()
	out.resize(KEYS.size())
	out[HP] = clampi(int(src.get("hp", 0)), 0, top)
	out[ATK] = atk
	out[SPA] = atk if src.get("spa") == null else clampi(int(src["spa"]), 0, top)
	out[DEF] = base if src.get("def") == null else clampi(int(src["def"]), 0, top)
	out[SDF] = base if src.get("sdf") == null else clampi(int(src["sdf"]), 0, top)
	out[SPD] = clampi(int(src.get("spd", 0)), 0, top)
	return out


static func to_dict(iv: PackedInt32Array) -> Dictionary:
	var out := {}
	for i in KEYS.size():
		out[KEYS[i]] = iv[i]
	return out


## Sorteio do gacha para um repetido (ivs.js rollGacha): a bola (0 a 3) decide a chance de a nova
## cópia ser pior, igual ou melhor que `ref` (a atual), pela soma total. Master com resultado melhor:
## `master_perfect` das vezes todos os seis IVs vêm acima dos de `ref`.
static func roll_gacha(ball: int, ref: PackedInt32Array, rng: RandomNumberGenerator) -> PackedInt32Array:
	if ref.size() != KEYS.size():
		return roll(rng)
	var bal := _bal()
	var b := clampi(ball, 0, 3)
	var ref_total := total(ref)
	var outcome := _fix_outcome(_pick_outcome(b, rng), ref_total)
	if outcome == Outcome.BETTER and b == 3 and rng.randf() < float(bal.get("iv_master_perfect")):
		var perfect := _all_better(ref, rng)
		if total(perfect) > ref_total:
			return perfect
	var iv := _roll_until(ref_total, outcome, rng)
	if iv.is_empty():
		match outcome:
			Outcome.WORSE:
				iv = _build_total(maxi(0, ref_total - 1), rng)
			Outcome.EQUAL:
				iv = _build_total(ref_total, rng)
			_:
				iv = _build_total(mini(max_total(), ref_total + 1), rng)
	return iv


static func _pick_outcome(ball: int, rng: RandomNumberGenerator) -> int:
	var table: PackedInt32Array = _bal().get("iv_outcome")
	var x := rng.randf() * 100.0
	var worse := float(table[ball * 3])
	if x < worse:
		return Outcome.WORSE
	x -= worse
	if x < float(table[ball * 3 + 1]):
		return Outcome.EQUAL
	return Outcome.BETTER


## Sem como piorar (soma 0) ou melhorar (soma máxima): troca pelo outro lado ou por igual.
static func _fix_outcome(outcome: int, ref_total: int) -> int:
	var can_worse := ref_total > 0
	var can_better := ref_total < max_total()
	if outcome == Outcome.WORSE and not can_worse:
		return Outcome.BETTER if can_better else Outcome.EQUAL
	if outcome == Outcome.BETTER and not can_better:
		return Outcome.WORSE if can_worse else Outcome.EQUAL
	return outcome


static func _roll_until(ref_total: int, outcome: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	for _i in TRIES:
		var iv := roll(rng)
		var t := total(iv)
		if (outcome == Outcome.WORSE and t < ref_total) or (outcome == Outcome.EQUAL and t == ref_total) \
				or (outcome == Outcome.BETTER and t > ref_total):
			return iv
	return PackedInt32Array()


## Seis IVs de soma `target`, repartidos ao acaso respeitando 0 a 31 em cada um.
static func _build_total(target: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var top := max_value()
	var out := PackedInt32Array()
	out.resize(KEYS.size())
	var rest := target
	for i in KEYS.size():
		var left := KEYS.size() - 1 - i
		var lo := maxi(0, rest - left * top)
		var hi := mini(top, rest)
		var v := rest if left == 0 else rng.randi_range(lo, hi)
		out[i] = v
		rest -= v
	return out


## Todos os seis acima de `ref`; quando algum já está no máximo, sobe um ponto em cada um que ainda pode.
static func _all_better(ref: PackedInt32Array, rng: RandomNumberGenerator) -> PackedInt32Array:
	var top := max_value()
	for _i in TRIES:
		var out := PackedInt32Array()
		out.resize(KEYS.size())
		var ok := true
		for k in KEYS.size():
			if ref[k] + 1 > top:
				ok = false
				break
			out[k] = rng.randi_range(ref[k] + 1, top)
		if ok:
			return out
	var up := ref.duplicate()
	for k in KEYS.size():
		if up[k] < top:
			up[k] += 1
	return up
