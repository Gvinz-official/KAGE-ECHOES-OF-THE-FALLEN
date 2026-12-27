class_name Player
extends CharacterBody2D
## Рэй. Только связывает компоненты: команды -> движение -> анимация.
## Новая логика (бой, Эхо) добавляется отдельными компонентами, не сюда.

@export var input_source: InputSource

@onready var movement: MovementController = $MovementController


func _physics_process(delta: float) -> void:
	movement.tick(self, input_source.next_frame(), delta)


## Поставить в точку. Позиция игрока — это точка у его ступней.
func place_at(point: Vector2, new_facing: int) -> void:
	global_position = point
	movement.reset(self)
	if new_facing != 0:
		movement.facing = new_facing


## Заморозить на время перехода между комнатами.
func set_active(active: bool) -> void:
	set_physics_process(active)
