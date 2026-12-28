class_name SensorData
extends RefCounted
## Reads the values that Bluetooth cycling sensors send. The formats are the public ones of
## the Bluetooth SIG. Numbers are stored with the lowest byte first.

const POWER_SERVICE := "00001818-0000-1000-8000-00805f9b34fb"
const POWER_VALUE := "00002a63-0000-1000-8000-00805f9b34fb"
const HEART_SERVICE := "0000180d-0000-1000-8000-00805f9b34fb"
const HEART_VALUE := "00002a37-0000-1000-8000-00805f9b34fb"


## power_w, and crank_turns with crank_time_s if the sensor counts pedal turns. Empty if the
## data is damaged.
static func read_power(data: PackedByteArray) -> Dictionary:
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
		if data.size() < at + 4:
			return {}
		result["crank_turns"] = data.decode_u16(at)
		result["crank_time_s"] = data.decode_u16(at + 2) / 1024.0
	return result


## heart_rate_bpm, and has_contact if the strap can tell whether it touches the skin.
static func read_heart_rate(data: PackedByteArray) -> Dictionary:
	if data.size() < 2 or (data[0] & 0x01 and data.size() < 3):
		return {}
	var result := {"heart_rate_bpm": data.decode_u16(1) if data[0] & 0x01 else data[1]}
	if data[0] & 0x04:
		result["has_contact"] = data[0] & 0x02 != 0
	return result


## Pedal turns per minute from two values of read_power, NAN if there was no new turn.
## Both counters start again at zero after 65536.
static func cadence_rpm(before: Dictionary, now: Dictionary) -> float:
	if "crank_turns" not in before or "crank_turns" not in now:
		return NAN
	var turns := posmod(now["crank_turns"] - before["crank_turns"], 65536)
	var time := fposmod(now["crank_time_s"] - before["crank_time_s"], 64.0)
	if turns == 0 or time == 0.0:
		return NAN
	return 60.0 * turns / time
