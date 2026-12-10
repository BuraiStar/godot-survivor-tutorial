extends Control
class_name OrbHud
## Health orb (bottom-left, energy shield as a blue half orb on its right)
## and mana orb (bottom-right). Hover an orb to see its stats.

const MARGIN := 10.0
const PotionScript := preload("res://scripts/items/potion.gd")
const PotionHudScript := preload("res://scripts/ui/potion_hud.gd")

var character: BaseCharacter
var health_orb: ResourceOrb
var mana_orb: ResourceOrb
## The life (key 1) and mana (key 2) potions, right of the life orb.
var life_potion: PotionHudScript
var mana_potion: PotionHudScript

var _info_panel: PanelContainer
var _info_label: Label
## The orb under the mouse, or null.
var _hovered: ResourceOrb


func setup(character_: BaseCharacter) -> void:
	character = character_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	health_orb = _add_orb(Color(0.75, 0.1, 0.12), false)
	mana_orb = _add_orb(Color(0.15, 0.3, 0.85), true)
	life_potion = _add_potion(PotionScript.Kind.LIFE, "1", 0)
	mana_potion = _add_potion(PotionScript.Kind.MANA, "2", 1)

	_info_panel = PanelContainer.new()
	_info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.06, 0.85)
	style.border_color = Color(0.55, 0.45, 0.3)
	style.set_border_width_all(1)
	style.set_content_margin_all(5)
	_info_panel.add_theme_stylebox_override("panel", style)
	add_child(_info_panel)
	_info_label = Label.new()
	_info_panel.add_child(_info_label)
	_info_panel.hide()


func _add_orb(colour: Color, right_side: bool) -> ResourceOrb:
	var orb := ResourceOrb.new()
	orb.fill_colour = colour
	add_child(orb)
	var diameter := ResourceOrb.RADIUS * 2.0
	orb.anchor_top = 1.0
	orb.anchor_bottom = 1.0
	orb.offset_top = -MARGIN - diameter
	orb.offset_bottom = -MARGIN
	if right_side:
		orb.anchor_left = 1.0
		orb.anchor_right = 1.0
		orb.offset_left = -MARGIN - diameter
		orb.offset_right = -MARGIN
	else:
		orb.offset_left = MARGIN
		orb.offset_right = MARGIN + diameter
	# The orb itself takes hover, so you can read its stats.
	orb.mouse_filter = Control.MOUSE_FILTER_PASS
	orb.mouse_entered.connect(func(): _hovered = orb)
	orb.mouse_exited.connect(func():
		if _hovered == orb:
			_hovered = null)
	return orb


## A potion flask just right of the life orb, above the exp bar.
func _add_potion(kind: PotionScript.Kind, key: String, index: int) -> PotionHudScript:
	var flask := PotionHudScript.new()
	add_child(flask)
	flask.setup(PotionScript.get_for(character, kind), key)
	flask.anchor_top = 1.0
	flask.anchor_bottom = 1.0
	flask.offset_left = get_side_width() + 2.0 + index * (PotionHudScript.SIZE.x + 4.0)
	flask.offset_right = flask.offset_left + PotionHudScript.SIZE.x
	flask.offset_bottom = -19.0
	flask.offset_top = flask.offset_bottom - PotionHudScript.SIZE.y
	return flask


func _process(_delta: float) -> void:
	if not is_instance_valid(character):
		return
	var c := character
	health_orb.set_values(c.health, c.max_health, c.energy_shield, c.max_energy_shield)
	mana_orb.set_values(c.mana, c.max_mana)
	_update_info()


## Width of the space the orbs take on each side (the exp bar goes between).
static func get_side_width() -> float:
	return MARGIN * 2.0 + ResourceOrb.RADIUS * 2.0


func _update_info() -> void:
	_info_panel.visible = _hovered != null and visible
	if _hovered == null:
		return
	var c := character
	var lines: Array[String] = []
	if _hovered == health_orb:
		lines.append("Life: %d / %d" % [ceili(c.health), roundi(c.max_health)])
		if c.max_energy_shield > 0.0:
			lines.append("Energy shield: %d / %d" % [ceili(c.energy_shield), roundi(c.max_energy_shield)])
			lines.append("  Recharges %d%%/s after %ss without damage" % [
				roundi(c.energy_shield_recharge_rate * 100), c.energy_shield_recharge_delay])
			if c.is_recharging_energy_shield():
				lines.append("  Recharging...")
		if c.shield > 0.0:
			lines.append("Shield: %d" % ceili(c.shield))
		lines.append("Defence: %d   Evasion: %d" % [c.get_defence(), c.get_evasion()])
		lines.append("Spell block: %d%%" % c.get_spell_block())
	else:
		lines.append("Mana: %d / %d" % [ceili(c.mana), roundi(c.max_mana)])
		lines.append("Regenerates %.1f mana/s" % c.mana_regen)
	_info_label.text = "\n".join(lines)

	# Sit just above the hovered orb, kept on screen.
	_info_panel.reset_size()
	var orb_rect := _hovered.get_rect()
	var x := orb_rect.position.x if _hovered == health_orb else orb_rect.end.x - _info_panel.size.x
	_info_panel.position = Vector2(x, orb_rect.position.y - _info_panel.size.y - 4)
