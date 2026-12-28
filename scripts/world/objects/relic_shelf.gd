class_name RelicShelf
extends UpPrompt
## Полка в додзё: здесь лежат найденные реликвии, кроме надетых.
## «Вверх» открывает выбор.

const SHELF := preload("res://assets/objects/relic_shelf.png")

## Держим их у себя, иначе Godot выгрузит картинки (см. WeaponRack).
var _relics: Array[RelicData] = []


func _ready() -> void:
	super()
	for id in RelicKeeper.ORDER:
		_relics.append(RelicData.find(id))
	_room.state.relics_changed.connect(queue_redraw)


func _use() -> void:
	_room.relics_requested.emit()


func _draw() -> void:
	draw_texture(SHELF, Vector2(-44, -46))
	for i in _relics.size():
		if _relics[i].id in _room.state.relics and not _relics[i].id in _room.state.worn_relics:
			@warning_ignore("integer_division")
			draw_texture(_relics[i].icon, Vector2(-37 + i % 4 * 19, -43 + i / 4 * 21))
