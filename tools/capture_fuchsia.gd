extends "res://tools/capture_celadon.gd"

## Capturas da aldeia do Koga, a horda do Ginásio de Fuchsia (plano 2026-12-28-fuchsia-visual). Precisa de janela.
## Uso: como tools/capture_celadon.gd, com --only=lugares,horda,profundidade,musgo.


func _initialize() -> void:
	site = FuchsiaLayout.SITE
	layout = FuchsiaLayout
	super()


func _plan() -> void:
	FuchsiaLayout.begin()
	if _only.contains("lugares"):
		_queue.append({"name": "chegada", "at": Vector2(0, 20)})
		var seen: Dictionary = {}
		for r in range(1, 5): # um terreiro de cada conjunto, do mais perto ao mais longe
			for ry in range(-r, r + 1):
				for rx in range(-r, r + 1):
					var n := FuchsiaLayout.node(rx, ry)
					if n.z >= 0 and not seen.has(n.z):
						seen[n.z] = true
						_queue.append({"name": "conjunto_%d" % n.z, "at": Vector2(n.x * 32 + 16, n.y * 32 + (110 if n.z == 6 else 60))})
		_queue.append({"name": "pantano", "at": _find(func(t: Vector2i) -> bool: return WorldGen.terrain(t.x, t.y) == WorldGen.FLOOR and WorldGen.terrain(t.x + 4, t.y) == WorldGen.LIQUID and WorldGen.terrain(t.x + 7, t.y + 2) == WorldGen.LIQUID)})
		_queue.append({"name": "mata", "at": _find(func(t: Vector2i) -> bool: return FuchsiaLayout.wood_at(t.x, t.y) > 0.95 and WorldGen.terrain(t.x, t.y) == WorldGen.FLOOR and WorldGen.terrain(t.x + 5, t.y - 3) == WorldGen.WALL)})
	if _only.contains("musgo"): # o canteiro mais cheio com o pântano ao lado
		var best := Vector2.ZERO
		var most := 0
		for ty in range(-80, 80, 2):
			for tx in range(-80, 80, 2):
				if WorldGen.terrain(tx, ty) != WorldGen.FLOOR or WorldGen.terrain(tx + 7, ty) != WorldGen.LIQUID:
					continue
				var n := 0
				for y in range(-4, 5):
					for x in range(-6, 7):
						n += FuchsiaLayout.moss(tx + x, ty + y)
				if n > most:
					most = n
					best = Vector2(tx * 32 + 16, ty * 32 + 16)
		_queue.append({"name": "musgo", "at": best})
	if _only.contains("profundidade"):
		for id: int in [FuchsiaLayout.Piece.GATE, FuchsiaLayout.Piece.HOUSE, FuchsiaLayout.Piece.TOWER, FuchsiaLayout.Piece.TOAD, FuchsiaLayout.Piece.WORKSHOP, FuchsiaLayout.Piece.CYPRESS]:
			var foot := _piece(id)
			for d: Array in [["atras", -56.0], ["encostado", -32.0], ["frente", 26.0]]:
				_queue.append({"name": "prof_%d_%s" % [id, d[0]], "at": foot + Vector2(64.0 if id == FuchsiaLayout.Piece.GATE else 0.0, d[1]), "still": true})
	if _only.contains("horda"):
		_queue.append({"name": "horda_a", "at": Vector2(0, 20), "horde": true})
		var n := FuchsiaLayout.node(-1, 0)
		_queue.append({"name": "horda_b", "at": Vector2(n.x * 32 + 16, n.y * 32 + 150), "horde": true})
