class_name EndingData
extends Resource
## Концовка: сцена в пустом зале, потом последние слова. Лежат в resources/endings/.

## Флаг в сохранении: эту концовку игрок уже видел.
@export var flag: StringName
@export var title: String
## Что написано у клинка до выбора.
@export var question: String
@export var scene: MemoryData
## Строки на чёрном экране, одна за другой.
@export var words: Array[String]
