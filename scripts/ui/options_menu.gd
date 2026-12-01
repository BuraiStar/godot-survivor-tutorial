extends Control
class_name OptionsMenu
## Fullscreen toggle and volume sliders. Esc or Back closes it.

signal closed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var box := MenuHelpers.build_centered_menu(self, "Options", 0.75)

	var fullscreen := CheckButton.new()
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen.toggled.connect(_on_fullscreen_toggled)
	box.add_child(fullscreen)

	_add_volume_slider(box, "Music", "music")
	_add_volume_slider(box, "Sound effects", "sfx")
	MenuHelpers.add_button(box, "Back", close)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	closed.emit()
	queue_free()


func _on_fullscreen_toggled(on: bool) -> void:
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _add_volume_slider(box: VBoxContainer, text: String, bus_name: String) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return
	var label := Label.new()
	label.text = text
	box.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = db_to_linear(AudioServer.get_bus_volume_db(bus))
	slider.value_changed.connect(func(value: float): AudioServer.set_bus_volume_db(bus, linear_to_db(value)))
	box.add_child(slider)
