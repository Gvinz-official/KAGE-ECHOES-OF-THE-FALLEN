class_name RegionData
extends Resource

@export var id: StringName
@export var display_name: String
## Музыка региона. Комната может заменить её своей.
@export var music: AudioStream
## С этим флагом музыка региона другая: шторм кончился.
@export var calm_flag: StringName
@export var calm_music: AudioStream
@export var map_color: Color = Color(0.45, 0.4, 0.85)
