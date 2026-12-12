extends BaseCharacter
class_name Ally
## Something that fights for you: totems, statues, skeletons, the Reaper...
## In group "ally", so enemies attack it too (like your Mirror Clone).
## Walks through characters; walking minions are stopped by walls.
##
## How it moves (move_mode):
##   STILL          - never moves (totems, statues)
##   CHASE          - runs to the nearest enemy, else follows you (warriors)
##   KEEP_DISTANCE  - stays keep_distance from the nearest enemy (mages)
##   FOLLOW_OWNER   - stays next to you (priest)
## floating = true: flies over walls and rocks (Reaper).

enum Move { STILL, CHASE, KEEP_DISTANCE, FOLLOW_OWNER }

## How it looks if it has no sprite: "totem", "statue" or "" (sprite).
var look := ""
var owner_character: BaseCharacter
var move_mode := Move.STILL
var floating := false
var keep_distance := 90.0
## Minions don't wander further than this from you.
var leash := 170.0
## Its skills cost you this share of their mana (totems). 0 = free.
var mana_share := 0.0
## Seconds left (-1 = until killed).
var time_left := -1.0
var bar_colour := Color(0.4, 0.8, 1.0)
## Totems: damage multiplier while you stand within NEAR_RANGE (God Totem Emperor).
var near_owner_damage := 1.0
const NEAR_RANGE := 90.0
var _time := 0.0
## Walking minions pick an enemy they can actually reach in a straight line
## (no wall in between), re-checked every RETARGET_TIME seconds; otherwise
## they come back to you, following the arena's path around walls.
const RETARGET_TIME := 0.25
var _target: BaseCharacter
var _retarget_left := 0.0
## Stuck against a wall while chasing: go back to you for this long.
var _unstick_left := 0.0


func _init() -> void:
	character_name = "Ally"
	mana_regen = 0.0


func _ready() -> void:
	add_to_group("ally")
	collision_layer = 0
	collision_mask = 0 if (floating or move_mode == Move.STILL) else 1 << 0  # walls only
	super()


## A weapon/skill it uses on its own.
func give_weapon(weapon: Weapon) -> Weapon:
	add_child(weapon)
	return weapon


## Uses a skill gem with these supports (totems, statues).
func use_skill(gem: SkillGem, supports: Array[SupportGem]) -> Weapon:
	var weapon := gem.create_weapon_node()
	weapon.support_gems = supports
	return give_weapon(weapon)


## Copies your weapons so attack skills (Heavy Strike...) can use them.
func copy_weapons_from(character: BaseCharacter) -> void:
	for slot in [Equipment.Slot.MAIN_HAND, Equipment.Slot.OFF_HAND]:
		var item := character.equipment.get_item(slot)
		if item != null:
			equip_item(item.duplicate(), slot)
	for weapon in get_attack_weapons():
		weapon.auto_attack = false


func has_mana(amount: float) -> bool:
	if mana_share <= 0.0 or not is_instance_valid(owner_character):
		return true
	return owner_character.has_mana(amount * mana_share)


func spend_mana(amount: float) -> bool:
	if mana_share <= 0.0 or not is_instance_valid(owner_character):
		return true
	return owner_character.spend_mana(amount * mana_share)


func get_conditional_damage_multiplier(_weapon: Weapon) -> float:
	if near_owner_damage != 1.0 and is_instance_valid(owner_character) \
			and global_position.distance_to(owner_character.global_position) <= NEAR_RANGE:
		return near_owner_damage
	return 1.0


func nearest_enemy(max_distance: float = INF) -> BaseCharacter:
	var best: BaseCharacter = null
	var best_distance := max_distance
	for other in get_opponents():
		var distance := global_position.distance_to(other.global_position)
		if distance < best_distance:
			best = other
			best_distance = distance
	return best


## The closest enemy within max_distance with no wall between you and it.
func nearest_visible_enemy(max_distance: float) -> BaseCharacter:
	var arena := Arena.current
	var candidates: Array = []
	for other in get_opponents():
		var distance := global_position.distance_to(other.global_position)
		if distance <= max_distance:
			candidates.append([distance, other])
	candidates.sort_custom(func(a, b): return a[0] < b[0])
	for entry in candidates:
		if arena == null or floating or arena.has_line_of_sight(global_position, entry[1].global_position):
			return entry[1]
	return null


## Whether nothing blocks the way from here to point (always for floaters).
func can_see(point: Vector2) -> bool:
	return floating or Arena.current == null or Arena.current.has_line_of_sight(global_position, point)


func get_move_direction() -> Vector2:
	if move_mode == Move.STILL or not is_instance_valid(owner_character):
		return Vector2.ZERO
	var owner_pos := owner_character.global_position
	var to_owner := owner_pos - global_position
	# Too far from you, or stuck on a wall: come back first.
	if to_owner.length() > leash or _unstick_left > 0.0:
		return _towards_owner()
	if move_mode == Move.FOLLOW_OWNER:
		return _towards_owner() if to_owner.length() > 30.0 else Vector2.ZERO
	var enemy := _get_target()
	if enemy == null:
		return _towards_owner() if to_owner.length() > 40.0 else Vector2.ZERO
	var to_enemy := enemy.global_position - global_position
	if move_mode == Move.KEEP_DISTANCE:
		if to_enemy.length() < keep_distance * 0.75:
			return -to_enemy.normalized()
		if to_enemy.length() <= keep_distance:
			return Vector2.ZERO
	elif to_enemy.length() < 12.0:
		return Vector2.ZERO
	return to_enemy.normalized()


## Straight to you if nothing is in the way, else around the walls (the
## arena's flow field leads to the player).
func _towards_owner() -> Vector2:
	var owner_pos := owner_character.global_position
	if not can_see(owner_pos) and owner_character.is_in_group("player"):
		var around := Arena.current.get_flow_direction(global_position)
		if around != Vector2.ZERO:
			return around
	return global_position.direction_to(owner_pos)


## Faces the way it walks; standing, it turns to its target.
func get_facing_x() -> float:
	if velocity.length() < 5.0 and is_instance_valid(_target):
		return _target.global_position.x - global_position.x
	return velocity.x


func _get_target() -> BaseCharacter:
	if _retarget_left <= 0.0 or not is_instance_valid(_target) or _target.health <= 0.0:
		_retarget_left = RETARGET_TIME * randf_range(0.8, 1.2)
		_target = nearest_visible_enemy(leash + 60.0)
	return _target


func character_update(delta: float) -> void:
	_time += delta
	_retarget_left -= delta
	_unstick_left = maxf(_unstick_left - delta, 0.0)
	# Walking into a wall and barely moving: give up on that enemy for a bit.
	if not floating and move_mode != Move.STILL and get_slide_collision_count() > 0 \
			and get_real_velocity().length() < move_speed * 0.25 and _unstick_left <= 0.0:
		_unstick_left = 0.6
		_target = null
	if time_left > 0.0:
		time_left -= delta
		if time_left <= 0.0:
			die()
			return
	queue_redraw()


func die() -> void:
	health = 0.0
	died.emit()
	queue_free()


func _draw() -> void:
	match look:
		"totem":
			_draw_totem()
		"flame_totem":
			_draw_flame_totem()
		"statue":
			_draw_statue()
		"spirit":
			_draw_spirit()
	# Life bar.
	var width := 16.0
	var top := Vector2(-width / 2.0, -16 if look != "" else -12)
	draw_rect(Rect2(top, Vector2(width, 2)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(top, Vector2(width * health / maxf(max_health, 0.001), 2)), bar_colour)


## A carved wooden pole with a face.
func _draw_totem() -> void:
	draw_circle(Vector2(0, 7), 5.0, Color(0, 0, 0, 0.35))
	draw_rect(Rect2(-4, -12, 8, 19), Color(0.45, 0.3, 0.18))
	draw_rect(Rect2(-4, -12, 8, 19), Color(0.25, 0.15, 0.08), false, 1.0)
	draw_rect(Rect2(-6, -13, 12, 3), Color(0.6, 0.4, 0.2))
	draw_rect(Rect2(-2.5, -8, 1.5, 1.5), Color(1.0, 0.8, 0.3))
	draw_rect(Rect2(1, -8, 1.5, 1.5), Color(1.0, 0.8, 0.3))
	draw_rect(Rect2(-2, -4, 4, 1), Color(0.15, 0.08, 0.05))
	var glow := 0.5 + 0.5 * sin(_time * 4.0)
	draw_arc(Vector2(0, 6), 7.0, 0.0, TAU, 16, Color(1.0, 0.7, 0.3, 0.25 + 0.2 * glow), 1.0)


## A stone pillar with a burning brazier on top (Flame Totems).
func _draw_flame_totem() -> void:
	draw_circle(Vector2(0, 7), 5.5, Color(0, 0, 0, 0.35))
	draw_rect(Rect2(-4, -10, 8, 17), Color(0.42, 0.38, 0.36))
	draw_rect(Rect2(-4, -10, 8, 17), Color(0.2, 0.17, 0.16), false, 1.0)
	draw_rect(Rect2(-3, -3, 6, 1), Color(0.95, 0.45, 0.15))  # glowing carved band
	draw_rect(Rect2(-3, 2, 6, 1), Color(0.95, 0.45, 0.15))
	draw_rect(Rect2(-6, -13, 12, 3), Color(0.3, 0.26, 0.25))  # the bowl
	var flicker := sin(_time * 13.0) * 1.0
	var flicker2 := sin(_time * 9.0 + 1.3) * 1.0
	draw_colored_polygon(PackedVector2Array([Vector2(-5, -13), Vector2(5, -13), Vector2(1 + flicker2, -22 - flicker), Vector2(-1, -18)]),
		Color(1.0, 0.45, 0.12, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(-3, -13), Vector2(3, -13), Vector2(flicker * 0.5, -18 - flicker2)]),
		Color(1.0, 0.85, 0.4, 0.95))


## A small stone statue on a plinth.
func _draw_statue() -> void:
	draw_circle(Vector2(0, 8), 6.0, Color(0, 0, 0, 0.35))
	draw_rect(Rect2(-6, 3, 12, 5), Color(0.55, 0.53, 0.5))
	draw_rect(Rect2(-3, -8, 6, 11), Color(0.75, 0.73, 0.68))
	draw_circle(Vector2(0, -10), 3.0, Color(0.8, 0.78, 0.72))
	var glow := 0.5 + 0.5 * sin(_time * 3.0)
	draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 20, Color(0.7, 0.9, 1.0, 0.2 + 0.25 * glow), 1.0)


## A little fire spirit (Invoker's Forge Spirits).
func _draw_spirit() -> void:
	var flicker := sin(_time * 12.0) * 1.0
	draw_circle(Vector2(0, 7), 4.0, Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -2), 6.0 + flicker * 0.3, Color(1.0, 0.45, 0.1, 0.8))
	draw_circle(Vector2(0, -4), 3.5, Color(1.0, 0.85, 0.4))
	draw_colored_polygon(PackedVector2Array([Vector2(-4, -6), Vector2(0, -14 + flicker), Vector2(4, -6)]), Color(1.0, 0.6, 0.2, 0.8))
