extends RefCounted

const Deck = preload("res://cards/system/deck.gd")
const Card = preload("res://cards/system/card_base.gd")
const Plan = preload("res://battles/plan.gd")
const Definition = preload("res://engine/card_definition.gd")
const GUARD = preload("res://cards/02_library/101001.tscn")
const STRIKE = preload("res://cards/02_library/101002.tscn")
const HEAL = preload("res://cards/02_library/101003.tscn")
const CURSE = preload("res://run/curse.tscn")
const CAST_CURSE = preload("res://run/cast_curse.tscn")
const GOODS = [GUARD, STRIKE, HEAL]
const ROUTE = [0,0,1,0,0,1,0,2]
const RANK = ["小怪","精英","Boss"]
const GOLD = [10,20,30]
const PRICE = 15
const CLEANSE = 10
const RELIC_PRICE = 30
enum Step { SELECT, FIGHT, DEFEAT, REWARD, ROOM, CLEAR, LOST }
var step := Step.SELECT
var stage := 0
var lamps := 3
var gold := 0
var visits := 0
var cards: Array[Definition] = []
var choices := []
var opponent: Dictionary
var pools: Array
var relic := false

func _init():
	for scene in Deck.load_starting().cards:
		if scene: add_card(scene)
	pools = [
		[
			_enemy("巡夜人","增援后提高攻击力",22,18,[GUARD,GUARD],[[GUARD,STRIKE],[STRIKE,STRIKE,HEAL]]),
			_enemy("引灯童","后排驻守，先治疗再增援",25,17,[GUARD,null,GUARD],[[HEAL,GUARD],[STRIKE,GUARD]]),
			_enemy("渡鸦","先施诅咒，再连续提高攻击力",27,16,[GUARD,GUARD],[[CAST_CURSE,GUARD],[STRIKE,STRIKE,GUARD]])
		],
		[
			_enemy("镇门将","三仆从列阵，交替增援与加攻",39,18,[GUARD,GUARD,GUARD],[[GUARD,STRIKE],[STRIKE,HEAL,GUARD]]),
			_enemy("咒师","双仆从在后，诅咒与加攻交替",38,17,[null,null,GUARD,GUARD],[[CAST_CURSE,HEAL],[GUARD,STRIKE,STRIKE]])
		],
		[_enemy("掌灯判官","满场列阵，施咒后连续提高攻击力",52,20,[GUARD,GUARD,GUARD,GUARD],[[CAST_CURSE,GUARD,HEAL],[STRIKE,STRIKE,GUARD],[GUARD,HEAL,STRIKE]])]
	]
	roll()

func _enemy(title:String, hint:String, win:int, loss:int, formation:Array, hands:Array) -> Dictionary:
	var plan := Plan.new()
	plan.win_steps = win
	plan.loss_steps = loss
	for i in formation.size(): plan.formation[i] = formation[i]
	plan.turns = []
	for h in hands: plan.turns.append([h])
	return {"title":title,"hint":hint,"plan":plan}

func rank() -> int:
	return ROUTE[stage]

func roll():
	step = Step.SELECT
	choices = pools[rank()].duplicate()
	choices.shuffle()
	choices = choices.slice(0,2)

func fight(enemy:Dictionary):
	if step == Step.SELECT and choices.has(enemy):
		opponent = enemy
	elif step != Step.DEFEAT or enemy != opponent:
		return
	step = Step.FIGHT

func settle(won:bool):
	if step != Step.FIGHT: return
	if won:
		gold += GOLD[rank()]
		step = Step.REWARD
	else:
		lamps -= 1
		step = Step.DEFEAT if lamps else Step.LOST

func reward(scene:PackedScene):
	if step != Step.REWARD or not GOODS.has(scene): return
	add_card(scene)
	visits = rank()
	if visits: step = Step.ROOM
	else: advance()

func advance():
	if stage == ROUTE.size()-1:
		step = Step.CLEAR
	else:
		stage += 1
		roll()

static func definition_for(scene:PackedScene) -> Definition:
	var sample := scene.instantiate()
	var data: Definition = sample.definition.duplicate(true)
	sample.free()
	data.set_meta("source_scene",scene)
	return data

func add_card(scene:PackedScene):
	cards.append(definition_for(scene))

func build(parent:Control) -> Array[Card]:
	var result: Array[Card] = []
	for data in cards:
		var card := Deck.create_card(data.get_meta("source_scene"),parent)
		card.definition = data
		card.set_meta("base_hp",data.health)
		result.append(card)
	result.shuffle()
	return result

func curses() -> int:
	return cards.filter(func(c): return c.id == "curse").size()

func visit(action:String, index := -1) -> bool:
	if step != Step.ROOM or visits <= 0: return false
	match action:
		"buy":
			if index < 0 or index >= GOODS.size() or gold < PRICE: return false
			gold -= PRICE
			add_card(GOODS[index])
		"relic":
			if relic or gold < RELIC_PRICE: return false
			gold -= RELIC_PRICE
			relic = true
		"cleanse":
			if gold < CLEANSE or not curses(): return false
			for c in cards:
				if c.id == "curse":
					cards.erase(c)
					break
			gold -= CLEANSE
		"remove","forge":
			if index < 0 or index >= cards.size(): return false
			var c := cards[index]
			if action == "remove":
				cards.remove_at(index)
			elif c.id == "curse": return false
			else:
				if c.card_type == Definition.MINION:
					c.attack += 1
					c.health += 1
				else:
					for key in c.parameters: c.parameters[key] += 2
				c.display_name += "+"
		_: return false
	visits -= 1
	if visits == 0: advance()
	return true
