extends Node2D
class_name HammerSlam
## Untamed War Chieftain: a giant hammer falls from the sky onto an enemy
## and smashes a big area of the floor.

const RADIUS := 55.0
const FALL_TIME := 0.35

var source: BaseCharacter
var damage := 20.0
var _age := 0.0
var _landed := false


static func drop(player: BaseCharacter, at: Vector2, _from: Vector2) -> void:
	var slam := HammerSlam.new()
	slam.source = player
	slam.damage = (12.0 + 4.0 * player.level) * player.damage_multiplier
	slam.position = at
	player.get_parent().add_child.call_deferred(slam)


func _ready() -> void:
	z_index = 7


func _process(delta: float) -> void:
	_age += delta
	if not _landed and _age >= FALL_TIME:
		_landed = true
		for enemy in AscFx.hit_area(get_tree(), global_position, RADIUS, damage):
			enemy.apply_chill(0.5, 0.6)  # dazed
		AscFx.flash(get_parent(), global_position, "ring", Color(1.0, 0.8, 0.4), RADIUS, 0.35)
	if _age >= FALL_TIME + 0.4:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var fall := clampf(_age / FALL_TIME, 0.0, 1.0)
	var fade := 1.0 if not _landed else clampf(1.0 - (_age - FALL_TIME) / 0.4, 0.0, 1.0)
	draw_circle(Vector2.ZERO, RADIUS * fall, Color(1.0, 0.7, 0.3, 0.12 * fade))
	# Hammer: handle and head, falling from above.
	var y := -90.0 * (1.0 - fall * fall)
	var head := Rect2(-14, y - 22, 28, 14)
	draw_line(Vector2(0, y - 8), Vector2(0, y - 48), Color(0.45, 0.3, 0.15, fade), 3.0)
	draw_rect(head, Color(0.6, 0.6, 0.65, fade))
	draw_rect(head, Color(0.3, 0.3, 0.35, fade), false, 1.0)
