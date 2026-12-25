extends Control

const MINION = preload("res://cards/minion_card.tscn")
const SKILL = preload("res://cards/skill_card.tscn")
const Unit = preload("res://cards/minion_card.gd")
const Card = preload("res://cards/card_base.gd")
const MINT := Color("52e6cc")
const CORAL := Color("ff816e")
const GOLD := Color("f7ca7e")
const WHITE := Color("fff2d5")
const MUTED := Color("a1b4c9")
const LINE := Color("304360")
const LIMIT := 25
const PILES := [Rect2(26,578,190,46), Rect2(235,578,190,46)]
const CLOSE := Rect2(939,14,130,42)
const DrawRules = preload("res://cards/draw_rules.gd")
@onready var turn_button: Button = $EndTurn
const BUTTON := Rect2(811,537,260,61)
enum Phase { PLAYER, ENEMY, FINISHED }

@onready var camera: Camera3D = $"../Camera"
@onready var beam: Node3D = $"../Balance/Fulcrum/BalanceBeam"
@export_range(0.01,2.0) var action_delay := 0.52
var phase := Phase.PLAYER
var round_no := 0
var progress: int:
	get: return weight(0) - weight(1)

var viewing := -1
var previews: Array[Card] = []
var pile_layer := Control.new()
var deck: Array[Card] = []
var hand: Array[Card] = []
var discard: Array[Card] = []
var intent: Array[Card] = []
var units: Array[Unit] = []
var spent := {}
var log_lines: Array[String] = []
var slots: Array[Vector2] = []
var dragging: Card
var pointer := Vector2.ZERO
var font := SystemFont.new()
var overlay := Control.new()
var tips := preload("res://cards/card_tips.gd").new()

func _process(_delta: float) -> void:
	var candidate: Card
	if not dragging:
		if viewing >= 0:
			for view in previews:
				if view.get_global_rect().has_point(pointer):
					candidate = view
					break
		else:
			candidate = _hit_card()
	tips.inspect(candidate)

var k := 1.0

func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC"])
	font.font_weight = 600
	units.resize(8)
	_setup_button()
	add_child(tips)
	get_window().mouse_exited.connect(func(): pointer = Vector2(-100,-100))
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pile_layer)
	pile_layer.mouse_filter = MOUSE_FILTER_IGNORE
	pile_layer.z_index = 12
	pile_layer.hide()
	pile_layer.draw.connect(_draw_pile)
	add_child(overlay)
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.z_index = 5
	overlay.draw.connect(_draw_overlay)
	resized.connect(_layout)
	for i in 10:
		deck.append(_make_card(i < 3))
	deck.shuffle()
	_layout()
	preload("res://cards/vanguard.gd").deploy(deck,_deploy_opening)
	if phase != Phase.FINISHED: _begin_turn()

func _deploy_opening(c: Unit, i: int) -> bool:
	_summon(c,i,false)
	_resolve()
	return phase != Phase.FINISHED

func _summon(c: Unit, i: int, enemy: bool) -> void:
	spent.erase(i)
	c.enemy = enemy
	c.compact = true
	c.queue_redraw()
	units[i] = c
	_note(c.名称 + "入场 · " + _slot_name(i))
	c.execute_effect(c)

func _make_card(minion: bool) -> Card:
	var c: Card = (MINION if minion else SKILL).instantiate()
	c.hand_view = true
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.hide()
	add_child(c)
	if c is Unit:
		c.set_meta("base_hp",c.血量)
		c.health_changed.connect(_health_changed.bind(c))
	return c

func _draw_cards(count: int) -> void:
	for i in count:
		DrawRules.draw_one(deck,hand,discard)

func _setup_button() -> void:
	turn_button.add_theme_font_override("font",font)
	turn_button.add_theme_font_size_override("font_size",21)
	for state in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal":GOLD,"hover":WHITE,"pressed":MINT,"disabled":LINE}[state]
		style.set_corner_radius_all(12)
		turn_button.add_theme_stylebox_override(state,style)
		var key: String = "font_color" if state=="normal" else "font_"+state+"_color"
		turn_button.add_theme_color_override(key,WHITE if state=="disabled" else Color("111e32"))
	turn_button.pressed.connect(_turn_pressed)

func _turn_pressed() -> void:
	if viewing >= 0 or dragging: return
	if phase == Phase.FINISHED:
		get_tree().reload_current_scene()
	else:
		end_turn()

func _begin_turn() -> void:
	round_no += 1
	phase = Phase.PLAYER
	spent.clear()
	_draw_cards(DrawRules.PER_TURN)
	for i in 4:
		intent.append(_make_card(i < 2))
	intent.shuffle()
	_note("第 %d 轮 · 我方行动" % round_no)
	_layout()

func _note(text: String) -> void:
	log_lines.push_front(text)
	if log_lines.size() > 4: log_lines.pop_back()
	queue_redraw()

func weight(side: int) -> int:
	var result := 0
	for i in range(side*4,side*4+4):
		if units[i]: result += units[i].血量 * (2 if i & 2 else 1)
	return result

func _sync_slider() -> void:
	beam.get_node("Slider").position.x = -0.64 * clampi(progress,-LIMIT,LIMIT) / LIMIT
	queue_redraw()

func _resolve() -> void:
	_sync_slider()
	if absi(progress) >= LIMIT:
		phase = Phase.FINISHED
		_note("我方胜利" if progress > 0 else "敌方胜利")
	_layout()

func _health_changed(old: int, hp: int, u: Unit) -> void:
	var i := units.find(u)
	if i < 0: return
	var label := Label.new()
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",roundi(26*k))
	label.add_theme_color_override("font_color",CORAL if hp < old else MINT)
	label.add_theme_color_override("font_outline_color",Color("101725"))
	label.add_theme_constant_override("outline_size",5)
	label.text = "%+d" % (hp-old)
	label.position = slots[i]-Vector2(16,24)*k
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.z_index = 6
	add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label,"position:y",label.position.y-46*k,0.62)
	tween.parallel().tween_property(label,"modulate:a",0.0,0.3).set_delay(0.32)
	tween.tween_callback(label.queue_free)
	if hp == 0:
		units[i] = null
		u.hide()
		if i < 4: discard.append(u)
		else: u.queue_free()
	_sync_slider()

func _valid_play(c: Card, i: int, enemy: bool) -> bool:
	if i < 0 or i >= 8: return false
	if c is Unit: return (i >= 4) == enemy and units[i] == null
	return units[i] != null

func _play(c: Card, i: int, enemy: bool) -> bool:
	var cards := intent if enemy else hand
	if phase != (Phase.ENEMY if enemy else Phase.PLAYER) or not cards.has(c) or not _valid_play(c,i,enemy):
		return false
	cards.erase(c)
	if c is Unit:
		_summon(c,i,enemy)
	else:
		_note("落雷 → " + _slot_name(i) + "  −3")
		c.execute_effect(units[i])
		c.hide()
		if enemy: c.queue_free()
		else: discard.append(c)
	_resolve()
	return true

func can_attack(source: int, target: int) -> bool:
	if phase == Phase.FINISHED or source < 0 or target < 0 or source >= 8 or target >= 8 or source == target:
		return false
	if not units[source] or not units[target] or spent.has(source): return false
	if phase == Phase.ENEMY:
		return source >= 4 and target == _enemy_target(source)
	return source < 4 and (target < 6 or not units[target-2])

func attack(source: int, target: int) -> bool:
	if not can_attack(source,target): return false
	spent[source] = true
	var damage := mini(units[source].攻击力,units[target].血量)
	_note(_slot_name(source)+" → "+_slot_name(target)+"  −"+str(damage))
	units[target].血量 -= damage
	_resolve()
	return true

func _slot_name(i: int) -> String:
	return ("敌" if i >= 4 else "我") + ["左前","右前","左后","右后"][i%4]

func _enemy_target(source: int) -> int:
	var col := source % 2
	for i in [col,col+2,1-col,3-col]:
		if units[i]: return i
	return -1

func _intent_target(c: Card) -> int:
	if c is Unit:
		for i in range(4,8):
			if not units[i]: return i
	else:
		for i in 4:
			if units[i]: return i
	return -1

func end_turn() -> void:
	if phase != Phase.PLAYER: return
	_cancel()
	phase = Phase.ENEMY
	_note("敌方行动")
	_layout()
	while not intent.is_empty():
		await get_tree().create_timer(action_delay, false).timeout
		var c := intent[0]
		var target := _intent_target(c)
		if target < 0:
			_note(c.名称+" · 无有效目标，跳过")
			intent.pop_front()
			c.hide()
			c.queue_free()
			_layout()
		else:
			_play(c,target,true)
		if phase == Phase.FINISHED: return
	for i in range(4,8):
		if not units[i] or _enemy_target(i) < 0: continue
		await get_tree().create_timer(action_delay, false).timeout
		attack(i,_enemy_target(i))
		if phase == Phase.FINISHED: return
	await get_tree().create_timer(action_delay, false).timeout
	if phase != Phase.FINISHED: _begin_turn()
func _place(c: Card, center: Vector2, dimensions: Vector2, factor: float) -> void:
	c.custom_minimum_size = Vector2.ZERO
	c.size = dimensions
	c.pivot_offset = dimensions/2
	c.scale = Vector2.ONE * factor*k
	c.position = center-c.pivot_offset
	c.show()

func _layout() -> void:
	k = minf(size.x/1152,size.y/648)
	if k <= 0: return
	camera.size = 13.85 * size.y / (648*k)
	camera.position = Vector3(-6,29,0)
	camera.look_at(Vector3(0,4.46,0))
	overlay.size = size
	turn_button.position = _screen(BUTTON.position)
	turn_button.scale = Vector2.ONE*k
	turn_button.disabled = phase == Phase.ENEMY
	turn_button.text = ["结束回合","敌方行动中","再来一局"][phase]
	_layout_pile()
	slots.clear()
	for i in 8:
		var row := ("Enemy" if i >= 4 else "Player") + ("RearTray" if i & 2 else "FrontTray")
		var tray := beam.get_node(row) as Node3D
		var point := tray.to_global(Vector3(0,0.81,-1.08 if i%2 == 0 else 1.08))
		slots.append(camera.unproject_position(point))
		if units[i]:
			_place(units[i],slots[i],Vector2(160,194),0.515)
			units[i].modulate = Color("858b98") if spent.has(i) else Color.WHITE
	for j in hand.size():
		var pos := Vector2(61+83*(j%5),364+132*floori(j/5.0))
		_place(hand[j],_screen(pos),Vector2(160,240),0.48)
	for j in intent.size():
		_place(intent[j],_screen(Vector2(75+99*j,137)),Vector2(160,240),0.54)
	queue_redraw()
	overlay.queue_redraw()

func _screen(p: Vector2) -> Vector2:
	return size/2+(p-Vector2(576,324))*k

func _hit_slot(p: Vector2) -> int:
	for i in slots.size():
		if Rect2(slots[i]-Vector2(49,53)*k,Vector2(98,106)*k).has_point(p): return i
	return -1

func _hit_card() -> Card:
	for c in hand + intent:
		if c.get_global_rect().has_point(pointer): return c
	var i := _hit_slot(pointer)
	return units[i] if i >= 0 else null

func _cancel() -> void:
	if dragging:
		dragging.modulate = Color.WHITE
		dragging = null
	queue_redraw()
	overlay.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and dragging: _cancel()

func _pile_at(p: Vector2) -> int:
	for index in PILES.size():
		if PILES[index].has_point(p): return index
	return -1

func _open_pile(index: int) -> void:
	_cancel()
	viewing = index
	get_tree().paused = true
	turn_button.hide()
	pile_layer.show()
	var cards := deck if index == 0 else discard
	# 从堆顶开始展示副本，不移动或修改原牌。
	for j in range(cards.size()-1,-1,-1):
		var original := cards[j]
		var view: Card = (MINION if original is Unit else SKILL).instantiate()
		view.名称 = original.名称
		view.卡图 = original.卡图
		view.效果 = original.效果
		if view is Unit:
			view.血量 = original.get_meta("base_hp")
			view.攻击力 = original.攻击力
			view.先遣 = original.先遣
		view.mouse_filter = MOUSE_FILTER_IGNORE
		pile_layer.add_child(view)
		previews.append(view)
	_layout_pile()

func _close_pile() -> void:
	for view in previews: view.queue_free()
	previews.clear()
	viewing = -1
	pile_layer.hide()
	turn_button.show()
	get_tree().paused = false
	queue_redraw()

func _exit_tree() -> void:
	if viewing >= 0: get_tree().paused = false

func _layout_pile() -> void:
	if viewing < 0: return
	pile_layer.size = size
	var two_rows := previews.size() > 5
	var columns := mini(previews.size(),5)
	for i in previews.size():
		var center := Vector2(576 + (i%5 - (columns-1)*0.5)*200, 203+285*(i/5) if two_rows else 338)
		_place(previews[i],_screen(center),Vector2(320,480),0.56 if two_rows else 0.61)
	pile_layer.queue_redraw()

func _draw_pile() -> void:
	pile_layer.draw_rect(Rect2(Vector2.ZERO,size),Color("091223fa"))
	pile_layer.draw_set_transform(_screen(Vector2.ZERO),0,Vector2.ONE*k)
	var title := "抽牌堆" if viewing == 0 else "弃牌堆"
	pile_layer.draw_string(font,Vector2(80,44),title+"   ·   %d 张     从堆顶到堆底" % previews.size(),HORIZONTAL_ALIGNMENT_LEFT,800,21,GOLD)
	pile_layer.draw_rect(CLOSE,LINE)
	pile_layer.draw_string(font,Vector2(CLOSE.position.x,42),"关闭  Esc",HORIZONTAL_ALIGNMENT_CENTER,CLOSE.size.x,17,WHITE)
	if previews.is_empty():
		pile_layer.draw_string(font,Vector2(0,334),title+"为空",HORIZONTAL_ALIGNMENT_CENTER,1152,24,MUTED)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse: pointer = event.position
	if viewing >= 0:
		if event.is_action_pressed("ui_cancel"):
			_close_pile()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and CLOSE.has_point((event.position-_screen(Vector2.ZERO))/k)):
				_close_pile()
		return
	if event.is_action_pressed("ui_cancel"):
		_cancel()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R: get_tree().reload_current_scene()
		elif event.keycode == KEY_SPACE and not dragging: end_turn()
		return
	if not (event is InputEventMouseMotion or event is InputEventMouseButton): return
	pointer = event.position
	var local := (pointer-_screen(Vector2.ZERO))/k
	var on_button := BUTTON.has_point(local)
	var pile := _pile_at(local)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and pile >= 0:
			_open_pile(pile)
			return
		if event.pressed and on_button: return
		if phase != Phase.PLAYER: return
		if event.pressed:
			var c := _hit_card()
			if c and not intent.has(c):
				var source := units.find(c) if c is Unit else -1
				if source >= 4: return
				if spent.has(source):
					_note("该随从本轮已攻击")
					return
				dragging = c
				c.modulate.a = 0.5
		elif dragging:
			var card := dragging
			var i := _hit_slot(pointer)
			_cancel()
			if hand.has(card):
				if not _play(card,i,false) and i >= 0: _note("请选择高亮位置")
			elif not attack(units.find(card),i) and i >= 0:
				_note("无法攻击该目标")
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if on_button or pile >= 0 or _hit_card() else CURSOR_ARROW
	queue_redraw()
	overlay.queue_redraw()

func _draw_overlay() -> void:
	if not dragging: return
	var from_hand := hand.has(dragging)
	var start := dragging.get_global_rect().get_center()
	for i in 8:
		var legal := _valid_play(dragging,i,false) if from_hand else can_attack(units.find(dragging),i)
		if legal:
			overlay.draw_rect(Rect2(slots[i]-Vector2(46,51)*k,Vector2(92,102)*k),WHITE if i==_hit_slot(pointer) else GOLD,false,2*k)
	overlay.draw_line(start,pointer,GOLD,2*k,true)
	overlay.draw_circle(pointer,6*k,WHITE)
	var offset := Vector2(14,-25) if pointer.x < size.x/2 else Vector2(-78,-25)
	overlay.draw_texture_rect(dragging.卡图,Rect2(pointer+offset*k,Vector2(64,50)*k),false,Color(1,1,1,0.85))

func _text(s: String, x: float, y: float, h: int, c: Color, width := 340.0) -> void:
	draw_string(font,Vector2(x-width/2,y),s,HORIZONTAL_ALIGNMENT_CENTER,width,h,c)

func _draw() -> void:
	if slots.size()!=8: return
	draw_set_transform(_screen(Vector2.ZERO),0,Vector2.ONE*k)
	for x in [438,767]:
		draw_line(Vector2(x,32),Vector2(x,616),LINE,1)
	_text("敌方手牌   ·   从左向右",224,44,19,CORAL)
	for i in intent.size():
		_text(str(i+1),75+i*99,226,14,GOLD)
	draw_line(Vector2(28,246),Vector2(422,246),LINE,1)
	_text("我的手牌   ·   %d / %d" % [hand.size(),DrawRules.LIMIT],225,282,19,MINT)
	if hand.is_empty(): _text("手牌已用完",225,420,17,MUTED)
	for index in PILES.size():
		var rect: Rect2 = PILES[index]
		var active := rect.has_point((pointer-_screen(Vector2.ZERO))/k)
		draw_rect(rect,LINE if active else Color("15253b"))
		draw_rect(rect,GOLD if active else LINE,false,1.5)
		var caption := "抽牌堆   %d" % deck.size() if index == 0 else "弃牌堆   %d" % discard.size()
		_text(caption+"   ›",rect.get_center().x,607,17,WHITE)
	for i in [0,2,4,6]:
		var y := (slots[i].y-size.y/2)/k+324
		_text("后排 ×2" if i & 2 else "前排 ×1",736,y+5,13,MUTED)
	var title := "我方回合" if phase == Phase.PLAYER else "敌方回合"
	if phase == Phase.FINISHED: title = "胜利" if progress > 0 else "失败"
	_text("第 %02d 轮    %s" % [round_no,title],941,57,25,GOLD)
	_text("敌方重量  %d" % weight(1),848,109,16,CORAL)
	_text("我方重量  %d" % weight(0),1034,109,16,MINT)
	_text("重量差  " + ("%+d" % progress if progress else "0"),941,153,22,WHITE)
	draw_line(Vector2(785,185),Vector2(1097,185),LINE,5)
	for x in range(-LIMIT,LIMIT+1):
		var pos := Vector2(941+x*156.0/LIMIT,185)
		draw_circle(pos,3 if x%5==0 else 1.5,MUTED)
	var dot := Vector2(941+clampi(progress,-LIMIT,LIMIT)*156.0/LIMIT,185)
	draw_line(Vector2(941,185),dot,MINT if progress>0 else CORAL,4)
	draw_circle(dot,10,GOLD,true,-1,true)
	draw_circle(dot,5,WHITE,true,-1,true)
	_text("−%d" % LIMIT,785,214,14,CORAL)
	_text("0",941,214,14,MUTED)
	_text("+%d" % LIMIT,1097,214,14,MINT)
	var c := dragging if dragging else _hit_card()
	if phase == Phase.FINISHED:
		_text("滑块抵达%s终点" % ("我方" if progress>0 else "敌方"),941,282,20,WHITE)
	elif c:
		var stats := "    攻 %d   血 %d" % [c.攻击力,c.血量] if c is Unit else ""
		_text(c.名称+stats,941,265,19,GOLD)
		var info := c.效果
		if c is Unit:
			info = "入场时自身血量 +2" if not c.compact else ("已攻击" if spent.has(units.find(c)) else "每轮可攻击一次")
		var i := _hit_slot(pointer)
		if dragging and i >= 0 and units[i] and not (hand.has(c) and c is Unit):
			if hand.has(c) or can_attack(units.find(c),i):
				info = "目标剩余血量  %d" % maxi(0,units[i].血量-(3 if hand.has(c) else c.攻击力))
			else: info = "不可选中该目标"
		_text(info,941,298,16,WHITE)
	else:
		_text("拖随从到我方空格，拖落雷到目标",941,263,16,WHITE)
		_text("拖动场上随从攻击，灰色表示已行动",941,295,15,MUTED)
	draw_line(Vector2(785,329),Vector2(1097,329),LINE,1)
	for i in log_lines.size():
		_text(log_lines[i],941,369+i*36,17,WHITE if i==0 else MUTED)
	_text("空格  结束回合      R  重开",941,625,13,MUTED)
