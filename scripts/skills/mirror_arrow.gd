extends Weapon
class_name MirrorArrow
## Skill gem (Ranger), MODIFIABLE: its first support socket holds another
## skill gem. Every COOLDOWN seconds it summons a clone of you next to the
## nearest enemy's direction. The clone has CLONE_SHARE of your stats
## (life, damage, defences...), uses the held skill with this slot's other
## supports, and taunts: enemies go for whichever of you is closer.
## Does nothing on its own (no skill gem in the first socket = no clone).

const COOLDOWN := 15.0
const CLONE_SHARE := 0.15
const CLONE_DURATION := 8.0
## Each gem level makes the clone last this much longer (seconds).
const DURATION_PER_LEVEL := 0.3
## How far from you (towards the enemy) the clone appears.
const CLONE_DISTANCE := 30.0

var _clone: MirrorClone
var _anim_for: SkillGem  # the held gem cast_animation was last taken from


## She shoots the clone out with the held skill's animation (Arrow Barrage:
## the kneeling volley), and the clone appears on its release frame.
func tick(delta: float) -> void:
	var slot := _get_slot()
	var inner: SkillGem = slot.support_gems[0] as SkillGem if slot != null else null
	if inner != _anim_for:
		_anim_for = inner
		cast_animation = ""
		if inner != null:
			var held := inner.create_weapon_node()
			cast_animation = held.cast_animation
			held.free()
	super(delta)


## The target died during the cast: the clone goes towards the nearest enemy.
func attack_at(_at: Vector2) -> void:
	var enemy := find_target()
	if enemy != null:
		attack(enemy)


func _init() -> void:
	weapon_name = "Mirror Arrow"
	tags = [SkillTags.Tag.MODIFIABLE, SkillTags.Tag.MINION, SkillTags.Tag.DURATION, SkillTags.Tag.BOW]
	required_weapon_types = [Item.WeaponType.BOW]
	attack_type = AttackType.RANGED
	min_damage = 0.0
	max_damage = 0.0
	attack_range = 230.0  # summons when an enemy is this close
	mana_cost = 8.0


## Fixed cooldown: attack speed doesn't change it.
func get_attacks_per_second() -> float:
	return 1.0 / COOLDOWN


## The skill slot this Mirror Arrow is in.
func _get_slot() -> SkillSlot:
	for slot in get_wielder().skill_slots:
		if slot.weapon_node == self:
			return slot
	return null


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var slot := _get_slot()
	var inner: SkillGem = slot.support_gems[0] as SkillGem if slot != null else null
	if inner == null:
		return
	# Supports in the other sockets that work with the held skill.
	var supports: Array[SupportGem] = []
	for gem in support_gems:
		if gem.can_support(inner.get_tags()):
			supports.append(gem)

	if is_instance_valid(_clone):
		_clone.queue_free()  # one clone at a time
	_clone = MirrorClone.new()
	var direction := wielder.global_position.direction_to(target.global_position)
	_clone.position = _find_clone_spot(wielder.position, direction)
	wielder.get_parent().add_child(_clone)
	_clone.copy_from(wielder, CLONE_SHARE, get_clone_duration())
	# Minion supports (Minion Life, Minion Damage) in this slot.
	_clone.max_health *= _support_product("minion_life_multiplier")
	_clone.health = _clone.max_health
	_clone.damage_multiplier *= _support_product("minion_damage_multiplier")
	_clone.use_skill(inner, supports)


## In front of you towards the target, but never inside a wall or rock (or
## behind one): tries closer spots, then your own position.
static func _find_clone_spot(from: Vector2, direction: Vector2) -> Vector2:
	var arena := Arena.current
	for distance in [CLONE_DISTANCE, CLONE_DISTANCE * 0.6, CLONE_DISTANCE * 0.3]:
		var spot: Vector2 = from + direction * distance
		if arena == null or (arena.is_walkable(spot, 6.0) and arena.has_line_of_sight(from, spot)):
			return spot
	# Sideways, then on top of you.
	for angle in [PI / 2.0, -PI / 2.0, PI]:
		var spot: Vector2 = from + direction.rotated(angle) * CLONE_DISTANCE * 0.6
		if arena.is_walkable(spot, 6.0) and arena.has_line_of_sight(from, spot):
			return spot
	return from


func get_clone_duration() -> float:
	return CLONE_DURATION + DURATION_PER_LEVEL * (gem_level - 1)


func describe_gem_level() -> String:
	return "+%.1fs clone duration" % DURATION_PER_LEVEL


## For the skill panel: "Clone uses Burning Arrow, every 15s".
func describe(character: BaseCharacter) -> String:
	var slot := _get_slot()
	var inner: SkillGem = slot.support_gems[0] as SkillGem if slot != null else null
	var name_text := inner.item_name if inner != null else "(no skill gem)"
	var left := maxf(_cooldown_left, 0.0)
	var ready_text := "ready" if left <= 0.0 else "%ds" % ceili(left)
	return "   Clone (%d%%) uses %s. %ds cd: %s" % [
		roundi(CLONE_SHARE * 100), name_text, COOLDOWN, ready_text]
