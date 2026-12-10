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


func _ready() -> void:
	load_from_disk()


static func load_from_disk() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		auto_pickup = config.get_value("gameplay", "auto_pickup", auto_pickup)
		weapon_attacks = config.get_value("gameplay", "weapon_attacks", weapon_attacks)
		music_volume = config.get_value("audio", "music", music_volume)
		sfx_volume = config.get_value("audio", "sfx", sfx_volume)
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
	return fullscreen


static func save() -> void:
	var config := ConfigFile.new()
	config.set_value("gameplay", "auto_pickup", auto_pickup)
	config.set_value("gameplay", "weapon_attacks", weapon_attacks)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	if fullscreen != null:
		config.set_value("display", "fullscreen", fullscreen)
	config.save(PATH)


static func apply(apply_window := true) -> void:
	_set_bus_volume("music", music_volume)
	_set_bus_volume("sfx", sfx_volume)
	if apply_window and fullscreen != null and DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)


static func _set_bus_volume(bus_name: String, volume: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus != -1:
		AudioServer.set_bus_volume_db(bus, linear_to_db(volume))
