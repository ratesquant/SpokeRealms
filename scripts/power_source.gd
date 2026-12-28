class_name PowerSource
extends Node
## Interface for anything that supplies rider power (keyboard or power meter).


## Current power in watts, >= 0.
func get_power() -> float:
	return 0.0


func is_connected_to_sensor() -> bool:
	return false
