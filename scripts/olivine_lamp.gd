class_name OlivineLamp
extends RefCounted

## O giro da lanterna do farol: dois fachos opostos param num rumo por `dwell_len` s, avisam o rumo seguinte e giram `step` × 45 graus.
## Serve ao salão (de 45 em 45) e à arena da Jasmine (de 90 em 90, de uma dupla de espelhos à outra).

enum { NONE, WARN, SWING, STOP }

var bearing := 1
var step := 1
var dwell := 0.0 ## s até girar
var swing := 0.0 ## s que faltam do giro em curso
var dwell_len := 6.4
var warn_s := 1.8
var swing_len := 0.9
var hold := false ## parada (apagão, Steelix enrolado)


func setup(c: Dictionary, step_: int) -> void:
	step = step_
	dwell_len = float(c["dwell_s"])
	warn_s = float(c["warn_s"])
	swing_len = float(c["swing_s"])
	dwell = dwell_len


func warning() -> bool:
	return not hold and swing <= 0.0 and dwell <= warn_s


## Ângulo do primeiro facho durante o giro.
func angle() -> float:
	return (float(bearing) + float(step) * (1.0 - swing / swing_len)) * PI / 4.0


func rest() -> void:
	swing = 0.0
	dwell = dwell_len


func tick(delta: float) -> int:
	if hold:
		return NONE
	if swing > 0.0:
		swing -= delta
		if swing > 0.0:
			return NONE
		bearing = (bearing + step) % 8
		rest()
		return STOP
	var was := dwell
	dwell -= delta
	if was > warn_s and dwell <= warn_s:
		return WARN
	if dwell > 0.0:
		return NONE
	swing = swing_len
	return SWING
