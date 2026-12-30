class_name WeaponData
extends Resource
## Оружие: набор ударов, защита и то, как оно ладит с Эхо.
## Владение растёт от нанесённого урона и открывает выгоды (см. MASTERY_*).

const FOLDER := "res://resources/weapons/"
## Сколько урона нужно нанести этим оружием для каждого уровня владения.
const MASTERY_STEPS: Array[int] = [600, 2000, 5000]
const MASTERY_PERKS: Array[String] = ["приём дешевле на 10", "дольше окно серии", "больше сил за парирование"]
## 1-й уровень: приём стоит меньше концентрации.
const MASTERY_DISCOUNT := 10
## 2-й уровень: серию можно продолжить позже.
const MASTERY_LINK_TICKS := 8
## 3-й уровень: парирование даёт больше концентрации.
const MASTERY_PARRY := 10

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Одна короткая строка: её показывают, когда оружие найдено.
@export var summary: String
## Где искать, пока оружие не найдено.
@export var hint: String
## Рэй с этим оружием в руках.
@export var frames: SpriteFrames
@export var icon: Texture2D
@export var swing_light: StringName = &"swing_light"
@export var swing_heavy: StringName = &"swing_heavy"
@export var attacks: Array[AttackData]

@export_group("Начальные удары")
@export var ground_light: StringName
@export var ground_heavy: StringName
@export var air_light: StringName
@export var air_heavy: StringName
@export var dodge_heavy: StringName
@export var parry_heavy: StringName
## Вверх + тяжёлый.
@export var launcher: StringName
## Вниз + тяжёлый, тратит концентрацию.
@export var technique: StringName

@export_group("Со стены")
## Удары, пока Рэй держится за стену: лёгкий с неё не срывает, тяжёлый — прыжок от неё.
@export var wall_light: StringName
@export var wall_heavy: StringName
@export_group("Вплотную")
## Ближе этого (от Рэя до края цели, в пикселях) удар слабее: древко длинное. 0 — нет.
@export var close_range: float = 0.0
@export_range(0.0, 1.0) var close_damage: float = 1.0
@export_group("Защита")
## Доля урона, проходящая через блок.
@export_range(0.0, 1.0) var block_damage: float = 0.25
@export var parry_ticks: int = 9
## Блок закрывает от снарядов и сзади, и сверху (раскрытый зонт).
@export var blocks_shots_around: bool = false
## Блок в воздухе замедляет падение до этой скорости. 0 — не умеет.
@export var glide_speed: float = 0.0
## Сколько тиков после уклонения тяжёлый удар станет выпадом.
@export var dodge_link_ticks: int = 9
## Концентрация за точное уклонение.
@export var dodge_concentration: int = 15

@export_group("Стрелы")
## Запас стрел. Пополняется ударами вблизи: одно попадание — одна стрела.
@export var arrows: int = 0
## Чем бить, когда стрелы кончились.
@export var no_arrows: StringName
@export_group("Эхо")
## Множители цены вызова и обмена местами, урона Эхо.
@export var echo_call_scale: float = 1.0
@export var echo_swap_scale: float = 1.0
@export var echo_damage_scale: float = 1.0


func get_attack(attack_id: StringName) -> AttackData:
	for attack in attacks:
		if attack.id == attack_id:
			return attack
	return null


static func find(weapon_id: StringName) -> WeaponData:
	return load("%s%s.tres" % [FOLDER, weapon_id]) as WeaponData


## Уровень владения по нанесённому урону: от 0 до MASTERY_STEPS.size().
static func get_mastery_level(points: int) -> int:
	var level := 0
	for step in MASTERY_STEPS:
		level += 1 if points >= step else 0
	return level
