extends Control
class_name DeathScreen
## Shown when the player dies: Try Again or Main Menu.

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"

var level_reached: int = 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var box := MenuHelpers.build_centered_menu(self, "You Died")
	var info := Label.new()
	info.text = "Reached level %d" % level_reached
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	MenuHelpers.add_button(box, "Try Again", func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	MenuHelpers.add_button(box, "Main Menu", func():
		get_tree().paused = false
		get_tree().change_scene_to_file(MAIN_MENU_SCENE))
