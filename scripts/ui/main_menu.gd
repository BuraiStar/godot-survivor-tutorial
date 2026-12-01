extends Control
## Title screen: Play, Options, Quit.

const GAME_TITLE := "Untitled Survivor"
const GAME_SCENE := "res://scenes/game.tscn"


func _ready() -> void:
	var box := MenuHelpers.build_centered_menu(self, GAME_TITLE, 1.0)
	MenuHelpers.add_button(box, "Play", func(): get_tree().change_scene_to_file(GAME_SCENE))
	MenuHelpers.add_button(box, "Options", _open_options)
	MenuHelpers.add_button(box, "Quit", func(): get_tree().quit())


func _open_options() -> void:
	add_child(OptionsMenu.new())
