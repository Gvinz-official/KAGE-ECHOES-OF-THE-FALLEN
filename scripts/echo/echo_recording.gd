class_name EchoRecording
extends RefCounted
## Запись команд Рэя. Хранит не координаты, а команды каждого тика, поэтому
## Эхо проживает их заново: сталкивается со стенами и попадает по врагам.

const RECORDED_BUTTONS := InputFrame.Btn.JUMP | InputFrame.Btn.DODGE \
	| InputFrame.Btn.LIGHT | InputFrame.Btn.HEAVY | InputFrame.Btn.BLOCK

## Направление записи: сторона первого шага или первого удара. При вызове оно
## совпадёт с взглядом Рэя, то есть Эхо начнёт туда, куда Рэй смотрит сейчас.
var start_facing: int = 1
## Состояние Рэя в начале записи — чтобы повтор начался так же.
var start_velocity: Vector2
var start_dodge_cooldown: int = 0
var start_concentration: int = 0
var start_arrows: int = 0
## Оружие и владение им на момент записи: Эхо повторяет приём тем же клинком,
## даже если Рэй уже сменил оружие.
var weapon: WeaponData
var mastery: int = 0
var relics: Array[RelicData] = []

var action_count: int = 0

var _ticks: PackedInt32Array = []
var _has_direction: bool = false


func size() -> int:
	return _ticks.size()


## Кнопки самого Эхо не записываются — иначе Эхо вызывало бы новое Эхо.
func add(frame: InputFrame) -> void:
	var pressed := frame.pressed & RECORDED_BUTTONS
	if not _has_direction and (frame.move_x != 0 or pressed != 0):
		_has_direction = true
		if frame.move_x != 0:
			start_facing = frame.move_x
	for button: InputFrame.Btn in InputFrame.Btn.values():
		if pressed & button:
			action_count += 1
	# Весь кадр в одном числе: кнопки по 8 бит, направления по 2 бита.
	_ticks.append(pressed | (frame.held & RECORDED_BUTTONS) << 8
		| (frame.move_x + 1) << 16 | (frame.move_y + 1) << 18)


## mirror = -1, если Рэй сейчас смотрит в другую сторону, чем при записи.
func get_frame(tick: int, mirror: int) -> InputFrame:
	var packed := _ticks[tick]
	var frame := InputFrame.new()
	frame.pressed = packed & 0xFF
	frame.held = packed >> 8 & 0xFF
	frame.move_x = ((packed >> 16 & 3) - 1) * mirror
	frame.move_y = (packed >> 18 & 3) - 1
	return frame
