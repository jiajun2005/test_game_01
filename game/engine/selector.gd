extends RefCounted

static func resolve(selector: StringName, ctx, board: Array) -> Array:
	var candidates := []
	for slot in board.size():
		var unit = board[slot]
		if not unit or unit.hp <= 0: continue
		var ally: bool = unit.enemy == ctx.source.enemy
		match selector:
			&"target":
				if unit == ctx.target: return [unit]
			&"self":
				if unit == ctx.source: return [unit]
			&"allies":
				if ally: candidates.append(unit)
			&"enemy_front":
				if not ally and slot % 4 < 2: candidates.append(unit)
			&"enemies", &"random_enemy", &"heaviest_enemy":
				if not ally: candidates.append(unit)
	if candidates.is_empty(): return []
	if selector == &"random_enemy": return [candidates.pick_random()]
	if selector == &"heaviest_enemy":
		var best = candidates[0]
		for unit in candidates:
			if weight(unit,board.find(unit)) > weight(best,board.find(best)): best = unit
		return [best]
	return candidates

static func weight(unit, slot: int) -> int:
	return unit.hp * (2 if slot % 4 >= 2 else 1)
