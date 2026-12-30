class_name FineProps
extends Resource
## Подробные предметы одним листом. Пишет tools/art/world.py, раскладывает FineArt.

@export var image: Image
## Обычная картинка → место её подробной на листе.
@export var cells: Dictionary[String, Rect2i] = {}
