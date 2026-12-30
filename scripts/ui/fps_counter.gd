extends CanvasLayer
class_name FpsCounter
## A small readout in the top-right corner (Options: "Show FPS"):
##   "60 fps  worst 18 ms  142 enemies"
## fps over the last half second, the slowest frame in it (a stutter shows
## here even when the average looks fine) and how many enemies are alive.
## Lives on the Settings autoload, so it shows on every screen.
##
## detailed (Options: "Developer stats"): a bigger panel with where the
## frame's time goes and how much is alive (see _detail_text).

const UPDATE_TIME := 0.5
const GOOD := Color(0.6, 1.0, 0.6)
const OK := Color(1.0, 0.9, 0.45)
const BAD := Color(1.0, 0.45, 0.4)

var _label: Label
var detailed := false:
	set(value):
		detailed = value
		if _label != null:
			_layout()
var _time := 0.0
var _frames := 0
var _worst := 0.0


func _ready() -> void:
	layer = 128  # over every menu and fade
	process_mode = Node.PROCESS_MODE_ALWAYS  # also while paused
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.anchor_left = 1.0
	_label.anchor_right = 1.0
	_label.offset_left = -200
	_label.offset_right = -4
	_label.offset_top = 2
	add_child(_label)
	_layout()
	_label.text = "-- fps"


func _layout() -> void:
	_label.offset_bottom = _label.offset_top + (150 if detailed else 12)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP


func _process(delta: float) -> void:
	_time += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _time < UPDATE_TIME:
		return
	var fps := _frames / _time
	var enemies := get_tree().get_node_count_in_group("enemy")
	var text := "%d fps  worst %d ms" % [roundi(fps), roundi(_worst * 1000.0)]
	if enemies > 0 and not detailed:
		text += "  %d enemies" % enemies
	if detailed:
		text += "\n" + _detail_text(enemies)
	_label.text = text
	# Below the touch controls' menu bar while that's on.
	_label.offset_top = 29.0 if TouchControls.is_active() else 2.0
	_layout()
	_label.modulate = GOOD if fps >= 55.0 else (OK if fps >= 30.0 else BAD)
	_time = 0.0
	_frames = 0
	_worst = 0.0


## Developer stats: one fact per line.
func _detail_text(enemies: int) -> String:
	var lines: Array[String] = []
	lines.append("process %.1f ms  physics %.1f ms" % [
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	lines.append("draw calls %d  items drawn %d" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	lines.append("nodes %d  objects %d" % [
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT)])
	lines.append("memory %d MB  video %d MB" % [
		roundi(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])
	lines.append("enemies %d  projectiles %d" % [enemies, Projectile.alive])
	lines.append("effects %d/%d  flashes %d/%d  bolts %d/%d" % [
		VfxBurst.playing, VfxBurst.MAX_OPTIONAL, FxFlash.flashes_playing, FxFlash.max_flashes,
		FxFlash.bolts_playing, ChainLightning.MAX_BOLTS])
	lines.append("damage numbers %d/%d" % [DamageNumber.on_screen, DamageNumber.max_on_screen])
	lines.append("spell glows %d/%d  torch limit %d" % [Lighting.glows, Lighting.MAX_GLOWS, Lighting.MAX_TORCHES])
	lines.append("sounds %d/%d" % [Sfx._voices, Sfx.MAX_VOICES])
	lines.append("quality %s" % GameSettings.QUALITY_NAMES[GameSettings.graphics_quality])
	return "\n".join(lines)
