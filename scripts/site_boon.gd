class_name SiteBoon
extends RefCounted

## Bênção temporária de um evento de local (plano docs/plans/2026-12-09-kanto.md, fatia K6): a Dança da Lua do Monte Lua
## (+30% em Fada e +10% nos outros por 30 s) e o Marowak fantasma da Torre (+15% em tudo por 45 s). Multiplicador do dano
## dos golpes do jogador e dos companheiros, aplicado junto com o da insígnia (Combat.attack_mul, RunAlly.attack_factor).
## Uma bênção nova substitui a anterior (não somam). O relógio anda no SiteEvent (passo fixo). Estado estático da run,
## zerado no começo de cada uma (SiteEvent._ready).

static var left := 0.0
static var label := ""
static var _type := -1
static var _type_k := 0.0
static var _all_k := 0.0


static func reset() -> void:
	left = 0.0
	label = ""
	_type = -1
	_type_k = 0.0
	_all_k = 0.0


## Bênção de `secs` s: +`type_k` no dano dos golpes do tipo `type` ("" = nenhum) e +`all_k` nos outros.
static func grant(type: String, type_k: float, all_k: float, secs: float, name: String) -> void:
	_type = Mastery.type_index(type) if type != "" else -1
	_type_k = type_k
	_all_k = all_k
	left = secs
	label = name


static func tick(delta: float) -> void:
	if left > 0.0:
		left = maxf(0.0, left - delta)


static func on() -> bool:
	return left > 0.0


## Fator do dano de um golpe do tipo `type` (1 sem bênção).
static func mul(type: String) -> float:
	if left <= 0.0:
		return 1.0
	if _type >= 0 and Mastery.type_index(type) == _type:
		return 1.0 + _type_k
	return 1.0 + _all_k
