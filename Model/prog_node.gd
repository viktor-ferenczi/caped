extends Object
class_name ProgNode

# For human identification
var title: String

# Flags
var enable: bool = true
var repeat: bool = false

# Identifier which is unique only at runtime (not saved)
var rt_id: int


func _init() -> void:
	rt_id = get_instance_id()
