@tool
extends Control

signal play_requested(card: Control)
const Definition = preload("res://engine/card_definition.gd")
const Instance = preload("res://engine/card_instance.gd")

var model := Instance.new(Definition.new())
@export_storage var definition: Definition:
	get: return model.data
	set(value):
		var previous_id := model.data.id
		var previous_hidden := model.data.hide_cost
		model = Instance.new(value if value else Definition.new())
		queue_redraw()
		if Engine.is_editor_hint() and (previous_id != model.data.id or previous_hidden != model.data.hide_cost):
			notify_property_list_changed()

# Inspector proxies the scene's definition. Never serialize live battle stats.
const STAT_LABELS := {"cost":"费用", "attack":"攻击力", "health":"血量", "attack_gain":"增加攻击力", "damage":"伤害", "heal":"治疗量"}
const STAT_PREFIX := "卡牌数值/"
const HIDE_COST := STAT_PREFIX + "不显示费用"

func _get_property_list() -> Array[Dictionary]:
	var properties: Array[Dictionary] = []
	if not model or model.data.id.is_empty(): return properties
	var limits := definition.stat_limits()
	properties.append({"name":HIDE_COST, "type":TYPE_BOOL, "usage":PROPERTY_USAGE_EDITOR})
	for stat in limits:
		if stat == "cost" and definition.hide_cost: continue
		properties.append({
			"name": STAT_PREFIX + STAT_LABELS.get(stat,stat), "type": TYPE_INT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "%d,99,1,or_greater" % limits[stat],
			"usage": PROPERTY_USAGE_EDITOR
		})
	return properties

func _stat_key(property: StringName) -> String:
	var label := property.trim_prefix(STAT_PREFIX)
	var key = STAT_LABELS.find_key(label)
	return key if key != null else label

func _get(property: StringName) -> Variant:
	if property == HIDE_COST: return definition.hide_cost
	if not property.begins_with(STAT_PREFIX): return null
	var key := _stat_key(property)
	if definition.parameters.has(key): return definition.parameters[key]
	return definition.get(key)

func _set(property: StringName, value: Variant) -> bool:
	if property == HIDE_COST:
		var copy := definition.duplicate() as Definition
		copy.hide_cost = bool(value)
		definition = copy
		return true
	if not property.begins_with(STAT_PREFIX): return false
	var stat := _stat_key(property)
	var limits := definition.stat_limits()
	if not limits.has(stat): return false
	# The loaded scene can be shared by the deck and other open previews.
	var edited := definition.duplicate() as Definition
	var amount := maxi(limits[stat], int(value))
	if edited.parameters.has(stat):
		edited.parameters = definition.parameters.duplicate()
		edited.parameters[stat] = amount
	else:
		edited.set(stat, amount)
	definition = edited
	return true

var hand_view := false
var enemy: bool:
	get: return model.enemy
	set(value): model.enemy = value
var display_name: String:
	get: return model.data.display_name
var artwork: Texture2D:
	get: return model.data.artwork
var cost: int:
	get: return model.cost
var attack: int:
	get: return model.attack
var health: int:
	get: return model.hp
var description: String:
	get: return model.data.description

func is_minion() -> bool:
	return model.is_minion()

var _font := SystemFont.new()
var _bold := FontVariation.new()
const GOLD := Color("#deb46c")
const INK := Color("#191d1c")

func _ready() -> void:
	_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	_font.font_weight = 600
	_bold.base_font = _font
	_bold.variation_embolden = 0.8
	resized.connect(queue_redraw)
	if not Engine.is_editor_hint() and mouse_filter != MOUSE_FILTER_IGNORE:
		var tips := preload("res://cards/system/card_tips.gd").new()
		add_child(tips)
		tips.top_level = true
		mouse_entered.connect(tips.inspect.bind(self))
		mouse_exited.connect(tips.inspect.bind(null))

func keyword_entries() -> Dictionary:
	return definition.keyword_entries()

func has_rule(rule: String) -> bool:
	return is_minion() and model.data.has_rule(rule)

func copy_face(view) -> void:
	view.definition = definition
	view.model.hp = model.hp
	view.model.attack = model.attack
	view.model.cost = model.cost
	view.model.enemy = model.enemy
	view.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if definition.hide_cost: return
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

func _label(content: String, rect: Rect2, font_size: int, color: Color, wrap := false, bold := false) -> void:
	if content.is_empty(): return
	var font: Font = _bold if bold else _font
	var p := TextParagraph.new()
	p.alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.width = rect.size.x
	if not wrap:
		p.break_flags = TextServer.BREAK_NONE
	while true:
		p.clear()
		p.add_string(content, font, font_size)
		if p.get_size().y <= rect.size.y and (wrap or font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= rect.size.x):
			break
		if font_size <= 10:
			p.max_lines_visible = maxi(1, int(rect.size.y / font.get_height(font_size)))
			p.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			break
		font_size -= 1
	p.draw(get_canvas_item(), rect.position + Vector2(0, (rect.size.y - p.get_size().y) / 2), color)

const PAPER := Color("f1d9ae")
const JADE := Color("17564f")
const RED := Color("9f3422")

func _art(dest: Rect2) -> void:
	if not artwork or artwork.get_width() == 0 or artwork.get_height() == 0:
		_placeholder_art(dest)
		return
	var tex := artwork.get_size()
	var crop := dest.size / maxf(dest.size.x / tex.x, dest.size.y / tex.y)
	draw_texture_rect_region(artwork, dest, Rect2((tex-crop)/2, crop))

# Small ink landscapes for the starter set until the scenes supply their own artwork.
func _placeholder_art(dest: Rect2) -> void:
	var id := "curse" if definition.id=="cast_curse" else definition.id
	var sky: Color = {"101001":Color("527973"), "101002":Color("455578"), "101003":Color("589780"), "curse":Color("854341")}.get(id,Color("666860"))
	draw_rect(dest,sky)
	var p := dest.position
	draw_circle(p+Vector2(120,57),48,Color("edd3a2"))
	for j in 2:
		var points := PackedVector2Array([p+Vector2(0,128)])
		for i in 13:
			points.append(p+Vector2(i*20,65+30*j+sin(i*0.9+j)*12+cos(i*2.5)*9))
		points.append(p+dest.size)
		draw_colored_polygon(points,sky.darkened(0.33+0.26*j))
	for i in 8:
		var a := p+Vector2(12+i*29,19+(i*37)%67)
		draw_line(a,a+Vector2(13,0),Color("efdeb988"),1.8,true)
	var center := p+Vector2(120,60)
	match id:
		"101002":
			var bolt := PackedVector2Array()
			for v in [Vector2(17,2),Vector2(-30,59),Vector2(-4,59),Vector2(-25,108),Vector2(38,43),Vector2(8,43)]:
				bolt.append(p+Vector2(120,0)+v)
			draw_colored_polygon(bolt,Color("243555"))
			draw_polyline(bolt,Color("fbf3c8"),3,true)
		"101003":
			for i in range(-2,3):
				var angle := i*0.57
				var leaf := PackedVector2Array()
				for v in [Vector2.ZERO,Vector2(-15,-33),Vector2(0,-72),Vector2(15,-33)]:
					leaf.append(center+Vector2(0,35)+v.rotated(angle))
				draw_colored_polygon(leaf,JADE.lightened(absf(i)*0.13))
				draw_polyline(leaf,PAPER,2,true)
		"curse":
			draw_circle(center,39,INK)
			draw_arc(center,32,0,TAU,32,RED,4,true)
			draw_colored_polygon(PackedVector2Array([center+Vector2(-31,0),center+Vector2(0,-15),center+Vector2(31,0),center+Vector2(0,15)]),GOLD)
			draw_circle(center,11,RED)
			draw_circle(center,6,INK)
		_:
			draw_circle(center,20,INK)
			draw_colored_polygon(PackedVector2Array([p+Vector2(66,57),p+Vector2(120,18),p+Vector2(174,57)]),INK)
			draw_colored_polygon(PackedVector2Array([p+Vector2(76,113),p+Vector2(103,72),p+Vector2(137,72),p+Vector2(166,113)]),INK)
			draw_line(p+Vector2(75,52),p+Vector2(165,52),GOLD,2,true)
			draw_line(p+Vector2(156,110),p+Vector2(182,17),INK,5,true)
			draw_line(p+Vector2(163,47),p+Vector2(185,51),RED,5,true)

func _corners(w: float, h: float, inset: float, factor: float) -> void:
	for sx in [-1,1]:
		for sy in [-1,1]:
			var line := PackedVector2Array()
			for p in [Vector2(0,29),Vector2(0,0),Vector2(29,0),Vector2(29,8),Vector2(9,8),Vector2(9,19),Vector2(19,19),Vector2(19,13)]:
				var v: Vector2 = p * factor + Vector2.ONE * inset
				line.append(Vector2(v.x if sx==1 else w-v.x, v.y if sy==1 else h-v.y))
			draw_polyline(line,GOLD,2.0,true)

func _draw() -> void:
	_frame(is_minion(), " · ".join(keyword_entries().keys()), GOLD)
	if is_minion():
		_stats(Rect2(0,0,268,450),39 if hand_view else 25,attack,health)

func _frame(is_unit: bool, keyword_text: String, rim: Color) -> void:
	# Inset the frame to leave room for the circular stat badges.
	var scale_factor := minf(size.x/320,size.y/480)
	if hand_view:
		scale_factor = minf(size.x/348,size.y/496)
	var origin := (size-Vector2(320,496 if hand_view else 480)*scale_factor)/2
	draw_set_transform(origin+Vector2(26,4)*scale_factor,0,Vector2.ONE*scale_factor)
	var accent := JADE if is_unit else RED
	_box(Rect2(0,0,268,450),INK,rim,7,7 if hand_view else 3)
	_box(Rect2(6,6,256,438),INK,Color("98784c"),4,1)
	_corners(268,450,10,0.78)
	_label(display_name,Rect2(30,6,208,43) if definition.hide_cost else Rect2(52,6,183,43),39 if hand_view else 28,PAPER)
	draw_rect(Rect2(12,51,244,132),GOLD)
	_art(Rect2(14,53,240,128))
	if not definition.hide_cost:
		var center := Vector2(16,30)
		draw_circle(center,33,INK,true,-1,true)
		draw_circle(center,30,GOLD,true,-1,true)
		draw_circle(center,27,Color("244e83"),true,-1,true)
		draw_arc(center,23,0,TAU,36,Color("84c9ed"),1.4,true)
		_label(str(cost),Rect2(-7,5,46,49),39,Color.WHITE)
	draw_rect(Rect2(12,185,244,224),PAPER)
	draw_rect(Rect2(17,190,234,214),Color("ba925d"),false,1)
	_box(Rect2(77,160,114,42),accent,GOLD,5,2)
	draw_rect(Rect2(81,164,106,34),PAPER,false,1)
	_label("仆  从" if is_unit else "技  能",Rect2(77,160,114,42),26 if hand_view else 18,PAPER)
	var body_size := 34 if hand_view else 18
	if keyword_text.is_empty():
		_label(description,Rect2(23,210,222,182),body_size,INK,true)
	else:
		var height := 188 if description.is_empty() else (80 if keyword_text.length() > 9 else 48)
		_label(keyword_text,Rect2(23,210,222,height),34 if hand_view else 22,RED,true,true)
		if not description.is_empty():
			_label(description,Rect2(24,210+height,220,189-height),28 if hand_view else 19,INK,true)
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
