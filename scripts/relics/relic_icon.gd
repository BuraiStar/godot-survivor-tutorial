extends Control
class_name RelicIcon
## A small square on the HUD for one relic you own: its colour and first
## letter. Hover for what it does (Aegis Shard also shows its recharge).

const SIZE := Vector2(14, 14)

var relic: Relic


func _ready() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = relic.get_tooltip()


func _get_tooltip(_at: Vector2) -> String:
	return relic.get_tooltip()


func _process(_delta: float) -> void:
	if relic.id == "aegis":
		queue_redraw()


func _draw() -> void:
	var colour := relic.get_colour()
	var rect := Rect2(Vector2.ZERO, SIZE)
	draw_rect(rect, Color(0.08, 0.07, 0.06, 0.85))
	draw_rect(rect.grow(-1), Color(colour, 0.35))
	draw_rect(rect, colour, false, 1.0)
	# Aegis recharging: a dark overlay shrinking as it recharges.
	if relic.id == "aegis" and relic.cooldown_left > 0.0:
		var share := relic.cooldown_left / Relic.AEGIS_COOLDOWN
		draw_rect(Rect2(0, 0, SIZE.x, SIZE.y * share), Color(0, 0, 0, 0.6))
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, 11), relic.get_display_name().left(1), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 10, Color.WHITE)
