class_name InputFrame
extends RefCounted
## Команды персонажу на ОДИН физический тик (1/60 секунды).
##
## Персонаж не знает, откуда пришли команды: клавиатура, геймпад, тач или
## запись Эхо. Поэтому Эхо сможет воспроизводить те же кадры той же логикой.

## Кнопки — битовые флаги, чтобы кадр занимал минимум памяти.
enum Btn { JUMP = 1, DODGE = 2, LIGHT = 4, HEAVY = 8, BLOCK = 16, ECHO = 32, RECORD = 64 }

var move_x: int = 0 ## -1 влево, 0 стоим, 1 вправо
var move_y: int = 0 ## -1 вверх, 0, 1 вниз
var pressed: int = 0 ## кнопки, нажатые именно в этот тик
var held: int = 0 ## кнопки, которые удерживаются


func is_pressed(button: Btn) -> bool:
	return pressed & button != 0


func is_held(button: Btn) -> bool:
	return held & button != 0
