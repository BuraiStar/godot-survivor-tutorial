extends Control
class_name PowerupMenu
## Placeholder for permanent upgrades bought between runs. Esc or Back closes it.


func _ready() -> void:
	var box := MenuHelpers.build_centered_menu(self, "Powerups", 0.75)
	var info := Label.new()
	info.text = "Coming soon"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.modulate = Color(1, 1, 1, 0.6)
	box.add_child(info)
	MenuHelpers.add_button(box, "Back", queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		queue_free()
		get_viewport().set_input_as_handled()
