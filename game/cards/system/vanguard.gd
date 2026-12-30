extends RefCounted

# Shuffle candidates only. Preserve deck order for cards left behind.
static func deploy(deck: Array, summon: Callable) -> void:
	var candidates := deck.filter(func(c): return c.has_rule("vanguard"))
	candidates.shuffle()
	for slot in mini(4,candidates.size()):
		var card = candidates[slot]
		deck.erase(card)
		if not summon.call(card,slot): break
