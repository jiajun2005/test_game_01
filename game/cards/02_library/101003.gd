extends RefCounted

const Action = preload("res://engine/action.gd")

static func build_triggers(data) -> Dictionary:
	return {"play": [Action.new(&"heal", &"target", data.parameters["heal"])]}
