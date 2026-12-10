extends BaseCharacter
class_name AncestralClone
## Ancestral Slam's clone: a red, ghostly copy of the hero that appears
## next to them, uses the same skill once on another enemy, then melts into
## the floor (a puddle of red goo with a glowing core). Nothing can target
## or hit it. Its hits deal damage_share of the hero's damage.

const MELT := preload("res://assets/shaders/pixel_melt.gdshader")
## Seconds the body takes to melt into the floor.
const MELT_TIME := 0.9
## Gives up and melts if the attack somehow hasn't ended by then.
const MAX_LIFE := 4.0
## How far from the hero (towards its target) it appears.
const SPAWN_DISTANCE := 16.0
## His feet are this many art pixels under the sheet cell's centre.
const FEET_BELOW_CENTRE := 18.0
const TINT := Color(1.35, 0.62, 0.55, 0.85)  # ghostly ancestral red

var _weapon: Weapon
var _target: WeakRef
var _age := 0.0
var _started := false
var _melt := -1.0  # 0..1 while melting, -1 before


func _init() -> void:
	character_name = "Ancestral Clone"
	mana_regen = 0.0


func _ready() -> void:
	collision_layer = 0  # nothing bumps into it or hits it
	collision_mask = 0
	untargetable_time = INF  # never in anyone's target list
	super()


## Makes a clone of owner_ next to them that uses source's skill on target.
## Called ANCESTRAL_DELAY after the hero's own attack started.
static func summon(owner_: BaseCharacter, source: Weapon, target: BaseCharacter, damage_share: float) -> void:
	if not is_instance_valid(owner_) or owner_.health <= 0.0 or owner_.get_parent() == null \
			or not is_instance_valid(source) or not is_instance_valid(target) or target.health <= 0.0:
		return
	var gem := source.get_meta("gem") as SkillGem if source.has_meta("gem") else null
	if gem == null:
		return
	var clone := AncestralClone.new()
	var towards := owner_.global_position.direction_to(target.global_position)
	var spot := owner_.global_position + towards * SPAWN_DISTANCE
	if Arena.current != null:
		spot = Arena.current.find_open_spot(spot, 7.0)
	clone.position = spot
	owner_.get_parent().add_child(clone)
	clone._copy_from(owner_, damage_share)
	clone._attack_with(gem, source.support_gems, target)


func _copy_from(owner_: BaseCharacter, damage_share: float) -> void:
	for slot in [Equipment.Slot.MAIN_HAND, Equipment.Slot.OFF_HAND]:
		var item := owner_.equipment.get_item(slot)
		if item != null:
			equip_item(item.duplicate(), slot)  # same weapon, same weapon damage
	for weapon in get_attack_weapons():
		weapon.auto_attack = false
	max_health = owner_.max_health
	health = max_health
	damage_multiplier = owner_.damage_multiplier * damage_share
	tag_damage_bonus = owner_.tag_damage_bonus.duplicate()
	attack_speed_multiplier = owner_.attack_speed_multiplier
	crit_chance_bonus = owner_.crit_chance_bonus
	attack_range_multiplier = owner_.attack_range_multiplier
	attack_size_multiplier = owner_.attack_size_multiplier
	if owner_.sprite != null:
		sprite = Sprite2D.new()
		sprite.texture = owner_.sprite.texture
		sprite.scale = owner_.sprite.scale
		sprite.flip_h = owner_.sprite.flip_h
		sprite.modulate = TINT
		add_child(sprite)
		var anim := HeroSprites.make_animator(owner_.character_name)
		if anim != null:
			anim.name = "Animator"
			add_child(anim)
			animator = anim
			anim.attach(sprite)


## Uses the skill once on target (the same way the hero's weapon would).
func _attack_with(gem: SkillGem, supports: Array[SupportGem], target: BaseCharacter) -> void:
	_weapon = gem.create_weapon_node()
	# Its own copy of the supports, minus Ancestral Slam (no clones of clones).
	var kept: Array[SupportGem] = []
	for support in supports:
		if support.ancestral_damage <= 0.0:
			kept.append(support)
	_weapon.support_gems = kept
	_weapon.auto_attack = false  # it attacks once, below, and never again
	add_child(_weapon)
	_weapon.update_palette()
	_target = weakref(target)
	_started = true
	if _weapon.cast_animation != "" and can_cast(_weapon.cast_animation):
		begin_cast(_weapon, target)
	else:
		_weapon.attack(target)
		on_skill_used(_weapon, target)


## Clones don't use mana.
func has_mana(_amount: float) -> bool:
	return true


func spend_mana(_amount: float) -> bool:
	return true


## Faces its target, and never turns round after its slam: it keeps the
## way it leapt (its facing lock) until it has melted away.
func get_facing_x() -> float:
	if _facing_lock != 0.0:
		return _facing_lock
	if is_casting() or is_leaping() or is_playing_out():
		return super()
	var target: BaseCharacter = _target.get_ref() if _target != null else null
	if is_instance_valid(target):
		return target.global_position.x - global_position.x
	return 0.0


func character_update(delta: float) -> void:
	_age += delta
	if _melt >= 0.0 or not _started:
		return
	var busy := is_leaping() or is_casting() or is_playing_out() \
		or (animator != null and animator.get_action() != "") \
		or (is_instance_valid(_weapon) and _weapon.is_busy())
	if (_age > 0.15 and not busy) or _age > MAX_LIFE:
		melt()


## Nothing can kill it; it only melts when its attack is done.
func take_damage(_amount: float, _type: int = 0, _crit: bool = false) -> void:
	pass


func die() -> void:
	melt()


## Sinks into the floor as red goo: the body sags down column by column
## while a goo puddle with a glowing core spreads under it.
func melt() -> void:
	if _melt >= 0.0:
		return
	_melt = 0.0
	set_physics_process(false)  # frozen in its last pose
	if is_instance_valid(_weapon):
		_weapon.queue_free()
	var feet := Vector2(0, 12)
	if sprite != null:
		var mat := ShaderMaterial.new()
		mat.shader = MELT
		if sprite.texture != null:
			var cell_h := sprite.texture.get_size().y
			mat.set_shader_parameter("cell_height", cell_h)
			mat.set_shader_parameter("feet_row", cell_h / 2.0 + FEET_BELOW_CENTRE)
			feet = sprite.position + Vector2(0, FEET_BELOW_CENTRE * sprite.scale.y)
		sprite.material = mat
	if _shadow != null:
		_shadow.visible = false
	var puddle := GooPuddle.new()
	# The puddle is fullest 30% into the melt (as the body gets small),
	# then shrinks away with it, gone when the melt ends.
	puddle.melt_time = MELT_TIME * 0.3
	puddle.fade_time = MELT_TIME * 0.7
	puddle.position = position + feet
	if get_parent() != null:
		get_parent().add_child(puddle)


func _process(delta: float) -> void:
	if _melt < 0.0:
		return
	_melt = minf(_melt + delta / MELT_TIME, 1.0)
	if sprite != null and sprite.material is ShaderMaterial:
		(sprite.material as ShaderMaterial).set_shader_parameter("progress", _melt)
	if _melt >= 1.0:
		queue_free()
