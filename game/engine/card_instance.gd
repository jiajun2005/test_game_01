@tool
extends RefCounted

const Definition = preload("res://engine/card_definition.gd")
var data: Definition
var enemy := false
var hp: int
var attack: int
var cost: int
var spent := false
var triggers: Dictionary = {}

func _init(definition: Definition):
	data = definition
	reset()

func reset() -> void:
	hp = data.health
	attack = data.attack
	cost = data.cost
	spent = false
	triggers = {}
	if not Engine.is_editor_hint() and data.ability:
		triggers = data.ability.build_triggers(data)

func is_minion() -> bool:
	return data.card_type == Definition.MINION

func needs_target() -> bool:
	for action in triggers.get("play",[]):
		if action.selector == &"target": return true
	return false

func prefers_ally() -> bool:
	for action in triggers.get("play",[]):
		if action.selector == &"target": return action.kind in [&"heal", &"attack_gain"]
	return false

func preview_hp(value: int) -> int:
	for action in triggers.get("play",[]):
		if action.selector == &"target" and value > 0:
			value = action.next_hp(value)
	return value
