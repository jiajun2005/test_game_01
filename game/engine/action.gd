@tool
extends RefCounted

# Each action resolves its selector afresh. Arrays of actions form a sequence.
var kind: StringName
var selector: StringName
var amount: int
var condition: Callable

func _init(op: StringName, targets: StringName, value: int, predicate := Callable()):
	kind = op
	selector = targets
	amount = value
	condition = predicate

func next_hp(hp: int) -> int:
	match kind:
		&"damage": return maxi(0,hp-amount)
		&"heal": return hp+amount
	return hp
