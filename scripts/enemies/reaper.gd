class_name Reaper
extends Enemy
## Жнец: душа, которая жнёт двадцатый год. Работает, пока Рэй не подойдёт близко.
## Серпы бьют дважды, второй взмах идёт снизу.
const WORK_TICKS := 150
const WALK_TICKS := 80

## Когда поле отпустили, жнецов здесь больше нет.
@export var leaves_with: StringName

var _work: int = 0


func _ready() -> void:
	super()
	var room := owner as Room
	if room != null and not leaves_with.is_empty() and room.state.has_flag(leaves_with):
		queue_free()


func is_working() -> bool:
	return state == State.PATROL and _work % (WORK_TICKS + WALK_TICKS) < WORK_TICKS


func _tick_patrol() -> float:
	_work += 1
	var speed := super()
	return 0.0 if is_working() else speed
