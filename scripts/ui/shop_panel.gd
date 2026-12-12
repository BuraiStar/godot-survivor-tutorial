extends UIPanel
class_name ShopPanel
## The shop (left, with the inventory on the right). Click an item to buy it;
## drag an item from your inventory or equipment onto the Sell box to sell it.

signal left_shop

const COLUMNS := 6
const SLOT_SIZE := Vector2(28, 28)
## Items sell for this share of their price.
const SELL_SHARE := 0.25

var offers: Array = []

var _gold_label: Label
var _status_label: Label
var _sections: VBoxContainer


func build() -> void:
	_gold_label = Label.new()
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_label.modulate = Color(1.0, 0.82, 0.3)
	content.add_child(_gold_label)
	character.gold_changed.connect(_on_gold_changed)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_sections = VBoxContainer.new()
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override("separation", 3)
	scroll.add_child(_sections)

	var sell_box := ShopSellSlot.new()
	sell_box.shop = self
	sell_box.custom_minimum_size = Vector2(0, 22)
	content.add_child(sell_box)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.modulate = Color(1, 1, 1, 0.6)
	content.add_child(_status_label)

	var leave := Button.new()
	leave.text = "Leave shop"
	leave.focus_mode = Control.FOCUS_NONE
	leave.pressed.connect(func(): left_shop.emit())
	add_centered(leave)


## Shows a shop's offers (see ShopStock).
func open(offers_: Array) -> void:
	offers = offers_
	_status_label.text = "Click to buy. Drop items on Sell."
	_rebuild()


func _rebuild() -> void:
	# queue_free, not free: this can run from a button's own click.
	for child in _sections.get_children():
		_sections.remove_child(child)
		child.queue_free()
	_add_item_section("Equipment", func(o): return o["item"] != null and Affixes.can_have_affixes(o["item"]))
	_add_item_section("Gems", func(o): return o["item"] is SkillGem or o["item"] is SupportGem)
	_add_item_section("Orbs", func(o): return o["item"] is Currency)
	_add_title("Character upgrades")
	for offer in offers:
		if offer["upgrade"] != "":
			var button := Button.new()
			button.focus_mode = Control.FOCUS_NONE
			button.text = "%s  -  %dg" % [ShopStock.UPGRADES[offer["upgrade"]][0], offer["price"]]
			button.disabled = offer["sold"]
			if offer["sold"]:
				button.text = ShopStock.UPGRADES[offer["upgrade"]][0] + "  -  bought"
			button.pressed.connect(buy.bind(offer))
			_sections.add_child(button)
	var relic_offers := offers.filter(func(o): return o.get("relic", "") != "")
	if not relic_offers.is_empty():
		_add_title("Relics")
	for offer in relic_offers:
		var relic_id: String = offer["relic"]
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		var owned := character.has_relic(relic_id)
		button.text = "%s  -  %s" % [Relic.ALL[relic_id][0], "owned" if owned else "%dg" % offer["price"]]
		button.tooltip_text = Relic.ALL[relic_id][1]
		button.modulate = Relic.ALL[relic_id][3].lerp(Color.WHITE, 0.5)
		button.disabled = offer["sold"] or owned
		button.pressed.connect(buy.bind(offer))
		_sections.add_child(button)
	_update_gold()


func _add_item_section(title: String, filter: Callable) -> void:
	_add_title(title)
	var grid := make_grid(COLUMNS, 3)
	for offer in offers.filter(filter):
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", -2)
		cell.custom_minimum_size.x = 40
		var slot := ShopItemSlot.new()
		slot.offer = offer
		slot.shop = self
		slot.setup(character, ItemLocation.inventory(0), SLOT_SIZE)
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(slot)
		var price := Label.new()
		price.text = "sold" if offer["sold"] else "%dg" % offer["price"]
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.modulate = Color(1.0, 0.82, 0.3) if character.gold >= offer["price"] else Color(1.0, 0.4, 0.4)
		cell.add_child(price)
		grid.add_child(cell)
	_sections.add_child(grid)


func _add_title(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.modulate = Color(1, 1, 1, 0.6)
	_sections.add_child(label)


func _update_gold() -> void:
	_gold_label.text = "Gold: %d" % character.gold


func buy(offer: Dictionary) -> void:
	if offer["sold"]:
		return
	if character.gold < offer["price"]:
		_status_label.text = "Not enough gold."
		return
	if offer.get("relic", "") != "":
		if character.has_relic(offer["relic"]):
			return
		character.spend_gold(offer["price"])
		character.add_relic(Relic.create(offer["relic"]))
		offer["sold"] = true
		_status_label.text = "Bought " + Relic.ALL[offer["relic"]][0]
	elif offer["upgrade"] != "":
		character.spend_gold(offer["price"])
		ShopStock.apply_upgrade(character, offer["upgrade"])
		offer["sold"] = true
		_status_label.text = "Bought " + ShopStock.UPGRADES[offer["upgrade"]][0]
	else:
		var item: Item = offer["item"]
		# Orbs never sell out, so hand over a copy.
		var bought: Item = Currency.create(item.kind) if offer["unlimited"] else item
		if not character.inventory.add_item(bought):
			_status_label.text = "Inventory full."
			return
		character.spend_gold(offer["price"])
		offer["sold"] = not offer["unlimited"]
		_status_label.text = "Bought " + item.get_display_name()
	get_tree().call_group("item_info", "hide_box")
	_rebuild()


## Gold you get for selling the item.
static func sell_price(item: Item) -> int:
	return maxi(roundi(item.get_value() * SELL_SHARE), 1)


func sell(location: ItemLocation) -> void:
	var item := character.get_item_at(location)
	if item == null or item.locked:
		return
	var price := sell_price(item)
	character.remove_item_at(location)
	character.add_gold(price)
	_status_label.text = "Sold %s for %dg" % [item.get_display_name(), price]
	_rebuild()


func refresh() -> void:
	super()
	if _gold_label != null:
		_update_gold()


func _on_gold_changed(_gold: int) -> void:
	_update_gold()
