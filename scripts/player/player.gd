class_name Player
extends Fighter
## Рэй: боец под управлением игрока и владелец Эхо.

signal died

@onready var echo: EchoController = $EchoController


func _ready() -> void:
	health.died.connect(died.emit)


func _before_actions(frame: InputFrame) -> void:
	echo.tick(frame)


func place_at(point: Vector2, new_facing: int) -> void:
	echo.interrupt()
	super(point, new_facing)


func revive() -> void:
	health.restore()
	concentration.reset()
	echo.restore_energy()


## Заморозить на время перехода между комнатами.
func set_active(active: bool) -> void:
	set_physics_process(active)
