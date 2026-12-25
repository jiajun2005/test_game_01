extends RefCounted

const LIMIT := 10
const PER_TURN := 5
const Unit = preload("res://cards/minion_card.gd")

static func draw_one(deck: Array, hand: Array, discard: Array) -> void:
	# 满手时不取牌，也不触发洗牌。
	if hand.size() >= LIMIT: return
	if deck.is_empty():
		if discard.is_empty(): return
		deck.append_array(discard)
		discard.clear()
		deck.shuffle()
	var card = deck.pop_back()
	if card is Unit:
		card.compact = false
		card.血量 = card.get_meta("base_hp",card.血量)
		card.queue_redraw()
	hand.append(card)
