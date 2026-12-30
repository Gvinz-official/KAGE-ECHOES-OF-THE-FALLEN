class_name AttackData
extends Resource
## Один удар. Время — в тиках (60 тиков = 1 секунда).
## Удар состоит из трёх фаз: замах -> активная (наносит урон) -> возврат.

enum Trail { BLADE, CHAIN, CHAIN_RING, NONE }

@export var id: StringName
## Анимация удара: 3 кадра замаха, затем удар, последние 3 кадра — возврат.
## Средних кадров может быть больше трёх, тогда они повторяются (разбег).
@export var animation: StringName = &"slash"

@export_group("Время")
@export var startup: int = 5
@export var active: int = 3
@export var recovery: int = 10
## Через сколько тиков возврата можно продолжить комбо. Меньше — плавнее.
@export var chain_delay: int = 2
## Активная фаза длится до касания земли (удар в падении).
@export var active_until_land: bool = false

@export_group("Сила")
@export var damage: int = 8
## Урон стойке. Когда стойка врага сломана, он оглушён.
@export var poise_damage: int = 10
## Отбрасывание: x — вперёд по удару, y — вверх (отрицательное).
@export var knockback: Vector2 = Vector2(60.0, 0.0)
## Насколько замирают оба бойца при попадании — «вес» удара.
@export var hitstop: int = 2
@export var shake: float = 0.0
@export var concentration_gain: int = 3
@export var concentration_cost: int = 0
## Рана кровоточит: столько здоровья враг потеряет потом, по капле.
@export var bleed: int = 0
## Рассеивает Эхо при попадании (удары особых врагов).
@export var breaks_echo: bool = false
## Замах и удар нельзя сбить: урон проходит, но боец не вздрагивает.
@export var armored: bool = false

## Проламывает блок: щит и глухая защита не держат, чужой блок ломается сразу.
@export var breaks_guard: bool = false
## Снаряд, попавший под удар, летит обратно во врага, а не гаснет (боевые веера).
@export var returns_shots: bool = false
@export_group("Выстрел")
## Чем ранит стрела. Если задано, сам удар никого не задевает: он только пускает стрелы.
@export var shot: AttackData
## По стреле на каждый угол в градусах: 0 — прямо, больше нуля — вверх.
@export var shot_angles: PackedFloat32Array = [0.0]
## Сколько стрел из запаса стоит выстрел.
@export var arrow_cost: int = 0
@export_group("Движение и зона")
## Скорость шага вперёд во время замаха и удара.
@export var lunge_speed: float = 70.0
## Вертикальная скорость бойца в начале активной фазы (0 — не менять).
@export var self_velocity_y: float = 0.0
## Зона удара относительно ступней бойца, который смотрит вправо.
@export var hitbox: Rect2 = Rect2(2, -36, 40, 30)
## Длинный удар не достаёт цель сквозь стену или закрытую дверь.
@export var stopped_by_walls: bool = false
## Как рисовать след: дуга клинка, цепь вперёд или цепь по кругу.
@export var trail: Trail = Trail.BLADE

@export_group("Комбо")
## id следующего удара. Пусто — серия закончена.
@export var next_light: StringName
@export var next_heavy: StringName
## Удар, который начнётся сам, без нажатия: так устроены приёмы из многих ударов.
@export var follow_up: StringName


func get_total_ticks() -> int:
	return startup + active + recovery
