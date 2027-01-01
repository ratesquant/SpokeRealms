class_name HeartCell
extends GraphCell
## HUD hexagon with recent heart rate above the current heart rate.

# The scale is fixed, so the same height always means the same effort.
const LOW := 100.0           # bpm, bottom of the graph: a very relaxed ride
const HIGH := 200.0          # bpm, top of the graph: the limit of a young rider

var _graph: HistoryGraph


func _init(history: ValueHistory) -> void:
	super("", HudIcon.new(HudIcon.Kind.HEART, HexTheme.RED, ICON_TOP))
	_graph = HistoryGraph.new(history, graph_height, HexTheme.RED)
	_area.add_child(_graph)


## bpm: 0 if unknown.
func show_heart_rate(bpm: int) -> void:
	set_number(str(bpm) if bpm > 0 else "--")
	_graph.refresh()


## Below LOW is no effort, so the graph shows nothing there. The number still does.
static func graph_height(bpm: float) -> float:
	return AREA.y * minf(inverse_lerp(LOW, HIGH, bpm), 1.0) if bpm >= LOW else NAN
