extends RefCounted

const LIMIT := 10
const PER_TURN := 5

static func draw_one(deck: Array, hand: Array, discard: Array) -> void:
	# A full hand also prevents reshuffling.
	if hand.size() >= LIMIT: return
	if deck.is_empty():
		if discard.is_empty(): return
		deck.append_array(discard)
		discard.clear()
		deck.shuffle()
	var card = deck.pop_back()
	if card.is_minion():
		card.model.reset()
		card.queue_redraw()
	hand.append(card)
