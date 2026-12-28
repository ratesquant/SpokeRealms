class_name HeartCell
extends GraphCell
## HUD hexagon with recent heart rate above the current heart rate.

# The scale is fixed, so the same height always means the same effort.
const LOW := 50.0            # bpm, bottom of the graph
const HIGH := 190.0          # bpm, top of the graph

var _graph: HistoryGraph


func _init(history: ValueHistory) -> void:
	super("bpm", HudIcon.new(HudIcon.Kind.HEART, HexTheme.RED, ICON_TOP))
	_graph = HistoryGraph.new(history, graph_height, HexTheme.RED)
	_area.add_child(_graph)


## bpm: 0 if unknown.
func show_heart_rate(bpm: int) -> void:
	set_number(str(bpm) if bpm > 0 else "--")
	_graph.refresh()


static func graph_height(bpm: float) -> float:
	return AREA.y * clampf(inverse_lerp(LOW, HIGH, bpm), 0.0, 1.0)
