class_name BleSensors
extends Node
## Finds power meters and heart rate straps. One of each kind can be paired: it is
## remembered, connected at every start, and connected again when it is lost. Bluetooth is
## not used at all until something is paired or scan() is called.
##
## Uses the GDBLE plugin, or `manager` if set before this enters the scene (tests).
##
## GDBLE 0.6.0 with Godot 4.8: BleDevice.disconnect() and is_connected() do not exist, because
## Object has methods with the same names. Use disconnect_device() of the manager instead.

signal changed                          ## of the list, or the state of a sensor

const POWER := "power"
const HEART := "heart_rate"
const SCAN_S := 15.0
const SEARCH_AGAIN := 10.0              # s between searches for a paired sensor
const RETRY_AFTER: Array[float] = [1.0, 2.0, 5.0, 10.0]  # s; the last one repeats
const STEP_TIMEOUT := 25.0              # s for connecting or getting ready
const POWER_GONE_AFTER := 3.0           # s without a value: the rider's power counts as 0
const SILENT_AFTER := 15.0              # s without a value: connect again
const NO_TURN_AFTER := 2.5              # s without a pedal turn: cadence is 0

enum State { FOUND, CONNECTING, READY, LOST }

class Sensor:
	var address := ""
	var name := ""
	var has_power := false
	var has_heart := false
	var state := State.FOUND
	var wanted: Array[String] = []      # the kinds it is paired as
	var tries := 0
	var wait := 0.0                     # s until the next try
	var since_step := 0.0               # s since connecting began
	var silent := 0.0                   # s since the last value
	var values := 0                     # since it was connected
	var unreadable := 0
	var device: Object

var manager: Node
var path := "user://sensors.json"       # where the paired sensors are remembered
## By kind: address and name.
var paired: Dictionary[String, Dictionary] = {}
var sensors: Dictionary[String, Sensor] = {}
var is_ready := false                   # Bluetooth is on
var is_scanning := false
var problem := ""                       # why Bluetooth does not work, for the player

var _power := 0.0
var _heart := 0
var _cadence := 0.0
var _power_age := INF
var _heart_age := INF
var _turn_age := INF
var _last_turn := {}
var _power_from := ""                   # address
var _heart_from := ""
var _search_wait := 0.0
var _wants_scan := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS  # stays connected while the ride is paused
	var saved := JsonFile.read(path)
	for kind: String in [POWER, HEART]:
		var entry: Variant = saved.get(kind)
		if entry is Dictionary and entry.get("address") is String and entry.get("name") is String:
			paired[kind] = {"address": entry["address"], "name": entry["name"]}


## W, 0 when no value came for a while.
func get_power() -> float:
	return _power if _power_age < POWER_GONE_AFTER else 0.0


func is_connected_to_sensor() -> bool:
	return _power_age < POWER_GONE_AFTER


## Beats per minute, 0 if unknown.
func get_heart_rate() -> int:
	return _heart if _heart_age < 5.0 else 0


func get_cadence() -> float:
	return _cadence if _turn_age < NO_TURN_AFTER else 0.0


func scan() -> void:
	_wants_scan = true
	if not is_ready:
		_start()
	elif not is_scanning:
		_wants_scan = false
		manager.start_scan(SCAN_S)


func _start() -> void:
	if manager == null:
		if not ClassDB.class_exists("BluetoothManager"):
			problem = "Bluetooth sensors do not work on this computer."
			GameLog.write("bluetooth", "the GDBLE plugin is not loaded")
			changed.emit()
			return
		# macOS would close the game at once, see play_mac.command.
		if OS.get_name() == "macOS" and OS.has_feature("editor") \
				and not OS.has_environment("SPOKEREALMS_BLUETOOTH"):
			problem = "Start the game with play_mac.command to use Bluetooth."
			GameLog.write("bluetooth", "not started with play_mac.command, so macOS does not allow it")
			changed.emit()
			return
		manager = ClassDB.instantiate("BluetoothManager")
	if not manager.is_inside_tree():
		add_child(manager)
		manager.adapter_initialized.connect(_on_adapter)
		manager.ble_event.connect(_on_event)
	GameLog.write("bluetooth", "starting")
	manager.initialize()


## Pairs a found sensor as the one of this kind, in place of the one before.
func pair(kind: String, address: String) -> void:
	var sensor := sensors[address]
	unpair(kind)
	paired[kind] = {"address": address, "name": sensor.name}
	GameLog.write("bluetooth", "paired %s as %s" % [sensor.name, kind])
	_save()
	_want(kind, sensor)


func unpair(kind: String) -> void:
	if kind not in paired:
		return
	var address: String = paired[kind]["address"]
	GameLog.write("bluetooth", "unpaired %s as %s" % [paired[kind]["name"], kind])
	paired.erase(kind)
	_save()
	if address in sensors and kind in sensors[address].wanted:
		var sensor := sensors[address]
		sensor.wanted.erase(kind)
		_forget_values(address)
		manager.disconnect_device(address)
		sensor.state = State.FOUND
		if not sensor.wanted.is_empty():  # still used as the other kind
			_lose(sensor)
	changed.emit()


## The paired sensor of a kind, or null if none is paired or it was not found yet.
func paired_sensor(kind: String) -> Sensor:
	return sensors.get(paired[kind]["address"]) if kind in paired else null


## Sensors of a kind that were found.
func found(kind: String) -> Array[Sensor]:
	var list: Array[Sensor] = []
	for sensor: Sensor in sensors.values():
		if sensor.has_power if kind == POWER else sensor.has_heart:
			list.append(sensor)
	return list


func _want(kind: String, sensor: Sensor) -> void:
	if kind in sensor.wanted:
		return
	sensor.wanted.append(kind)
	sensor.tries = 0
	if sensor.wanted.size() > 1:  # connect again to get the values of both kinds
		manager.disconnect_device(sensor.address)
		sensor.state = State.FOUND
		_lose(sensor)
	else:
		_connect(sensor)


func _save() -> void:
	var error := JsonFile.write(path, paired)
	if error != OK:
		push_error("Could not save the paired sensors: %s" % error_string(error))


func _process(delta: float) -> void:
	_power_age += delta
	_heart_age += delta
	_turn_age += delta
	if not is_scanning and paired.keys().any(func(kind: String) -> bool:
			return paired_sensor(kind) == null):
		_search_wait -= delta
		if _search_wait <= 0.0:
			_search_wait = SEARCH_AGAIN
			scan()
	for sensor: Sensor in sensors.values():
		if sensor.wanted.is_empty():
			continue
		match sensor.state:
			State.LOST:
				sensor.wait -= delta
				if sensor.wait <= 0.0 and is_ready:
					_connect(sensor)
			State.CONNECTING:
				sensor.since_step += delta
				if sensor.since_step > STEP_TIMEOUT:
					GameLog.write("bluetooth", "%s: connecting took too long" % sensor.name)
					manager.disconnect_device(sensor.address)
					_lose(sensor)
			State.READY:
				sensor.silent += delta
				if sensor.silent > SILENT_AFTER:
					GameLog.write("bluetooth", "%s: connected, but no value for %.0f s" % [sensor.name, SILENT_AFTER])
					manager.disconnect_device(sensor.address)
					_lose(sensor)


func _on_adapter(success: bool, error: String) -> void:
	GameLog.write("bluetooth", "ready" if success else "not available: " + error)
	is_ready = success
	problem = "" if success else "Bluetooth is off or not available."
	if success and (_wants_scan or not paired.is_empty()):
		scan()
	changed.emit()


func _on_event(event: Dictionary) -> void:
	if event.operation in [&"scan", &"initialize"] and event.phase != &"progress":
		_log_event("search" if event.operation == &"scan" else "adapter", event)
	match event.operation:
		&"scan":
			if event.phase == &"progress":
				_found(event.data)
			elif event.phase == &"started":
				is_scanning = true
				changed.emit()
			elif event.terminal:
				is_scanning = false
				changed.emit()
		&"initialize":
			if event.phase == &"progress" and str(event.data) == "powered_on":
				manager.initialize()
			elif event.phase == &"failed" and not event.terminal:
				is_ready = false
				is_scanning = false
				problem = "Bluetooth is off or not available."
				for sensor: Sensor in sensors.values():
					if not sensor.wanted.is_empty() and sensor.state != State.LOST:
						_lose(sensor)
				changed.emit()


func _found(info: Dictionary) -> void:
	var address: String = info["address"]
	var services: Array = info.get("services", [])
	var has_power := SensorData.POWER_SERVICE in services
	var has_heart := SensorData.HEART_SERVICE in services
	if address not in sensors:
		if not has_power and not has_heart:
			return  # a phone or television: nothing of this is kept
		var added := Sensor.new()
		added.address = address
		for kind in paired:
			if paired[kind]["address"] == address:
				added.name = paired[kind]["name"]
		sensors[address] = added
		GameLog.write("bluetooth", "found %s, signal %s dBm%s%s" % [info.get("name"), info.get("rssi"),
				", power" if has_power else "", ", heart rate" if has_heart else ""])
	var sensor := sensors[address]
	sensor.has_power = sensor.has_power or has_power
	sensor.has_heart = sensor.has_heart or has_heart
	if info.get("name"):
		sensor.name = info["name"]
	elif sensor.name == "":
		sensor.name = "Power meter" if has_power else "Heart rate strap"
	for kind in paired:
		if paired[kind]["address"] == address:
			if info.get("name") and paired[kind]["name"] != sensor.name:
				paired[kind]["name"] = sensor.name
				_save()
			_want(kind, sensor)
	changed.emit()


func _connect(sensor: Sensor) -> void:
	GameLog.write("bluetooth", "%s: connecting, try %d" % [sensor.name, sensor.tries + 1])
	sensor.state = State.CONNECTING
	sensor.since_step = 0.0
	if sensor.device == null:
		sensor.device = manager.get_or_create_device(sensor.address)
		if sensor.device == null:
			_lose(sensor)
			return
		sensor.device.ble_event.connect(_on_device_event.bind(sensor), CONNECT_DEFERRED)
	sensor.device.connect_async()
	changed.emit()


func _on_device_event(event: Dictionary, sensor: Sensor) -> void:
	if sensor.wanted.is_empty():
		return
	if event.phase not in [&"started", &"received", &"progress"] or event.operation == &"disconnect":
		_log_event(sensor.name, event)
	match [event.operation, event.phase]:
		[&"connect", &"succeeded"]:
			sensor.device.discover_services()
		[&"discover_services", &"succeeded"]:
			_subscribe(sensor, event.data)
		[&"subscribe", &"succeeded"]:
			sensor.state = State.READY
			sensor.silent = 0.0
			sensor.tries = 0
			sensor.values = 0
			sensor.unreadable = 0
			changed.emit()
		[&"notification", &"received"]:
			sensor.silent = 0.0
			_receive(sensor, event.characteristic_uuid, event.data)
		[&"disconnect", &"received"]:
			_lose(sensor)
		[&"connect", &"failed"], [&"discover_services", &"failed"], [&"subscribe", &"failed"], \
				[&"notification", &"failed"]:
			manager.disconnect_device(sensor.address)
			_lose(sensor)


func _subscribe(sensor: Sensor, services: Array) -> void:
	var count := 0
	for kind: Array in [[POWER, SensorData.POWER_SERVICE, SensorData.POWER_VALUE],
			[HEART, SensorData.HEART_SERVICE, SensorData.HEART_VALUE]]:
		if kind[0] not in sensor.wanted:
			continue
		for service: Dictionary in services:
			if service["uuid"] == kind[1]:
				sensor.device.subscribe_characteristic(kind[1], kind[2])
				count += 1
	if count == 0:
		GameLog.write("bluetooth", "%s: does not offer %s, only %s" % [sensor.name, " or ".join(sensor.wanted),
				services.map(func(service: Dictionary) -> String: return service["uuid"].left(8))])
		manager.disconnect_device(sensor.address)
		_lose(sensor)


func _lose(sensor: Sensor) -> void:
	if sensor.state == State.LOST or sensor.wanted.is_empty():
		return
	sensor.state = State.LOST
	sensor.wait = RETRY_AFTER[mini(sensor.tries, RETRY_AFTER.size() - 1)]
	sensor.tries += 1
	GameLog.write("bluetooth", "%s: lost, next try in %.0f s" % [sensor.name, sensor.wait])
	_forget_values(sensor.address)
	changed.emit()


func _forget_values(address: String) -> void:
	if _power_from == address:
		_power_age = INF
		_turn_age = INF
		_last_turn = {}
	if _heart_from == address:
		_heart_age = INF


func _receive(sensor: Sensor, kind: String, data: PackedByteArray) -> void:
	if kind == SensorData.POWER_VALUE:
		var values := SensorData.read_power(data)
		_log_value(sensor, data, values)
		if values.is_empty():
			return
		_power = maxf(0.0, values["power_w"])
		_power_age = 0.0
		_power_from = sensor.address
		_count_turns(values)
	elif kind == SensorData.HEART_VALUE:
		var values := SensorData.read_heart_rate(data)
		_log_value(sensor, data, values)
		if values.is_empty():
			return
		_heart = values["heart_rate_bpm"]
		_heart_age = 0.0
		_heart_from = sensor.address


func _count_turns(values: Dictionary) -> void:
	if "crank_turns" not in values:
		return
	if not _last_turn.is_empty():
		var cadence := SensorData.cadence_rpm(_last_turn, values)
		if is_nan(cadence):
			return  # no new turn yet
		# The time between turns means nothing after a pause.
		_cadence = cadence if _turn_age < 10.0 and cadence < 250.0 else 0.0
		_turn_age = 0.0
	_last_turn = values


## State and newest values of the paired sensors, for the log.
func describe() -> String:
	var parts := PackedStringArray()
	for kind in paired:
		var sensor := paired_sensor(kind)
		var state: String = "not found" if sensor == null else State.keys()[sensor.state].to_lower()
		var age := _power_age if kind == POWER else _heart_age
		var value := "%.0f W, %.0f rpm" % [_power, get_cadence()] if kind == POWER else "%d bpm" % _heart
		parts.append("%s %s, %s" % [paired[kind]["name"], state,
				"no value" if is_inf(age) else "%s, %.1f s ago" % [value, age]])
	return "; ".join(parts)


func _log_event(who: String, event: Dictionary) -> void:
	var error: Dictionary = event.error
	var why := ""
	if error.get("code", "") != "" or error.get("message", "") != "":
		why = ": %s %s %s" % [error.get("code"), error.get("message"), error.get("details", {})]
	GameLog.write("bluetooth", "%s: %s %s%s" % [who, event.operation, event.phase, why])


## The first value after connecting and the first few that make no sense, with their bytes.
func _log_value(sensor: Sensor, data: PackedByteArray, values: Dictionary) -> void:
	sensor.values += 1
	if values.is_empty():
		sensor.unreadable += 1
		if sensor.unreadable <= 3:
			GameLog.write("bluetooth", "%s: cannot read %s" % [sensor.name, data.hex_encode()])
	elif sensor.values == 1:
		GameLog.write("bluetooth", "%s: first value %s, bytes %s" % [sensor.name, values, data.hex_encode()])
