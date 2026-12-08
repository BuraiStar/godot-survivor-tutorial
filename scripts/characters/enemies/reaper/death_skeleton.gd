extends Enemy
class_name DeathSkeleton
## Summoned by the Reaper (two at a time): runs at you, and once within
## FUSE_DISTANCE it starts beeping (flashing red, faster and faster, a red
## circle growing under it) and FUSE_TIME seconds later blows up in green
## death fire. Run from it, kill it first, or tank the blast. It keeps
## chasing while it beeps.

const FUSE_DISTANCE := 50.0
const FUSE_TIME := 2.0
const BLAST_RADIUS := 42.0
## Before the damage multiplier (the Reaper passes his on).
const BLAST_DAMAGE := 8.0
const BLAST_SHEET := "res://assets/vfx/death_skull_blast.json"
const TINT := Color(0.55, 1.0, 0.6)
const BEEP_SOUND := preload("res://assets/audio/click5.ogg")

## Seconds since it started beeping (-1 = not yet).
var _fuse := -1.0
var _next_beep := 0.0


func _init() -> void:
	super()
	character_name = "Death Skeleton"
	max_health = 6.0
	move_speed = 80.0
	exp_reward = 2.0
	texture = preload("res://assets/characters/skeleton.png")  # fallback
	sheet_json = "res://assets/characters/enemies/skeleton.json"


func _ready() -> void:
	super()
	if sprite != null:
		sprite.modulate = TINT


func is_beeping() -> bool:
	return _fuse >= 0.0


func character_update(delta: float) -> void:
	super(delta)
	var player := get_chase_target()
	if _fuse < 0.0:
		if player != null and global_position.distance_to(player.global_position) <= FUSE_DISTANCE:
			_fuse = 0.0
			_next_beep = 0.0
		return
	_fuse += delta
	if _fuse >= _next_beep:
		_beep()
		# Beeps speed up as the blast nears: every 0.4s down to every 0.1s.
		_next_beep = _fuse + lerpf(0.4, 0.1, _fuse / FUSE_TIME)
	queue_redraw()
	if _fuse >= FUSE_TIME:
		_explode()


func _beep() -> void:
	if sprite != null:
		sprite.modulate = Color(3.0, 0.4, 0.3)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", TINT, 0.08)
	var sound := AudioStreamPlayer2D.new()
	sound.stream = BEEP_SOUND
	sound.bus = "sfx"
	sound.pitch_scale = 2.2
	sound.volume_db = -4.0
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


func _explode() -> void:
	var world := get_parent()
	if world != null:
		var burst := HeroAnimator.sheet_frames(BLAST_SHEET)
		VfxBurst.spawn(world, global_position, burst["frames"], 14.0, BLAST_RADIUS * 2.0 / 50.0)
		Lighting.flash(world, global_position, DeathFlame.COLOUR, BLAST_RADIUS * 3.0, 0.4)
	for target in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
		if global_position.distance_to(target.global_position) <= BLAST_RADIUS:
			target.take_damage(BLAST_DAMAGE * damage_multiplier, SkillTags.Tag.CHAOS)
	# Blew itself up: no experience or loot.
	health = 0.0
	died.emit()
	queue_free()


## The warning circle: where the blast will reach, filling as the fuse burns.
func _draw() -> void:
	if _fuse < 0.0:
		return
	var red := Telegraph.COLOUR
	draw_circle(Vector2.ZERO, BLAST_RADIUS, Color(red, 0.12))
	draw_circle(Vector2.ZERO, BLAST_RADIUS * clampf(_fuse / FUSE_TIME, 0.0, 1.0), Color(red, 0.3))
	draw_arc(Vector2.ZERO, BLAST_RADIUS, 0.0, TAU, 32, Color(red, 0.85), 1.5)


func _flash() -> void:
	if sprite == null or health <= 0.0:
		return
	sprite.modulate = Color(3, 3, 3)
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", TINT, 0.15)


## Summons drop nothing.
func _drop_loot() -> void:
	pass


func _drop_gold() -> void:
	pass
