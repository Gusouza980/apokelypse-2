class_name SpatialGrid
extends RefCounted

## Grade espacial uniforme para entidades em massa (CLAUDE.md 1.3; plano horda-em-lote, T4).
## Reconstruída a cada tick por contagem + prefix sum, sem Dictionary nem lista por célula:
## os itens da célula c ficam em cell_items[cell_start[c] .. cell_start[c + 1]).
## Pontos fora dos limites caem na célula de borda mais próxima. A consulta também limita o
## intervalo de células à grade e filtra pela distância exata, então o resultado continua certo.
## Mapa infinito (plano 2026-12-08-mapa-infinito): a grade tem tamanho fixo e quem a usa pode re-centrá-la
## (recenter) antes de cada rebuild, em volta de onde está a ação.

const CELL := 64.0

var origin := Vector2.ZERO
var cols := 0
var rows := 0
## Início de cada célula em cell_items; cell_start[cols * rows] = quantidade de itens.
var cell_start := PackedInt32Array()
## Índices dos itens (posição no array do chamador), agrupados por célula.
var cell_items := PackedInt32Array()

var _item_pos := PackedVector2Array()  # posições na mesma ordem de cell_items (leitura contínua)
var _item_cell := PackedInt32Array()  # célula de cada item, pelo índice original


func _init(bounds: Rect2, capacity: int = 0) -> void:
	origin = bounds.position
	cols = maxi(1, ceili(bounds.size.x / CELL))
	rows = maxi(1, ceili(bounds.size.y / CELL))
	cell_start.resize(cols * rows + 1)
	cell_start.fill(0)
	_reserve(capacity)


## Põe o centro da grade em `center` (alinhado a CELL). Vale a partir do próximo rebuild.
func recenter(center: Vector2) -> void:
	var half := Vector2(cols, rows) * (CELL * 0.5)
	origin = ((center - half) / CELL).floor() * CELL


## Reagrupa os `count` primeiros itens de `positions`. Só aloca se `count` passar da capacidade.
func rebuild(positions: PackedVector2Array, count: int) -> void:
	_reserve(count)
	var cells := cols * rows
	cell_start.fill(0)
	# 1) Contagem por célula.
	for i in count:
		var c := cell_of(positions[i])
		_item_cell[i] = c
		cell_start[c] += 1
	# 2) Prefix sum inclusivo: cell_start[c] passa a ser o fim da célula c.
	var run := 0
	for c in cells:
		run += cell_start[c]
		cell_start[c] = run
	cell_start[cells] = count
	# 3) Distribui de trás para frente, decrementando o fim. No final, cell_start[c] é o início
	#    da célula c, e a ordem dentro de cada célula segue a ordem original dos índices.
	var i := count - 1
	while i >= 0:
		var c := _item_cell[i]
		var slot := cell_start[c] - 1
		cell_start[c] = slot
		cell_items[slot] = i
		_item_pos[slot] = positions[i]
		i -= 1


## Escreve em `out` os índices dos itens a até `radius` de `center` (inclusive) e devolve quantos
## escreveu. Para quando `out` enche: dimensione o buffer pelo pior caso de quem chama.
func query_circle(center: Vector2, radius: float, out: PackedInt32Array) -> int:
	var cap := out.size()
	var r2 := radius * radius
	var x0 := clampi(int(floor((center.x - radius - origin.x) / CELL)), 0, cols - 1)
	var x1 := clampi(int(floor((center.x + radius - origin.x) / CELL)), 0, cols - 1)
	var y0 := clampi(int(floor((center.y - radius - origin.y) / CELL)), 0, rows - 1)
	var y1 := clampi(int(floor((center.y + radius - origin.y) / CELL)), 0, rows - 1)
	var n := 0
	for cy in range(y0, y1 + 1):
		var row := cy * cols
		for c in range(row + x0, row + x1 + 1):
			for k in range(cell_start[c], cell_start[c + 1]):
				if _item_pos[k].distance_squared_to(center) <= r2:
					if n >= cap:
						return n
					out[n] = cell_items[k]
					n += 1
	return n


func cell_of(at: Vector2) -> int:
	var cx := clampi(int(floor((at.x - origin.x) / CELL)), 0, cols - 1)
	var cy := clampi(int(floor((at.y - origin.y) / CELL)), 0, rows - 1)
	return cy * cols + cx


func _reserve(capacity: int) -> void:
	if capacity <= cell_items.size():
		return
	cell_items.resize(capacity)
	_item_pos.resize(capacity)
	_item_cell.resize(capacity)
