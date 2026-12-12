class_name SkillTags
## Tags describing what a skill or weapon is. Support gems use them to decide
## which skills they can link to (e.g. Multiple Projectiles needs PROJECTILE).

enum Tag {
	# What kind of skill
	ATTACK,       ## Uses attack speed; basic weapon attacks and attack skills
	SPELL,        ## Cast with mana; uses cast speed
	MELEE,        ## Hits things right next to you
	PROJECTILE,   ## Fires something that flies
	AREA,         ## Hits everything in an area
	AURA,         ## Always-on effect around you
	BUFF,         ## Makes you (or allies) stronger
	DURATION,     ## Lasts for a while
	MINION,       ## Summons helpers
	CHANNELLING,  ## Held down continuously
	MOVEMENT,     ## Moves you
	TRIGGER,      ## Fires automatically when something happens
	# Weapon / delivery
	STRIKE,       ## A single melee hit
	SLAM,         ## Hits the ground, area around the impact
	BOW,          ## Needs or is a bow
	# Damage types
	PHYSICAL,
	FIRE,
	COLD,
	LIGHTNING,
	CHAOS,
	# Special
	MODIFIABLE,   ## Its first support socket holds a skill gem that it uses (Mirror Arrow)
	AERIAL,       ## Shot up into the air to come down on the ground (Arrow Barrage, Mines)
}


## e.g. "Spell, Projectile, Fire"
static func to_text(tags: Array) -> String:
	var names: Array[String] = []
	for tag in tags:
		names.append(Tag.keys()[tag].capitalize())
	return ", ".join(names)
