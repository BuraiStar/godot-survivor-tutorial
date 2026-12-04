extends RefCounted
class_name Relic
## Relics: passive trinkets bought in shops (one of each). Some are silly
## (a dog bark on every hit), some are cosmetic (blood, confetti), some are
## useful (block a hit every 30s, a pet that fetches loot) and some are
## strong (more damage, exploding hits). Kept on BaseCharacter.relics.
##
## To add one: a row in ALL, then handle its id in the hooks below.

## id -> [name, description, base price, colour]
const ALL := {
	"bark": ["Squeaky Bone", "A dog barks every time you hit an enemy.\nWhy? Nobody knows.", 60, Color(0.85, 0.75, 0.55)],
	"chicken": ["Rubber Chicken", "Squeaks whenever you get hit.", 50, Color(1.0, 0.9, 0.3)],
	"gore": ["Vial of Gore", "Your hits splatter blood.", 70, Color(0.8, 0.1, 0.1)],
	"confetti": ["Party Popper", "Enemies you kill burst into confetti.", 70, Color(1.0, 0.5, 0.8)],
	"aegis": ["Aegis Shard", "Blocks one hit completely,\nonce every 30 seconds.", 200, Color(1.0, 0.85, 0.4)],
	"pet": ["Fetching Pup", "A little dog that runs to nearby\nitems and gold and picks them up.", 170, Color(0.75, 0.55, 0.35)],
	"fury": ["Berserker's Totem", "20% more damage.", 260, Color(0.9, 0.3, 0.2)],
	"volatile": ["Volatile Core", "Hits have a 15% chance to explode,\ndealing 60% of the hit to nearby enemies.", 230, Color(1.0, 0.55, 0.15)],
	"lucky": ["Lucky Coin", "+30% gold found.", 140, Color(1.0, 0.82, 0.3)],
}

const AEGIS_COOLDOWN := 30.0
const FURY_DAMAGE := 1.2
const VOLATILE_CHANCE := 0.15
const VOLATILE_DAMAGE := 0.6
const VOLATILE_RADIUS := 30.0
const LUCKY_GOLD := 0.3
## Sounds can't play more often than this (seconds), or auras would be noise.
const SOUND_GAP := 0.12

var id: String
## Aegis Shard: seconds until it can block again (0 = ready).
var cooldown_left := 0.0
var _sound_gap_left := 0.0

static var _sounds := {}


static func create(id_: String) -> Relic:
	var relic := Relic.new()
	relic.id = id_
	return relic


func get_display_name() -> String:
	return ALL[id][0]


func get_description() -> String:
	return ALL[id][1]


func get_colour() -> Color:
	return ALL[id][3]


static func get_base_price(id_: String) -> int:
	return ALL[id_][2]


## Shown on the relic's HUD icon tooltip.
func get_tooltip() -> String:
	var text := "%s\n%s" % [get_display_name(), get_description()]
	if id == "aegis":
		text += "\n" + ("Ready" if cooldown_left <= 0.0 else "Recharging: %ds" % ceili(cooldown_left))
	return text


# --- Hooks (called by BaseCharacter) ------------------------------------------

## Once, when you get it.
func on_gained(owner: BaseCharacter) -> void:
	match id:
		"fury":
			owner.damage_multiplier *= FURY_DAMAGE
		"lucky":
			owner.gold_find += LUCKY_GOLD
		"pet":
			var pet := FetchPet.new()
			pet.owner_character = owner
			owner.add_child(pet)
		"aegis":
			var ring := AegisRing.new()
			ring.relic = self
			owner.add_child(ring)


## You hit an enemy for damage.
func on_hit(owner: BaseCharacter, target: BaseCharacter, damage: float) -> void:
	var world := target.get_parent()
	if world == null:
		return
	match id:
		"bark":
			_play(owner, "bark")
		"gore":
			Splatter.spawn(world, target.global_position, Splatter.Kind.BLOOD)
		"confetti":
			if target.health <= 0.0:
				Splatter.spawn(world, target.global_position, Splatter.Kind.CONFETTI)
		"volatile":
			if randf() < VOLATILE_CHANCE:
				var blast := Explosion.new()
				blast.delay = 0.0
				blast.radius = VOLATILE_RADIUS
				blast.damage = damage * VOLATILE_DAMAGE
				blast.target_groups = owner.get_target_groups()  # enemies only
				blast.colour = get_colour()
				blast.damage_type = SkillTags.Tag.FIRE
				blast.position = target.position
				world.add_child.call_deferred(blast)


## You took a hit (it wasn't blocked).
func on_damaged(owner: BaseCharacter, _amount: float) -> void:
	if id == "chicken":
		_play(owner, "squeak")


## Return true to cancel the hit.
func try_block_hit(owner: BaseCharacter) -> bool:
	if id != "aegis" or cooldown_left > 0.0:
		return false
	cooldown_left = AEGIS_COOLDOWN
	if owner.get_parent() != null:
		DamageNumber.spawn_text(owner.get_parent(), owner.global_position, "Blocked!", get_colour(), 10)
	return true


func update(_owner: BaseCharacter, delta: float) -> void:
	cooldown_left = maxf(cooldown_left - delta, 0.0)
	_sound_gap_left = maxf(_sound_gap_left - delta, 0.0)


# --- Sounds (made in code, no audio files needed) -----------------------------

func _play(owner: BaseCharacter, sound: String) -> void:
	if _sound_gap_left > 0.0 or not owner.is_inside_tree():
		return
	_sound_gap_left = SOUND_GAP
	var player := AudioStreamPlayer.new()
	player.stream = get_sound(sound)
	player.bus = "sfx"
	player.volume_db = -6.0
	player.pitch_scale = randf_range(0.9, 1.1)
	owner.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


static func get_sound(sound: String) -> AudioStreamWAV:
	if not _sounds.has(sound):
		_sounds[sound] = _make_bark() if sound == "bark" else _make_squeak()
	return _sounds[sound]


const MIX_RATE := 22050


## "Woof": a buzzy tone sliding down, with some breath noise.
static func _make_bark() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var length := int(MIX_RATE * 0.22)
	var phase := 0.0
	for i in length:
		var t := float(i) / MIX_RATE
		var freq := 520.0 * pow(0.42, t / 0.22)
		phase += TAU * freq / MIX_RATE
		var envelope := minf(t / 0.012, 1.0) * exp(-t * 13.0)
		var tone := 0.6 * signf(sin(phase)) + 0.3 * sin(phase * 2.0)
		samples.append((tone + randf_range(-0.35, 0.35)) * envelope)
	return _to_wav(_smooth(samples))


## A rubbery squeak: a wobbling high tone.
static func _make_squeak() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var length := int(MIX_RATE * 0.18)
	var phase := 0.0
	for i in length:
		var t := float(i) / MIX_RATE
		var freq := 1300.0 + 500.0 * sin(t * 40.0) + 900.0 * t
		phase += TAU * freq / MIX_RATE
		var envelope := minf(t / 0.01, 1.0) * (1.0 - t / 0.18)
		samples.append(sin(phase) * envelope * 0.7)
	return _to_wav(samples)


## Softens harsh edges (a tiny low-pass filter).
static func _smooth(samples: PackedFloat32Array) -> PackedFloat32Array:
	var previous := 0.0
	for i in samples.size():
		previous = lerpf(previous, samples[i], 0.35)
		samples[i] = previous
	return samples


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav
