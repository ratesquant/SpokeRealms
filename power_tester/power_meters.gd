class_name PowerMeters
extends Node
## Finds all power meters and indoor bikes nearby, connects to every one of them, and
## connects again when one is lost. Uses the GDBLE plugin, or `manager` if set before this
## enters the scene (demo and tests).
##
## GDBLE 0.6.0 with Godot 4.8: BleDevice.disconnect() does not exist, because Object has a
## method with the same name. Use disconnect_device() of the manager.

const SCAN_S := 15.0
const SEARCH_AGAIN := 5.0               # s between searches
const RETRY_AFTER: Array[float] = [1.0, 2.0, 5.0, 10.0]  # s; the last one repeats
const STEP_TIMEOUT := 25.0              # s for connecting or getting ready
const GONE_AFTER := 3.0                 # s without a value
const SILENT_AFTER := 20.0              # s without a value: connect again
const NO_TURN_AFTER := 2.5              # s without a pedal turn: cadence is 0

enum State { CONNECTING, READY, LOST, USELESS }

class Meter:
	var address := ""
	var name := ""
	var state := State.LOST
	var tries := 0
	var wait := 0.0                     # s until the next try
	var since_step := 0.0               # s since connecting began
	var silent := 0.0                   # s since any value
	var asked := 0                      # subscriptions without an answer yet
	var device: Object
	var logged: Array[String] = []      # kinds of data seen since it was connected

	var power := 0.0                    # W
	var cadence := 0.0                  # rpm
	var power_age := INF                # s
	var cadence_age := INF
	var turn_age := INF
	# Which of MeterData.SOURCES the values come from. A better one takes over for good, so
	# a meter that sends its power twice never mixes them.
	var power_source := 99
	var cadence_source := 99
	var last_turn := {}
	var counts_turns := false           # cadence follows from the times of the pedal turns

	## W, NAN if unknown.
	func get_power() -> float:
		return power if power_age < GONE_AFTER else NAN

	## rpm, NAN if unknown.
	func get_cadence() -> float:
		if cadence_age >= GONE_AFTER:
			return NAN
		return 0.0 if counts_turns and turn_age >= NO_TURN_AFTER else cadence

var manager: Node
var meters: Dictionary[String, Meter] = {}  # by address, in the order they were found
var problem := ""                       # why Bluetooth does not work
var is_scanning := false
var may_search := true                  # off while recording, because it can disturb the values

var _is_ready := false                  # Bluetooth is on
var _search_wait := 0.0


func _ready() -> void:
	if manager == null:
		if not ClassDB.class_exists("BluetoothManager"):
			problem = "The Bluetooth plugin does not work on this computer."
			return
		# macOS would close the program at once, see start_mac.command.
		if OS.get_name() == "macOS" and not OS.has_environment("POWERTESTER_BLUETOOTH"):
			problem = "Start this program with start_mac.command to use Bluetooth."
			return
		manager = ClassDB.instantiate("BluetoothManager")
	add_child(manager)
	manager.adapter_initialized.connect(_on_adapter)
	manager.ble_event.connect(_on_event)
	manager.initialize()


func disconnect_all() -> void:
	for meter: Meter in meters.values():
		meter.state = State.USELESS     # do not connect again
		manager.disconnect_device(meter.address)


func _process(delta: float) -> void:
	if _is_ready and may_search and not is_scanning:
		_search_wait -= delta
		if _search_wait <= 0.0:
			_search_wait = SEARCH_AGAIN
			manager.start_scan(SCAN_S)
	for meter: Meter in meters.values():
		meter.power_age += delta
		meter.cadence_age += delta
		meter.turn_age += delta
		match meter.state:
			State.LOST:
				meter.wait -= delta
				if meter.wait <= 0.0 and _is_ready:
					_connect(meter)
			State.CONNECTING:
				meter.since_step += delta
				if meter.since_step > STEP_TIMEOUT:
					_give_up(meter, "connecting took too long")
			State.READY:
				meter.silent += delta
				if meter.silent > SILENT_AFTER:
					_give_up(meter, "no value for %.0f s" % SILENT_AFTER)


func _on_adapter(success: bool, error: String) -> void:
	_log("Bluetooth ready" if success else "Bluetooth not available: " + error)
	_is_ready = success
	problem = "" if success else "Bluetooth is off or not available."


func _on_event(event: Dictionary) -> void:
	match event.operation:
		&"scan":
			if event.phase == &"progress":
				_found(event.data)
			elif event.phase == &"started":
				is_scanning = true
			elif event.terminal:
				is_scanning = false
		&"initialize":
			if event.phase == &"progress" and str(event.data) == "powered_on":
				manager.initialize()
			elif event.phase == &"failed" and not event.terminal:
				_is_ready = false
				is_scanning = false
				problem = "Bluetooth is off or not available."
				for meter: Meter in meters.values():
					_lose(meter)


func _found(info: Dictionary) -> void:
	var address: String = info["address"]
	var services: Array = info.get("services", [])
	var given: String = info["name"] if info.get("name") else ""
	if address in meters:
		if given != "":
			meters[address].name = given
		return
	# Everything else, such as a phone or television, is left alone.
	if MeterData.POWER_SERVICE not in services and MeterData.MACHINE_SERVICE not in services \
			and not given.to_lower().contains("bike"):
		return
	var meter := Meter.new()
	meter.address = address
	meter.name = given if given != "" else "Power meter"
	meters[address] = meter
	_log("found %s, signal %s dBm, offers %s" % [meter.name, info.get("rssi"), _short(services)])
	_connect(meter)


func _connect(meter: Meter) -> void:
	_log("%s: connecting, try %d" % [meter.name, meter.tries + 1])
	meter.state = State.CONNECTING
	meter.since_step = 0.0
	if meter.device == null:
		meter.device = manager.get_or_create_device(meter.address)
		if meter.device == null:
			_lose(meter)
			return
		meter.device.ble_event.connect(_on_device_event.bind(meter), CONNECT_DEFERRED)
	meter.device.connect_async()


func _on_device_event(event: Dictionary, meter: Meter) -> void:
	if meter.state == State.USELESS:
		return
	if event.phase == &"failed" or event.operation == &"disconnect":
		_log("%s: %s %s %s" % [meter.name, event.operation, event.phase, event.error.get("message", "")])
	match [event.operation, event.phase]:
		[&"connect", &"succeeded"]:
			meter.device.discover_services()
		[&"discover_services", &"succeeded"]:
			_subscribe(meter, event.data)
		[&"subscribe", &"succeeded"]:
			meter.asked -= 1
			meter.state = State.READY
			meter.silent = 0.0
			meter.tries = 0
		[&"subscribe", &"failed"]:
			# Some offer more than they send, so only a problem if nothing works.
			meter.asked -= 1
			if meter.asked <= 0 and meter.state != State.READY:
				_give_up(meter, "sends nothing useful")
		[&"notification", &"received"]:
			_receive(meter, event.characteristic_uuid, event.data)
		[&"disconnect", &"received"]:
			_lose(meter)
		[&"connect", &"failed"], [&"discover_services", &"failed"]:
			_give_up(meter, "could not connect")


func _subscribe(meter: Meter, services: Array) -> void:
	var offered := services.map(func(service: Dictionary) -> String: return service["uuid"])
	_log("%s: connected, offers %s" % [meter.name, _short(offered)])
	if MeterData.POWER_SERVICE not in offered and MeterData.MACHINE_SERVICE not in offered:
		meter.state = State.USELESS
		manager.disconnect_device(meter.address)
		return
	meter.asked = 0
	meter.logged.clear()
	for source in MeterData.SOURCES:
		if source[0] in offered:
			meter.asked += 1
			meter.device.subscribe_characteristic(source[0], source[1])


func _give_up(meter: Meter, why: String) -> void:
	_log("%s: %s" % [meter.name, why])
	manager.disconnect_device(meter.address)
	_lose(meter)


func _lose(meter: Meter) -> void:
	if meter.state in [State.LOST, State.USELESS]:
		return
	meter.state = State.LOST
	meter.wait = RETRY_AFTER[mini(meter.tries, RETRY_AFTER.size() - 1)]
	meter.tries += 1
	meter.power_age = INF
	meter.cadence_age = INF
	meter.turn_age = INF
	meter.last_turn = {}


func _receive(meter: Meter, kind: String, data: PackedByteArray) -> void:
	var values := MeterData.read(kind, data)
	if kind not in meter.logged:
		meter.logged.append(kind)
		_log("%s: first %s value %s, bytes %s" % [meter.name, kind.substr(4, 4), values, data.hex_encode()])
	var source := -1
	for i in MeterData.SOURCES.size():
		if MeterData.SOURCES[i][1] == kind:
			source = i
	if values.is_empty() or source < 0:
		return
	meter.silent = 0.0
	if "power_w" in values and source <= meter.power_source:
		meter.power_source = source
		meter.power = values["power_w"]
		meter.power_age = 0.0
	if source > meter.cadence_source:
		return
	if "cadence_rpm" in values:
		meter.cadence_source = source
		meter.counts_turns = false
		meter.cadence = values["cadence_rpm"]
		meter.cadence_age = 0.0
	elif "crank_turns" in values:
		if source != meter.cadence_source:
			meter.last_turn = {}        # the counters of another source are different
		meter.cadence_source = source
		meter.counts_turns = true
		meter.cadence_age = 0.0
		if not meter.last_turn.is_empty():
			var cadence := MeterData.cadence_rpm(meter.last_turn, values)
			if is_nan(cadence):
				return                  # no new turn yet
			# The time between turns means nothing after a pause.
			meter.cadence = cadence if meter.turn_age < 10.0 and cadence < 250.0 else 0.0
			meter.turn_age = 0.0
		meter.last_turn = values


static func _short(services: Array) -> String:
	return " ".join(services.map(func(uuid: String) -> String: return uuid.substr(4, 4)))


## Godot keeps what is printed in user://logs/godot.log.
func _log(text: String) -> void:
	print("%s  %s" % [Time.get_time_string_from_system(), text])
