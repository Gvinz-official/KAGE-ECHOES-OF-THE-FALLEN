class_name EndingData
extends Resource
## Концовка: сцена в пустом зале, потом последние слова. Лежат в resources/endings/.

## Флаг в сохранении: эту концовку игрок уже видел.
@export var flag: StringName
@export var title: String
## Что написано у клинка до выбора.
@export var question: String
@export var scene: MemoryData
## Короткая сцена после последних слов: что было потом.
@export var epilogue: MemoryData
## Строки на чёрном экране, одна за другой.
@export var words: Array[String]
## Что написано под названием. Пусто — благодарность за пройденную игру.
@export var summary: String
## Не конец игры, а конец части: Рэй уходит этим выходом и играет дальше.
@export var leaves_by: StringName
