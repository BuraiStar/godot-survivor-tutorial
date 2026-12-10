extends BaseCharacter
class_name MirrorClone
## A copy of the player made by Mirror Arrow. Stands still, uses one skill
## (with the player's weapons, so attack skills work), and has a share of the
## player's stats. Enemies treat it like the player (group "ally"), so it
## taunts the ones closer to it. Disappears after its duration or when killed.

const DISSOLVE := preload("res://assets/shaders/pixel_dissolve.gdshader")
## Seconds the clone takes to dissolve when it dies or runs out of time.
const FADE_TIME := 1.2

var time_left := 8.0
var _duration := 8.0
var _fade := -1.0  # 0..1 while dissolving, -1 before
var _face_x := 1.0  # which way it faces (sign of x): towards the nearest enemy


func _init() -> void:
	character_name = "Mirror Clone"
	mana_regen = 0.0


func _ready() -> void:
	add_to_group("ally")
	collision_layer = 0  # enemies walk through it like they do through you
	collision_mask = 0
	super()


## Takes share (0.15 = 15%) of the owner's stats and its weapons.
func copy_from(owner_: BaseCharacter, share: float, duration: float) -> void:
	_duration = duration
	time_left = duration
	# Same weapons, so attack skills use the same weapon damage.
	for slot in [Equipment.Slot.MAIN_HAND, Equipment.Slot.OFF_HAND]:
		var item := owner_.equipment.get_item(slot)
		if item != null:
			equip_item(item.duplicate(), slot)  # shallow: a deep copy would clone the weapon script
	for weapon in get_attack_weapons():
		weapon.auto_attack = false  # no basic attacks, only the skill

	max_health = owner_.max_health * share
	health = max_health
	max_energy_shield = owner_.max_energy_shield * share
	energy_shield = max_energy_shield
	defence = owner_.get_defence() * share
	evasion = owner_.get_evasion() * share
	spell_block = owner_.get_spell_block() * share
	damage_multiplier = owner_.damage_multiplier * share
	tag_damage_bonus = owner_.tag_damage_bonus.duplicate()
	# Speed, crit, range and size stay the same, so the skill behaves like yours.
	attack_speed_multiplier = owner_.attack_speed_multiplier
	crit_chance_bonus = owner_.crit_chance_bonus
	attack_range_multiplier = owner_.attack_range_multiplier
	attack_size_multiplier = owner_.attack_size_multiplier

	if owner_.sprite != null:
		sprite = Sprite2D.new()
		sprite.texture = owner_.sprite.texture
		sprite.scale = owner_.sprite.scale
		sprite.modulate = Color(0.6, 0.85, 1.3, 0.75)  # ghostly blue
		add_child(sprite)
		# Animated heroes: the clone idles, and plays the attack / cast
		# animations when it uses its skill, like the player does.
		var anim := HeroSprites.make_animator(owner_.character_name)
		if anim != null:
			anim.name = "Animator"
			add_child(anim)
			animator = anim
			anim.attach(sprite)
			_face_x = owner_.get_facing_x()


## The skill the clone casts, with the supports that fit it.
func use_skill(gem: SkillGem, supports: Array[SupportGem]) -> void:
	var weapon := gem.create_weapon_node()
	weapon.support_gems = supports
	add_child(weapon)


## Clones don't use mana.
func has_mana(_amount: float) -> bool:
	return true


func spend_mana(_amount: float) -> bool:
	return true


## Faces the nearest enemy (it stands still, so it never turns by walking).
func get_facing_x() -> float:
	if is_casting():
		return super()
	var best := INF
	for enemy in get_tree().get_nodes_in_group("enemy"):
		var d := global_position.distance_squared_to((enemy as Node2D).global_position)
		if d < best:
			best = d
			_face_x = (enemy as Node2D).global_position.x - global_position.x
	return _face_x


func character_update(delta: float) -> void:
	time_left -= delta
	queue_redraw()
	if time_left <= 0.0:
		fade_out()


func die() -> void:
	if _fade >= 0.0:
		return
	died.emit()
	fade_out()


func is_fading() -> bool:
	return _fade >= 0.0


## Dissolves from the feet up while green lights spiral away, then frees
## itself. It stops acting at once: no skill, no taunt, frozen in its pose.
func fade_out() -> void:
	if _fade >= 0.0:
		return
	_fade = 0.0
	remove_from_group("ally")
	for child in get_children():
		if child is Weapon:
			child.queue_free()
	set_physics_process(false)  # stops the animator too: it keeps its last frame
	if sprite != null:
		var mat := ShaderMaterial.new()
		mat.shader = DISSOLVE
		if sprite.texture != null:
			mat.set_shader_parameter("cell_height", sprite.texture.get_size().y)
		sprite.material = mat
	var lights := FairySpiral.new()
	lights.emit_time = FADE_TIME
	lights.position = position + Vector2(0, 10)  # from about the feet
	if get_parent() != null:
		get_parent().add_child(lights)
	queue_redraw()


func _process(delta: float) -> void:
	if _fade < 0.0:
		return
	_fade = minf(_fade + delta / FADE_TIME, 1.0)
	if sprite != null and sprite.material is ShaderMaterial:
		(sprite.material as ShaderMaterial).set_shader_parameter("progress", _fade)
	if _shadow != null:
		_shadow.modulate.a = 1.0 - _fade
	if _fade >= 1.0:
		queue_free()


## Life bar and time left above the clone.
func _draw() -> void:
	if _fade >= 0.0:
		return  # no bars while it dissolves
	var width := 16.0
	var top := Vector2(-width / 2.0, -12)
	draw_rect(Rect2(top, Vector2(width, 2)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(top, Vector2(width * health / maxf(max_health, 0.001), 2)), Color(0.4, 0.8, 1.0))
	draw_rect(Rect2(top + Vector2(0, 3), Vector2(width * time_left / _duration, 1)), Color(1, 1, 1, 0.6))
