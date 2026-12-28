class_name PowerCell
extends GraphCell
## HUD hexagon with recent power above the current power.

const FULL_POWER := 1000.0   # W, fills the height; anything above is capped

var _graph: HistoryGraph


func _init(history: ValueHistory) -> void:
	super("W", HudIcon.new(HudIcon.Kind.POWER, HexTheme.YELLOW, ICON_TOP))
	_graph = HistoryGraph.new(history, graph_height, HexTheme.ORANGE)
	_area.add_child(_graph)


func show_power(power: float) -> void:
	set_number("%.0f" % power)
	_graph.refresh()


static func graph_height(power: float) -> float:
	return AREA.y * height_share(power, FULL_POWER)
