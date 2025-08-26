extends PanelContainer
class_name  SampleSelector

signal sample_selected(sample: Sample)

@onready var samples_box := $Scroll/Samples as HBoxContainer
@onready var grid_button_scene := preload("res://Scenes/Grid/GridButton.tscn")
@onready var button_group := ButtonGroup.new()

var selected_sample: Sample


func _ready() -> void:
	for child in samples_box.get_children():
		samples_box.remove_child(child)


func clear():
	selected_sample = null
	for child in samples_box.get_children():
		child.hide()
		child.remove_meta("sample")


func append_samples(samples: Array[Sample]):
	for sample in samples:
		append_sample(sample)


func append_sample(sample: Sample):
	var button := reserve_button()
	button.set_meta("sample", sample)
	button.toggle_mode = true
	button.button_group = button_group
	button.toggled.connect(_on_button_toggled.bind(sample))
	button.grid = sample.input
	button.show()


func reserve_button() -> GridButton:
	for child in samples_box.get_children():
		if not child.visible:
			return child as GridButton
		
	var grid_control := grid_button_scene.instantiate() as GridButton
	samples_box.add_child(grid_control)
	return grid_control


func set_selected_sample_no_signal(sample: Sample):
	for child in samples_box.get_children():
		var button := child as GridButton
		if button.visible and is_same(button.get_meta("sample") as Sample, sample):
			selected_sample = sample
			button.set_pressed_no_signal(true)


func _on_button_toggled(toggled_on: bool, sample: Sample) -> void:
	if toggled_on:
		selected_sample = sample
		sample_selected.emit(sample)
