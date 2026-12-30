@tool
extends Resource

const Keyword = preload("res://cards/system/keyword.gd")
const MINION := "minion"
const SPELL := "spell"

# All editor-facing data lives here. Ability scripts run only during play.
@export_storage var id := ""
@export_storage var display_name := ""
@export_storage var artwork: Texture2D
@export_storage var card_type := MINION
@export_storage var cost := 0
@export_storage var hide_cost := false
@export_storage var attack := 0
@export_storage var health := 0
@export_storage var keywords: Array[Keyword] = []
@export_storage var effect_text := ""
@export_storage var parameters: Dictionary[String, int] = {}
@export_storage var ability: Script

var description: String:
	get: return effect_text.format(parameters)

func keyword_entries() -> Dictionary:
	var entries := {}
	for item in keywords:
		if not item or item.display_name.strip_edges().is_empty(): continue
		if card_type != MINION and item.rule in ["vanguard", "enter"]: continue
		entries[item.display_name] = item.explanation
	return entries

func summary() -> String:
	var parts := PackedStringArray()
	if card_type == MINION:
		parts.append("%d 攻 %d 血" % [attack,health])
	parts.append_array(keyword_entries().keys())
	if not description.is_empty(): parts.append(description)
	return " · ".join(parts)

func stat_limits() -> Dictionary:
	var limits := {"cost": 0}
	if card_type == MINION:
		limits["attack"] = 0
		limits["health"] = 1
	for key in parameters:
		limits[key] = 0
	return limits

func has_rule(rule: String) -> bool:
	for keyword in keywords:
		if keyword and keyword.rule == rule: return true
	return false
