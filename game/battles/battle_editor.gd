extends ColorRect

const Deck = preload("res://cards/system/deck.gd")
const DIRECTORY := "res://battles/"
const Plan = preload("res://battles/plan.gd")
var current := "default"
var plan := ResourceLoader.load(DIRECTORY+"default.tres","",ResourceLoader.CACHE_MODE_IGNORE) as Plan
var picker := OptionButton.new()
var new_name := LineEdit.new()
var slots: Array[OptionButton] = []
var win_input := SpinBox.new()
var loss_input := SpinBox.new()
var discard := ConfirmationDialog.new()
var pending := ""
var dirty := false
var library: Array[PackedScene] = []
var minions: Array[PackedScene] = []
var names := {}
var summaries := {}
var turn := 0
var choice := 0
var columns := HBoxContainer.new()
var status := Label.new()

func _ready() -> void:
	for file in DirAccess.get_files_at(Deck.LIBRARY):
		if file.get_extension() != "tscn": continue
		var path := Deck.LIBRARY + file
		var missing := false
		for dependency in ResourceLoader.get_dependencies(path):
			if not ResourceLoader.exists(dependency.get_slice("::",0)):
				missing = true
				break
		if missing: continue
		var scene := load(path) as PackedScene
		if not scene: continue
		var sample := scene.instantiate()
		if sample is Deck.Card:
			library.append(scene)
			if sample.is_minion(): minions.append(scene)
			names[scene] = ("仆从  " if sample.is_minion() else "技能  ") + sample.definition.display_name
			summaries[scene] = sample.definition.summary()
		sample.free()

	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	var body := VBoxContainer.new()
	margin.add_child(body)
	body.add_theme_constant_override("separation",12)
	var bar := _row(body)
	_title(bar,"战斗编辑器   /   敌方")
	bar.add_child(status)
	_button(bar,"保存战斗",_save)
	_button(bar,"保存并试战",func():
		if _save():
			get_tree().set_meta("trial_plan",plan)
			get_tree().change_scene_to_file("res://player_table.tscn")
	)
	var files := _row(body)
	_title(files,"敌人配置")
	files.add_child(picker)
	picker.custom_minimum_size.x = 220
	picker.fit_to_longest_item = false
	picker.item_selected.connect(func(index):
		_request_open(picker.get_item_text(index) if index else "")
	)
	files.add_child(new_name)
	new_name.placeholder_text = "新配置名称"
	new_name.custom_minimum_size.x = 210
	_button(files,"另存为",_save_as)
	add_child(discard)
	discard.title = "切换敌人配置"
	discard.dialog_text = "当前修改尚未保存，确定放弃修改并切换吗？"
	discard.ok_button_text = "放弃并切换"
	discard.cancel_button_text = "取消"
	discard.confirmed.connect(_open_pending)
	_refresh_picker()
	body.add_child(HSeparator.new())
	var rules := _row(body)
	_title(rules,"胜利条件 · 我方重量领先")
	_setup_threshold(rules,win_input,plan.win_steps)
	_title(rules,"失败条件 · 敌方重量领先")
	_setup_threshold(rules,loss_input,plan.loss_steps)
	_title(body,"初始站位    ·    下方靠近玩家")
	for pair in [[2,3],[0,1]]:
		var line := _row(body)
		for slot in pair:
			var label := Label.new()
			line.add_child(label)
			label.text = ["左前","右前","左后","右后"][slot]
			var menu := _menu(line,minions,plan.formation[slot],"空位")
			slots.append(menu)
			menu.item_selected.connect(func(index):
				plan.formation[slot] = null if index == 0 else minions[index-1]
				_mark_dirty()
			)
	body.add_child(HSeparator.new())
	body.add_child(columns)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",18)
	_render()

func _setup_threshold(row: Control, field: SpinBox, initial: int) -> void:
	field.min_value = 1
	field.max_value = 9999
	field.value = initial
	field.suffix = "格"
	field.custom_minimum_size.x = 132
	row.add_child(field)
	field.value_changed.connect(func(value):
		if field == win_input: plan.win_steps = int(value)
		else: plan.loss_steps = int(value)
		_mark_dirty()
	)

func _refresh_picker() -> void:
	picker.clear()
	picker.add_item("＋ 新建空白配置")
	picker.select(0)
	for file in DirAccess.get_files_at(DIRECTORY):
		if file.get_extension() != "tres": continue
		picker.add_item(file.get_basename())
		if file.get_basename() == current: picker.select(picker.item_count-1)

func _request_open(key: String) -> void:
	pending = key
	if dirty:
		_refresh_picker()
		discard.popup_centered()
	else:
		_open_pending()

func _open_pending() -> void:
	var next := Plan.new()
	if not pending.is_empty():
		next = ResourceLoader.load(DIRECTORY+pending+".tres","",ResourceLoader.CACHE_MODE_IGNORE) as Plan
		if not next:
			status.text = "无法读取该配置"
			_refresh_picker()
			return
	plan = next
	win_input.value = plan.win_steps
	loss_input.value = plan.loss_steps
	current = pending
	new_name.clear()
	dirty = false
	status.text = "请输入新配置名称" if current.is_empty() else ""
	_refresh_picker()
	for i in slots.size():
		slots[i].select(minions.find(plan.formation[[2,3,0,1][i]])+1)
	_select(0,0)

func _mark_dirty() -> void:
	dirty = true
	status.text = "未保存"

func _save_as() -> bool:
	var key := new_name.text.strip_edges()
	if not key.is_valid_filename() or key.begins_with(".") or key.ends_with("."):
		status.text = "请输入有效的配置名称"
		return false
	if FileAccess.file_exists(DIRECTORY+key+".tres"):
		status.text = "配置已存在，请换个名称"
		return false
	return _write(key)

func _save() -> bool:
	if current.is_empty(): return _save_as()
	if not new_name.text.strip_edges().is_empty():
		status.text = "请点击另存为，或清空新名称"
		return false
	return _write(current)

func _write(key: String) -> bool:
	var error := ResourceSaver.save(plan,DIRECTORY+key+".tres")
	if error != OK:
		status.text = "保存失败 • " + error_string(error)
		return false
	current = key
	new_name.clear()
	dirty = false
	status.text = "已保存"
	_refresh_picker()
	return true

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	return row

func _title(parent: Control, caption: String) -> void:
	var label := Label.new()
	parent.add_child(label)
	label.text = caption
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color",Color("efc686"))
	label.add_theme_font_size_override("font_size",19)

func _button(parent: Control, caption: String, action: Callable, disabled := false) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.text = caption
	button.disabled = disabled
	button.pressed.connect(action)
	return button

func _menu(parent: Control, cards: Array, current: PackedScene, placeholder: String) -> OptionButton:
	var menu := OptionButton.new()
	parent.add_child(menu)
	menu.size_flags_horizontal = SIZE_EXPAND_FILL
	menu.add_item(placeholder)
	for scene in cards:
		menu.add_item(names[scene])
		menu.set_item_tooltip(menu.item_count - 1, summaries[scene])
	menu.select(cards.find(current)+1)
	return menu

func _column(caption: String, hint: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	columns.add_child(box)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	_title(box,caption)
	var label := Label.new()
	box.add_child(label)
	label.text = hint
	label.modulate = Color("95bdc4")
	return box

func _list(box: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	box.add_child(scroll)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	var list := VBoxContainer.new()
	scroll.add_child(list)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	return list

func _render() -> void:
	for child in columns.get_children():
		columns.remove_child(child)
		child.queue_free()
	var choices: Array = plan.turns[turn]
	var hand: Array = choices[choice]
	var rounds := _column("01   回合循环","末回合后返回第 1 回合")
	_button(rounds,"＋ 添加回合",func():
		plan.turns.append([[]])
		_select(plan.turns.size()-1,0,true)
	)
	var rows := _list(rounds)
	for i in plan.turns.size():
		var row := _row(rows)
		var button := _button(row,"第 %d 回合   ·   %d 种意图" % [i+1,plan.turns[i].size()],_select.bind(i,0))
		_mark(button,i == turn)
		_button(row,"删除",func():
			plan.turns.remove_at(i)
			_select(clampi(turn-int(i<turn),0,plan.turns.size()-1),0,true)
		,plan.turns.size()==1)

	var alternatives := _column("02   候选意图","每次等概率抽取一整手")
	_button(alternatives,"＋ 添加意图",func():
		choices.append([])
		_select(turn,choices.size()-1,true)
	)
	var options := _list(alternatives)
	for i in choices.size():
		var row := _row(options)
		var button := _button(row,"意图 %d   ·   %d 张" % [i+1,choices[i].size()],_select.bind(turn,i))
		_mark(button,i == choice)
		_button(row,"删除",func():
			choices.remove_at(i)
			_select(turn,clampi(choice-int(i<choice),0,choices.size()-1),true)
		,choices.size()==1)

	var order := _column("03   出牌顺序","从上到下出牌，随后仆从攻击")
	var add := _menu(order,library,null,"＋ 选择卡牌加入手牌")
	add.item_selected.connect(func(index):
		if index > 0:
			hand.append(library[index-1])
			_select(turn,choice,true)
	)
	var cards := _list(order)
	if hand.is_empty(): _title(cards,"空手牌 · 仅仆从攻击")
	for i in hand.size():
		var row := _row(cards)
		var label := Label.new()
		row.add_child(label)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.text = "%d.  %s" % [i+1,names.get(hand[i],"卡牌缺失")]
		_button(row,"↑",_move.bind(hand,i,-1),i==0)
		_button(row,"↓",_move.bind(hand,i,1),i==hand.size()-1)
		_button(row,"删除",_move.bind(hand,i,0))

func _move(hand: Array, i: int, direction: int) -> void:
	var card = hand.pop_at(i)
	if direction: hand.insert(i+direction,card)
	_select(turn,choice,true)

func _mark(button: Button, selected: bool) -> void:
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	if selected:
		button.text = "▸  " + button.text
		button.modulate = Color("76edce")

func _select(t: int, c: int, changed := false) -> void:
	turn = t
	choice = c
	if changed: _mark_dirty()
	_render()
