extends Control
class_name RunEndScreen
## Shown when the run ends: "You Died" or "Victory".

var victory := false
var level_reached: int = 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var box := MenuHelpers.build_centered_menu(self, "Victory!" if victory else "You Died")
	var info := Label.new()
	info.text = "Reached level %d on floor %d" % [level_reached, RunState.get_floor()]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	MenuHelpers.add_button(box, "New Run", func():
		SceneTransition.change_scene(RunState.HERO_SELECT_SCENE, RunState.end_run))
	MenuHelpers.add_button(box, "Main Menu", func():
		SceneTransition.change_scene(RunState.MAIN_MENU_SCENE, RunState.end_run))
