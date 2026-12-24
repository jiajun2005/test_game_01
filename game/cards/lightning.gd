extends RefCounted

const Minion = preload("res://cards/minion_card.gd")

func execute(_source, target = null) -> void:
	if target is Minion and target.血量 > 0:
		target.血量 -= 3
