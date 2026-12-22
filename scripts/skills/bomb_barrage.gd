extends Weapon
class_name BombBarrage
## Skill gem (Ranger): she kneels and lobs a bomb arrow up; it comes down on
## the target and explodes, then FOLLOW_UPS smaller blasts go off around it,
## turned 45 degrees from the way she shot: fired to the right they form an
## X, fired diagonally a + (cross). Fire damage. Needs a bow; uses its damage.

## Seconds from the shot to the first blast, and from it to the others.
const FLIGHT := 0.35
const FOLLOW_DELAY := 0.25
const FOLLOW_UPS := 4
const BASE_RADIUS := 32.0
## The follow-up blasts: how far out (x the main radius), how big, how strong.
const FOLLOW_DISTANCE := 0.85
const FOLLOW_SIZE := 0.75
const FOLLOW_DAMAGE := 0.6
const SHEETS: Array[String] = [
	"res://assets/vfx/explosion_a.json",
	"res://assets/vfx/explosion_b.json",
	"res://assets/vfx/explosion_c.json",
]


func _init() -> void:
	weapon_name = "Bomb Barrage"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.AREA, SkillTags.Tag.BOW, SkillTags.Tag.FIRE, SkillTags.Tag.AERIAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.2
	weapon_speed_multiplier = 0.3
	attack_type = AttackType.RANGED
	attack_range = 220.0
	mana_cost = 8.0
	cast_animation = "volley_k4"


func get_radius() -> float:
	return BASE_RADIUS * get_attack_size()


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	var radius := get_radius()
	var direction := at - wielder.global_position
	if direction.length() < 1.0:
		direction = Vector2.RIGHT
	var shots := SkyShots.spawn(world, at, SkyShots.Kind.BOMB)
	shots.add_shot(Vector2.ZERO, FLIGHT)
	_blast(world, at, radius, FLIGHT, 1.0)
	for spot in follow_up_offsets(direction, radius):
		shots.add_shot(spot, FLIGHT + FOLLOW_DELAY)
		_blast(world, at + spot, radius * FOLLOW_SIZE, FLIGHT + FOLLOW_DELAY, FOLLOW_DAMAGE)


## Where the follow-up blasts go (from the first): 45 degrees off the shot's
## direction and every 90 degrees from there.
static func follow_up_offsets(direction: Vector2, radius: float) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for k in FOLLOW_UPS:
		var angle := direction.angle() + PI / 4.0 + k * TAU / FOLLOW_UPS
		spots.append(Vector2.from_angle(angle) * radius * FOLLOW_DISTANCE)
	return spots


func _blast(world: Node, at: Vector2, radius: float, delay: float, share: float) -> void:
	var blast := Explosion.new()
	blast.delay = delay
	blast.radius = radius
	blast.damage = get_damage() * share
	blast.crit = _last_roll_crit
	blast.elements = get_elements()
	blast.damage_type = get_main_damage_type()
	blast.target_groups = get_wielder().get_target_groups()
	blast.source = get_wielder()
	blast.skill = self
	blast.colour = Color(1.0, 0.6, 0.25)
	blast.chain_bounces = get_chain_bounces()
	blast.chain_damage_share = CHAIN_DAMAGE_SHARE
	blast.palette = get_palette()
	blast.burst_sheets = SHEETS
	blast.burst_scale = radius * 2.4 / 144.0
	blast.draw_shapes = false
	blast.position = at
	world.add_child(blast)
