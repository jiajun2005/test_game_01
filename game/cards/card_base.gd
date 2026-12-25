@tool
extends Control

signal play_requested(card: Control)

var hand_view := false:
	set(value):
		hand_view = value
		queue_redraw()

@export var 名称 := "":
	set(value):
		名称 = value
		queue_redraw()
@export_multiline var 效果 := "":
	set(value):
		效果 = value
		queue_redraw()
@export var 卡图: Texture2D:
	set(value):
		卡图 = value
		queue_redraw()
@export var 效果脚本: Script:
	set(value):
		效果脚本 = value
		_effect = null

var _effect: RefCounted
var _font := SystemFont.new()
const GOLD := Color("#deb46c")
const INK := Color("#191d1c")

func _ready() -> void:
	_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	_font.font_weight = 600
	resized.connect(queue_redraw)
	if not Engine.is_editor_hint() and mouse_filter != MOUSE_FILTER_IGNORE:
		var tips := preload("res://cards/card_tips.gd").new()
		add_child(tips)
		tips.top_level = true
		mouse_entered.connect(tips.inspect.bind(self))
		mouse_exited.connect(tips.inspect.bind(null))

func keyword_entries() -> Dictionary:
	return {}

func copy_face(view) -> void:
	view.名称 = 名称
	view.效果 = 效果
	view.卡图 = 卡图

# 由战斗系统在选定目标后调用。脚本需继承 RefCounted 并实现 execute(source, target)。
func execute_effect(target = null) -> void:
	if Engine.is_editor_hint() or not 效果脚本:
		return
	if not _effect:
		if not 效果脚本.can_instantiate() or 效果脚本.get_instance_base_type() != &"RefCounted":
			push_error("效果脚本需要继承 RefCounted")
			return
		_effect = 效果脚本.new()
	if not _effect.has_method("execute"):
		push_error("效果脚本缺少 execute(source, target)")
		return
	_effect.call("execute", self, target)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		play_requested.emit(self)
		accept_event()

func _box(rect: Rect2, fill: Color, edge: Color, radius: int, width: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)

func _label(content: String, rect: Rect2, font_size: int, color: Color, wrap := false) -> void:
	var p := TextParagraph.new()
	p.alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.width = rect.size.x
	if not wrap:
		p.break_flags = TextServer.BREAK_NONE
	while true:
		p.clear()
		p.add_string(content, _font, font_size)
		if p.get_size().y <= rect.size.y and (wrap or _font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= rect.size.x):
			break
		if font_size <= 10:
			p.max_lines_visible = maxi(1, int(rect.size.y / _font.get_height(font_size)))
			p.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			break
		font_size -= 1
	p.draw(get_canvas_item(), rect.position + Vector2(0, (rect.size.y - p.get_size().y) / 2), color)

const PAPER := Color("f1d9ae")
const JADE := Color("17564f")
const RED := Color("9f3422")

func _art(dest: Rect2) -> void:
	if not 卡图: return
	var tex := 卡图.get_size()
	var crop := dest.size / maxf(dest.size.x / tex.x, dest.size.y / tex.y)
	draw_texture_rect_region(卡图, dest, Rect2((tex-crop)/2, crop))

func _corners(w: float, h: float, inset: float, factor: float) -> void:
	for sx in [-1,1]:
		for sy in [-1,1]:
			var line := PackedVector2Array()
			for p in [Vector2(0,29),Vector2(0,0),Vector2(29,0),Vector2(29,8),Vector2(9,8),Vector2(9,19),Vector2(19,19),Vector2(19,13)]:
				var v: Vector2 = p * factor + Vector2.ONE * inset
				line.append(Vector2(v.x if sx==1 else w-v.x, v.y if sy==1 else h-v.y))
			draw_polyline(line,GOLD,2.0,true)

func _frame(is_unit: bool, keyword_text := "", rim := GOLD) -> void:
	# 内缩牌框，为两个以底角为圆心的圆章留出出血空间。
	var scale_factor := minf(size.x/320,size.y/480)
	if hand_view:
		scale_factor = minf(size.x/348,size.y/496)
	var origin := (size-Vector2(320,496 if hand_view else 480)*scale_factor)/2
	draw_set_transform(origin+Vector2(26,4)*scale_factor,0,Vector2.ONE*scale_factor)
	var accent := JADE if is_unit else RED
	_box(Rect2(0,0,268,450),INK,rim,7,7 if hand_view else 3)
	_box(Rect2(6,6,256,438),INK,Color("98784c"),4,1)
	_corners(268,450,10,0.78)
	_label(名称,Rect2(35,6,198,43),39 if hand_view else 28,PAPER)
	draw_rect(Rect2(12,51,244,132),GOLD)
	_art(Rect2(14,53,240,128))
	draw_rect(Rect2(12,185,244,224),PAPER)
	draw_rect(Rect2(17,190,234,214),Color("ba925d"),false,1)
	_box(Rect2(77,160,114,42),accent,GOLD,5,2)
	draw_rect(Rect2(81,164,106,34),PAPER,false,1)
	_label("随  从" if is_unit else "技  能",Rect2(77,160,114,42),26 if hand_view else 18,PAPER)
	var body_size := 34 if hand_view else 18
	while not hand_view and body_size > 16 and 效果.length() <= 14 and _font.get_string_size(效果,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x > 222:
		body_size -= 1
	if keyword_text.is_empty():
		_label(效果,Rect2(23,210,222,182),body_size,INK,true)
	else:
		_label(keyword_text,Rect2(23,212,222,46),34 if hand_view else 22,RED,true)
		_label(效果,Rect2(24,258,220,139),28 if hand_view else 19,INK,true)
	for side in [-1,1]:
		draw_line(Vector2(134+side*19,427),Vector2(134+side*88,427),Color("af894f"),1.5)
	draw_circle(Vector2(134,427),10,GOLD,true,-1,true)
	draw_circle(Vector2(134,427),8,INK,true,-1,true)
	draw_circle(Vector2(134,427),6,GOLD,true,-1,true)
	draw_rect(Rect2(131,424,6,6),INK)

func _stats(frame: Rect2, radius: float, atk: int, hp: int) -> void:
	for i in 2:
		var center := Vector2(frame.position.x if i==0 else frame.end.x,frame.end.y)
		draw_circle(center,radius,INK,true,-1,true)
		draw_circle(center,radius-1.5,GOLD,true,-1,true)
		draw_circle(center,radius-4,RED if i==0 else JADE,true,-1,true)
		var bounds := Rect2(center-Vector2.ONE*(radius-4),Vector2.ONE*(radius-4)*2)
		_label(str(atk if i==0 else hp),bounds,int(radius*1.18),Color.WHITE)
