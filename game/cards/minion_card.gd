@tool
extends "res://cards/card_base.gd"

signal health_changed(previous: int, current: int)
var compact := false
var enemy := false

@export var 血量 := 6:
	set(value):
		var previous := 血量
		血量 = maxi(0, value)
		if previous != 血量 and not Engine.is_editor_hint():
			health_changed.emit(previous, 血量)
		queue_redraw()
@export_range(0, 999) var 攻击力 := 3:
	set(value):
		攻击力 = maxi(0, value)
		queue_redraw()
func _draw() -> void:
	if compact:
		_draw_unit()
		return
	if hand_view:
		_draw_hand("攻 %d  血 %d" % [攻击力,血量],Color("72e1cf"))
		return
	_draw_frame("随  从", Color("#173849"), 93)
	for left in [true, false]:
		var x := 56 if left else 264
		_box(Rect2(x-38,410,76,56), Color("#93432e" if left else "#14675f"), GOLD, 16, 3)
		_label(str(攻击力 if left else 血量), Rect2(x-34,411,68,36), 27, Color.WHITE)
		_label("攻击" if left else "血量", Rect2(x-34,444,68,18), 13, Color("#fff1ca"))
	draw_line(Vector2(106,420), Vector2(214,420), Color("#af874b"), 2)
	draw_colored_polygon(PackedVector2Array([Vector2(150,420),Vector2(160,410),Vector2(170,420),Vector2(160,430)]), INK)

func _draw_unit() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(160, 194))
	var rim := Color("ff8268") if enemy else Color("4ce2cb")
	_box(Rect2(0,0,160,194), INK, rim, 14, 4)
	if 卡图:
		draw_texture_rect(卡图, Rect2(6,6,148,112), false)
	_label(名称, Rect2(3,118,154,31), 21, Color("ffedbf"))
	for i in 2:
		var x := 6 + 75 * i
		_box(Rect2(x,150,73,38), Color("963c28" if i == 0 else "116155"), INK, 8, 1)
		_label(str(攻击力 if i == 0 else 血量), Rect2(x+2,150,69,38), 30, Color.WHITE)

