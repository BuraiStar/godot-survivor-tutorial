class_name Sfx
## Plays the game's sound effects (assets/audio/sfx, made by
## tools/make_sfx.py). Sounds with variants (name_1, name_2, ...) pick one
## at random. Each sound has a minimum gap between plays, and only so many
## play at once, so a hundred enemies being hit doesn't become noise.
##
##   Sfx.play("coin")                       # not positioned (UI, pickups)
##   Sfx.play_at("imp_meteor", position)    # in the world: quieter far away
##   Sfx.skill(weapon)                      # the sound for a skill going off

const FOLDER := "res://assets/audio/sfx/"
static var MAX_VOICES := 28  # set by the Graphics quality option
## Seconds between two plays of the same sound, unless given.
const DEFAULT_GAP := 0.05
## Beyond this distance from the camera a world sound is silent.
const HEARING_RANGE := 700.0

## Skills that borrow another sound (minions' attacks, ascendancy skills).
const ALIASES := {
	"Phantom Dive": "imp_raven_peck",
	"Falcon Dash": "imp_falcon_dash",
	"Claw Swipe": "imp_cat_swipe",
	"Bear Slam": "imp_bear_slam",
	"Ethereal Summonings": "cast_summon_skeletons",
	"Summon Grand Magi Skeleton": "cast_summon_skeletons",
	"Summon Undead Priest": "cast_summon_skeletons",
	"Summon Reaper": "cast_summon_skeletons",
	"Reaper's Scythe": "cast_reap",
	"Ethereal Bolt": "cast_magic_bolt",
	"Spirit Flame": "cast_fireball",
	"Grand Magi Spells": "cast_arcane_shards",
	"Prayer": "gem_level_up",
	"Berserker's Wrath": "cast_earthen_roar",
	"Colossus": "cast_strength_of_toukohama",
	"Ancestral Totems": "cast_flame_totems",
	"Aura Statue": "cast_earth_wall",
}

## name -> Array[AudioStream] (empty = no such sound).
static var _streams := {}
## name -> time (ms) it last played.
static var _last := {}
static var _voices := 0
## Finished world-sound players kept for reuse (see play_at).
static var _idle_2d: Array[AudioStreamPlayer2D] = []
const MAX_IDLE := 32


## Back in the pool when its time is up even if "finished" never comes (no
## audio device, paused scene...), so voices can't leak. Each play has an id
## so an old timer can't cut short the player's next sound.
static func _release_later(player: AudioStreamPlayer2D) -> void:
	var id: int = player.get_meta("play_id", 0) + 1
	player.set_meta("play_id", id)
	var ref: WeakRef = weakref(player)
	player.get_tree().create_timer(player.stream.get_length() / player.pitch_scale + 0.2, true, false, true) \
			.timeout.connect(func():
				var node := ref.get_ref() as AudioStreamPlayer2D
				if node != null and node.get_meta("play_id", 0) == id and node.get_meta("busy", false):
					node.stop()
					_release_2d(node))


static func _release_2d(player: AudioStreamPlayer2D) -> void:
	if not is_instance_valid(player) or not player.get_meta("busy", false):
		return
	player.set_meta("busy", false)
	_voices -= 1
	if _idle_2d.size() < MAX_IDLE:
		_idle_2d.append(player)
	else:
		player.queue_free()


## The streams for a sound (its variants), loaded once.
static func get_streams(sound: String) -> Array:
	if not _streams.has(sound):
		var list: Array = []
		if ResourceLoader.exists(FOLDER + sound + ".ogg"):
			list.append(load(FOLDER + sound + ".ogg"))
		else:
			var i := 1
			while ResourceLoader.exists("%s%s_%d.ogg" % [FOLDER, sound, i]):
				list.append(load("%s%s_%d.ogg" % [FOLDER, sound, i]))
				i += 1
		_streams[sound] = list
	return _streams[sound]


static func has_sound(sound: String) -> bool:
	return not get_streams(sound).is_empty()


## Whether the sound may play now (not too soon after itself, voices left).
static func _can_play(sound: String, gap: float) -> bool:
	if _voices >= MAX_VOICES:
		return false
	var now := Time.get_ticks_msec()
	if now - int(_last.get(sound, -100000)) < int(gap * 1000.0):
		return false
	_last[sound] = now
	return true


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## A sound not placed in the world (menus, pickups, your own level-up).
static func play(sound: String, volume_db: float = 0.0, pitch_jitter: float = 0.04, gap: float = DEFAULT_GAP) -> void:
	var streams := get_streams(sound)
	var tree := _tree()
	if streams.is_empty() or tree == null or not _can_play(sound, gap):
		return
	var player := AudioStreamPlayer.new()
	player.stream = streams.pick_random()
	player.bus = "sfx"
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	_start(player, tree.root)


## A sound at a spot in the world: quieter the further it is from the camera.
static func play_at(sound: String, at: Vector2, volume_db: float = 0.0, pitch_jitter: float = 0.06,
		gap: float = DEFAULT_GAP) -> void:
	# Cheapest checks first: most hit sounds in a big fight stop here.
	if _voices >= MAX_VOICES or Time.get_ticks_msec() - int(_last.get(sound, -100000)) < int(gap * 1000.0):
		return
	var streams := get_streams(sound)
	var tree := _tree()
	if streams.is_empty() or tree == null or tree.current_scene == null:
		return
	var camera := tree.root.get_viewport().get_camera_2d()
	if camera != null and camera.get_screen_center_position().distance_to(at) > HEARING_RANGE:
		return
	if not _can_play(sound, gap):
		return
	var scene := tree.current_scene
	# A finished player from this scene is reused (no new node per sound).
	while not _idle_2d.is_empty():
		var idle: AudioStreamPlayer2D = _idle_2d.pop_back()
		if is_instance_valid(idle) and idle.get_parent() == scene and not idle.is_queued_for_deletion():
			idle.stream = streams.pick_random()
			idle.volume_db = volume_db
			idle.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
			idle.position = at
			_voices += 1
			idle.set_meta("busy", true)
			idle.play()
			_release_later(idle)
			return
	var player := AudioStreamPlayer2D.new()
	player.set_meta("pooled", true)
	player.stream = streams.pick_random()
	player.bus = "sfx"
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.max_distance = HEARING_RANGE
	player.attenuation = 0.7
	player.position = at
	_start(player, tree.current_scene)


static func _start(player: Node, parent: Node) -> void:
	_voices += 1
	if player.has_meta("pooled"):
		# World sounds go back in the pool when done instead of being freed.
		player.set_meta("busy", true)
		player.tree_exited.connect(func():
			if player.get_meta("busy", false):
				_voices -= 1)
		player.connect("finished", _release_2d.bind(player))
		parent.add_child(player)
		player.call("play")
		_release_later(player)
		return
	player.tree_exited.connect(func(): _voices -= 1)
	player.connect("finished", player.queue_free)
	parent.add_child(player)
	player.call("play")
	# Freed when its time is up even if "finished" never comes (no audio
	# device, paused scene...), so voices can't leak.
	var stream: AudioStream = player.get("stream")
	var pitch: float = player.get("pitch_scale")
	var ref: WeakRef = weakref(player)
	player.get_tree().create_timer(stream.get_length() / pitch + 0.2, true, false, true).timeout.connect(func():
		var node := ref.get_ref() as Node
		if node != null and not node.is_queued_for_deletion():
			node.queue_free())


## "Phantom Ravens" -> "cast_phantom_ravens".
static func skill_sound(weapon: Weapon) -> String:
	if ALIASES.has(weapon.weapon_name):
		return ALIASES[weapon.weapon_name]
	return "cast_" + weapon.weapon_name.to_lower().replace(" ", "_").replace("'", "")


## Bow skills that don't loose an arrow from the string (no twang).
const NO_TWANG := ["Boomerang Glaive"]


## The sound of a skill or weapon attack going off. Your own skills (and
## your clones', totems' and minions') get their own sound; a weapon with no
## skill sound gets a melee / spell one; monsters get a quiet swing or shot.
## Every bow shot also twangs one of 8 bow strings (bow_twang_1..8); the
## skill's own sound is its flavour on top (fire, frost, the arrow's whiz).
static func skill(weapon: Weapon) -> void:
	var wielder := weapon.get_wielder()
	if wielder == null or weapon.tags.has(SkillTags.Tag.AURA):
		return
	var at := wielder.global_position
	if wielder is Enemy:
		var ranged := weapon.attack_type != Weapon.AttackType.MELEE
		play_at("enemy_shot" if ranged else "enemy_attack", at, -12.0, 0.1, 0.12)
		return
	var volume := 0.0 if wielder.is_in_group("player") else -7.0
	var bow := weapon.tags.has(SkillTags.Tag.BOW) and not NO_TWANG.has(weapon.weapon_name)
	if bow:
		play_at("bow_twang", at, volume - 2.0, 0.03, 0.05)
	var sound := skill_sound(weapon)
	if not has_sound(sound):
		if bow:
			return  # a plain bow shot: the twang is the sound
		sound = "weapon_melee" if weapon.attack_type == Weapon.AttackType.MELEE else "weapon_spell"
		volume -= 4.0
	play_at(sound, at, volume - (7.0 if bow else 3.0), 0.05, 0.07)


## An enemy (or you) being hit: by damage type, plus a crunch for crits.
static func hit(target: BaseCharacter, damage_type: int, crit: bool) -> void:
	var sound := "hit_physical"
	match damage_type:
		SkillTags.Tag.FIRE:
			sound = "hit_fire"
		SkillTags.Tag.COLD:
			sound = "hit_cold"
		SkillTags.Tag.LIGHTNING:
			sound = "hit_lightning"
		SkillTags.Tag.CHAOS:
			sound = "hit_chaos"
	play_at(sound, target.global_position, -12.0, 0.1, 0.045)
	if crit:
		play_at("hit_crit", target.global_position, -8.0, 0.08, 0.08)


## A blast: by its damage type ("imp_explosion_fire" etc.).
static func explosion(at: Vector2, damage_type: int, volume_db: float = -4.0) -> void:
	var sound := "imp_explosion_physical"
	match damage_type:
		SkillTags.Tag.FIRE:
			sound = "imp_explosion_fire"
		SkillTags.Tag.COLD:
			sound = "imp_explosion_cold"
		SkillTags.Tag.LIGHTNING:
			sound = "imp_explosion_lightning"
		SkillTags.Tag.CHAOS:
			sound = "imp_explosion_chaos"
	play_at(sound, at, volume_db, 0.08, 0.06)
