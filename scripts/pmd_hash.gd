class_name PmdHash
extends RefCounted

## Mesmo G.U.hash de js/core/util.js (inteiros de 32 bits).
## Vetores: hash(3,5,1)=0.82870252 · hash(0,0,0)=0 · hash(12,4,7)=0.98089057

static var _checked := false


## Conta em 64 bits e corta para 32 só no fim (plano 2026-12-08-mapa-infinito: o terreno passou a ser gerado em jogo,
## e a versão antiga, com uma chamada por _imul/_u32/_i32, custava ~2,3 µs; esta ~0,14 µs, com os mesmos números).
## Cada fator cabe em 32 bits e cada constante em 31 (2246822519 entra como o mesmo valor em complemento de 2,
## −2048144777), então nenhum produto passa de 2^63.
static func unit(x: int, y: int, seed: int = 0) -> float:
	var h := (((x & 0xFFFFFFFF) * 374761393) ^ ((y & 0xFFFFFFFF) * 668265263) ^ ((seed & 0xFFFFFFFF) * -2048144777)) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h ^= h >> 16
	return float(h) / 4294967296.0


## A versão original, passo a passo como o JS (referência para tools/check_infinite_map.gd).
static func unit_ref(x: int, y: int, seed: int = 0) -> float:
	var h := _i32(_u32(_imul(x, 374761393)) ^ _u32(_imul(y, 668265263)) ^ _u32(_imul(seed, 2246822519)))
	h = _imul(_i32(_u32(h) ^ (_u32(h) >> 13)), 1274126177)
	h = _i32(_u32(h) ^ (_u32(h) >> 16))
	return float(_u32(h)) / 4294967296.0


static func check() -> void:
	if _checked:
		return
	_checked = true
	var got := unit(3, 5, 1)
	if absf(got - 0.82870252) > 0.000001:
		push_error("PmdHash divergiu do jogo web (hash 3,5,1 = %s)." % got)


static func _u32(n: int) -> int:
	return n & 0xFFFFFFFF


static func _i32(n: int) -> int:
	n = _u32(n)
	if n >= 0x80000000:
		n -= 0x100000000
	return n


static func _imul(a: int, b: int) -> int:
	return _i32(_i32(a) * _i32(b))
