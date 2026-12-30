@tool
class_name CardKeyword
extends Resource

## The card shows the short name. Hover to read the explanation.
@export var display_name := "":
	set(value):
		display_name = value
		emit_changed()
@export_multiline var explanation := "":
	set(value):
		explanation = value
		emit_changed()
## Display names are independent of rule IDs.
@export_enum("tooltip", "vanguard", "enter") var rule: String = "tooltip":
	set(value):
		rule = value
		emit_changed()
