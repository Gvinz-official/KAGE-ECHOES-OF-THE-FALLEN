class_name RoomData
extends Resource
## Неизменное описание комнаты. Прогресс игрока (посещена, зачищена) здесь
## НЕ хранится — он будет жить в сохранении, иначе смешается с данными проекта.

@export var id: StringName
@export var region_id: StringName
@export var display_name: String
@export_file("*.tscn") var scene_path: String
