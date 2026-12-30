@tool
extends Resource

const Card = preload("res://cards/system/card_base.gd")

const LIBRARY := "res://cards/02_library/"
const PREFIX := "卡牌张数/"

# Store packed scene references so exports need no directory scan.
@export_storage var cards: Array[PackedScene] = []
@export_tool_button("刷新已有卡牌", "Reload") var refresh_library = notify_property_list_changed

func _get_property_list() -> Array[Dictionary]:
	var properties: Array[Dictionary] = []
	if not Engine.is_editor_hint(): return properties
	for file in DirAccess.get_files_at(LIBRARY):
		if file.get_extension() != "tscn": continue
		properties.append({
			"name": PREFIX + file.get_basename(),
			"type": TYPE_INT, "hint": PROPERTY_HINT_RANGE,
			"hint_string": "0,99,1,or_greater", "usage": PROPERTY_USAGE_EDITOR
		})
	return properties

func _get(property: StringName) -> Variant:
	if not property.begins_with(PREFIX): return null
	var path := LIBRARY + property.trim_prefix(PREFIX) + ".tscn"
	var count := 0
	for scene in cards:
		if scene and scene.resource_path == path: count += 1
	return count

func _set(property: StringName, value: Variant) -> bool:
	if not property.begins_with(PREFIX): return false
	var file := property.trim_prefix(PREFIX) + ".tscn"
	if file != file.get_file() or not ResourceLoader.exists(LIBRARY + file): return false
	var scene := load(LIBRARY + file) as PackedScene
	if not scene: return false
	var count := maxi(0, int(value))
	var next: Array[PackedScene] = []
	for entry in cards:
		if entry and entry.resource_path != scene.resource_path: next.append(entry)
	for i in count: next.append(scene)
	cards = next
	emit_changed()
	return true

func build(parent: Control) -> Array[Card]:
	var deck: Array[Card] = []
	for scene in cards:
		if not scene: continue
		var card := create_card(scene, parent)
		if card: deck.append(card)
	deck.shuffle()
	return deck

static func create_card(scene: PackedScene, parent: Control) -> Card:
	var card := scene.instantiate()
	if not card is Card:
		push_warning("Skipping non-card scene: " + scene.resource_path)
		if card: card.free()
		return null
	card.hand_view = true
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.hide()
	parent.add_child(card)
	if card.is_minion(): card.set_meta("base_hp", card.health)
	return card

static func load_starting() -> Resource:
	return load("res://cards/03_starting_decks/player_starting_deck.tres")

func first_scene(minion: bool) -> PackedScene:
	for scene in cards:
		if not scene: continue
		var sample := scene.instantiate()
		var matches: bool = sample.is_minion() == minion
		sample.free()
		if matches: return scene
	return null
