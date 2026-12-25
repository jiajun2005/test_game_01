@tool
extends "res://cards/card_base.gd"

signal health_changed(previous: int, current: int)
const VANGUARD_TEXT := "对局开始时，若此牌在抽牌堆中，则自动将其召唤至己方场上。"
@export var 先遣 := true:
	set(value):
		先遣 = value
		queue_redraw()

var compact := false
var enemy := false

@export var 血量 := 3:
	set(value):
		var previous := 血量
		血量 = maxi(0, value)
		if previous != 血量 and not Engine.is_editor_hint():
			health_changed.emit(previous, 血量)
		queue_redraw()
@export_range(0, 999) var 攻击力 := 2:
	set(value):
		攻击力 = maxi(0, value)
		queue_redraw()

func keyword_entries() -> Dictionary:
	var entries := {}
	if 先遣: entries["先遣"] = VANGUARD_TEXT
	if 效果.begins_with("入场时"):
		entries["入场"] = "此随从进入战场时，立即触发一次对应效果。"
	return entries

func copy_face(view) -> void:
	super.copy_face(view)
	view.先遣 = 先遣
	view.攻击力 = 攻击力
	view.血量 = 血量

func _draw() -> void:
	var rim := GOLD
	if compact:
		rim = Color("ff8064" if enemy else "54e3c4")
	_frame(true,"先遣。" if 先遣 else "",rim)
	_stats(Rect2(0,0,268,450),39 if hand_view else 25,攻击力,血量)
