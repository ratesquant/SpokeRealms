class_name TrackTile
extends Button
## Hexagon button. The rectangles of neighboring tiles overlap, so only the hexagon itself
## can be clicked.


func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, HexStyleBox.corners(Rect2(Vector2.ZERO, size)))
