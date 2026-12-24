extends Node
class_name HeroAnimator
## Plays a hero's sprite-sheet animations on its Sprite2D.
##
## Reads an Aseprite JSON export: frames + meta.frameTags (name, from, to).
## If the export is a single image holding a grid (one frame), the grid is
## cut with meta.cellSize (42x42 for the witch) in reading order.
##
## Tags used, by name or by name prefix plus a number (any count works):
##   idle     standing still (loops)
##   run      moving (loops); "walk" or "move" work too
##            (no idle? standing shows the first moving frame)
##   attackN  each time a skill attacks or casts (a random one)
##   summonN  summoning minions or Corpse Explosion (a random one)
##   deathN   dying (a random one, holds the last frame)
##   dash     dashing/blinking, and coming out of a portal into a room
## A tag with direction "reverse" plays from its last frame to its first.
##
## Per-tag options in the JSON:
##   "fps": N            play this animation at N frames a second
##   "blocksAttacks": true  no attacks or casts until it has finished
##   "release": N        cast animations: the frame (within the tag) the
##                       skill goes off on (see BaseCharacter.begin_cast)
##   "skip": [[a, b], ...]  sheet frames a..b are left out of the tag
##                       ("release" and the frame count go by what is left)
##   "fx": {...}         any extra data for the game (get_tag_data)
##
## Priority: an animation that is playing can only be cut off by one with a
## HIGHER priority; anything equal or lower is skipped until it finishes.
## Give a tag "priority": N in the JSON to change it; otherwise the default
## for its group is used (DEFAULT_PRIORITY). Death always wins.
##
## Interruptible: a tag with "interruptible": true can also be cut off by
## an animation of the SAME priority (or higher), so two attacks in a row
## play twice, the second restarting it. Lower priorities still can't.

## Default priorities by name (a tag "summon2" uses "summon"'s).
const DEFAULT_PRIORITY := {"attack": 10, "hurt": 15, "summon": 20, "dash": 30}
const ACTION_FPS := 14.0  ## attacks, summons and dashes play a bit faster

## A one-shot animation reached a new frame (0 = its first).
signal action_frame(tag: String, frame: int)
## A one-shot animation stopped: it played to the end (completed) or was
## cut off by another animation / death (not completed).
signal action_ended(tag: String, completed: bool)

var sprite: Sprite2D
## The art faces left, so the sprite flips when moving right.
var faces_left := true
var fps := 10.0

var _frames: Array[Texture2D] = []
var _tags := {}  # name -> Vector2i(from, to)
var _interruptible := {}  # tag names marked "interruptible": true
var _tag_fps := {}  # tag name -> frames per second from the JSON
var _blocks := {}  # tag names with "blocksAttacks": true
var _priority := {}  # tag name -> priority from the JSON, if given
var _reversed := {}  # names of tags played backwards (direction "reverse")
var _holds := {}  # tags with "hold": true stay on their last frame (see stop_action)
var _frame_lists := {}  # tags with "skip": tag name -> sheet frames it plays
var _tag_data := {}  # tag name -> the tag's whole JSON entry (release, fx, ...)
## When set, this tag loops instead of idle/walk (e.g. the Reaper without
## his scythe floats with "idle_empty").
var base_override := ""
var _current := ""
var _frame := 0
var _time := 0.0
var _one_shot := false
var _action_fps := 10.0
var _dead := false


static var _frame_cache := {}  # "path|tag" -> {"frames": [...], "fps": float}


## The frames of one tag of a sheet (empty tag = its first tag) and their
## speed, loaded once and cached. For effects and projectiles.
static func sheet_frames(json_path: String, tag: String = "") -> Dictionary:
	var key := json_path + "|" + tag
	if not _frame_cache.has(key):
		var result := {"frames": [] as Array[Texture2D], "fps": 10.0}
		var sheet := load_from(json_path)
		if sheet != null:
			var name_ := tag
			if name_ == "" and not sheet._tags.is_empty():
				name_ = sheet._tags.keys()[0]
			result["frames"] = sheet.get_frames(name_) if name_ != "" else sheet._frames
			result["fps"] = sheet.fps
			sheet.free()
		_frame_cache[key] = result
	return _frame_cache[key]


## Loads the animations from an Aseprite JSON (with the sheet next to it).
## Sheets already read: path -> a loaded animator whose frames and tags
## new ones share (an enemy wave used to read and parse the JSON and cut
## new frame textures for every single monster).
static var _sheet_cache := {}


static func load_from(json_path: String) -> HeroAnimator:
	var template: HeroAnimator = _sheet_cache.get(json_path)
	if template == null:
		template = _read_sheet(json_path)
		if template == null:
			return null
		_sheet_cache[json_path] = template
	var animator := HeroAnimator.new()
	animator.faces_left = template.faces_left
	animator.fps = template.fps
	# Shared, read-only after loading.
	animator._frames = template._frames
	animator._tags = template._tags
	animator._interruptible = template._interruptible
	animator._tag_fps = template._tag_fps
	animator._blocks = template._blocks
	animator._priority = template._priority
	animator._reversed = template._reversed
	animator._holds = template._holds
	animator._frame_lists = template._frame_lists
	animator._tag_data = template._tag_data
	return animator


static func _read_sheet(json_path: String) -> HeroAnimator:
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		return null
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return null
	var meta: Dictionary = data.get("meta", {})
	var sheet: Texture2D = load(json_path.get_base_dir().path_join(meta.get("image", "")))
	if sheet == null:
		return null
	var animator := HeroAnimator.new()
	var rects: Array[Rect2] = []
	var frames = data.get("frames", {})
	var list: Array = frames.values() if frames is Dictionary else frames
	if list.size() > 1:
		for f in list:
			var r: Dictionary = f["frame"]
			rects.append(Rect2(r["x"], r["y"], r["w"], r["h"]))
		if list.size() > 0 and list[0].has("duration"):
			animator.fps = 1000.0 / float(list[0]["duration"])
	else:
		var cell: Dictionary = meta.get("cellSize", {"w": 42, "h": 42})
		var size := sheet.get_size()
		for y in int(size.y / cell["h"]):
			for x in int(size.x / cell["w"]):
				rects.append(Rect2(x * cell["w"], y * cell["h"], cell["w"], cell["h"]))
		if list.size() == 1 and list[0].has("duration"):
			animator.fps = 1000.0 / float(list[0]["duration"])
	for rect in rects:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = rect
		animator._frames.append(atlas)
	animator.faces_left = bool(meta.get("facesLeft", true))
	for tag in meta.get("frameTags", []):
		animator._tags[tag["name"]] = Vector2i(int(tag["from"]), int(tag["to"]))
		if tag.has("skip"):
			# Sheet frames left out of the tag (e.g. a held pose that drags on).
			var kept: Array[int] = []
			for i in range(int(tag["from"]), int(tag["to"]) + 1):
				var skipped := false
				for span in tag["skip"]:
					skipped = skipped or (i >= int(span[0]) and i <= int(span[1]))
				if not skipped:
					kept.append(i)
			animator._frame_lists[tag["name"]] = kept
		animator._tag_data[tag["name"]] = tag
		if tag.get("interruptible", false):
			animator._interruptible[tag["name"]] = true
		if tag.has("fps"):
			animator._tag_fps[tag["name"]] = float(tag["fps"])
		if tag.get("blocksAttacks", false):
			animator._blocks[tag["name"]] = true
		if tag.has("priority"):
			animator._priority[tag["name"]] = int(tag["priority"])
		if tag.get("hold", false):
			animator._holds[tag["name"]] = true
		if tag.get("direction", "forward") == "reverse":
			animator._reversed[tag["name"]] = true
	return animator


func attach(sprite_: Sprite2D) -> void:
	sprite = sprite_
	_switch(_base_tag(false), false)
	_apply()


## The looping animation for standing (false) or moving (true).
const MOVING_ORDER: Array[String] = ["run", "walk", "move", "idle"]
const STILL_ORDER: Array[String] = ["idle", "run", "walk", "move"]


func _base_tag(moving: bool) -> String:
	if base_override != "" and _tags.has(base_override):
		return base_override
	for tag in (MOVING_ORDER if moving else STILL_ORDER):
		if _tags.has(tag):
			return tag
	return ""


## All frames of one tag, in play order (projectiles use this).
func get_frames(tag: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	if not _tags.has(tag):
		return out
	for i in _length(tag):
		out.append(_frames[_sheet_index(tag, i)])
	return out


## The first idle frame (portraits).
func get_still() -> Texture2D:
	var tag: Vector2i = _tags.get(_base_tag(false), Vector2i.ZERO)
	return _frames[tag.x] if tag.x < _frames.size() else null


## A tag's JSON entry (e.g. its "release" frame and "fx" data); {} if none.
func get_tag_data(tag: String) -> Dictionary:
	return _tag_data.get(tag, {})


func has_animation(name_: String) -> bool:
	return not _variants(name_).is_empty()


## Plays name (or a random nameN variant) once, then returns to idle/run.
## fit_time > 0 speeds it up so it finishes within that many seconds.
## speed multiplies how fast it plays (2 = twice as fast; see
## Weapon.get_animation_speed).
## force: cut off whatever is playing, whatever its priority, unless it
## holds attacks ("blocksAttacks": a dash or a cast) (skills that play out
## in full use it, so they never go off with the wrong animation).
func play_action(name_: String, fit_time: float = 0.0, speed: float = 1.0, force: bool = false) -> void:
	if _dead:
		return
	var options := _variants(name_)
	if options.is_empty():
		return
	var chosen: String = options.pick_random()
	# Only a higher priority cuts off the animation that is playing (or an
	# equal one, if the playing one is interruptible).
	if _one_shot:
		var new_priority := get_priority(chosen)
		var old_priority := get_priority(_current)
		var cuts := new_priority > old_priority \
			or (new_priority == old_priority and _interruptible.has(_current)) \
			or (force and not _blocks.has(_current))
		if not cuts:
			return
	_switch(chosen, true)
	var length := _length(chosen)
	_action_fps = _tag_fps.get(chosen, ACTION_FPS) * speed
	if fit_time > 0.0:
		_action_fps = maxf(_tag_fps.get(chosen, ACTION_FPS) * speed, length / fit_time)
	_apply()


## How long an action animation takes to play once (seconds).
func get_duration(name_: String) -> float:
	var options := _variants(name_)
	if options.is_empty():
		return 0.0
	var tag: String = options[0]
	return _length(tag) / float(_tag_fps.get(tag, ACTION_FPS))


## Frames per second of the action playing.
func get_action_fps() -> float:
	return _action_fps


## Seconds until the action playing ends (0 while looping idle/walk).
func get_action_time_left() -> float:
	if not _one_shot or _dead or _holds.has(_current):
		return 0.0
	return maxf((_length(_current) - _frame) / _action_fps - _time, 0.0)


## True while an animation marked "blocksAttacks" is playing.
func is_blocking_attacks() -> bool:
	return _one_shot and _blocks.has(_current)


## A tag's priority: its own from the JSON, else its group's default.
func get_priority(tag: String) -> int:
	if _priority.has(tag):
		return _priority[tag]
	for group in DEFAULT_PRIORITY:
		if tag.begins_with(group):
			return DEFAULT_PRIORITY[group]
	return 0


func play_death() -> float:
	var options := _variants("death")
	if options.is_empty():
		return 0.0
	_dead = true
	var chosen: String = options.pick_random()
	_switch(chosen, true)
	_action_fps = fps
	_apply()
	return _length(chosen) / fps


## Ends the action playing (e.g. a held pose) and goes back to idle/walk.
func stop_action() -> void:
	if _one_shot and not _dead:
		_switch(_base_tag(false), false)
		_apply()


## The action playing (one-shot), or "" while looping idle/walk.
func get_action() -> String:
	return _current if _one_shot else ""


func is_dead() -> bool:
	return _dead


## Called every physics frame by the character.
## facing_x: which way to face (sign), 0 = keep facing the same way.
func update(delta: float, velocity: Vector2, facing_x: float = NAN) -> void:
	if sprite == null:
		return
	if is_nan(facing_x):
		facing_x = velocity.x
	if absf(facing_x) > 0.1 and not _dead:
		sprite.flip_h = (facing_x > 0.0) if faces_left else (facing_x < 0.0)
	var moving := velocity.length() > 5.0
	if not _one_shot:
		var wanted := _base_tag(moving)
		if wanted != _current and wanted != "":
			_switch(wanted, false)
	# Standing still with no idle animation: hold the first moving frame.
	var hold := not _one_shot and not moving and not _tags.has("idle")
	_time = 0.0 if hold else _time + delta
	if hold:
		_frame = 0
	# Loops (idle/run) play at their tag's own fps when the sheet gives one.
	var step := 1.0 / (_action_fps if _one_shot else float(_tag_fps.get(_current, fps)))
	while _time >= step:
		_time -= step
		_frame += 1
		if _frame >= _length(_current):
			if _dead:
				_frame = _length(_current) - 1
			elif _one_shot and _holds.has(_current):
				_frame = _length(_current) - 1  # hold the pose until told otherwise
			elif _one_shot:
				var finished := _current
				_one_shot = false
				_switch(_base_tag(moving), false)
				action_ended.emit(finished, true)
			else:
				_frame = 0
		elif _one_shot:
			action_frame.emit(_current, _frame)
	_apply()


func _variants(name_: String) -> Array:
	var found := []
	for tag in _tags:
		if tag == name_ or (tag.begins_with(name_) and tag.substr(name_.length()).is_valid_int()):
			found.append(tag)
	return found


func _length(tag: String) -> int:
	if _frame_lists.has(tag):
		return _frame_lists[tag].size()
	var range_: Vector2i = _tags.get(tag, Vector2i.ZERO)
	return range_.y - range_.x + 1


func _switch(tag: String, one_shot: bool) -> void:
	var cut := _one_shot and _current != ""
	var old := _current
	_current = tag
	_frame = 0
	_time = 0.0
	_one_shot = one_shot
	if cut:
		action_ended.emit(old, false)
	if one_shot:
		action_frame.emit(tag, 0)


func _apply() -> void:
	if sprite == null or not _tags.has(_current):
		return
	var index := _sheet_index(_current, _frame)
	if index < _frames.size() and sprite.texture != _frames[index]:
		sprite.texture = _frames[index]  # (only when the frame changes)


## The sheet frame shown at step i of a tag (after any "skip").
func _sheet_index(tag: String, i: int) -> int:
	var n := _length(tag)
	var step := (n - 1 - i) if _reversed.has(tag) else i
	if _frame_lists.has(tag):
		return _frame_lists[tag][step]
	return _tags[tag].x + step
