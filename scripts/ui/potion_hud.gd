extends Control
class_name PotionHud
## One potion flask next to the life orb: the liquid shows its charges (the
## notches mark one drink each), the key that drinks it is under it, it
## bubbles while a drink is working and shakes red when it can't be drunk.
## Hover it for the details.

const PotionScript := preload("res://scripts/items/potion.gd")
const SIZE := Vector2(18, 34)
const GLASS := Color(0.75, 0.8, 0.85, 0.9)
const GLASS_DARK := Color(0.08, 0.07, 0.1, 0.85)
const CORK := Color(0.55, 0.38, 0.22)
const LIQUID := {
	PotionScript.Kind.LIFE: [Color(0.85, 0.12, 0.14), Color(1.0, 0.45, 0.4)],
	PotionScript.Kind.MANA: [Color(0.18, 0.35, 0.95), Color(0.5, 0.7, 1.0)],
}

var potion: PotionScript
var key_text := "1"
## Shown fill (slides towards the real one).
var _shown := 1.0
var _flash := 0.0
var _shake := 0.0
var _time := 0.0


func setup(potion_: PotionScript, key: String) -> void:
	potion = potion_
	key_text = key
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	_shown = potion.charges / PotionScript.MAX_CHARGES
	potion.drunk.connect(func(): _flash = 1.0)


## Called when its key is pressed: drinks, or shakes if it can't.
func try_drink() -> void:
	if not is_instance_valid(potion):
		return
	if not potion.drink():
		_shake = 0.35


func _process(delta: float) -> void:
	if not is_instance_valid(potion):
		return
	_time += delta
	_flash = maxf(_flash - delta * 3.0, 0.0)
	_shake = maxf(_shake - delta, 0.0)
	_shown = move_toward(_shown, potion.charges / PotionScript.MAX_CHARGES, delta * 1.5)
	var what := "life" if potion.kind == PotionScript.Kind.LIFE else "mana"
	tooltip_text = "%s (%s)\nCharges: %d / %d (%d per drink)\nRestores %d%% of your %s over %ss\nKills refill it: +1, magic +3, rare +6,\nunique +10, boss +30" % [
		PotionScript.NAMES[potion.kind], key_text, floori(potion.charges), int(PotionScript.MAX_CHARGES),
		int(PotionScript.CHARGES_PER_USE), roundi(PotionScript.RECOVERY[potion.kind] * 100), what, PotionScript.DURATION]
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(potion):
		return
	var dx := roundf(sin(_shake * 60.0) * 2.0) if _shake > 0.0 else 0.0
	var usable := potion.get_uses() > 0
	var colours: Array = LIQUID[potion.kind]
	var dark: Color = colours[0]
	var light: Color = colours[1]
	if not usable:
		dark = dark.darkened(0.45)
		light = light.darkened(0.45)
	# Body: a round-bottomed bottle, drawn row by row (pixel style).
	var cx := 9.0 + dx
	var body_top := 9.0
	var body_bottom := 27.0
	var centre_y := 20.0
	var radius := 8.0
	var level := lerpf(body_bottom, body_top, clampf(_shown, 0.0, 1.0))
	for y in range(int(body_top), int(body_bottom)):
		var row := float(y) + 0.5
		var half := 4.0  # the shoulders up top
		if row > centre_y - radius:
			half = maxf(4.0, floorf(sqrt(maxf(radius * radius - (row - centre_y) * (row - centre_y), 0.0))))
		if row < body_top + 3.0:
			half = 3.0 + (row - body_top)  # sloping shoulders
		var x0 := cx - half
		draw_rect(Rect2(x0 - 1, y, half * 2.0 + 2.0, 1), GLASS)  # outline
		var fill := GLASS_DARK
		if row >= level:
			fill = light if row < level + 1.5 else dark
		draw_rect(Rect2(x0, y, half * 2.0, 1), fill)
	draw_rect(Rect2(cx - 6, body_bottom, 12, 1), GLASS)  # base
	# Neck and cork.
	draw_rect(Rect2(cx - 3, 3, 6, 6), GLASS)
	draw_rect(Rect2(cx - 2, 4, 4, 5), GLASS_DARK)
	draw_rect(Rect2(cx - 3, 0, 6, 4), CORK)
	draw_rect(Rect2(cx - 3, 0, 6, 1), CORK.lightened(0.3))
	# A notch per drink on the side.
	var uses_total := int(PotionScript.MAX_CHARGES / PotionScript.CHARGES_PER_USE)
	for i in range(1, uses_total):
		var y := roundf(lerpf(body_bottom, body_top, float(i) / uses_total))
		draw_rect(Rect2(cx + 4, y, 3, 1), Color(1, 1, 1, 0.35))
	# Glint.
	draw_rect(Rect2(cx - 5, 15, 1, 4), Color(1, 1, 1, 0.45))
	# Bubbles while a drink is working.
	if potion.is_drinking():
		for i in 3:
			var t := fmod(_time * 1.4 + i * 0.33, 1.0)
			var by := lerpf(body_bottom - 2.0, maxf(level, body_top + 2.0), t)
			var bx := cx - 3.0 + i * 3.0 + roundf(sin(_time * 6.0 + i) * 1.0)
			if by > level:
				draw_rect(Rect2(bx, by, 1, 1), Color(1, 1, 1, 0.7))
	if _flash > 0.0:
		draw_rect(Rect2(cx - 8, body_top, 16, body_bottom - body_top), Color(1, 1, 1, 0.35 * _flash))
	if _shake > 0.0:
		draw_rect(Rect2(cx - 8, body_top, 16, body_bottom - body_top), Color(1, 0.1, 0.1, 0.4))
	# The key.
	var font := get_theme_default_font()
	draw_string(font, Vector2(cx - 3, SIZE.y), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
		Color.WHITE if usable else Color(0.6, 0.6, 0.6))
