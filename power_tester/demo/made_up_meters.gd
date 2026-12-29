class_name MadeUpMeters
extends Node
## Stands in for the Bluetooth plugin, for the demo and the tests: pedals, and an indoor bike
## that shows 10% too much and sends its values only as a fitness machine.

signal adapter_initialized(success: bool, error: String)
signal ble_event(event: Dictionary)

const PEDALS := "aa:00:00:00:00:01"
const BIKE := "aa:00:00:00:00:02"

class Device:
	extends RefCounted
	signal ble_event(event: Dictionary)
	var owner: MadeUpMeters
	var address := ""
	var kinds: Array[String] = []       # it was asked to send

	func connect_async() -> int:
		if address in owner.out_of_range:
			owner.later(self, &"connect", &"failed", null, "out of range")
		else:
			owner.later(self, &"connect", &"succeeded")
		return 1

	func discover_services() -> int:
		var uuids: Array = owner.services[address]
		owner.later(self, &"discover_services", &"succeeded", uuids.map(
				func(uuid: String) -> Dictionary: return {"uuid": uuid, "characteristics": []}))
		return 1

	func subscribe_characteristic(_service: String, kind: String) -> int:
		if kind in owner.broken:
			owner.later(self, &"subscribe", &"failed", null, "not supported")
		else:
			kinds.append(kind)
			owner.later(self, &"subscribe", &"succeeded")
		return 1

var services := {
	PEDALS: [MeterData.POWER_SERVICE],
	BIKE: [MeterData.MACHINE_SERVICE, MeterData.CADENCE_SERVICE],
	"aa:00:00:00:00:03": ["0000180a-0000-1000-8000-00805f9b34fb"],
}
var out_of_range: Array[String] = []
var broken: Array[String] = [MeterData.CADENCE_VALUE]
var watts := 200.0
var rpm := 90.0
var wobble := 15.0                      # W
var devices: Dictionary[String, Device] = {}

var _time := 0.0
var _turns := 65530.0                   # just before the counter starts again
var _wait := {PEDALS: 0.0, BIKE: 0.0}


func initialize() -> int:
	(func() -> void: adapter_initialized.emit(true, "")).call_deferred()
	return 1


func start_scan(_seconds: float) -> int:
	(func() -> void:
		ble_event.emit(event("", &"scan", &"started"))
		for found: Array in [["bb:00:00:00:00:09", "Television", []],
				[PEDALS, "Made-up pedals", services[PEDALS]], [BIKE, "Made-up bike", services[BIKE]],
				["aa:00:00:00:00:03", "Bike without power", []]]:
			ble_event.emit(event(found[0], &"scan", &"progress",
					{"address": found[0], "name": found[1], "rssi": -60, "services": found[2]}))
		var done := event("", &"scan", &"succeeded", "timeout")
		done.terminal = true
		ble_event.emit(done)).call_deferred()
	return 1


func get_or_create_device(address: String) -> Device:
	if address not in devices:
		devices[address] = Device.new()
		devices[address].owner = self
		devices[address].address = address
	return devices[address]


func disconnect_device(address: String) -> int:
	if address in devices:
		devices[address].kinds.clear()
	return 1


## As if a meter went out of range or its battery was taken out.
func drop(address: String) -> void:
	out_of_range.append(address)
	devices[address].kinds.clear()
	later(devices[address], &"disconnect", &"received", "remote")


func later(device: Device, operation: StringName, phase: StringName, data: Variant = null, message := "") -> void:
	var made := event(device.address, operation, phase, data)
	made.error.message = message
	(func() -> void: device.ble_event.emit(made)).call_deferred()


static func event(address: String, operation: StringName, phase: StringName, data: Variant = null) -> Dictionary:
	return {"operation": operation, "phase": phase, "operation_id": 1, "terminal": false,
			"device_address": address, "service_uuid": "", "characteristic_uuid": "", "data": data,
			"error": {"code": "", "message": "", "retryable": false, "details": {}}}


func _process(delta: float) -> void:
	_time += delta
	_turns += rpm / 60.0 * delta
	for address: String in _wait:
		_wait[address] -= delta
		if _wait[address] > 0.0 or address not in devices:
			continue
		_wait[address] = 1.0 if address == PEDALS else 0.4
		for kind in devices[address].kinds:
			var made := event(address, &"notification", &"received")
			made.characteristic_uuid = kind
			var now := watts + wobble * sin(_time)
			made.data = pedal_bytes(now) if address == PEDALS else bike_bytes(now * 1.1)
			devices[address].ble_event.emit(made)


## With balance and pedal turns. The time is that of the last whole turn.
func pedal_bytes(power: float) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(9)
	data.encode_u16(0, 0x21)
	data.encode_s16(2, roundi(power))
	data[4] = 100
	data.encode_u16(5, int(_turns) % 65536)
	var turn_time := _time - fmod(_turns, 1.0) / maxf(rpm / 60.0, 0.01)
	data.encode_u16(7, posmod(int(turn_time * 1024.0), 65536))
	return data


## Speed, cadence, distance, resistance and power.
func bike_bytes(power: float) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(13)
	data.encode_u16(0, 0x74)
	data.encode_u16(2, 3000)
	data.encode_u16(4, roundi(rpm * 2.0))
	data.encode_u16(9, 25)
	data.encode_s16(11, roundi(power))
	return data
