extends Node

## Recinto do raro gigante, final da Zona Safari (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.2; números em
## data/legend_finales.json `arenas.paddock`). Regra: a investida que acerta uma rocha derruba o raro (Exposto `knock_s` s).
## Aquela rocha só volta a servir depois de `rest_s` s. Só a investida conta: o pouso não.
## O desenho (chão, cerca, estados da rocha) é do PaddockArenaArt, filho da arena; ele só lê `rock_rest` daqui.

const HALF := 32.0 ## meio lado da rocha (2 tiles)

var arena: GymArena
var rock_at := PackedVector2Array()
var rock_rest := PackedFloat32Array()
var knocks := 0 ## checks
var art: PaddockArenaArt
var _knock_s := 2.6
var _pad := 14.0
var _rest_s := 16.0


func setup(a: GymArena, cfg: Dictionary, _dmg_k: float) -> void:
	arena = a
	_knock_s = float(cfg["knock_s"])
	_pad = float(cfg["knock_pad"])
	_rest_s = float(cfg["rest_s"])
	for p: Array in cfg["pillars"]:
		rock_at.append(arena.center + Vector2((float(p[0]) + 0.5) * 32.0, (float(p[1]) + 0.5) * 32.0))
	rock_rest.resize(rock_at.size())
	art = PaddockArenaArt.new()
	a.add_child(art)
	art.setup(self, a, _rest_s)


func _physics_process(delta: float) -> void:
	for i in rock_rest.size():
		rock_rest[i] = maxf(0.0, rock_rest[i] - delta)


## Segundos de Exposto se o corpo bateu numa rocha pronta; 0 se não bateu (GymMon._hits_pillar).
func strike_pillar(at: Vector2, radius: float, landed: bool) -> float:
	if landed:
		return 0.0
	var lim := HALF + radius + _pad
	for i in rock_at.size():
		var d := at - rock_at[i]
		if rock_rest[i] <= 0.0 and absf(d.x) < lim and absf(d.y) < lim:
			rock_rest[i] = _rest_s
			knocks += 1
			return _knock_s
	return 0.0
