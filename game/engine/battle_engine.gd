extends RefCounted

const Action = preload("res://engine/action.gd")
const Selector = preload("res://engine/selector.gd")
const Card = preload("res://engine/card_instance.gd")
signal attack_changed(slot: int)
signal changed(slot: int, before: int, after: int)
signal draw_requested(count: int)
signal settled
var board: Array[Card] = []
var history: Array[Dictionary] = []
var pending: Array[Dictionary] = []
var resolving := false

func _init():
	board.resize(8)

func weight(enemy: bool) -> int:
	var total := 0
	var start := 4 if enemy else 0
	for i in range(start,start+4):
		if board[i]: total += Selector.weight(board[i],i)
	return total

func can_play(card: Card, i: int, enemy: bool) -> bool:
	if card.data.hide_cost: return false
	return _valid_slot(card,i,enemy)

func _valid_slot(card: Card, i: int, enemy: bool) -> bool:
	if i < 0 or i >= board.size(): return false
	if card.is_minion(): return (i >= 4) == enemy and not board[i]
	return not card.needs_target() or board[i] != null

func intent_target(card: Card) -> int:
	var start := 4 if card.is_minion() or card.prefers_ally() else 0
	for i in range(start,start+4):
		if can_play(card,i,true): return i
	return -1

func enemy_target(source: int) -> int:
	var col := source % 2
	for i in [col,col+2,1-col,3-col]:
		if board[i]: return i
	return -1

func can_attack(source: int, target: int, enemy: bool) -> bool:
	if source < 0 or target < 0 or source >= 8 or target >= 8 or source == target: return false
	if not board[source] or not board[target] or board[source].spent: return false
	if enemy: return source >= 4 and target == enemy_target(source)
	return source < 4 and (target < 6 or not board[target-2])

func begin_turn() -> void:
	for card in board:
		if card: card.spent = false

func attack(source: int, target: int, enemy: bool) -> bool:
	if not can_attack(source,target,enemy): return false
	var attacker := board[source]
	attacker.spent = true
	_enqueue(attacker,board[target],"attack",[Action.new(&"damage",&"target",attacker.attack)])
	_resolve()
	return true

func play(card: Card, slot: int, enemy: bool, played := true) -> bool:
	# Initial deployment is not a play from hand.
	if played:
		if not can_play(card,slot,enemy): return false
	elif not card.is_minion() or not _valid_slot(card,slot,enemy): return false
	card.enemy = enemy
	if card.is_minion():
		board[slot] = card
		card.spent = false
	if played: _trigger(card,board[slot],"play")
	if card.is_minion(): _trigger(card,card,"enter")
	_resolve()
	return true

func _trigger(source, target, event: String) -> void:
	_enqueue(source,target,event,source.triggers.get(event,[]))

func _enqueue(source, target, event: String, actions: Array) -> void:
	for action in actions:
		pending.append({"source":source,"target":target,"event":event,"action":action})

func _resolve() -> void:
	if resolving: return
	resolving = true
	var steps := 0
	while not pending.is_empty():
		steps += 1
		if steps > 512:
			pending.clear()
			push_error("Card resolution aborted after 512 steps")
			break
		var ctx: Dictionary = pending.pop_front()
		var action: Action = ctx.action
		if action.condition.is_valid() and not action.condition.call(ctx,board): continue
		history.append({"source":ctx.source.data.id,"event":ctx.event,"action":action.kind,"amount":action.amount})
		if action.kind == &"draw":
			if not ctx.source.enemy: draw_requested.emit(action.amount)
			continue
		var changes := []
		for unit in Selector.resolve(action.selector,ctx,board):
			if action.kind == &"attack_gain":
				unit.attack += action.amount
				attack_changed.emit(board.find(unit))
				continue
			var before: int = unit.hp
			unit.hp = action.next_hp(before)
			if unit.hp != before: changes.append([board.find(unit),unit,before])
		# Remove the whole batch before dispatching deaths or choosing new targets.
		for change in changes:
			if change[1].hp == 0: board[change[0]] = null
		for change in changes:
			var unit: Card = change[1]
			if unit.hp < change[2]: _trigger(unit,ctx.source,"damaged")
			if unit.hp == 0:
				_trigger(unit,unit,"death")
				for ally in board:
					if ally and ally.enemy == unit.enemy: _trigger(ally,unit,"ally_death")
			changed.emit(change[0],change[2],unit.hp)
	resolving = false
	settled.emit()
