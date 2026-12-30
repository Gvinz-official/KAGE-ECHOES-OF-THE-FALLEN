class_name ArenaData
extends Resource
## Арена боя двух игроков.

## Что видно на экране. Вокруг комната шире: на длинных экранах видны стены.
const VIEW := Rect2(192, 64, 640, 360)

@export var display_name: String
@export var scene: PackedScene
@export var music: AudioStream
@export var is_floor_wooden: bool = false
