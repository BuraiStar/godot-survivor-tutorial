extends CanvasLayer
## Autoload "SceneTransition": fade to black, change scene, fade back in.
## Use SceneTransition.change_scene(path) instead of change_scene_to_file().

const FADE_TIME := 0.3

var _rect: ColorRect
var _busy := false

## The new scene has fully faded in.
signal finished


func _ready() -> void:
	layer = 100  # above every other UI
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func is_busy() -> bool:
	return _busy


## before_change runs while the screen is black, right before the scene
## changes (e.g. to take the player out of the old scene).
func change_scene(path: String, before_change: Callable = Callable()) -> void:
	if _busy:
		return
	_busy = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP  # block clicks while fading

	var tween := create_tween()
	tween.tween_property(_rect, "color:a", 1.0, FADE_TIME)
	await tween.finished

	if before_change.is_valid():
		before_change.call()
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame

	tween = create_tween()
	tween.tween_property(_rect, "color:a", 0.0, FADE_TIME)
	await tween.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
	finished.emit()
