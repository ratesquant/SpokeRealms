class_name HexGrid
extends Control
## Flat-topped hexagons that interlock with an even gap: every second column is half a row
## lower. Used for the track tiles; the ride HUD uses cell_position.

var _cell: Vector2
var _gap: float
var _columns: int


func _init(cell: Vector2, gap: float, columns: int) -> void:
	_cell = cell
	_gap = gap
	_columns = columns


## Fills the first row from left to right, then the next one.
func add_cell(cell: Control) -> void:
	var i := get_child_count()
	cell.size = _cell
	cell.position = cell_position(i % _columns, i / _columns, _cell, _gap)
	add_child(cell)
	custom_minimum_size = custom_minimum_size.max(cell.position + _cell)


static func cell_position(column: int, row: int, cell: Vector2, gap: float) -> Vector2:
	return Vector2(column * column_step(cell, gap), (row + 0.5 * (column % 2)) * (cell.y + gap))


## Keeps the gap between the slanted sides too.
static func column_step(cell: Vector2, gap: float) -> float:
	return 0.75 * cell.x + gap * sqrt(3.0) / 2.0
