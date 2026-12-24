class_name MahoganyShell
extends RefCounted

## A casca de gelo do Ginásio de Mahogany (plano docs/plans/2026-12-24-johto.md, J11), comum à casa (MahoganyCold) e à arena do Pryce
## (arena_mahogany.gd). Quem para gela em estágios: 1 o sopro, 2 o gelo nos pés, 3 o gelo até o peito com rachaduras, 4 congelado.
## Voltar a andar com a casca feita (2 ou 3) a ESTILHAÇA: o estouro é a arma do mapa, e quem usa a classe decide o que ele faz.
## Quem anda nunca gela. No calor a casca derrete. Na rajada ela cresce mesmo andando, mas só até estourar sozinha no estágio 3.
## Quem usa chama `tick` uma vez por passo de física e lê `event`. Números no bloco `shell` do JSON.

enum { NONE, GROW, SHED, FROZEN, THAW } ## o que aconteceu no último `tick`

var cold := 0.0 ## 0 a 4; a parte inteira é o estágio
var stage := 0
var event := NONE
var shed := 0 ## estágio da casca que estourou neste `tick`
var frozen := 0.0 ## s de gelo que faltam
var rest := 0.0 ## s sem poder gelar de novo
var tough := false ## Fogo ou Gelo: mais tempo no último estágio e metade do dano
## Checks.
var sheds := 0
var freezes := 0

var _step_s := 1.1
var _last_s := 1.7
var _melt := 2.2
var _still2 := 1600.0
var _frozen_s := 1.2
var _rest_s := 2.5
var _immune_s := 5.0
var _tough_k := 1.6
var _pct := 0.08
var _struggle := 0.12
var _was := Vector2.ZERO
var _step_t := 0.0 ## s andando desde a última parada


func setup(c: Dictionary) -> void:
	_step_s = float(c["step_s"])
	_last_s = float(c["last_s"])
	_melt = float(c["melt_per_s"])
	_still2 = float(c["still_speed"]) * float(c["still_speed"])
	_frozen_s = float(c["frozen_s"])
	_rest_s = float(c["rest_s"])
	_immune_s = float(c["immune_s"])
	_tough_k = float(c["tough_k"])
	_pct = float(c["pct"])
	_struggle = float(c["struggle_s"])


func drop() -> void:
	cold = 0.0
	stage = 0
	frozen = 0.0
	event = NONE


## `warm`: no calor de um fogareiro; `gust`: na rajada.
func tick(delta: float, player: Node2D, warm: bool, gust: bool) -> void:
	event = NONE
	var v: Vector2 = player.get("velocity")
	if frozen > 0.0:
		var want: Vector2 = player.call("_axis")
		if want != Vector2.ZERO and want != _was: # debater-se solta mais cedo
			frozen -= _struggle
		_was = want
		frozen -= delta
		player.set("daze_t", maxf(frozen, 0.0))
		if frozen <= 0.0:
			drop()
			rest = _immune_s
			event = THAW
		return
	rest = maxf(0.0, rest - delta)
	if warm:
		cold = maxf(0.0, cold - _melt * delta)
		_set_stage()
		return
	_step_t = _step_t + delta if v.length_squared() > _still2 else 0.0
	if _step_t > 0.05:
		if stage >= 2 and (not gust or stage == 3):
			event = SHED
			shed = stage
			sheds += 1
			cold = 0.0
			stage = 0
			rest = _rest_s
			return
		if not gust:
			cold = maxf(0.0, cold - _melt * delta)
			_set_stage()
			return
	if rest > 0.0:
		return
	var last := _last_s * (_tough_k if tough else 1.0)
	cold += delta / (last if stage == 3 else _step_s)
	if cold >= 4.0:
		freezes += 1
		frozen = _frozen_s
		_was = player.call("_axis")
		stage = 4
		event = FROZEN
		player.call("daze", _frozen_s)
		player.call("hurt", float(player.get("max_hp")) * _pct * (0.5 if tough else 1.0), "Frio")
		return
	_set_stage()


func _set_stage() -> void:
	var s := int(cold)
	if s > stage:
		event = GROW
	stage = s


## Fração do último estágio já gasta: é o que falta para congelar.
func urgency() -> float:
	return clampf(cold - 3.0, 0.0, 1.0) if stage == 3 else 0.0


static func is_tough(player: Node2D) -> bool:
	var types: Array = player.call("types_now")
	return types.has("fire") or types.has("ice")
