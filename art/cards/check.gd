extends SceneTree

const Deck = preload("res://cards/system/deck.gd")
const Start = preload("res://cards/03_starting_decks/player_starting_deck.tres")
func _initialize():
	run.call_deferred()

func snapshot(file):
	if DisplayServer.get_name() == "headless": return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("res://../art/cards/" + file + ".png"))

func check_definitions():
	var pattern := RegEx.create_from_string("^(000|[1-3][0-9]{2})[0-9]{3}$")
	for file in DirAccess.get_files_at("res://cards/02_library"):
		if file.ends_with(".tscn"):
			var code := file.get_basename()
			assert(pattern.search(code) != null and not code.ends_with("000"), file)
	var counts := {}
	for scene in Start.cards:
		var card = scene.instantiate()
		var id = card.definition.id
		assert(scene.resource_path.get_file().get_basename() == id)
		assert(card.display_name == id and card.definition.ability.resource_path.get_file().get_basename() == id)
		assert(card.cost == 1 and not card.artwork)
		counts[id] = counts.get(id, 0) + 1
		if id == "101002" or id == "101003":
			assert(not card.is_minion() and card.keyword_entries().is_empty())
			assert(card.description == ("使一个仆从获得3点攻击力" if id == "101002" else "使一个仆从获得5点血量"))
			var action = card.model.triggers.play[0]
			assert(action.selector == &"target")
			assert(action.kind == (&"attack_gain" if id == "101002" else &"heal"))
			card.model.reset()
			assert(card.model.triggers.play[0] != action)
		card.free()
	assert(counts.has_all(["101001", "101002", "101003"]))
	print("Passed standalone card definitions")

func check_inspector():
	var cases = {"101001":{"费用":0,"攻击力":7,"血量":9}, "101002":{"费用":2,"增加攻击力":8}, "101003":{"费用":3,"治疗量":10}}
	for id in cases:
		var scene = load("res://cards/02_library/%s.tscn" % id)
		var card = scene.instantiate()
		var available = []
		for prop in card.get_property_list():
			if prop.name.begins_with("卡牌数值/"):
				available.append(prop.name.trim_prefix("卡牌数值/"))
		assert(available == ["不显示费用"] + cases[id].keys())
		for field in cases[id]:
			card.set("卡牌数值/" + field,cases[id][field])
		var packed := PackedScene.new()
		assert(packed.pack(card) == OK)
		var path := OS.get_environment("TEMP").path_join("stats_%s_%s.tscn" % [id,OS.get_process_id()])
		assert(ResourceSaver.save(packed,path) == OK)
		var loaded = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
		DirAccess.remove_absolute(path)
		for field in cases[id]:
			assert(loaded.get("卡牌数值/" + field) == cases[id][field])
		assert(loaded.cost == cases[id]["费用"])
		if id == "101001":
			assert(loaded.attack == 7 and loaded.health == 9 and loaded.has_rule("vanguard"))
		else:
			assert(loaded.description == ("使一个仆从获得8点攻击力" if id == "101002" else "使一个仆从获得10点血量"))
			assert(loaded.model.preview_hp(12) == (12 if id == "101002" else 22))
		card.free()
		loaded.free()
		print("Passed inspector round trip ",id,available)

func check_hidden_cost():
	var scene = preload("res://cards/02_library/101002.tscn")
	var spell = scene.instantiate()
	var guard = preload("res://cards/02_library/101001.tscn").instantiate()
	var engine = preload("res://engine/battle_engine.gd").new()
	var field := "卡牌数值/不显示费用"
	guard.set(field,true)
	assert(not engine.play(guard.model,0,false))
	assert(not engine.play(guard.model,4,true))
	assert(engine.play(guard.model,0,false,false))
	spell.set(field,true)
	assert(spell.definition.hide_cost and spell.cost==1)
	assert(not spell.get_property_list().any(func(p): return p.name=="卡牌数值/费用"))
	var packed := PackedScene.new()
	assert(packed.pack(spell)==OK)
	var saved = packed.instantiate()
	assert(saved.get(field) and saved.definition.hide_cost)
	assert(not engine.play(saved.model,0,false))
	assert(engine.intent_target(saved.model)==-1 and guard.health==3)
	saved.set(field,false)
	assert(saved.cost==1 and spell.definition.hide_cost)
	saved.set("卡牌数值/费用",0)
	assert(saved.cost==0 and engine.play(saved.model,0,false))
	var curse = preload("res://run/curse.tscn").instantiate()
	assert(curse.definition.hide_cost and not engine.can_play(curse.model,0,false))
	for card in [spell,guard,saved,curse]: card.free()
	print("Passed hidden cost, unplayable cards and zero cost")

func check_template():
	var unit = load("res://cards/02_library/101001.tscn")
	var a = unit.instantiate()
	var b = unit.instantiate()
	assert(a.definition == b.definition and a.model != b.model)
	assert(a.cost == 1 and a.attack == 1 and a.health == 3 and a.has_rule("vanguard"))
	assert(a.description.is_empty() and not a.artwork)
	var engine = preload("res://engine/battle_engine.gd").new()
	var action = preload("res://engine/action.gd")
	assert(engine.play(a.model,0,false,false))
	assert(engine.play(b.model,4,true,false))
	var buff = preload("res://cards/02_library/101002.tscn").instantiate()
	assert(engine.intent_target(buff.model) == 4)
	assert(engine.play(buff.model,4,true))
	assert(b.attack == 4 and a.attack == 1 and b.health == 3)
	b.model.reset()
	assert(b.attack == 1)
	buff.free()
	b.model.attack = 2
	a.model.triggers["damaged"] = [action.new("heal","self",1)]
	assert(engine.attack(4,0,true))
	assert(a.health == 2 and b.health == 3 and not engine.attack(4,0,true))
	a.model.triggers["death"] = [action.new("damage","enemy_front",3)]
	engine.begin_turn()
	assert(engine.attack(4,0,true))
	assert(engine.board[0] == null and engine.board[4] == null)
	assert(engine.history.back().event == "death")
	var deck = []
	var hand = []
	var discard = [a]
	preload("res://cards/system/draw_rules.gd").draw_one(deck,hand,discard)
	assert(hand[0].health == 3 and hand[0].model.triggers.is_empty())
	a.free()
	b.free()
	print("Passed independent models, event chain, death and redraw")

func play(board, card, index):
	board.dragging = card
	board._drop(index)

func check_library():
	var test = Deck.new()
	for scene in Start.cards:
		var key = "卡牌张数/" + scene.resource_path.get_file().get_basename()
		test.set(key, 2)
		assert(test.get(key) == 2)
	var path := OS.get_environment("TEMP").path_join("test_card_counts_%s.tres" % OS.get_process_id())
	assert(ResourceSaver.save(test, path) == OK)
	var saved = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	assert(saved.cards.size() == test.cards.size())
	DirAccess.remove_absolute(path)

func check_card_text(board):
	var library := {}
	for scene in Start.cards:
		var sample = scene.instantiate()
		library[sample.definition.id] = sample.definition
		sample.free()
	var plan = preload("res://battles/default.tres")
	assert(board.battle_plan == plan)
	var scenes = plan.formation.duplicate()
	for turn in plan.turns:
		for choice in turn: scenes.append_array(choice)
	var definitions = board.starting_cards.duplicate()
	for scene in scenes:
		if scene: definitions.append(preload("res://run/journey.gd").definition_for(scene))
	for card in board.hand + board.deck + board.enemy_hand + board.units:
		if card: definitions.append(card.definition)
	for data in definitions:
		var original = library[data.id]
		assert(data.display_name == original.display_name)
		assert(data.description == original.description)
		assert(data.keyword_entries() == original.keyword_entries())
	print("Passed library, default battle, table and deck text")

func run():
	check_inspector()
	check_hidden_cost()
	check_definitions()
	check_template()
	check_library()
	var path = ProjectSettings.get_setting("application/run/main_scene")
	assert(path == "res://run/main.tscn")
	# Exercise the standalone table independently of randomized campaign opponents.
	change_scene_to_file("res://player_table.tscn")
	await scene_changed
	var board = current_scene
	assert(board is Node3D and board.cost.remaining == 3)
	check_card_text(board)
	await snapshot("Table")
	assert(board.engine.weight(false) == 12 and board.hand.size() == 5)
	var healing = board.hand.filter(func(c): return c.definition.id == "101003")[0]
	var buff = board.hand.filter(func(c): return c.definition.id == "101002")[0]
	play(board,buff,3)
	assert(board.hand.has(buff) and board.cost.remaining == 3)
	play(board,healing,0)
	assert(board.units[0].health == 8 and board.engine.weight(false) == 17)
	play(board,buff,0)
	assert(board.units[0].health == 8 and board.units[0].attack == 4 and board.engine.weight(false) == 17)
	assert(board.cost.remaining == 1 and board.discard.size() == 2)
	assert(board.attack(0,1) and not board.attack(0,1))
	assert(not board.units[1] and board.discard.size() == 3)
	board.enemy_timer.wait_time = 0.01
	board._end_player_turn()
	while board.phase == 1: await process_frame
	assert(board.round_no == 2 and board.cost.remaining == 3)
	print("Passed 3D combat and turn reset: ", board.name)
	quit()
