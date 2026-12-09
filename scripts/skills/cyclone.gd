extends Weapon
class_name Cyclone
## Skill gem (Barbarian): spin with your weapon, hitting every enemy around
## you once every HIT_INTERVAL seconds (a fixed rate, whatever the weapon's
## or your attack speed), paying the mana cost for each hit. It keeps
## spinning as long as an enemy is in range. Needs an axe, sword or mace;
## uses its damage.

const HIT_INTERVAL := 0.25
## Knockback (away from you): each hit knocks back with this chance x the
## enemy's own knockback chance (bosses never). Low, as it hits 4 times a
## second; short, so enemies stay close enough to keep spinning into.
const KNOCKBACK_CHANCE := 0.1
const KNOCKBACK_DISTANCE := 14.0


func _init() -> void:
	weapon_name = "Cyclone"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 0.5
	attacks_per_second = 1.0 / HIT_INTERVAL
	attack_type = AttackType.MELEE
	attack_range = 34.0
	mana_cost = 1.0


var _spin_left := 0.0
## The whirlwind drawn around you while spinning (loops; fades in and out).
const SPIN_SHEET := "res://assets/vfx/cyclone.json"
const FADE_TIME := 0.15
var _frames: Array = []
var _fps := 12.0
var _anim_time := 0.0
var _visible_amount := 0.0


## Always one hit every HIT_INTERVAL seconds.
func get_attacks_per_second() -> float:
	return 1.0 / HIT_INTERVAL


## Spin radius grows with attack size.
func get_attack_range() -> float:
	return super() * get_attack_size()


func attack(_target: BaseCharacter) -> void:
	var radius := get_attack_range()
	for other in get_wielder().get_opponents():
		if other.global_position.distance_to(global_position) <= radius:
			hit(other, get_damage())
			if other.health > 0.0:
				var away := global_position.direction_to(other.global_position)
				if away == Vector2.ZERO:
					away = Vector2.RIGHT.rotated(randf() * TAU)
				other.try_knockback(KNOCKBACK_CHANCE, away, KNOCKBACK_DISTANCE)
	_spin_left = 0.3


func tick(delta: float) -> void:
	super(delta)
	if _frames.is_empty():
		var look := HeroAnimator.sheet_frames(SPIN_SHEET)
		_frames = look["frames"]
		_fps = look["fps"]
		z_index = 1  # over the character, see-through


## The whirlwind fades every frame here, not in tick(): the wielder stops
## ticking its skills while it dashes or is dead, and the whirlwind must
## still go away then.
func _process(delta: float) -> void:
	_spin_left = maxf(_spin_left - delta, 0.0)
	var target_amount := 1.0 if _spin_left > 0.0 else 0.0
	var wielder := get_wielder()
	if wielder == null or wielder.health <= 0.0 or wielder.is_dashing():
		target_amount = 0.0
		_visible_amount = 0.0
		_spin_left = 0.0
	# Heroes with a spin animation (the barbarian): the whirlwind shows only
	# while he is actually spinning, and goes as soon as he stops.
	elif wielder.has_cast_animation("spin"):
		var spinning := wielder.animator.get_action() == "spin"
		target_amount = 1.0 if spinning else 0.0
		if not spinning:
			_visible_amount = 0.0
	var before := _visible_amount
	_visible_amount = move_toward(_visible_amount, target_amount, delta / FADE_TIME)
	if _visible_amount > 0.0:
		_anim_time += delta
	if _visible_amount > 0.0 or before > 0.0:
		queue_redraw()


func _draw() -> void:
	if _visible_amount <= 0.0 or _frames.is_empty():
		return
	# The whirlwind fills the spin's hit area (64 px canvas = its diameter).
	var frame: Texture2D = _frames[int(_anim_time * _fps) % _frames.size()]
	var size := Vector2.ONE * get_attack_range() * 2.0 * (0.85 + 0.15 * _visible_amount)
	draw_texture_rect(frame, Rect2(-size / 2.0, size), false, Color(1, 1, 1, 0.75 * _visible_amount))
