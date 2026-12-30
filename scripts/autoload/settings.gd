extends Node
class_name GameSettings
## Options the player picks, saved on this computer (user://settings.cfg).
## The "Settings" autoload loads them when the game starts; read them
## anywhere with e.g. GameSettings.auto_pickup, change them with
## GameSettings.set_value() (applies and saves).

const PATH := "user://settings.cfg"

## Walk over items to pick them up (on by default). Off: use the pickup list / F key.
static var auto_pickup := true
## Your equipped weapons attack on their own (on by default). Off: only
## your skills attack (Skill Gems panel, "Weapon attacks" button).
static var weapon_attacks := true
## 0 to 1.
static var music_volume := 1.0
static var sfx_volume := 1.0
## null = not chosen yet (the project default is used).
static var fullscreen: Variant = null
## Graphics quality: 0 Low, 1 Medium, 2 High. Lower settings show fewer
## damage numbers, hit sparks, lightning bolts, spell glows and torch
## lights, play fewer sounds at once and drop torch shadows and embers,
## for slower computers and huge fights. The fights themselves don't change.
static var graphics_quality := 2
## FPS counter in the top-right corner (see FpsCounter). Off by default.
static var show_fps := false
## Developer stats: the FPS counter grows into a panel of timings and counts.
static var dev_stats := false
## On-screen touch controls (TouchControls): 0 Auto (on with a touch
## screen), 1 On, 2 Off.
static var touch_controls := 0
const TOUCH_NAMES := ["Auto", "On", "Off"]
static var torch_particles := true
const QUALITY_NAMES := ["Low", "Medium", "High"]
## Per quality: damage numbers, optional hit effects, lightning bolts,
## rings and flashes, spell glows, torches lit, sound voices.
const QUALITY := [
	{"numbers": 15, "vfx": 12, "bolts": 12, "flashes": 30, "glows": 0, "torches": 3, "voices": 14,
		"torch_shadows": false, "torch_particles": false},
	{"numbers": 35, "vfx": 28, "bolts": 28, "flashes": 70, "glows": 2, "torches": 5, "voices": 20,
		"torch_shadows": true, "torch_particles": true},
	{"numbers": 60, "vfx": 50, "bolts": 50, "flashes": 120, "glows": 3, "torches": 7, "voices": 28,
		"torch_shadows": true, "torch_particles": true},
]


func _ready() -> void:
	load_from_disk()


static func load_from_disk() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		auto_pickup = config.get_value("gameplay", "auto_pickup", auto_pickup)
		weapon_attacks = config.get_value("gameplay", "weapon_attacks", weapon_attacks)
		music_volume = config.get_value("audio", "music", music_volume)
		sfx_volume = config.get_value("audio", "sfx", sfx_volume)
		graphics_quality = clampi(config.get_value("display", "graphics_quality", graphics_quality), 0, 2)
		show_fps = config.get_value("display", "show_fps", show_fps)
		dev_stats = config.get_value("display", "dev_stats", dev_stats)
		touch_controls = clampi(config.get_value("gameplay", "touch_controls", touch_controls), 0, 2)
		if config.has_section_key("display", "fullscreen"):
			fullscreen = config.get_value("display", "fullscreen")
	# Run from the Godot editor: keep the editor's windowed debug mode so the
	# editor (and its Game tab speed controls) stays reachable. The saved
	# choice still applies in exported builds, or when toggled in Options.
	apply(not OS.has_feature("editor"))


## setting: "auto_pickup", "weapon_attacks", "music_volume", "sfx_volume" or "fullscreen".
static func set_value(setting: String, value: Variant) -> void:
	match setting:
		"auto_pickup":
			auto_pickup = value
		"weapon_attacks":
			weapon_attacks = value
		"music_volume":
			music_volume = value
		"sfx_volume":
			sfx_volume = value
		"fullscreen":
			fullscreen = value
		"graphics_quality":
			graphics_quality = clampi(value, 0, 2)
		"show_fps":
			show_fps = value
		"dev_stats":
			dev_stats = value
		"touch_controls":
			touch_controls = clampi(value, 0, 2)
	apply()
	save()


static func get_value(setting: String) -> Variant:
	match setting:
		"auto_pickup":
			return auto_pickup
		"weapon_attacks":
			return weapon_attacks
		"music_volume":
			return music_volume
		"sfx_volume":
			return sfx_volume
		"graphics_quality":
			return graphics_quality
		"show_fps":
			return show_fps
		"dev_stats":
			return dev_stats
		"touch_controls":
			return touch_controls
	return fullscreen


static func save() -> void:
	var config := ConfigFile.new()
	config.set_value("gameplay", "auto_pickup", auto_pickup)
	config.set_value("gameplay", "weapon_attacks", weapon_attacks)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.set_value("display", "graphics_quality", graphics_quality)
	config.set_value("display", "show_fps", show_fps)
	config.set_value("display", "dev_stats", dev_stats)
	config.set_value("gameplay", "touch_controls", touch_controls)
	if fullscreen != null:
		config.set_value("display", "fullscreen", fullscreen)
	config.save(PATH)


static func apply(apply_window := true) -> void:
	apply_quality()
	_apply_fps_counter()
	_set_bus_volume("music", music_volume)
	_set_bus_volume("sfx", sfx_volume)
	if apply_window and fullscreen != null and DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)


## Sets every effects budget for graphics_quality. Torch shadows and embers
## change from the next room on.
static func apply_quality() -> void:
	var q: Dictionary = QUALITY[graphics_quality]
	DamageNumber.max_on_screen = q["numbers"]
	VfxBurst.MAX_OPTIONAL = q["vfx"]
	ChainLightning.MAX_BOLTS = q["bolts"]
	FxFlash.max_flashes = q["flashes"]
	Lighting.MAX_GLOWS = q["glows"]
	Lighting.MAX_TORCHES = q["torches"]
	Lighting.MAX_TORCH_LIGHTS = q["torches"] + 3
	Lighting.torch_shadows = q["torch_shadows"]
	torch_particles = q["torch_particles"]
	Sfx.MAX_VOICES = q["voices"]


## Shows or hides the FPS counter (a child of the Settings autoload, so it
## stays on screen through every scene change).
static func _apply_fps_counter() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.get_node_or_null("Settings") if tree != null else null
	if host == null:
		return
	var counter := host.get_node_or_null("FpsCounter")
	var wanted := show_fps or dev_stats
	if wanted and counter == null:
		counter = FpsCounter.new()
		counter.name = "FpsCounter"
		host.add_child(counter)
	elif not wanted and counter != null:
		counter.queue_free()
		return
	if counter != null:
		counter.detailed = dev_stats


static func _set_bus_volume(bus_name: String, volume: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus != -1:
		AudioServer.set_bus_volume_db(bus, linear_to_db(volume))
