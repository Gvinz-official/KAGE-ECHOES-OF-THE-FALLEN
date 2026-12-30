class_name Echo
extends Fighter
## Эхо: повторяет запись от места, где его вызвали.
## Обычные удары проходят сквозь него; удар с breaks_echo его рассеивает.

signal dissolved

## Если Эхо улетело в пропасть ниже этой глубины от точки вызова.
const MAX_FALL := 700.0

## «Призрачная стража»: пока Эхо блокирует, вокруг него стоит купол.
var can_shield: bool = false
var shield_radius: float = 0.0
## Бой двух игроков: Эхо соперника можно рассеять тяжёлым ударом.
var is_fragile: bool = false

var _linger_left: int = 0
var _start_y: float = 0.0

@onready var source: EchoInputSource = $EchoInputSource


func _ready() -> void:
	combat.hurtbox.handler = _receive_hit
	_set_present(false)


func is_present() -> bool:
	return visible


func is_shielding() -> bool:
	return is_present() and can_shield and combat.state == PlayerCombat.State.GUARD


func get_shield_center() -> Vector2:
	return global_position + Vector2(0.0, -18.0)


func start(recording: EchoRecording, point: Vector2, facing: int, stats: EchoStats) -> void:
	_set_present(true) # сначала вернуть тело в физику, потом двигать
	place_at(point, facing)
	_settle_on_floor()
	var mirror := facing * recording.start_facing
	velocity = Vector2(recording.start_velocity.x * mirror, recording.start_velocity.y)
	movement.set_dodge_cooldown(recording.start_dodge_cooldown)
	health.restore()
	combat.equip(recording.weapon, recording.mastery)
	combat.arrows = recording.start_arrows
	combat.relics = recording.relics
	combat.is_ash_spent = true # пепел спасает только Рэя
	concentration.reset()
	concentration.add(recording.start_concentration)
	combat.runner.damage_scale = stats.damage_scale * recording.weapon.echo_damage_scale
	source.play(recording, mirror)
	_linger_left = stats.linger_ticks
	_start_y = point.y


func dissolve() -> void:
	if not is_present():
		return
	_set_present(false)
	combat.reset()
	dissolved.emit()


func _before_actions(_frame: InputFrame) -> void:
	if global_position.y > _start_y + MAX_FALL:
		dissolve.call_deferred()
	if source.is_finished():
		_linger_left -= 1
		if _linger_left <= 0:
			dissolve.call_deferred()


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if hit.attack.breaks_echo or (is_fragile and hit.attack.damage >= CombatEffects.HEAVY_DAMAGE):
		dissolve.call_deferred()
		return HitInfo.Result.HIT
	# Записанный блок и парирование Эхо работают по-настоящему.
	if combat.state == PlayerCombat.State.GUARD:
		return combat.receive_hit(hit)
	return HitInfo.Result.IGNORED


## Без этого первый тик повтора считался бы прыжком в воздухе.
func _settle_on_floor() -> void:
	velocity = Vector2(0.0, 30.0)
	move_and_slide()


func _set_present(present: bool) -> void:
	visible = present
	set_physics_process(present)
	process_mode = Node.PROCESS_MODE_INHERIT if present else Node.PROCESS_MODE_DISABLED
