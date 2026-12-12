class_name StarterItems
## Items the player starts a run with. Gear now comes from the shop, so this
## is the class's skill gems, the support gems and a few orbs to try.


static func create_test_items(class_name_: String = "") -> Array[Item]:
	var items: Array[Item] = []
	items.append_array(GemCatalog.skills_for_class(class_name_) if class_name_ != "" else GemCatalog.all_skills())
	items.append_array(GemCatalog.all_supports([SupportGem.Tier.NORMAL]))
	items.append(Currency.create(Currency.Kind.TRANSMUTATION, 2))
	items.append(Currency.create(Currency.Kind.ALCHEMY, 2))
	items.append(Currency.create(Currency.Kind.CHAOS, 1))
	return items
