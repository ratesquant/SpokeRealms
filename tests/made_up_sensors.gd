class_name MadeUpSensors
extends Node
## Stands in for the Bluetooth plugin: a made-up power meter and heart rate strap that send
## bytes like real ones do.

signal adapter_initialized(success: bool, error: String)
signal ble_event(event: Dictionary)

const METER := "aa:00:00:00:00:01"
const STRAP := "aa:00:00:00:00:02"
const STRAP_2 := "aa:00:00:00:00:03"      # sends one beat more

class Device:
	extends RefCounted
	signal ble_event(event: Dictionary)
	var owner: MadeUpSensors
	var address := ""
	var is_subscribed := false

	func connect_async() -> int:
		owner.connects += 1
		if owner.is_reachable and address not in owner.absent:
			owner.later(self, &"connect", &"succeeded")
		else:
			owner.later(self, &"connect", &"failed", null, "out of range")
		return 1

	func discover_services() -> int:
		var service := SensorData.POWER_SERVICE if address == METER else SensorData.HEART_SERVICE
		owner.later(self, &"discover_services", &"succeeded", [{"uuid": service, "characteristics": []}])
		return 1

	func subscribe_characteristic(_service: String, _kind: String) -> int:
		is_subscribed = true
		owner.later(self, &"subscribe", &"succeeded")
		return 1

var is_reachable := true
var is_visible := true                  # found by a search
var absent: Array[String] = []          # addresses of sensors that are switched off
var is_silent := false
var watts := 200.0
var bpm := 130.0
var rpm := 90.0
var connects := 0
var devices: Dictionary[String, Device] = {}

var _time := 0.0
var _turns := 65530.0                   # just before the counter starts again
var _wait := 0.0


func initialize() -> int:
	(func() -> void: adapter_initialized.emit(true, "")).call_deferred()
	return 1


func start_scan(_seconds: float) -> int:
	(func() -> void:
		ble_event.emit(event("", &"scan", &"started"))
		for found: Array in [["bb:00:00:00:00:09", "Television", []],
				[METER, "Made-up power meter", [SensorData.POWER_SERVICE]],
				[STRAP, null, [SensorData.HEART_SERVICE]],
				[STRAP_2, "Made-up strap 2", [SensorData.HEART_SERVICE]]]:
			if not is_visible:
				break
			if found[0] in absent:
				continue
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
		devices[address].is_subscribed = false
	return 1


## As if the sensors went out of range or their batteries were taken out.
func drop() -> void:
	is_reachable = false
	for device: Device in devices.values():
		device.is_subscribed = false
		later(device, &"disconnect", &"received", "remote")


## One sensor is switched off.
func switch_off(address: String) -> void:
	absent.append(address)
	devices[address].is_subscribed = false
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
	_wait -= delta
	if _wait > 0.0 or is_silent:
		return
	_wait = 0.5
	for device: Device in devices.values():
		if device.is_subscribed:
			var made := event(device.address, &"notification", &"received")
			made.characteristic_uuid = SensorData.POWER_VALUE if device.address == METER else SensorData.HEART_VALUE
			made.data = power_bytes() if device.address == METER else PackedByteArray(
					[0x06, roundi(bpm) + (1 if device.address == STRAP_2 else 0)])
			device.ble_event.emit(made)


## With balance and pedal turns. The time is that of the last whole turn.
func power_bytes() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(9)
	data.encode_u16(0, 0x21)
	data.encode_s16(2, roundi(watts))
	data[4] = 100
	data.encode_u16(5, int(_turns) % 65536)
	var turn_time := _time - fmod(_turns, 1.0) / maxf(rpm / 60.0, 0.01)
	data.encode_u16(7, posmod(int(turn_time * 1024.0), 65536))
	return data
