extends RefCounted

const Unit = preload("res://cards/minion_card.gd")

# 只打乱候选列表。未选中的牌保持原有牌序。
static func deploy(deck: Array, summon: Callable) -> void:
	var candidates := deck.filter(func(c): return c is Unit and c.先遣)
	candidates.shuffle()
	for slot in mini(4,candidates.size()):
		var card: Unit = candidates[slot]
		deck.erase(card)
		if not summon.call(card,slot): break
