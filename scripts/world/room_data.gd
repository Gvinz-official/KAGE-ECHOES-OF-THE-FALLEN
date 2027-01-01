class_name RoomData
extends Resource
## Неизменное описание комнаты. Прогресс игрока хранит WorldState.

@export var id: StringName
@export var region_id: StringName
@export var display_name: String
@export_file("*.tscn") var scene_path: String
## Своя музыка комнаты. Пусто — играет музыка региона.
@export var music: AudioStream

@export_group("Карта")
## Место и размер на карте. 1 клетка — примерно 8 тайлов комнаты.
@export var map_rect: Rect2i
@export var has_checkpoint: bool = false
## Сколько в комнате находок: собираются один раз. Уникальный враг — тоже находка.
@export var secret_count: int = 0
## Флаг победы над боссом комнаты: «id_комнаты/ИмяУзла». Пусто — босса нет.
@export var boss_flag: StringName
## Сюда в третьей части придёт чернильный прилив (InkTide).
@export var has_tide: bool = false
