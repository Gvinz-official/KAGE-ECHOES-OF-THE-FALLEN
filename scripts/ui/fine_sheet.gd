class_name FineSheet
extends Resource
## Подробный лист бойца: где какой кадр лежит. Пишет tools/art/characters.py.

@export var texture: Texture2D
## Во сколько раз подробнее обычного.
@export var zoom: int = 2
## Размер кадра в пикселях мира, как у обычного листа.
@export var frame_size: Vector2i
## Анимация → по 6 чисел на кадр: x, y, ширина, высота, отступ слева, отступ сверху.
@export var cells: Dictionary[StringName, PackedInt32Array] = {}


func get_cell(animation: StringName, index: int) -> Rect2:
	var numbers := cells[animation]
	var i := index * 6
	return Rect2(numbers[i], numbers[i + 1], numbers[i + 2], numbers[i + 3])


func get_offset(animation: StringName, index: int) -> Vector2:
	var numbers := cells[animation]
	return Vector2(numbers[index * 6 + 4], numbers[index * 6 + 5])
