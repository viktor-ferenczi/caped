extends Object
class_name Stopper

var started: int
var message: String

func _init(message_: String):
	message = message_
	started = Time.get_ticks_usec()
	
func finish():
	var elapsed := Time.get_ticks_usec() - started
	print("%s: %.3fs" % [message, elapsed * 1e-6])
