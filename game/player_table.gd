extends Node3D

signal resolved(won: bool)
const Journey = preload("res://run/journey.gd")
var journey: Journey

const DrawRules = preload("res://cards/system/draw_rules.gd")
const BattlePlan = preload("res://battles/plan.gd")
@export var battle_plan: BattlePlan = preload("res://battles/default.tres")
var cost := preload("res://cards/system/turn_cost.gd").new()
const Card = preload("res://cards/system/card_base.gd")
const GOLD := Color("e6bb73")
const INK := Color("151b20")
const PAPER := Color("ffe4ad")
const STEP := 0.105
@onready var camera: Camera3D = $PlayerCamera
@onready var room_camera: Camera3D = $RoomCamera
@onready var hud: Control = $Cards
@onready var stacks := [$DrawPile,$DiscardPile]
enum Phase { PLAYER, ENEMY, FINISHED }
const WIN_RAIL_STEPS := 22.0
const LOSS_RAIL_STEPS := 18.0
const STEP_LENGTH := 0.27
const SLOT_SIZE := Vector2(4.7, 3.2)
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
@onready var mirror_glass: Control = $CardPrints/Glass
@onready var reflection: Camera3D = $EnemyMirror/Surface/Reflection
var deck: Array[Card] = []
var hand: Array[Card] = []
var discard: Array[Card] = []
@onready var initial_camera := camera.transform
var view := 0
var dragging: Card
var attack_from := -1
var print_cards := {}
var engine := preload("res://engine/battle_engine.gd").new()
var aim := Line2D.new()
var slots: Array[Node3D] = []
var highlights: Array[MeshInstance3D] = []
var units: Array[Card] = []
var faces: Array[Sprite3D] = []
var hovered: Card
var font := SystemFont.new()
var anchors: Array[Vector2] = []
var motions := {}
var ratio := 1.0
var spacing := 0.0
var edge_mesh := BoxMesh.new()
var paper_mesh := BoxMesh.new()

var gallery := preload("res://cards/system/card_gallery.gd").new()
var pile_buttons: Array[Button] = []
var starting_cards := []

var tips := preload("res://cards/system/card_tips.gd").new()

func _process(_delta: float) -> void:
	_update_reflection()
	if room_camera.current or dragging or phase == Phase.FINISHED: return
	var candidate := hovered
	if not candidate:
		var index := _slot_at(hud.get_global_mouse_position())
		if index >= 0 and units[index]:
			candidate = units[index]
			# Use the hidden original for hover bounds and details.
			candidate.scale = Vector2.ONE*ratio*0.4
			candidate.position = camera.unproject_position(slots[index].global_position)-candidate.pivot_offset
	tips.inspect(candidate)

func _ready() -> void:
	if journey:
		battle_plan = journey.opponent.plan
		if journey.relic: cost.limit += 1
	elif get_tree().has_meta("trial_plan"):
		battle_plan = get_tree().get_meta("trial_plan")
	engine.draw_requested.connect(_draw_cards)
	engine.changed.connect(_health_changed)
	engine.attack_changed.connect(_refresh_unit)
	room_camera.look_at(Vector3(0, 2.7, 0))
	get_window().focus_exited.connect(_leave_room_view)
	hud.add_child(tips)
	aim.z_index = 25
	aim.default_color = GOLD
	aim.end_cap_mode = Line2D.LINE_CAP_ROUND
	hud.add_child(aim)
	font.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC"])
	font.font_weight = 600
	_prepare_mesh(edge_mesh,Vector3(3.02,STEP,2.04),INK)
	_prepare_mesh(paper_mesh,Vector3(3.03,STEP*0.68,2.05),Color("e4bc80"))
	var starting := preload("res://cards/system/deck.gd").load_starting()
	deck = journey.build(hud) if journey else starting.build(hud)
	if not journey:
		for scene in starting.cards:
			if scene: starting_cards.append(Journey.definition_for(scene))
	add_child(gallery)
	gallery.fetch = _card_groups
	gallery.prepare = _prepare_gallery
	for i in 2:
		var b := gallery.button(hud,"",Rect2(0,0,134,38),gallery.open.bind(i+1))
		b.z_index = 8
		b.mouse_entered.connect(_highlight_pile.bind(i,true))
		b.mouse_exited.connect(_highlight_pile.bind(i,false))
		pile_buttons.append(b)
	_create_slots()
	hud.draw.connect(_draw_labels)
	hud.resized.connect(_layout)
	get_window().mouse_exited.connect(_cancel_drag)
	turn_label.add_theme_font_override("font",font)
	$Cards/TurnPanel/Cost.add_theme_font_override("font",font)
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
	$EnemyMirror.material_override.set_shader_parameter("reflection", mirror_surface.get_texture())
	_update_reflection()
	# Evaluate victory only after both sides have deployed.
	for i in 4:
		var scene: PackedScene = battle_plan.formation[i]
		if scene:
			var unit := preload("res://cards/system/deck.gd").create_card(scene,hud)
			if unit and unit.is_minion(): _summon(unit,4+i)
			elif unit: unit.queue_free()
	preload("res://cards/system/vanguard.gd").deploy(deck,_summon)
	engine.settled.connect(_balance_changed)
	_balance_changed()
	if phase != Phase.FINISHED: _start_player_turn()
	else: refresh()

func _weight(first: int) -> int:
	return engine.weight(first == 4)

func _balance_changed() -> void:
	if phase == Phase.FINISHED: return
	player_weight = _weight(0)
	enemy_weight = _weight(4)
	var difference := player_weight-enemy_weight
	var next := clampi(difference,-battle_plan.loss_steps,battle_plan.win_steps)
	if progress != next:
		progress = next
		if movement: movement.kill()
		movement = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		movement.tween_method(_move_balance,shown_steps,float(progress),0.38)
	hud.queue_redraw()
	if difference >= battle_plan.win_steps or difference <= -battle_plan.loss_steps:
		phase = Phase.FINISHED
		enemy_timer.stop()
		for glow in highlights: glow.hide()
		turn_label.text = "我方胜利" if difference > 0 else "我方失败"
		turn_label.add_theme_color_override("font_color",Color("6df1ca") if difference>0 else Color("ff9672"))
		end_turn.text = "查看结算" if journey else "再来一局"
		end_turn.disabled = false
		tips.inspect(null)

func _move_balance(steps: float) -> void:
	shown_steps = steps
	# Map each threshold to its end of the fixed-length rail.
	var travel := steps * (WIN_RAIL_STEPS / battle_plan.win_steps if steps >= 0 else LOSS_RAIL_STEPS / battle_plan.loss_steps)
	seal.position.x = -travel*STEP_LENGTH

func _turn_button_pressed() -> void:
	if phase == Phase.FINISHED:
		if journey:
			end_turn.disabled = true
			resolved.emit(progress > 0)
		else:
			get_tree().reload_current_scene()
	else:
		_end_player_turn()

func _draw_balance() -> void:
	var accent := Color("63e4c3") if progress>0 else (Color("ff9274") if progress<0 else PAPER)
	var bg := gallery.style(Color("101b20f5"),Color("b08a52"))
	hud.draw_set_transform(turn_panel.position-Vector2(0,139)*ratio,0,Vector2.ONE*ratio)
	hud.draw_style_box(bg,Rect2(-12,0,200,turn_panel.size.y+151))
	hud.draw_string(font,Vector2(0,28),"我方 %d    ·    敌方 %d" % [player_weight,enemy_weight],HORIZONTAL_ALIGNMENT_CENTER,176,16,PAPER)
	hud.draw_string(font,Vector2(0,61),"重量差  %+d" % progress,HORIZONTAL_ALIGNMENT_CENTER,176,22,accent)
	var x := 88.0+80.0*progress/(battle_plan.win_steps if progress>=0 else battle_plan.loss_steps)
	hud.draw_line(Vector2(8,79),Vector2(88,79),Color("804536"),6)
	hud.draw_line(Vector2(88,79),Vector2(168,79),Color("236456"),6)
	hud.draw_line(Vector2(88,73),Vector2(88,85),PAPER,1.5)
	hud.draw_line(Vector2(88,79),Vector2(x,79),accent,5)
	hud.draw_circle(Vector2(x,79),6,INK)
	hud.draw_circle(Vector2(x,79),4.5,accent)
	hud.draw_string(font,Vector2(5,108),"败 −%d" % battle_plan.loss_steps,HORIZONTAL_ALIGNMENT_LEFT,78,15,Color("ffab8e"))
	hud.draw_string(font,Vector2(93,108),"胜 +%d" % battle_plan.win_steps,HORIZONTAL_ALIGNMENT_RIGHT,78,15,Color("89dbbf"))
	hud.draw_line(Vector2(0,123),Vector2(176,123),Color("755c38"),1)

func _start_player_turn() -> void:
	round_no += 1
	cost.reset()
	_generate_enemy_hand()
	engine.begin_turn()
	for face in faces:
		if face: face.modulate = Color.WHITE
	phase = Phase.PLAYER
	end_turn.text = "结束回合"
	turn_label.text = "第 %d 回合 · 我方" % round_no
	end_turn.disabled = false
	draw_cards(DrawRules.PER_TURN)

func _end_player_turn() -> void:
	if phase != Phase.PLAYER: return
	if dragging: _drop(-1)
	phase = Phase.ENEMY
	end_turn.text = "敌方行动中"
	turn_label.text = "第 %d 回合 · 对方" % round_no
	end_turn.disabled = true
	discard.append_array(hand)
	hand.clear()
	refresh()
	next_attacker = 4
	enemy_timer.start()

func _generate_enemy_hand() -> void:
	for scene in battle_plan.choose_hand(round_no):
		if not scene: continue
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
		back.double_sided = false
		enemy_backs.add_child(back)
		var face := Sprite3D.new()
		face.name = "Face"
		face.double_sided = false
		face.rotation.y = PI
		# Pre-flip the ink so that reflected text reads normally.
		face.flip_h = true
		face.texture = $CardPrints.get_texture()
		face.region_enabled = true
		back.add_child(face)
	var count := enemy_hand.size()
	$CardPrints.size = Vector2i(320 * maxi(1, count), 456)
	var width := minf(7.2, 18.0 / maxi(1, count))
	for i in count:
		var back := enemy_backs.get_child(i) as Sprite3D
		back.position.z = (i - (count - 1) * 0.5) * width * 1.04
		back.basis = Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
		back.pixel_size = width / back.texture.get_width()
		var face := back.get_node("Face") as Sprite3D
		face.pixel_size = width / 316.0
		enemy_hand[i].position = Vector2(320 * i + 2, 2)
		face.region_rect = Rect2(enemy_hand[i].position, Vector2(316, 452))
	$CardPrints.render_target_update_mode = SubViewport.UPDATE_ONCE

func _enemy_target(source: int) -> int:
	return engine.enemy_target(source)

func _enemy_step() -> void:
	if phase != Phase.ENEMY: return
	for glow in highlights: glow.hide()
	if not enemy_hand.is_empty():
		var card: Card = enemy_hand.pop_front()
		var target := engine.intent_target(card.model)
		card.hide()
		if journey and target >= 0 and card.definition.id == "cast_curse":
			journey.add_card(journey.CURSE)
			discard.append(journey.Deck.create_card(journey.CURSE,hud))
			card.queue_free()
			refresh()
		elif target < 0:
			card.queue_free()
		elif card.is_minion():
			card.reparent(hud,false)
			_summon(card,target,true)
		else:
			engine.play(card.model,target,true)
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
		engine.attack(source,target,true)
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

func _update_reflection() -> void:
	# The off-axis frustum passes through the mirror rim. Its near plane
	# clips the solid backing and anything behind the glass.
	var eye := get_viewport().get_camera_3d()
	if not eye: return
	var center: Vector3 = $EnemyMirror.global_position
	var delta_eye := eye.global_position - center
	var distance := -delta_eye.x
	if distance <= 0.01: return
	reflection.global_position = center + Vector3(distance, delta_eye.y, delta_eye.z)
	reflection.set_frustum($EnemyMirror.mesh.size.x, Vector2(delta_eye.z, -delta_eye.y), distance, distance + 100.0)

func _create_slots() -> void:
	for i in 8:
		units.append(null)
		faces.append(null)
		var slot := Node3D.new()
		$Board.add_child(slot)
		# Both front ranks face the center. Rear ranks retain their double weight.
		var depth := 2.65 if i % 4 < 2 else 7.55
		slot.position = Vector3(-depth if i < 4 else depth, 0, -3.04 if i % 2 == 0 else 3.04)
		var outline := MeshInstance3D.new()
		outline.mesh = BoxMesh.new()
		_prepare_mesh(outline.mesh, Vector3(SLOT_SIZE.x, 0.01, SLOT_SIZE.y), Color("b48351"))
		slot.add_child(outline)
		var inset := MeshInstance3D.new()
		inset.mesh = BoxMesh.new()
		_prepare_mesh(inset.mesh, Vector3(SLOT_SIZE.x - 0.12, 0.014, SLOT_SIZE.y - 0.12), Color("253936" if i < 4 else "502729"))
		slot.add_child(inset)
		slots.append(slot)
		var glow := MeshInstance3D.new()
		glow.mesh = BoxMesh.new()
		_prepare_mesh(glow.mesh,Vector3(SLOT_SIZE.x,0.025,SLOT_SIZE.y),Color("48eabd"))
		glow.hide()
		slot.add_child(glow)
		highlights.append(glow)

func _summon(c: Card, index: int, played := false) -> bool:
	units[index] = c
	c.enemy = index >= 4
	# Render the original library scene with its default layout and live battle stats.
	var scene: PackedScene = load(c.scene_file_path)
	var print_card := scene.instantiate() as Card
	print_card.model = c.model
	print_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var surface := SubViewport.new()
	surface.size = Vector2i(print_card.size)
	surface.transparent_bg = true
	surface.disable_3d = true
	surface.gui_disable_input = true
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	var face := Sprite3D.new()
	face.name = "Minion"
	slots[index].add_child(face)
	face.add_child(surface)
	face.texture = surface.get_texture()
	face.pixel_size = minf(SLOT_SIZE.x / surface.size.y, SLOT_SIZE.y / surface.size.x) * 0.98
	face.basis = Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
	face.position.y = 0.035
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://board_card.gdshader")
	ink.set_shader_parameter("print_texture", surface.get_texture())
	face.material_override = ink
	surface.add_child(print_card)
	c.hide()
	faces[index] = face
	print_cards[index] = print_card
	engine.play(c.model,index,c.enemy,played)
	return phase != Phase.FINISHED

func _refresh_unit(index: int) -> void:
	var print_card: Card = print_cards[index]
	print_card.queue_redraw()
	print_card.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE

func _health_changed(index: int, _before: int, hp: int) -> void:
	var c := units[index]
	if hp > 0:
		_refresh_unit(index)
		return
	print_cards.erase(index)
	units[index] = null
	faces[index].hide()
	faces[index].queue_free()
	faces[index] = null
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
		if absf(p.x) <= SLOT_SIZE.x / 2 and absf(p.z) <= SLOT_SIZE.y / 2: return i
	return -1

func can_attack(source: int, target: int) -> bool:
	return phase == Phase.PLAYER and engine.can_attack(source,target,false)

func attack(source: int, target: int) -> bool:
	if not can_attack(source,target): return false
	faces[source].modulate = Color("92989e")
	engine.attack(source,target,false)
	refresh()
	return true

func _valid_target(index: int) -> bool:
	if index < 0 or index >= units.size() or not dragging: return false
	if attack_from >= 0: return can_attack(attack_from,index)
	if phase != Phase.PLAYER or not hand.has(dragging) or not cost.can_pay(dragging.cost): return false
	return engine.can_play(dragging.model,index,false)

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
	elif _valid_target(index) and cost.pay(c.cost):
		hand.erase(c)
		if c.is_minion():
			_summon(c,index,true)
		else:
			engine.play(c.model,index,false)
			discard.append(c)
	dragging = null
	for glow in highlights: glow.hide()
	refresh()

func _toggle_view() -> void:
	view = (view+1)%3
	tips.inspect(null)
	match view:
		0: camera.transform = initial_camera
		1: camera.transform = Transform3D(Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP),Vector3(-2.8,29,0))
		2:
			camera.position = Vector3(5, 25, 0)
			camera.look_at($EnemyMirror.global_position)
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

func _draw_cards(count: int) -> void:
	for i in count:
		DrawRules.draw_one(deck,hand,discard)

func draw_cards(count: int) -> void:
	_draw_cards(count)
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
	$Cards/TurnPanel/Cost.text = "费用  %d / %d" % [cost.remaining,cost.limit]
	var screen := hud.size
	if screen.x <= 0 or screen.y <= 0: return
	ratio = minf(screen.x/1152.0,screen.y/648.0)
	room_camera.fov = rad_to_deg(2*atan(tan(deg_to_rad(20.5))*screen.y/(648*ratio)))
	tips.dock_left = view == 0
	turn_panel.visible = view != 2 or phase == Phase.FINISHED
	turn_panel.scale = Vector2.ONE*ratio
	turn_panel.position = screen*Vector2(0.5,0.5)+Vector2(346,-44)*ratio
	camera.fov = rad_to_deg(2*atan(tan(deg_to_rad([35.5, 25.0, 15.0][view]))*screen.y/(648*ratio)))
	for i in pile_buttons.size():
		var b := pile_buttons[i]
		b.visible = view!=2
		if not b.visible: continue
		var pos := camera.unproject_position(stacks[i].global_position + Vector3(-1.6,0,0))
		pos += Vector2((-1 if i==0 else 1)*(87 if view==0 else 70),-42 if view==0 else 0)*ratio
		b.position = pos-Vector2(67,3)*ratio
		b.scale = Vector2.ONE*ratio
		b.text = ("抽牌堆" if i==0 else "弃牌堆")+"   "+str(deck.size() if i==0 else discard.size())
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
		c.visible = view != 2 or c == dragging
		if c != dragging: _pose(c,i,false)
	hud.queue_redraw()

func _pose(c: Card, i: int, animate: bool) -> void:
	var focus := hovered == c
	var pos := anchors[i]-c.pivot_offset-Vector2(0,31*ratio if focus else 0)
	var zoom := Vector2.ONE*ratio*(0.65 if focus else 0.54)
	var tint := Color(1.24,1.18,1.07) if focus else Color.WHITE
	if c.definition.hide_cost or not cost.can_pay(c.cost): tint = Color("888895")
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
	if view == 2: return null
	for i in hand.size():
		var delta := point-anchors[i]
		var top := -109.0 if hovered==hand[i] else -65.0
		var half := minf(spacing/2,43.2*ratio)
		if absf(delta.x)<=half and delta.y>=top*ratio and delta.y<=65*ratio:
			return hand[i]
	if hovered and hovered.get_global_rect().has_point(point): return hovered
	return null

func _leave_room_view() -> void:
	if room_camera.current:
		camera.make_current()
		hud.show()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_TAB and not event.echo:
		get_viewport().set_input_as_handled()
		if not event.pressed:
			_leave_room_view()
		elif not dragging:
			_hover(null)
			tips.inspect(null)
			hud.hide()
			room_camera.make_current()
		return
	if room_camera.current: return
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
	if gallery.opener.get_global_rect().has_point(event.position): return
	if end_turn.visible and end_turn.get_global_rect().has_point(event.position): return
	if view!=2 and not dragging:
		for i in 2:
			if pile_buttons[i].get_global_rect().has_point(event.position): return
			if _pile_at(i,event.position):
				get_viewport().set_input_as_handled()
				gallery.open(i+1)
				return
	if phase != Phase.PLAYER: return
	var card := _hand_at(event.position)
	if card and card.definition.hide_cost: return
	if card and not cost.can_pay(card.cost):
		$Cards/TurnPanel/Cost.text = "费用不足  %d / %d" % [cost.remaining,cost.limit]
		return
	if not card:
		var source := _slot_at(event.position)
		if source < 0 or source >= 4 or not units[source] or units[source].model.spent: return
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
	if turn_panel.visible: _draw_balance()

func _prepare_gallery():
	_cancel_drag()
	_leave_room_view()
	tips.inspect(null)

func _card_groups() -> Array:
	var result := [journey.cards if journey else starting_cards]
	for pile in [deck,discard]:
		var definitions: Array = pile.map(func(c): return c.definition)
		definitions.reverse()
		result.append(definitions)
	return result

func _pile_at(i:int, point:Vector2) -> bool:
	var origin := camera.project_ray_origin(point)
	var direction := camera.project_ray_normal(point)
	var top:Vector3 = stacks[i].get_node("Back").global_position
	var hit = Plane(Vector3.UP,top.y).intersects_ray(origin,direction)
	return hit!=null and absf(hit.x-top.x)<=1.6 and absf(hit.z-top.z)<=1.12

func _highlight_pile(i:int, on:bool):
	var count := deck.size() if i==0 else discard.size()
	stacks[i].get_node("Back").modulate = GOLD if on else (Color.WHITE if count else Color(0.43,0.41,0.4))
