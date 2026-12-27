class_name PowerCell
extends GraphCell
## HUD hexagon with recent power, newest on the right, above the current power.

const FULL_POWER := 1000.0   # W, fills the height; anything above is capped

var _history: PowerHistory
var _bars: Bars
var _drawn_second := -1


func _init(history: PowerHistory) -> void:
	super("W")
	_history = history
	_bars = Bars.new(history)
	_area.add_child(_bars)


func show_power(power: float) -> void:
	set_number("%.0f" % power)
	var second := int(_history.elapsed)
	if second != _drawn_second:  # once a second is enough for a graph of minutes
		_drawn_second = second
		_bars.queue_redraw()


static func bar_height(power: float) -> float:
	return AREA.y * height_share(power, FULL_POWER)


class Bars extends Control:
	var _history: PowerHistory

	func _init(history: PowerHistory) -> void:
		_history = history

	func _draw() -> void:
		draw_rect(Rect2(0, AREA.y, AREA.x, 1.5), ProfileCell.AHEAD)  # zero line
		var averages := _history.averages()
		var width := AREA.x / PowerHistory.SLOTS
		for i in averages.size():
			var height := PowerCell.bar_height(averages[i])
			var x := AREA.x - width * (averages.size() - i)
			draw_rect(Rect2(x, AREA.y - height, width, height), HexTheme.TEAL)
