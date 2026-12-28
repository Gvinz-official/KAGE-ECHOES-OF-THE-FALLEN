class_name AbilityData
extends Resource
## Способность, которая открывает новые пути.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String


static func find(ability_id: StringName) -> AbilityData:
	return load("res://resources/abilities/%s.tres" % ability_id) as AbilityData
