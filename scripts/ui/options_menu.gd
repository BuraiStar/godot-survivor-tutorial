extends Control
class_name OptionsMenu
## Fullscreen, volume and gameplay options (saved, see GameSettings). Esc or Back closes it.

signal closed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var box := MenuHelpers.build_centered_menu(self, "Options", 0.75)

	var fullscreen := CheckButton.new()
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen.toggled.connect(_on_fullscreen_toggled)
	box.add_child(fullscreen)

	var quality_label := Label.new()
	quality_label.text = "Graphics quality"
	box.add_child(quality_label)
	var quality := OptionButton.new()
	for name in GameSettings.QUALITY_NAMES:
		quality.add_item(name)
	quality.selected = GameSettings.graphics_quality
	quality.tooltip_text = "Lower = fewer damage numbers, hit sparks, glows and\ntorch lights / shadows, for slower computers and huge\nfights. Fights play the same."
	quality.item_selected.connect(func(index: int): GameSettings.set_value("graphics_quality", index))
	box.add_child(quality)

	var fps := CheckButton.new()
	fps.text = "Show FPS"
	fps.tooltip_text = "Frames per second in the top-right corner, with the\nslowest frame of the last half second and the enemy count."
	fps.button_pressed = GameSettings.show_fps
	fps.toggled.connect(func(on: bool): GameSettings.set_value("show_fps", on))
	box.add_child(fps)

	var dev := CheckButton.new()
	dev.text = "Developer stats"
	dev.tooltip_text = "A panel of timings and counts: script / physics time,\ndraw calls, nodes, memory, enemies, projectiles,\neffects, damage numbers, lights and sounds."
	dev.button_pressed = GameSettings.dev_stats
	dev.toggled.connect(func(on: bool): GameSettings.set_value("dev_stats", on))
	box.add_child(dev)

	_add_volume_slider(box, "Music", "music_volume")
	_add_volume_slider(box, "Sound effects", "sfx_volume")

	var touch_label := Label.new()
	touch_label.text = "Touch controls"
	box.add_child(touch_label)
	var touch := OptionButton.new()
	for name in GameSettings.TOUCH_NAMES:
		touch.add_item(name)
	touch.selected = GameSettings.touch_controls
	touch.tooltip_text = "On-screen joystick and buttons.\nAuto: on when the device has a touch screen."
	touch.item_selected.connect(func(index: int): GameSettings.set_value("touch_controls", index))
	box.add_child(touch)

	var auto_pickup := CheckButton.new()
	auto_pickup.text = "Auto pick up items"
	auto_pickup.tooltip_text = "On: walk over items to pick them up.\nOff: pick them up from the list next to you (or press F)."
	auto_pickup.button_pressed = GameSettings.auto_pickup
	auto_pickup.toggled.connect(func(on: bool): GameSettings.set_value("auto_pickup", on))
	box.add_child(auto_pickup)
	MenuHelpers.add_button(box, "Back", close)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	closed.emit()
	queue_free()


func _on_fullscreen_toggled(on: bool) -> void:
	GameSettings.set_value("fullscreen", on)


## setting: "music_volume" or "sfx_volume" (see GameSettings).
func _add_volume_slider(box: VBoxContainer, text: String, setting: String) -> void:
	var label := Label.new()
	label.text = text
	box.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = GameSettings.get_value(setting)
	slider.value_changed.connect(func(value: float): GameSettings.set_value(setting, value))
	box.add_child(slider)
