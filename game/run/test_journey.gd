extends SceneTree

const Journey = preload("res://run/journey.gd")
const Step = Journey.Step
var game
var checks := 0

func _initialize():
	test.call_deferred()

func check(ok:bool, message:String):
	if not ok:
		push_error(message)
		quit(1)
	checks += 1

func frame():
	await process_frame
	await process_frame
	check(game.menu.size.y<=637,"Menu exceeds canvas: "+str(game.menu.size))

func test():
	seed(20261230)
	game = preload("res://run/main.tscn").instantiate()
	root.add_child(game)
	await frame()
	var run = game.run
	game.card_list("view")
	await frame()
	check(paused and game.gallery.grid.get_child_count()==10,"gallery")
	game.gallery.close()
	game.show_step()
	var foe = run.pools[0][2]
	run.choices = [foe]
	for n in 3:
		game.start_battle(foe)
		var b = game.battle
		await process_frame
		check(b.deck.size()+b.hand.size()+3==run.cards.size(),"deck size")
		var original = b.deck.duplicate()
		b.pile_buttons[0].pressed.emit()
		await frame()
		check(paused and b.gallery.active==1 and b.gallery.groups[1][0]==b.deck.back().definition,"draw order")
		b.gallery.tabs[2].pressed.emit()
		check(b.gallery.grid.get_child_count()==0,"empty discard")
		b.gallery.close()
		check(not paused and original==b.deck,"resume")
		b._end_player_turn()
		var remaining = b.enemy_timer.time_left
		b.pile_buttons[1].pressed.emit()
		await frame()
		check(b.enemy_timer.time_left==remaining,"paused enemy timer")
		check(paused and b.gallery.grid.get_child_count()==5 and b.gallery.groups[2][0]==b.discard.back().definition,"discard")
		b.gallery.close()
		for turn in 30:
			if b.phase==b.Phase.FINISHED: break
			b._end_player_turn()
			for i in 20:
				if b.phase!=b.Phase.ENEMY: break
				b._enemy_step()
		check(b.phase==b.Phase.FINISHED and b.progress<0,"defeat")
		b.end_turn.pressed.emit()
		await frame()
		check(run.lamps==2-n and run.gold==0 and run.curses()>=n+1,"retry persistence")
	check(run.step==Step.LOST,"loss")
	game.restart()
	run = game.run
	check(run.curses()==0 and run.lamps==3,"reset")
	for stage in 8:
		await frame()
		check(run.stage==stage and run.step==Step.SELECT,"stage")
		check(run.choices.size()==(1 if stage==7 else 2),"pool")
		game.start_battle(run.choices[0])
		await process_frame
		var b = game.battle
		for turn in 20:
			if b.phase==b.Phase.FINISHED: break
			for id in ["101001","101003","101002"]:
				for c in b.hand.duplicate():
					if c.definition.id!=id or b.phase!=b.Phase.PLAYER: continue
					var slots := [0,1,2,3] if c.is_minion() else [2,3,0,1]
					for slot in slots:
						if b.engine.can_play(c.model,slot,false):
							b.dragging = c
							b._drop(slot)
							break
			for src in 4:
				for dst in range(4,8):
					if b.phase==b.Phase.PLAYER and b.can_attack(src,dst):
						b.attack(src,dst)
						break
			b._end_player_turn()
			for i in 20:
				if b.phase!=b.Phase.ENEMY: break
				b._enemy_step()
		print("Stage ",stage+1,"  round ",b.round_no,"  balance ",b.progress)
		check(b.phase==b.Phase.FINISHED and b.progress>0,"win")
		b._turn_button_pressed()
		await frame()
		check(run.step==Step.REWARD,"reward")
		game.claim(2)
		await frame()
		if stage==2:
			game.shop()
			await frame()
			game.apply_visit("relic",-1)
		if stage==5:
			game.card_list("forge")
			await frame()
			game.gallery.select(0)
			game.gallery.choose()
			check(run.cards[0].health==4 and run.cards[1].health==3,"single upgrade")
		if stage==7:
			game.card_list("remove")
			await frame()
			game.gallery.select(0)
			game.gallery.choose()
			check(run.visits==1,"two visits")
			game.apply_visit("buy",1)
	await frame()
	check(run.step==Step.CLEAR and run.gold==75,"clear")
	print("Journey checks completed: ",checks)
	quit()
