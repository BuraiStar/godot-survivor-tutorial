extends Weapon
class_name ProjectileWeapon
## Weapon that fires projectile_count projectiles per attack, fanned out
## around the direction of the target. Used by bows and spells.

@export var projectile_speed: float = 300.0
## Angle between neighbouring projectiles when firing more than one.
@export var spread_degrees: float = 12.0
@export var projectile_color: Color = Color.WHITE
## Optional animated look: a sprite sheet JSON and the animation to loop
## (e.g. the skeleton's spinning bone). Empty = the plain line.
@export var projectile_sheet: String = ""
@export var projectile_animation: String = ""
## Or several looks: each cast picks one at random (Fireball's 3 fireballs).
@export var projectile_sheets: Array[String] = []
## Projectile art is drawn at this size (bone art is 24x24).
@export var projectile_sprite_scale: float = 0.5
## Animated effect where a projectile hits an enemy or a wall; each hit
## picks one at random (Fireball's 3 explosions). Empty = none.
@export var hit_effect_sheets: Array[String] = []
@export var hit_effect_scale: float = 0.5
## Times each projectile bounces to another enemy after hitting (Mirror Shot).
@export var ricochets: int = 0
## Above 0: the projectiles are spread evenly across this fixed cone however
## many there are (Barrage); more projectiles fill it in, it doesn't widen.
@export var cone_degrees: float = 0.0
## Where the next attack's projectiles start (Cyclone Shot's wind ball);
## INF = from the wielder.
var fire_origin := Vector2.INF


## The look for one cast: {"frames", "fps"} (frames empty = plain line).
func _pick_projectile_look() -> Dictionary:
	if not projectile_sheets.is_empty():
		return HeroAnimator.sheet_frames(projectile_sheets.pick_random())
	if projectile_sheet != "":
		return HeroAnimator.sheet_frames(projectile_sheet, projectile_animation)
	return {"frames": [], "fps": 10.0}


func _get_projectile_frames() -> Array[Texture2D]:
	return _pick_projectile_look()["frames"]


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var origin := wielder.global_position if fire_origin == Vector2.INF else fire_origin
	var base_direction := origin.direction_to(target.global_position)
	var count := maxi(get_projectile_count(), 1)

	for i in count:
		# Spread evenly around the aim direction, e.g. 3 arrows -> -12°, 0°, +12°
		var offset := (i - (count - 1) / 2.0) * spread_degrees
		if cone_degrees > 0.0:
			offset = 0.0 if count == 1 else -cone_degrees / 2.0 + cone_degrees * i / (count - 1)
		var projectile := Projectile.new()
		projectile.direction = base_direction.rotated(deg_to_rad(offset))
		projectile.speed = projectile_speed * (1.0 + support_sum("projectile_speed"))
		projectile.damage = get_damage()  # rolled per projectile
		projectile.crit = _last_roll_crit
		projectile.elements = get_elements()
		projectile.damage_type = get_main_damage_type()
		projectile.target_groups = wielder.get_target_groups()
		projectile.hit_radius = 8.0 * get_attack_size()
		projectile.scale = Vector2.ONE * get_attack_size()
		projectile.max_distance = get_attack_range() * 1.5
		projectile.color = projectile_color
		var look := _pick_projectile_look()
		if not look["frames"].is_empty():
			projectile.frames = look["frames"]
			projectile.frames_per_second = look["fps"]
			projectile.sprite_scale = projectile_sprite_scale
		projectile.hit_effect_sheets = hit_effect_sheets
		var impact := "imp_" + Sfx.skill_sound(self).trim_prefix("cast_")
		if Sfx.has_sound(impact):
			projectile.hit_sound = impact
		projectile.chain_bounces = get_chain_bounces()
		var palette := get_palette()
		if palette != null:
			projectile.palette = palette
			projectile.material = palette.get_material()
			projectile.color = palette.get_colour()  # its glow light
		projectile.chain_damage_share = CHAIN_DAMAGE_SHARE
		projectile.hit_effect_scale = hit_effect_scale * get_attack_size()
		projectile.source = wielder
		projectile.skill = self
		projectile.ricochets = ricochets + roundi(support_sum("ricochets"))
		projectile.ignite_chance = get_ignite_chance()
		projectile.ignite_dps = get_ignite_dps()
		# Pierce, Seeker, Explosive Tips supports.
		if projectile.pierce >= 0:
			projectile.pierce += roundi(support_sum("pierce"))
		projectile.homing += support_sum("homing")
		projectile.explode_radius = maxf(projectile.explode_radius, support_sum("explode"))
		projectile.skill_tags = tags
		_setup_projectile(projectile, i, count)
		wielder.modify_projectile(projectile, self)
		# Added next to the wielder (not as its child), so it doesn't move with it.
		wielder.get_parent().add_child(projectile)
		projectile.global_position = origin


## Skills change each projectile here before it flies (Guiding Arrow).
func _setup_projectile(_projectile: Projectile, _index: int, _count: int) -> void:
	pass
