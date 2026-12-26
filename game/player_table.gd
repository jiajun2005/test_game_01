extends Node3D

const DrawRules = preload("res://cards/draw_rules.gd")
const MINION = preload("res://cards/minion_card.tscn")
const SKILL = preload("res://cards/skill_card.tscn")
const Card = preload("res://cards/card_base.gd")
const GOLD := Color("e6bb73")
const INK := Color("151b20")
const PAPER := Color("ffe4ad")
const STEP := 0.105
@onready var camera: Camera3D = $PlayerCamera
@onready var hud: Control = $Cards
@onready var stacks := [$DrawPile,$DiscardPile]
enum Phase { PLAYER, ENEMY, FINISHED }
const WIN_STEPS := 22
const LOSS_STEPS := 18
const STEP_LENGTH := 0.27
const DEGREES_PER_STEP := 0.4
@onready var beam: Node3D = $Balance/Fulcrum/BalanceBeam
@onready var seal: Node3D = $JadeRail/JadeSeal
var player_weight := 0
var enemy_weight := 0
var progress := 0
var shown_steps := 0.0
var movement: Tween
var phase := Phase.PLAYER
var round_no := 0
@onready var turn_panel: VBoxContainer = $Cards/TurnPanel
@onready var turn_label: Label = $Cards/TurnPanel/Phase
@onready var end_turn: Button = $Cards/TurnPanel/EndTurn
@onready var enemy_timer: Timer = $EnemyTimer
@onready var enemy_backs: Node3D = $EnemyHand
var enemy_hand: Array[Card] = []
var next_attacker := 4
@onready var mirror_surface: SubViewport = $EnemyMirror/Surface
@onready var mirror_glass: Control = $EnemyMirror/Surface/Glass
var deck: Array[Card] = []
var hand: Array[Card] = []
var discard: Array[Card] = []
const Unit = preload("res://cards/minion_card.gd")
@onready var initial_camera := camera.transform
var view := 0
var dragging: Card
var attack_from := -1
var spent := {}
var aim := Line2D.new()
var slots: Array[Node3D] = []
var highlights: Array[MeshInstance3D] = []
var units: Array[Unit] = []
var faces: Array[Sprite3D] = []
var hovered: Card
var font := SystemFont.new()
var anchors: Array[Vector2] = []
var motions := {}
var ratio := 1.0
var spacing := 0.0
var edge_mesh := BoxMesh.new()
var paper_mesh := BoxMesh.new()

var tips := preload("res://cards/card_tips.gd").new()

func _process(_delta: float) -> void:
	if dragging or phase == Phase.FINISHED: return
	var candidate := hovered
	if not candidate:
		var index := _slot_at(hud.get_global_mouse_position())
		if index >= 0 and units[index]:
			candidate = units[index]
			# 隐藏的原牌仅提供悬浮详情的位置和数据。
			candidate.scale = Vector2.ONE*ratio*0.4
			candidate.position = camera.unproject_position(slots[index].global_position)-candidate.pivot_offset
	tips.inspect(candidate)

func _ready() -> void:
	hud.add_child(tips)
	aim.z_index = 25
	aim.default_color = GOLD
	aim.end_cap_mode = Line2D.LINE_CAP_ROUND
	hud.add_child(aim)
	font.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC"])
	font.font_weight = 600
	_prepare_mesh(edge_mesh,Vector3(3.02,STEP,2.04),INK)
	_prepare_mesh(paper_mesh,Vector3(3.03,STEP*0.68,2.05),Color("e4bc80"))
	for i in 10:
		var c: Card = (MINION if i < 3 else SKILL).instantiate()
		c.hand_view = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.hide()
		hud.add_child(c)
		deck.append(c)
		if c is Unit: c.set_meta("base_hp",c.血量)
	beam.get_node("Slider").hide()
	$JadeRail.reparent(beam,true)
	_create_slots()
	deck.shuffle()
	hud.draw.connect(_draw_labels)
	hud.resized.connect(_layout)
	get_window().mouse_exited.connect(_cancel_drag)
	turn_label.add_theme_font_override("font",font)
	end_turn.add_theme_font_override("font",font)
	for state in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal":GOLD,"hover":PAPER,"pressed":Color("bc8848"),"disabled":INK}[state]
		style.border_color = GOLD
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		end_turn.add_theme_stylebox_override(state,style)
		var key: String = "font_color" if state=="normal" else "font_"+state+"_color"
		end_turn.add_theme_color_override(key,PAPER if state=="disabled" else INK)
	end_turn.pressed.connect(_turn_button_pressed)
	enemy_timer.timeout.connect(_enemy_step)
	mirror_glass.draw.connect(_draw_mirror)
	$EnemyMirror.texture = mirror_surface.get_texture()
	preload("res://cards/vanguard.gd").deploy(deck,_summon)
	if phase != Phase.FINISHED: _start_player_turn()
	else: refresh()

func _weight(first: int) -> int:
	var total := 0
	for i in range(first,first+4):
		if units[i]:
			total += units[i].血量 * (2 if (i%4) >= 2 else 1)
	return total

func _balance_changed() -> void:
	if phase == Phase.FINISHED: return
	player_weight = _weight(0)
	enemy_weight = _weight(4)
	var difference := player_weight-enemy_weight
	var next := clampi(difference,-LOSS_STEPS,WIN_STEPS)
	if progress != next:
		progress = next
		if movement: movement.kill()
		# 两个属性共用插值曲线，每格的倾角和滑动距离固定。
		movement = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		movement.tween_method(_move_balance,shown_steps,float(progress),0.38)
	hud.queue_redraw()
	if difference >= WIN_STEPS or difference <= -LOSS_STEPS:
		phase = Phase.FINISHED
		enemy_timer.stop()
		for glow in highlights: glow.hide()
		turn_label.text = "我方胜利" if difference > 0 else "我方失败"
		turn_label.add_theme_color_override("font_color",Color("6df1ca") if difference>0 else Color("ff9672"))
		end_turn.text = "再来一局"
		end_turn.disabled = false
		tips.inspect(null)

func _move_balance(steps: float) -> void:
	shown_steps = steps
	beam.rotation.z = deg_to_rad(steps*DEGREES_PER_STEP)
	seal.position.x = -steps*STEP_LENGTH

func _turn_button_pressed() -> void:
	if phase == Phase.FINISHED:
		get_tree().reload_current_scene()
	else:
		_end_player_turn()

func _draw_balance() -> void:
	var accent := Color("63e4c3") if progress>0 else (Color("ff9274") if progress<0 else PAPER)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("151b20f5")
	bg.border_color = GOLD
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(7)
	hud.draw_set_transform(turn_panel.position-Vector2(0,126)*ratio,0,Vector2.ONE*ratio)
	hud.draw_style_box(bg,Rect2(0,0,176,110))
	hud.draw_string(font,Vector2(0,26),"我方 %d   ·   敌方 %d" % [player_weight,enemy_weight],HORIZONTAL_ALIGNMENT_CENTER,176,16,PAPER)
	hud.draw_string(font,Vector2(0,61),"滑块  %+d 格" % progress,HORIZONTAL_ALIGNMENT_CENTER,176,23,accent)
	hud.draw_line(Vector2(16,73),Vector2(160,73),Color("825533"),1.5)
	hud.draw_string(font,Vector2(0,96),"胜 +%d    败 −%d" % [WIN_STEPS,LOSS_STEPS],HORIZONTAL_ALIGNMENT_CENTER,176,15,GOLD)

func _start_player_turn() -> void:
	round_no += 1
	_generate_enemy_hand()
	spent.clear()
	for face in faces:
		if face: face.modulate = Color.WHITE
	phase = Phase.PLAYER
	turn_label.text = "第 %d 回合 · 我方" % round_no
	end_turn.disabled = false
	draw_cards(DrawRules.PER_TURN)

func _end_player_turn() -> void:
	if phase != Phase.PLAYER: return
	if dragging: _drop(-1)
	phase = Phase.ENEMY
	turn_label.text = "第 %d 回合 · 对方" % round_no
	end_turn.disabled = true
	discard.append_array(hand)
	hand.clear()
	refresh()
	next_attacker = 4
	enemy_timer.start()

func _generate_enemy_hand() -> void:
	for scene in [SKILL,SKILL,MINION]:
		var card: Card = scene.instantiate()
		card.hand_view = true
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size = Vector2(316,452)
		mirror_glass.add_child(card)
		enemy_hand.append(card)
	_arrange_enemy_hand()

func _arrange_enemy_hand() -> void:
	while enemy_backs.get_child_count() > enemy_hand.size():
		var first := enemy_backs.get_child(0)
		enemy_backs.remove_child(first)
		first.queue_free()
	while enemy_backs.get_child_count() < enemy_hand.size():
		var back := Sprite3D.new()
		back.texture = $DrawPile/Back.texture
		back.pixel_size = 0.004
		enemy_backs.add_child(back)
	for i in enemy_hand.size():
		var offset := i-(enemy_hand.size()-1)*0.5
		var back := enemy_backs.get_child(i) as Sprite3D
		back.position = Vector3(-0.035*i,-0.16*absf(offset),1.14*offset)
		back.basis = Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT)*Basis(Vector3(1,0,0),-deg_to_rad(30))*Basis(Vector3.BACK,-offset*0.23)
	for i in enemy_hand.size():
		enemy_hand[i].position = Vector2(442+(i-(enemy_hand.size()-1)*0.5)*322,174)
	mirror_glass.queue_redraw()
	mirror_surface.render_target_update_mode = SubViewport.UPDATE_ONCE

func _enemy_target(source: int) -> int:
	var lane := source%2
	for i in [lane,lane+2,1-lane,3-lane]:
		if units[i]: return i
	return -1

func _enemy_step() -> void:
	if phase != Phase.ENEMY: return
	for glow in highlights: glow.hide()
	if not enemy_hand.is_empty():
		var card: Card = enemy_hand.pop_front()
		var target := -1
		for i in 4:
			if card is Unit:
				if not units[i+4]: target = i+4
			elif units[i]:
				target = i
			if target >= 0: break
		card.hide()
		if target < 0:
			card.queue_free()
		elif card is Unit:
			card.reparent(hud,false)
			_summon(card,target)
		else:
			card.execute_effect(units[target])
			card.queue_free()
		_arrange_enemy_hand()
		_show_enemy_action(target)
		return
	while next_attacker < units.size():
		var source := next_attacker
		next_attacker += 1
		if not units[source]: continue
		var target := _enemy_target(source)
		if target < 0: continue
		faces[source].modulate = Color("92989e")
		units[target].血量 -= units[source].攻击力
		_show_enemy_action(target)
		return
	_start_player_turn()

func _show_enemy_action(target: int) -> void:
	if phase == Phase.FINISHED:
		refresh()
		return
	if target >= 0:
		highlights[target].mesh.material.albedo_color = Color("fe704a")
		highlights[target].show()
	refresh()
	enemy_timer.start()

func _draw_mirror() -> void:
	# 镜面与手牌共用离屏视口，牌序始终与实际出牌顺序一致。
	for inset in [0,9,16,36,41,52,57]:
		var a := float(inset)
		var b := 1200-a
		var d := 730-a
		var cut := 90.0 - a*0.5
		var outline := PackedVector2Array([Vector2(a+cut,a),Vector2(b-cut,a),
			Vector2(b,a+cut),Vector2(b,d-cut),Vector2(b-cut,d),Vector2(a+cut,d),
			Vector2(a,d-cut),Vector2(a,a+cut)])
		var colors := {0:INK,9:GOLD,16:Color("783426"),36:INK,41:GOLD,52:INK,57:Color("184547")}
		mirror_glass.draw_colored_polygon(outline,colors[inset])
	for x in [214,410,806]:
		mirror_glass.draw_colored_polygon(PackedVector2Array([Vector2(x,58),Vector2(x+68,58),
			Vector2(x-84,672),Vector2(x-152,672)]),Color(0.74,1,1,0.055))
	for side in [-1,1]:
		var p := Vector2(600+side*211,124)
		mirror_glass.draw_line(p,p+Vector2(side*197,0),GOLD,3)
		mirror_glass.draw_circle(p,8,GOLD)
		for y in [85,645]:
			var center := Vector2(600+side*515,y)
			mirror_glass.draw_circle(center,23,GOLD)
			mirror_glass.draw_circle(center,17,INK)
			mirror_glass.draw_circle(center,10,Color("dd6243"))
	mirror_glass.draw_string(font,Vector2(0,142),"敌方手牌  ·  %d" % enemy_hand.size(),HORIZONTAL_ALIGNMENT_CENTER,1200,48,PAPER)
	if enemy_hand.is_empty():
		mirror_glass.draw_string(font,Vector2(0,412),"手牌已尽",HORIZONTAL_ALIGNMENT_CENTER,1200,50,GOLD)

func _create_slots() -> void:
	for i in 8:
		var row := ("Player" if i < 4 else "Enemy") + ("FrontTray" if i%4 < 2 else "RearTray")
		units.append(null)
		faces.append(null)
		var tray := $Balance/Fulcrum/BalanceBeam.get_node(row) as MeshInstance3D
		var slot := Node3D.new()
		tray.add_child(slot)
		slot.position = Vector3(0,tray.get_aabb().end.y+0.04,-1.08 if i%2==0 else 1.08)
		slots.append(slot)
		var glow := MeshInstance3D.new()
		glow.mesh = BoxMesh.new()
		_prepare_mesh(glow.mesh,Vector3(2.48,0.015,1.84),Color("48eabd"))
		glow.hide()
		slot.add_child(glow)
		highlights.append(glow)

func _summon(c: Unit, index: int) -> bool:
	units[index] = c
	c.enemy = index >= 4
	c.compact = true
	c.execute_effect(c)
	# 用预制体生成纹理，场上只渲染托盘下的 3D 卡牌。
	var surface := SubViewport.new()
	surface.size = Vector2i(348,496)
	surface.transparent_bg = true
	surface.disable_3d = true
	surface.gui_disable_input = true
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	var face := Sprite3D.new()
	face.name = "Minion"
	slots[index].add_child(face)
	face.add_child(surface)
	face.texture = surface.get_texture()
	face.pixel_size = 0.00485
	face.basis = Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
	face.position.y = 0.022
	var print_card := Unit.new()
	print_card.hand_view = true
	print_card.compact = true
	print_card.enemy = c.enemy
	print_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	print_card.size = Vector2(surface.size)
	surface.add_child(print_card)
	c.copy_face(print_card)
	c.hide()
	faces[index] = face
	c.health_changed.connect(_health_changed.bind(index,print_card))
	_balance_changed()
	return phase != Phase.FINISHED

func _health_changed(_before: int, hp: int, index: int, print_card: Unit) -> void:
	var c := units[index]
	_balance_changed()
	if hp > 0:
		c.copy_face(print_card)
		print_card.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	c.health_changed.disconnect(_health_changed.bind(index,print_card))
	units[index] = null
	faces[index].hide()
	faces[index].queue_free()
	faces[index] = null
	spent.erase(c)
	if c.enemy: c.queue_free()
	else: discard.append(c)

func _slot_at(point: Vector2) -> int:
	if view == 2: return -1
	var origin := camera.project_ray_origin(point)
	var direction := camera.project_ray_normal(point)
	for i in slots.size():
		var slot := slots[i]
		var plane := Plane(slot.global_basis.y.normalized(),slot.global_position)
		var hit = plane.intersects_ray(origin,direction)
		if hit == null: continue
		var p := slot.to_local(hit)
		if absf(p.x) <= 1.26 and absf(p.z) <= 1.06: return i
	return -1

func can_attack(source: int, target: int) -> bool:
	if phase != Phase.PLAYER or source < 0 or source >= 4: return false
	if target < 0 or target >= units.size() or source == target: return false
	if not units[source] or not units[target] or spent.has(units[source]): return false
	# 敌方后排仅在同列前排为空时可被攻击。
	return target < 6 or not units[target-2]

func attack(source: int, target: int) -> bool:
	if not can_attack(source,target): return false
	var attacker := units[source]
	spent[attacker] = true
	faces[source].modulate = Color("92989e")
	units[target].血量 -= attacker.攻击力
	refresh()
	return true

func _valid_target(index: int) -> bool:
	if index < 0 or not dragging: return false
	if attack_from >= 0: return can_attack(attack_from,index)
	return (index < 4 and units[index] == null) if dragging is Unit else (units[index] != null)

func _move_drag(point: Vector2) -> void:
	if attack_from >= 0:
		aim.visible = view != 2
		aim.width = 4*ratio
		aim.points = PackedVector2Array([camera.unproject_position(slots[attack_from].global_position),point])
	else:
		dragging.position = point-dragging.pivot_offset+Vector2(0,70)*ratio
	var target := _slot_at(point)
	for i in slots.size():
		highlights[i].visible = _valid_target(i)
		if highlights[i].visible:
			highlights[i].mesh.material.albedo_color = PAPER if target==i else Color("247d72")

func _drop(index: int) -> void:
	var c := dragging
	if attack_from >= 0:
		var source := attack_from
		attack_from = -1
		aim.clear_points()
		dragging = null
		for glow in highlights: glow.hide()
		attack(source,index)
		return
	elif _valid_target(index):
		hand.erase(c)
		if c is Unit:
			_summon(c,index)
		else:
			c.execute_effect(units[index])
			discard.append(c)
	dragging = null
	for glow in highlights: glow.hide()
	refresh()

func _toggle_view() -> void:
	view = (view+1)%3
	enemy_backs.visible = view != 2
	match view:
		0: camera.transform = initial_camera
		1: camera.transform = Transform3D(Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP),Vector3(-0.6,29.5,0))
		2: camera.transform = Transform3D(Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT),Vector3(-2.5,9.1,0))
	_hover(null)
	_layout()

func _prepare_mesh(mesh: BoxMesh, dimensions: Vector3, color: Color) -> void:
	mesh.size = dimensions
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	mesh.material = material

func _stack(node: Node3D, count: int) -> void:
	var layers := node.get_node("Layers")
	while layers.get_child_count() > count:
		var last := layers.get_child(-1)
		layers.remove_child(last)
		last.queue_free()
	while layers.get_child_count() < count:
		var card := MeshInstance3D.new()
		card.mesh = edge_mesh
		card.position.y = STEP*(layers.get_child_count()+0.5)
		layers.add_child(card)
		var paper := MeshInstance3D.new()
		paper.mesh = paper_mesh
		card.add_child(paper)
	node.get_node("Back").position.y = STEP*count+0.009
	node.get_node("Back").modulate = Color.WHITE if count else Color(0.43,0.41,0.4)

func draw_cards(count: int) -> void:
	for i in count:
		DrawRules.draw_one(deck,hand,discard)
	refresh()

func discard_card(card: Card) -> void:
	if not hand.has(card): return
	hand.erase(card)
	discard.append(card)
	refresh()

func refresh() -> void:
	_hover(null)
	for pile in [deck,discard]:
		for c in pile: c.hide()
	_stack(stacks[0],deck.size())
	_stack(stacks[1],discard.size())
	_layout()

func _layout() -> void:
	if not hud: return
	var screen := hud.size
	if screen.x <= 0 or screen.y <= 0: return
	ratio = minf(screen.x/1152.0,screen.y/648.0)
	turn_panel.scale = Vector2.ONE*ratio
	turn_panel.position = screen*Vector2(0.5,0.5)+Vector2(302,-44)*ratio
	camera.fov = rad_to_deg(2*atan(tan(deg_to_rad(27.5 if view == 0 else 25.0))*screen.y/(648*ratio)))
	anchors.clear()
	var spread := 310.0 if view == 1 else 436.0
	spacing = minf(92.0,spread/maxi(1,hand.size()-1))*ratio
	for i in hand.size():
		var c := hand[i]
		c.custom_minimum_size = Vector2.ZERO
		c.size = Vector2(160,240)
		c.pivot_offset = c.size/2
		var offset := (i-(hand.size()-1)*0.5)*spacing
		anchors.append(Vector2(screen.x/2+offset,screen.y-76*ratio))
		c.show()
		if c != dragging: _pose(c,i,false)
	hud.queue_redraw()

func _pose(c: Card, i: int, animate: bool) -> void:
	var focus := hovered == c
	var pos := anchors[i]-c.pivot_offset-Vector2(0,31*ratio if focus else 0)
	var zoom := Vector2.ONE*ratio*(0.65 if focus else 0.54)
	var tint := Color(1.24,1.18,1.07) if focus else Color.WHITE
	c.z_index = 20 if focus else i
	if motions.has(c) and motions[c].is_valid(): motions[c].kill()
	if animate:
		var tween := c.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motions[c] = tween
		tween.tween_property(c,"position",pos,0.14)
		tween.tween_property(c,"scale",zoom,0.14)
		tween.tween_property(c,"modulate",tint,0.14)
	else:
		c.position = pos
		c.scale = zoom
		c.modulate = tint

func _hover(next: Card) -> void:
	if hovered == next: return
	var old := hovered
	hovered = next
	for i in hand.size():
		if hand[i] == old or hand[i] == next: _pose(hand[i],i,true)

func _cancel_drag() -> void:
	if dragging: _drop(-1)
	_hover(null)

func _hand_at(point: Vector2) -> Card:
	for i in hand.size():
		var delta := point-anchors[i]
		var top := -109.0 if hovered==hand[i] else -65.0
		var half := minf(spacing/2,43.2*ratio)
		if absf(delta.x)<=half and delta.y>=top*ratio and delta.y<=65*ratio:
			return hand[i]
	if hovered and hovered.get_global_rect().has_point(point): return hovered
	return null

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_end_player_turn()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and dragging:
			_drop(-1)
		return
	if event is InputEventMouseMotion:
		if phase == Phase.FINISHED: return
		if dragging: _move_drag(event.position)
		else: _hover(_hand_at(event.position))
		return
	if not event is InputEventMouseButton: return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_toggle_view()
			if dragging: _move_drag(event.position)
		return
	if event.button_index != MOUSE_BUTTON_LEFT: return
	if not event.pressed:
		if dragging: _drop(_slot_at(event.position))
		return
	if end_turn.get_global_rect().has_point(event.position): return
	if phase != Phase.PLAYER: return
	var card := _hand_at(event.position)
	if not card:
		var source := _slot_at(event.position)
		if source < 0 or source >= 4 or not units[source] or spent.has(units[source]): return
		_hover(null)
		tips.inspect(null)
		attack_from = source
		dragging = units[source]
		_move_drag(event.position)
		return
	_hover(null)
	tips.inspect(null)
	dragging = card
	if motions.has(card) and motions[card].is_valid(): motions[card].kill()
	card.z_index = 30
	card.scale = Vector2.ONE*ratio*0.5
	card.modulate = Color(1,1,1,0.8)
	_move_drag(event.position)

func _draw_labels() -> void:
	if view == 2: return
	_draw_balance()
	for i in 2:
		var pos := camera.unproject_position(stacks[i].global_position + Vector3(-1.6,0,0))
		if view == 1:
			pos.x += (-74 if i == 0 else 74)*ratio
		elif view == 0:
			pos.x += (-22 if i == 0 else 22)*ratio
		var count := deck.size() if i==0 else discard.size()
		var text := ("抽牌堆" if i==0 else "弃牌堆")+"   "+str(count)
		hud.draw_set_transform(pos,0,Vector2.ONE*ratio)
		var style := StyleBoxFlat.new()
		style.bg_color = INK
		style.border_color = GOLD
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		hud.draw_style_box(style,Rect2(-59,0,118,32))
		hud.draw_string(font,Vector2(-59,22),text,HORIZONTAL_ALIGNMENT_CENTER,118,16,PAPER)
