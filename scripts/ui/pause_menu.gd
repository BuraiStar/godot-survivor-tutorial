extends Control
class_name PauseMenu
## Esc menu: Return, Options, Exit to Main Menu.

signal closed

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"

var _menu: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var box := MenuHelpers.build_centered_menu(self, "Paused")
	_menu = box.get_parent().get_parent()  # the panel, hidden while Options is open
	MenuHelpers.add_button(box, "Return", close)
	MenuHelpers.add_button(box, "Options", _open_options)
	MenuHelpers.add_button(box, "Exit to Main Menu", _exit_to_main_menu)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	closed.emit()
	queue_free()


func _open_options() -> void:
	var options := OptionsMenu.new()
	add_child(options)
	_menu.hide()
	options.closed.connect(_menu.show)


## Ends the run (the hero is lost) and goes back to the main menu.
func _exit_to_main_menu() -> void:
	SceneTransition.change_scene(MAIN_MENU_SCENE, RunState.end_run)
