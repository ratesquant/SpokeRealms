class_name PlaceGrid
extends RefCounted
## Finds the numbered places near a point quickly, however many there are.

const CELL := 28.0           # m, the largest distance that `near` can answer

var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


func add(at: Vector3, number: int) -> void:
	var cell := _cell(at)
	if cell not in _cells:
		_cells[cell] = PackedInt32Array()
	_cells[cell].append(number)


## Everything within CELL metres, and some places a little further away.
func near(at: Vector3) -> PackedInt32Array:
	var found := PackedInt32Array()
	var middle := _cell(at)
	for x in range(-1, 2):
		for y in range(-1, 2):
			var inside: Variant = _cells.get(middle + Vector2i(x, y))
			if inside != null:
				found.append_array(inside)
	return found


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))
