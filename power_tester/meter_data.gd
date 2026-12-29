class_name MeterData
extends RefCounted
## Reads the values that power meters and indoor bikes send. The formats are the public ones
## of the Bluetooth SIG. Numbers are stored with the lowest byte first.

const POWER_SERVICE := "00001818-0000-1000-8000-00805f9b34fb"    # power meters
const POWER_VALUE := "00002a63-0000-1000-8000-00805f9b34fb"
const MACHINE_SERVICE := "00001826-0000-1000-8000-00805f9b34fb"  # indoor bikes, trainers
const MACHINE_VALUE := "00002ad2-0000-1000-8000-00805f9b34fb"    # "indoor bike data"
const CADENCE_SERVICE := "00001816-0000-1000-8000-00805f9b34fb"  # speed and cadence sensors
const CADENCE_VALUE := "00002a5b-0000-1000-8000-00805f9b34fb"

## What to listen to, best first.
const SOURCES: Array[Array] = [[POWER_SERVICE, POWER_VALUE], [MACHINE_SERVICE, MACHINE_VALUE],
		[CADENCE_SERVICE, CADENCE_VALUE]]


## What is in the data, any of: power_w, cadence_rpm, or crank_turns with crank_time_s (the
## time of the last whole turn). Empty if it is damaged or has none of these.
static func read(kind: String, data: PackedByteArray) -> Dictionary:
	match kind:
		POWER_VALUE:
			return _read_power(data)
		MACHINE_VALUE:
			return _read_machine(data)
		CADENCE_VALUE:
			return _read_cadence(data)
	return {}


static func _read_power(data: PackedByteArray) -> Dictionary:
	if data.size() < 4:
		return {}
	var flags := data.decode_u16(0)
	var result := {"power_w": float(data.decode_s16(2))}
	var at := 4
	if flags & 0x01:  # balance between left and right
		at += 1
	if flags & 0x04:  # torque
		at += 2
	if flags & 0x10:  # wheel turns and time
		at += 6
	if flags & 0x20:
		return _add_turns(result, data, at)
	return result


static func _read_machine(data: PackedByteArray) -> Dictionary:
	if data.size() < 2:
		return {}
	var flags := data.decode_u16(0)
	var result := {}
	var at := 2
	# Bytes of each value, in the order of the flags. The first flag is the other way round:
	# the speed is there if it is NOT set.
	var sizes: Array[int] = [2, 2, 2, 2, 3, 2, 2]
	for bit in sizes.size():
		if (flags & (1 << bit) != 0) == (bit == 0):
			continue
		if data.size() < at + sizes[bit]:
			return {}
		if bit == 2:
			result["cadence_rpm"] = data.decode_u16(at) / 2.0
		elif bit == 6:
			result["power_w"] = float(data.decode_s16(at))
		at += sizes[bit]
	return result


static func _read_cadence(data: PackedByteArray) -> Dictionary:
	if data.is_empty() or data[0] & 0x02 == 0:
		return {}
	return _add_turns({}, data, 7 if data[0] & 0x01 else 1)


static func _add_turns(result: Dictionary, data: PackedByteArray, at: int) -> Dictionary:
	if data.size() < at + 4:
		return {}
	result["crank_turns"] = data.decode_u16(at)
	result["crank_time_s"] = data.decode_u16(at + 2) / 1024.0
	return result


## Pedal turns per minute from two values, NAN if there was no new turn. Both counters start
## again at zero after 65536.
static func cadence_rpm(before: Dictionary, now: Dictionary) -> float:
	var turns := posmod(now["crank_turns"] - before["crank_turns"], 65536)
	var time := fposmod(now["crank_time_s"] - before["crank_time_s"], 64.0)
	if turns == 0 or time == 0.0:
		return NAN
	return 60.0 * turns / time
