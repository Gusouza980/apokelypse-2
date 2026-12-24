class_name OlivineMirrorView
extends Sprite2D

## O disco de um espelho do farol, dentro do aro da peça (OlivineArt.Piece.MIRROR): virado para o rumo dele, claro quando tem luz. Fica
## meio px na frente da peça, que tem a mesma silhueta; a profundidade segue a dela. Serve ao salão e à arena.

const TEX := preload("res://assets/maps/olivine_mirror.png")
const MID := Vector2(0, -62) ## do pé da peça ao meio do aro, em px de mundo

var _w: Node
var _m := 0
var _spin := 0.0 ## s de tremor depois de girar
var _dir := -1
var _mid := MID


func setup(owner_: Node, m: int) -> void:
	_w = owner_
	_m = m
	texture = TEX
	region_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2(2, 2)
	var light: OlivineLight = _w.get("light")
	# Na arena o espelho fica num bloco: o pé dele é a beira de baixo do bloco e o aro, mais alto.
	var foot: Vector2 = _w.get("mirror_foot") if "mirror_foot" in _w else Vector2.ZERO
	_mid = _w.get("mirror_mid") if "mirror_mid" in _w else MID
	position = light.at[m] + foot + Vector2(0, 0.5)
	offset = _mid * 0.5


func _process(delta: float) -> void:
	var light: OlivineLight = _w.get("light")
	if light.at.size() <= _m:
		return
	if light.dir[_m] != _dir:
		if _dir >= 0:
			_spin = 0.3
		_dir = light.dir[_m]
	_spin = maxf(0.0, _spin - delta)
	region_rect = Rect2(_dir * 40, 40 if light.level[_m] >= 0 else 0, 40, 40)
	offset = _mid * 0.5 + Vector2(roundf(sin(_spin * 60.0) * _spin * 5.0), 0)
