extends CanvasLayer

# Render independent card faces. Never reparent or reorder the live battle cards.
const Card = preload("res://cards/system/card_base.gd")
const GOLD = Color("e8bf7b")
const PAPER = Color("f9eace")
const INK = Color("101b20")
const JADE = Color("8ed7bd")
const SIZE := Vector2(1152,648)
const TITLES = ["本局牌组","抽牌堆","弃牌堆"]
var opener: Button
var fetch: Callable
var prepare: Callable
var overlay: ColorRect
var page: Control
var preview: Card
var scroll: ScrollContainer
var grid: GridContainer
var tabs: Array[Button] = []
var caption: Label
var detail: Label
var confirm: Button
var groups: Array
var selected := -1
var action := "view"
var commit: Callable
var font := SystemFont.new()
var paused_before := false
var active := 0

func _ready():
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	font.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	opener = button(self,"查看牌组   D",Rect2(0,0,158,42),open)
	overlay = ColorRect.new()
	overlay.color = Color("061016ef")
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.hide()
	page = Control.new()
	page.size = SIZE
	overlay.add_child(page)
	var panel := Panel.new()
	panel.position = Vector2(21,17)
	panel.size = Vector2(1110,614)
	panel.add_theme_stylebox_override("panel",style(Color("101e22f5"),Color("896c44")))
	page.add_child(panel)
	for i in 3:
		tabs.append(button(page,"",Rect2(47+i*174,39,162,43),show_group.bind(i)))
	button(page,"关闭    Esc",Rect2(947,39,154,43),close)
	caption = label(Rect2(48,90,745,30),16,JADE)
	scroll = ScrollContainer.new()
	scroll.position = Vector2(45,128)
	scroll.size = Vector2(745,474)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",12)
	scroll.add_child(grid)
	var line := ColorRect.new()
	line.color = Color("725d40")
	line.position = Vector2(804,112)
	line.size = Vector2(1,485)
	page.add_child(line)
	preview = face(page,Vector2(292,422))
	preview.position = Vector2(816,109)
	detail = label(Rect2(814,528,298,30),16,GOLD)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm = button(page,"",Rect2(846,565,234,42),choose)
	get_viewport().size_changed.connect(resize_ui)
	resize_ui()

func resize_ui():
	var screen := get_viewport().get_visible_rect().size
	var scale := minf(screen.x/SIZE.x,screen.y/SIZE.y)
	page.scale = Vector2.ONE*scale
	page.position = (screen-SIZE*scale)/2
	opener.scale = Vector2.ONE*scale
	opener.position = Vector2(screen.x-176*scale,14*scale)

static func style(fill:Color, edge:Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(7)
	return box

func button(parent:Node, title:String, rect:Rect2, fn:Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_color_override("font_color",PAPER)
	b.add_theme_color_override("font_hover_color",GOLD)
	b.add_theme_stylebox_override("normal",style(INK,GOLD))
	b.add_theme_stylebox_override("hover",style(Color("27534d"),GOLD))
	b.add_theme_stylebox_override("pressed",style(Color("39685f"),PAPER))
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func label(rect:Rect2, pixels:int, color:Color) -> Label:
	var l := Label.new()
	l.position = rect.position
	l.size = rect.size
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",pixels)
	l.add_theme_color_override("font_color",color)
	page.add_child(l)
	return l

func face(parent:Control, dimensions:Vector2) -> Card:
	var card := Card.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.hand_view = true
	card.size = dimensions
	parent.add_child(card)
	return card

func open(index:=0, mode:="view", on_pick:=Callable()):
	if overlay.visible or not visible: return
	if prepare.is_valid(): prepare.call()
	groups = fetch.call()
	action = mode
	commit = on_pick
	paused_before = get_tree().paused
	get_tree().paused = true
	opener.hide()
	overlay.show()
	show_group(index)

func show_group(index:int):
	active = index
	for i in tabs.size():
		tabs[i].visible = i < groups.size()
		if not tabs[i].visible: continue
		tabs[i].text = "%s   %d" % [TITLES[i],groups[i].size()]
		tabs[i].add_theme_stylebox_override("normal",style(Color("295049") if i==index else INK,GOLD if i==index else Color("516463")))
		tabs[i].add_theme_color_override("font_color",GOLD if i==index else PAPER)
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	var cards: Array = groups[index]
	caption.text = "全部卡牌   ·   悬停放大，滚轮翻阅" if index==0 else "从堆顶到堆底   ·   悬停放大，滚轮翻阅"
	if action=="forge": caption.text = "铁匠台   /   点击选牌，仆从攻血各 +1，法术效果 +2"
	if action=="remove": caption.text = "香炉   /   点击选牌，确认后从本局牌组移除"
	selected = -1
	preview.visible = not cards.is_empty()
	confirm.visible = action!="view" and not cards.is_empty()
	confirm.text = "确认强化" if action=="forge" else "确认移除"
	confirm.disabled = true
	detail.text = ""
	if cards.is_empty():
		caption.text = TITLES[index]+"暂时没有卡牌"
		return
	for i in cards.size():
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(140,222)
		slot.focus_mode = Control.FOCUS_NONE
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot.add_theme_stylebox_override("normal",style(Color("15292d"),Color("293b3d")))
		slot.add_theme_stylebox_override("hover",style(Color("26403e"),GOLD))
		slot.add_theme_stylebox_override("pressed",style(Color("26403e"),GOLD))
		grid.add_child(slot)
		var card := face(slot,Vector2(140,212))
		card.position.y = 5
		card.definition = cards[i]
		slot.mouse_entered.connect(inspect.bind(i))
		slot.pressed.connect(select.bind(i))
	inspect(0)

func inspect(i:int):
	if selected>=0 and action!="view": return
	preview.definition = groups[active][i]
	detail.text = "%d  /  %d" % [i+1,groups[active].size()]
	if active>0 and i==0: detail.text += "    堆顶"

func select(i:int):
	if selected>=0:
		grid.get_child(selected).remove_theme_stylebox_override("normal")
		grid.get_child(selected).add_theme_stylebox_override("normal",style(Color("15292d"),Color("293b3d")))
	selected = -1
	inspect(i)
	if action=="view": return
	selected = i
	grid.get_child(i).add_theme_stylebox_override("normal",style(Color("26403e"),GOLD))
	confirm.disabled = action=="forge" and preview.definition.id=="curse"
	if confirm.disabled: detail.text = "诅咒无法强化"

func choose():
	if selected<0 or confirm.disabled: return
	var fn := commit
	var i := selected
	close()
	fn.call(i)

func close():
	if not overlay.visible: return
	overlay.hide()
	opener.show()
	get_tree().paused = paused_before
	groups = []
	commit = Callable()

func _input(event:InputEvent):
	if not visible: return
	var key:bool = event is InputEventKey and event.pressed and not event.echo
	if key and event.keycode==KEY_D:
		if overlay.visible: close()
		else: open()
	elif overlay.visible and ((key and event.keycode==KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT)):
		close()
	else: return
	get_viewport().set_input_as_handled()

func _exit_tree():
	if overlay and overlay.visible: get_tree().paused = paused_before
