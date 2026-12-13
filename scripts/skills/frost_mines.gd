extends Weapon
class_name FrostMines
## Skill gem (Ranger): she kneels and fires MINES_PER_CAST mines up; they
## drop out of the sky onto random spots around her and arm. When an enemy
## steps on one it bursts in a frost nova: cold damage (chills) around it.
## At most MAX_MINES lie around at once (the oldest goes); each lasts
## LIFETIME seconds.
## Needs a bow; uses its damage.

const MINES_PER_CAST := 3
const MAX_MINES := 9
const LIFETIME := 12.0
const TRIGGER_RADIUS := 12.0
const BASE_RADIUS := 42.0
## How far from her they land.
const MIN_DISTANCE := 35.0
const MAX_DISTANCE := 110.0

var _mines: Array[Node2D] = []


func _init() -> void:
	weapon_name = "Mines"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.AREA, SkillTags.Tag.BOW, SkillTags.Tag.COLD, SkillTags.Tag.DURATION, SkillTags.Tag.AERIAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.9
	weapon_speed_multiplier = 0.3
	attack_type = AttackType.RANGED
	attack_range = 180.0
	mana_cost = 7.0
	cast_animation = "volley_k4"


func get_radius() -> float:
	return BASE_RADIUS * get_attack_size()


func attack(_target: BaseCharacter) -> void:
	attack_at(Vector2.ZERO)


func attack_at(_at: Vector2) -> void:
	var wielder := get_wielder()
	_mines = _mines.filter(func(m): return is_instance_valid(m))
	for i in MINES_PER_CAST:
		while _mines.size() >= MAX_MINES:
			_mines.pop_front().queue_free()
		var spot := wielder.global_position \
				+ Vector2.from_angle(randf() * TAU) * randf_range(MIN_DISTANCE, MAX_DISTANCE)
		var mine := FrostMineNode.new()
		mine.skill = self
		mine.position = spot
		mine.flight_time = randf_range(0.45, 0.8)  # they come down one by one
		wielder.get_parent().add_child(mine)
		_mines.append(mine)


## A mine went off: a frost nova where it was.
func detonate(at: Vector2, world: Node) -> void:
	var wielder := get_wielder()
	if wielder == null:
		return
	var radius := get_radius()
	var palette := get_palette()
	IceFx.burst(world, FrostNova.NOVA_SHEET, at, radius * 2.0 / 96.0, palette)
	IceFx.frost_particles(world, at, radius, palette)
	Sfx.play_at("imp_explosion_cold", at, -4.0)
	Lighting.flash(world, at, IceFx.FROST, radius * 2.0, 0.3)
	for other in wielder.get_opponents():
		if other.global_position.distance_to(at) <= radius:
			hit(other, get_damage())


func _exit_tree() -> void:
	for mine in _mines:
		if is_instance_valid(mine):
			mine.queue_free()
	_mines.clear()
