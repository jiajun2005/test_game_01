extends Control

# Ignore mouse input so the player can drag the card underneath.
var dock_left := false
var source
var preview: Control
var panels := VBoxContainer.new()
var font := SystemFont.new()
var last_rect := Rect2()
var last_screen := Vector2.ZERO

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 100
	font.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	font.font_weight = 600
	panels.mouse_filter = MOUSE_FILTER_IGNORE
	panels.add_theme_constant_override("separation",10)
	add_child(panels)
	hide()

func _label(text: String, color: Color, pixels: int) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	label.add_theme_constant_override("line_spacing",3)
	label.text = text
	return label

func _panel(title: String, explanation: String) -> void:
	var box := PanelContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("172524")
	style.border_color = Color("deb46c")
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 17
	style.content_margin_right = 17
	style.content_margin_top = 12
	style.content_margin_bottom = 15
	style.shadow_size = 5
	style.shadow_color = Color(0,0,0,0.45)
	box.add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",6)
	column.add_child(_label(title,Color("f4be69"),21))
	var body := _label(explanation,Color("fff1d4"),17)
	body.custom_minimum_size.x = 238
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(body)
	box.add_child(column)
	panels.add_child(box)

func inspect(card) -> void:
	if not is_instance_valid(card): card = null
	if card != source or (not card and visible):
		source = card
		if preview:
			preview.hide()
			preview.queue_free()
			preview = null
		for box in panels.get_children():
			panels.remove_child(box)
			box.queue_free()
		hide()
		if not source: return
		var entries: Dictionary = source.keyword_entries()
		for title in entries:
			_panel(title,entries[title])
		if source.hand_view:
			preview = source.get_script().new()
			preview.mouse_filter = MOUSE_FILTER_IGNORE
			preview.size = Vector2(320,480)
			add_child(preview)
			source.copy_face(preview)
		if not preview and entries.is_empty(): return
		show()
		last_screen = Vector2.ZERO
		_reflow.call_deferred()
	if visible and source:
		if last_rect != source.get_global_rect() or last_screen != get_viewport_rect().size:
			_reflow()
		if preview and (preview.health != source.health or preview.attack != source.attack):
			source.copy_face(preview)

func _reflow() -> void:
	if not visible or not is_instance_valid(source): return
	last_rect = source.get_global_rect()
	last_screen = get_viewport_rect().size
	var right := last_rect.get_center().x < last_screen.x/2
	var room := last_screen.x-last_rect.end.x if right else last_rect.position.x
	var panel_width := 272.0 if panels.get_child_count() else 0.0
	var face_width := 320.0 if preview else 0.0
	if dock_left:
		var side := minf(last_screen.x / 1152.0, last_screen.y / 648.0)
		var face_height := 480.0 if preview else 0.0
		var total := face_height + panels.get_combined_minimum_size().y + 10.0
		var header := 60.0 * side
		var available := last_screen.y - header - 12.0 * side
		scale = Vector2.ONE * minf(side * 0.92, available / total)
		position = Vector2(12.0 * side, header + (available - total * scale.y) / 2)
		if preview: preview.position = Vector2.ZERO
		panels.position = Vector2(20, face_height + 10)
		panels.size = Vector2(panel_width, 0)
		return
	var width := panel_width+face_width
	var height := maxf(480.0 if preview else 0.0,panels.get_combined_minimum_size().y)
	var factor := minf(1.0,minf((room-20)/width,(last_screen.y-24)/maxf(height,1)))
	factor = maxf(0.1,factor)
	scale = Vector2.ONE*factor
	var x := last_rect.end.x+10 if right else last_rect.position.x-width*factor-10
	position = Vector2(x,clampf(last_rect.get_center().y-height*factor/2,12,maxf(12,last_screen.y-height*factor-12)))
	if preview: preview.position = Vector2(0 if right else panel_width,0)
	panels.position = Vector2(face_width if right else 0,0)
	panels.size = Vector2(panel_width,0)

