extends Control
class_name RunEndScreen
## Shown when the run ends: "You Died" or "Victory".

var victory := false
var level_reached: int = 1
var hero_name := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Sfx.play("victory" if victory else "defeat", -2.0)
	var box := MenuHelpers.build_centered_menu(self, "Victory!" if victory else "You Died")
	var info := Label.new()
	info.text = "Reached level %d on floor %d" % [level_reached, RunState.get_floor()]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	var earned := Ascension.coins_for_run(RunState.get_floor(), level_reached, victory)
	Ascension.add_coins(earned, hero_name)
	var coins := Label.new()
	coins.text = "+%d %s ascension coins  (%d total)" % [earned, hero_name, Ascension.coins]
	coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coins.modulate = Color(1.0, 0.85, 0.45)
	box.add_child(coins)
	MenuHelpers.add_button(box, "Ascension Tree", func(): add_child(AscensionMenu.create(hero_name)))
	MenuHelpers.add_button(box, "New Run", func():
		SceneTransition.change_scene(RunState.HUB_SCENE, RunState.end_run))
	MenuHelpers.add_button(box, "Main Menu", func():
		SceneTransition.change_scene(RunState.MAIN_MENU_SCENE, RunState.end_run))
