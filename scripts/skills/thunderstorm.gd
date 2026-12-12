extends ThunderingClouds
class_name Thunderstorm
## Skill gem (Witch): a storm cloud like Thundering Clouds, but its
## lightning isn't aimed: every STRIKE_INTERVAL seconds for DURATION
## seconds a bolt hits a random spot under the cloud and blasts everything
## within BLAST_RADIUS of it. Bigger storm, bigger strikes, less damage
## each. Can shock. Needs a wand or staff.

const STORM_RADIUS := 70.0
const BLAST_RADIUS := 32.0


func _init() -> void:
	super()
	weapon_name = "Thunderstorm"
	min_damage = 4.0
	max_damage = 8.0


func _setup_storm(storm: Storm) -> void:
	storm.aimed = false
	storm.area_radius = STORM_RADIUS
	storm.strike_radius = BLAST_RADIUS
