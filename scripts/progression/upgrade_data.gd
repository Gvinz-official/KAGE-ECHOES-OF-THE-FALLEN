class_name UpgradeData
extends Resource
## Улучшение, которое покупают за осколки в додзё.
## Что именно оно меняет, решает PlayerProgression по id.

@export var id: StringName
@export var display_name: String
@export var description: String
## Цена каждого уровня. Сколько чисел — столько уровней.
@export var costs: Array[int]
## Прибавка за уровень.
@export var step: float = 0.0
