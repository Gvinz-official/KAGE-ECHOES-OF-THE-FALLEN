class_name EnemyData
extends Resource
## Характеристики врага. Сложность — в поведении, а не в огромном здоровье.

@export var id: StringName
@export var display_name: String
@export var max_health: int = 60
## Стойка: сколько урона стойке нужно, чтобы оглушить.
@export var poise: int = 30
## Через сколько тиков без ударов стойка восстанавливается.
@export var poise_recovery_ticks: int = 100
@export var stagger_ticks: int = 34
@export var parried_ticks: int = 55
@export_range(0.0, 2.0) var knockback_scale: float = 1.0
## Не умирает (манекен).
@export var immortal: bool = false
## Босс не погибает, а останавливает бой и уходит.
@export var leaves_alive: bool = false
## Надпись после победы. Пусто — «… повержен» или «Дуэль окончена».
@export var victory: String
## Побеждённый уникальный враг больше не возвращается.
@export var unique: bool = false
@export var shards: int = 0
## Музыка боя с боссом. Пусто — общая.
@export var music: AudioStream

@export_group("Поведение")
@export var patrol_speed: float = 28.0
@export var chase_speed: float = 72.0
@export var sight: Vector2 = Vector2(180.0, 56.0)
## Когда игрок дальше этого, враг теряет его из виду.
@export var lose_distance: float = 280.0
## Пусто — враг не атакует.
@export var attack: AttackData
## Второй удар серии. Пусто — враг бьёт один раз.
@export var follow_up: AttackData
@export var attack_range: float = 40.0
@export var attack_cooldown_ticks: int = 50
