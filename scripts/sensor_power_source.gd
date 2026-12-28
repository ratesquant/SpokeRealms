class_name SensorPowerSource
extends PowerSource
## Power from the paired power meter. 0 while it is not connected.

var _sensors: BleSensors


func _init(sensors: BleSensors) -> void:
	_sensors = sensors


func get_power() -> float:
	return _sensors.get_power()


func is_connected_to_sensor() -> bool:
	return _sensors.is_connected_to_sensor()
