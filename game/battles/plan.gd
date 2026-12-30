extends Resource

@export_range(1, 9999) var win_steps := 22
@export_range(1, 9999) var loss_steps := 18
@export_storage var formation: Array[PackedScene] = [null, null, null, null]
# Cycle of turns -> alternative hands -> ordered PackedScene references.
@export_storage var turns: Array = [[[]]]

func choose_hand(round_number: int) -> Array:
	if turns.is_empty(): return []
	var choices: Array = turns[(round_number - 1) % turns.size()]
	return [] if choices.is_empty() else choices.pick_random()
