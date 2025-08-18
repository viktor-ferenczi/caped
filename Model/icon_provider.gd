extends Node
class_name IconProvider


static var rule_options_atlas := Utils.split_atlas_to_textures(preload("res://Resources/Icons/Generated/IconAtlas.png"), Vector2i(32, 32))


const ICON_ATLAS_COLUMNS = 18

const ICON_SHOWN: int = ICON_ATLAS_COLUMNS
const ICON_DISABLED: int = ICON_ATLAS_COLUMNS * 2

const ICON_ENABLE: int = 0
const ICON_REPEAT: int = 2
const ICON_INVERT: int = 3
const ICON_SINGLE: int = 4
const ICON_WRAP: int = 5
const ICON_RESIZE: int = 6
const ICON_PERMUTATION: int = 9
const ICON_ORIENTATION: int = 10


static func get_rule_option_icon(shape: int, show_icon: bool = true, enabled: bool = true) -> Texture2D:
	var index := shape + (ICON_SHOWN if show_icon else 0) + (0 if enabled else ICON_DISABLED)
	return rule_options_atlas[index]
