extends Node

const Journey = preload("res://run/journey.gd")
const Step = Journey.Step
const Table = preload("res://player_table.tscn")
const Figure = preload("res://run/figure.gd")
const GOLD = Color("edc37e")
const PAPER = Color("f7ead2")
const JADE = Color("89dbbf")
const INK = Color("121c20")
var products: Array[String] = []
var run := Journey.new()
var battle
var menu := VBoxContainer.new()
var font := SystemFont.new()
var status: Label
var gallery := preload("res://cards/system/card_gallery.gd").new()
var before_curses := 0
var notice := ""

func _ready():
	add_child(gallery)
	gallery.fetch = func(): return [run.cards]
	for scene in Journey.GOODS:
		var c := Journey.definition_for(scene)
		var detail := c.summary()
		var price := "无法打出" if c.hide_cost else "%d 费" % c.cost
		products.append("%s  ·  %s  %s" % [c.display_name,price,detail])
	font.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	$Room/Camera.look_at(Vector3(0,3,0))
	var shade := ColorRect.new()
	shade.color = Color("081217bf")
	$UI.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_theme_constant_override("separation",14)
	$UI.add_child(menu)
	get_viewport().size_changed.connect(_resize)
	_resize()
	show_step()

func _resize():
	var screen := get_viewport().get_visible_rect().size
	var factor := minf(screen.x/1152,screen.y/648)
	menu.size = Vector2(1100,636)
	menu.scale = Vector2.ONE*factor
	menu.position = (screen-menu.size*factor)/2

func _style(bg:Color, edge:Color, padding:=9) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(padding)
	return box

func _text(parent:Control, value:String, size:=18, color:=PAPER) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)
	return label

func _row(parent:Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",14)
	parent.add_child(row)
	return row

func _panel(parent:Control, width:int) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size.x = width
	frame.add_theme_stylebox_override("panel",_style(Color("132125f7"),Color("947447"),17))
	parent.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",9)
	frame.add_child(col)
	return col

func _button(parent:Control, title:String, action:Callable, enabled:=true) -> Button:
	var b := Button.new()
	b.text = title
	b.disabled = not enabled
	b.custom_minimum_size.x = 145
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",18)
	for state in ["normal","hover","pressed","disabled"]:
		var fill:Color = {"normal":Color("213b39"),"hover":GOLD,"pressed":PAPER,"disabled":INK}[state]
		b.add_theme_stylebox_override(state,_style(fill,Color("997a50")))
		var key:String = "font_color" if state=="normal" else "font_"+state+"_color"
		b.add_theme_color_override(key,PAPER if state=="normal" else (Color("868882") if state=="disabled" else INK))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _header(title:String, subtitle:String):
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	_text(menu,"左 右 为 难     /     第一层     ·     命灯 %d     金币 %d     牌组 %d     诅咒 %d%s" % [run.lamps,run.gold,run.cards.size(),run.curses(),"     玉佩  +1 费用" if run.relic else ""],17,GOLD)
	var route := _row(menu)
	for i in Journey.ROUTE.size():
		var color := GOLD if i==run.stage else (JADE if i<run.stage else Color("a8a7a0"))
		var stop := _text(route,"%02d  %s" % [i+1,Journey.RANK[Journey.ROUTE[i]]],16,color)
		stop.add_theme_stylebox_override("normal",_style(INK,color if i==run.stage else INK,7))
	_text(menu,title,31,PAPER)
	_text(menu,subtitle,17,JADE)
	_resize()

func show_step():
	var rank := run.rank()
	var delta := run.curses()-before_curses
	match run.step:
		Step.SELECT:
			_header("第 %d 关   ·   选择对手" % (run.stage+1),"胜利获得 %d 金币和 1 张卡牌   ·   房间交互 %d 次" % [Journey.GOLD[rank],rank])
			var row := _row(menu)
			for enemy in run.choices:
				var tile := _panel(row,342)
				var model := Figure.new()
				tile.add_child(model)
				model.setup(rank,run.pools[rank].find(enemy))
				_text(tile,enemy.title,24,GOLD)
				_text(tile,enemy.hint,17)
				_text(tile,"胜 +%d     败 −%d" % [enemy.plan.win_steps,enemy.plan.loss_steps],16,JADE)
				_button(tile,"迎战",start_battle.bind(enemy))
			if run.choices.is_empty():
				_text(menu,"本关敌人池为空，请检查关卡配置。")
				_button(_row(menu),"重新开局",restart)
		Step.REWARD:
			_header("击败%s   ·   选择一张牌" % run.opponent.title,"金币 +%d    ·    本场新增诅咒 %d    ·    房间交互 %d 次" % [Journey.GOLD[rank],delta,rank])
			var row := _row(menu)
			for i in products.size():
				var col := _panel(row,300)
				_text(col,products[i],18,GOLD)
				_button(col,"收入牌组",claim.bind(i))
		Step.ROOM:
			_header("房间   ·   还可交互 %d 次" % run.visits,"选择设施后可返回。完成购买、强化或移除才会消耗次数。")
			var row := _row(menu)
			for item in [["商店","买牌、玉佩或净化",shop],["铁匠台","强化一张正常牌",card_list.bind("forge")],["香炉","移除任意一张牌",card_list.bind("remove")]]:
				var col := _panel(row,245)
				var model := Figure.new()
				col.add_child(model)
				model.setup(-1,row.get_child_count()-1)
				_text(col,item[1],17)
				_button(col,item[0],item[2])
		Step.DEFEAT,Step.LOST:
			_header("命灯已尽   ·   本局失败" if not run.lamps else "战败   ·   熄灭一盏命灯","第 %d 关   %s    /    本场新增诅咒 %d，全部保留" % [run.stage+1,run.opponent.title,delta])
			if run.lamps: _button(_row(menu),"重试同一对手",start_battle.bind(run.opponent))
			else: _button(_row(menu),"再来一局",restart)
		Step.CLEAR:
			_header("一层八关   ·   通关","已击败 5 名小怪、2 名精英和 1 名 Boss   ·   剩余命灯 %d 盏" % run.lamps)
			_button(_row(menu),"再来一局",restart)
	if notice:
		_text(menu,notice,16,GOLD)
		notice = ""

func restart():
	run = Journey.new()
	show_step()

func start_battle(enemy:Dictionary):
	if battle: return
	run.fight(enemy)
	if run.step != Step.FIGHT: return
	before_curses = run.curses()
	gallery.hide()
	$UI.hide()
	$Room.hide()
	battle = Table.instantiate()
	battle.journey = run
	battle.resolved.connect(finish_battle,CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	add_child(battle)
	battle.camera.make_current()
	status = _text(battle.hud,"",15,GOLD)
	battle.hud.resized.connect(_resize_status)
	_resize_status()
	status.add_theme_stylebox_override("normal",_style(INK,Color("826645"),7))
	update_status()
	battle.enemy_timer.timeout.connect(update_status)

func _resize_status():
	status.scale = Vector2.ONE*battle.ratio
	status.position = Vector2(16,14)*battle.ratio

func update_status():
	status.text = "第 %d / 8 关   %s   ·   命灯 %d   金币 %d   诅咒 %d" % [run.stage+1,run.opponent.title,run.lamps,run.gold,run.curses()]

func finish_battle(won:bool):
	if not battle: return
	remove_child(battle)
	battle.queue_free()
	battle = null
	run.settle(won)
	$Room.show()
	$Room/Camera.make_current()
	gallery.show()
	$UI.show()
	show_step()

func claim(index:int):
	run.reward(Journey.GOODS[index])
	notice = "已获得  " + run.cards.back().display_name
	show_step()

func shop():
	_header("商店","每次交互可购买一件商品")
	var col := _panel(_row(menu),480)
	for i in products.size():
		_button(col,products[i]+"      %d 金币" % Journey.PRICE,apply_visit.bind("buy",i),run.gold>=Journey.PRICE)
	_button(col,"玉佩   ·   每回合费用上限 +1      %d 金币" % Journey.RELIC_PRICE,apply_visit.bind("relic",-1),not run.relic and run.gold>=Journey.RELIC_PRICE)
	_button(col,"移除 1 张诅咒      %d 金币" % Journey.CLEANSE,apply_visit.bind("cleanse",-1),run.curses()>0 and run.gold>=Journey.CLEANSE)
	_button(_row(menu),"返回房间",show_step)

func card_list(action:String):
	gallery.open(0,action,func(index): apply_visit(action,index))

func apply_visit(action:String,index:int):
	if run.visit(action,index):
		notice = {"buy":"已购入卡牌","forge":"强化完成","remove":"已移除卡牌","cleanse":"已移除一张诅咒","relic":"已获得玉佩"}[action]
		show_step()
