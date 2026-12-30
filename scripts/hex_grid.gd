class_name HexGrid
extends RefCounted
## Places of flat-topped hexagons that interlock with an even gap: every second column is half
## a row lower. For the ride HUD.


static func cell_position(column: int, row: int, cell: Vector2, gap: float) -> Vector2:
	return Vector2(column * column_step(cell, gap), (row + 0.5 * (column % 2)) * (cell.y + gap))


## Keeps the gap between the slanted sides too.
static func column_step(cell: Vector2, gap: float) -> float:
	return 0.75 * cell.x + gap * sqrt(3.0) / 2.0
