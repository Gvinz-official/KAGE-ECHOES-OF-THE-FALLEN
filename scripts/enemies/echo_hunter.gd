class_name EchoHunter
extends Enemy
## Охотник на Эхо: чует Эхо издалека, бросает Рэя и рассеивает Эхо ударом.
## Это его сила и слабость: Эхо — приманка, которая открывает его спину.

const ECHO_SENSE := 260.0


func _select_target() -> Fighter:
	if _player == null:
		return null
	var echo := _player.echo.echo
	if echo.is_present() and global_position.distance_to(echo.global_position) < ECHO_SENSE:
		return echo
	return _player


func is_hunting_echo() -> bool:
	return _target is Echo
