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
const GOLD := Color("#e5ba74")
const INK := Color("#111f31")

func _ready() -> void:
	_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	_font.font_weight = 600
	resized.connect(queue_redraw)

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

func _draw_frame(kind: String, panel: Color, description_height: int) -> void:
	var scale_factor := minf(size.x / 320, size.y / 480)
	draw_set_transform((size - Vector2(320, 480) * scale_factor) / 2, 0, Vector2.ONE * scale_factor)
	_box(Rect2(1,1,318,478), INK, GOLD, 23, 4)
	_box(Rect2(10,10,300,460), panel, Color("#96784c"), 15, 1)
	_label(名称, Rect2(31,12,258,43), 25, Color("#fff1ca"))
	_box(Rect2(15,57,290,224), INK, GOLD, 3, 2)
	if 卡图:
		var dest := Rect2(17,59,286,220)
		var tex := 卡图.get_size()
		var crop := dest.size / maxf(dest.size.x / tex.x, dest.size.y / tex.y)
		draw_texture_rect_region(卡图, dest, Rect2((tex - crop)/2, crop))
	_box(Rect2(16,287,288,155), Color("#f4e6c9"), GOLD, 9, 2)
	_box(Rect2(112,268,96,32), INK, GOLD, 15, 2)
	_label(kind, Rect2(112,268,96,32), 16, GOLD)
	_label(效果, Rect2(31,306,258,description_height), 19, INK, true)


# 仅手牌区使用简化卡面，完整描述由战斗面板显示。
func _draw_hand(summary: String, accent: Color) -> void:
	draw_set_transform(Vector2.ZERO,0,size / Vector2(160,240))
	_box(Rect2(1,1,158,238),INK,accent,13,4)
	_label(名称,Rect2(6,5,148,40),24,Color("fff1ca"))
	if 卡图:
		draw_texture_rect(卡图,Rect2(6,46,148,114),false)
	_label(summary,Rect2(4,167,152,62),26,accent)
