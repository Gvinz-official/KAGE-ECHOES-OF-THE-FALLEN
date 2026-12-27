class_name Player
extends CharacterBody2D
## Рэй. Только связывает компоненты: команды -> бой -> движение.
## Новая логика (Эхо) добавляется отдельными компонентами, не сюда.

signal died

@export var input_source: InputSource

var _freeze_left: int = 0
var _pending_pressed: int = 0

@onready var movement: MovementController = $MovementController
@onready var combat: PlayerCombat = $PlayerCombat
@onready var health: Health = $Health
@onready var concentration: Concentration = $Concentration


func _ready() -> void:
	health.died.connect(died.emit)


func _physics_process(delta: float) -> void:
	var frame := input_source.next_frame()
	if _freeze_left > 0:
		# Замерли от попадания. Нажатия не теряем — отдаём их сразу после паузы.
		_freeze_left -= 1
		_pending_pressed |= frame.pressed
		return
	frame.pressed |= _pending_pressed
	_pending_pressed = 0

	movement.read_direction(frame)
	combat.tick(frame)
	movement.tick(self, frame, delta)


## Замереть на несколько тиков (hitstop): так чувствуется вес удара.
func freeze(ticks: int) -> void:
	_freeze_left = maxi(_freeze_left, ticks)


func is_frozen() -> bool:
	return _freeze_left > 0


## Поставить в точку. Позиция игрока — это точка у его ступней.
func place_at(point: Vector2, new_facing: int) -> void:
	global_position = point
	_freeze_left = 0
	_pending_pressed = 0
	movement.reset(self)
	combat.reset()
	if new_facing != 0:
		movement.facing = new_facing


func revive() -> void:
	health.restore()
	concentration.reset()


## Заморозить на время перехода между комнатами.
func set_active(active: bool) -> void:
	set_physics_process(active)
