class_name EcruteakGlow
extends Node2D

## Luz de um castiçal aceso na escuridão do teatro (grupo site_light: Atmosphere). São poucas, reaproveitadas pelas velas de perto.

var light_r := 0.0
var light_tone := 1.0


func set_on(on: bool, r: float) -> void:
	light_r = r
	if on and not is_in_group("site_light"):
		add_to_group("site_light")
	elif not on and is_in_group("site_light"):
		remove_from_group("site_light")
