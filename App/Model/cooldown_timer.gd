extends Object
class_name CooldownTimer

var cooldown_until: int # ms
var duration: int = 100 # ms


static func create(duration_: int) -> CooldownTimer:
	var ct = CooldownTimer.new()
	ct.duration = duration_
	return ct


func reset(duration_: int = -1):
	cooldown_until = Time.get_ticks_msec() + (duration if duration_ < 0 else duration_)


func check() -> bool:
	return Time.get_ticks_msec() >= cooldown_until
