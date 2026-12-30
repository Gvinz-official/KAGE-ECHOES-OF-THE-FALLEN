class_name LessonGate
extends Gate
## Решётка учебного двора: поднимается навсегда, когда приём сделан.

## SERIES — тяжёлый удар после быстрого. GUARD — удар принят на блок.
## ECHO — попало Эхо.
enum Task { SERIES, GUARD, ECHO }

const SERIES_TICKS := 60

@export var task: Task

var _since_light: int = SERIES_TICKS

@onready var _room := owner as Room


func _ready() -> void:
	CombatEvents.attack_connected.connect(_on_attack_connected)
	if is_passed():
		openness = 1.0
		_shape.disabled = true


func is_passed() -> bool:
	return _room.state.has_flag(_get_flag())


func _get_flag() -> StringName:
	return StringName("training/%s" % (Task.keys()[task] as String).to_lower())


func _physics_process(delta: float) -> void:
	_since_light += 1
	super(delta)


func _wants_open() -> bool:
	return is_passed()


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result, _point: Vector2) -> void:
	if is_passed():
		return
	var is_done := false
	match task:
		Task.SERIES:
			if hit.attacker is Player:
				var is_heavy := hit.attack.poise_damage >= Boss.HABIT_HEAVY
				is_done = is_heavy and _since_light < SERIES_TICKS
				if not is_heavy:
					_since_light = 0
		Task.GUARD:
			is_done = hit.attacker is Enemy and result in [HitInfo.Result.BLOCKED, HitInfo.Result.PARRIED]
		Task.ECHO:
			is_done = hit.attacker is Echo
	if is_done:
		_room.state.set_flag(_get_flag())
