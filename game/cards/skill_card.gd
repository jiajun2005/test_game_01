@tool
extends "res://cards/card_base.gd"

func _draw() -> void:
	if hand_view:
		_draw_hand("技 能",Color("d2b2ff"))
		return
	_draw_frame("技  能", Color("#38295a"), 119)
	draw_line(Vector2(64,455),Vector2(138,455),GOLD,2)
	draw_line(Vector2(182,455),Vector2(256,455),GOLD,2)
	draw_colored_polygon(PackedVector2Array([
		Vector2(166,443),Vector2(149,456),Vector2(159,456),
		Vector2(154,467),Vector2(171,453),Vector2(161,453)
	]), GOLD)
