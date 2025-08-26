extends Object
class_name CooldownTimer

var last_time: int # ms
var duration: int = 100 # ms


static func create(duration_: int) -> CooldownTimer:
	var ct = CooldownTimer.new()
	ct.duration = duration_
	return ct


func reset(_duration: int = -1):
	last_time = Time.get_ticks_msec()


func check() -> bool:
	return Time.get_ticks_msec() >= last_time + duration
