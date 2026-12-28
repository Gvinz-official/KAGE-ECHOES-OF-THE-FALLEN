class_name EchoStats
extends Resource
## Баланс Эхо. Время — в тиках (60 тиков = 1 секунда).

@export_group("Запись")
@export var max_record_ticks: int = 240
## Сколько нажатий кнопок помещается в запись.
@export var max_actions: int = 12
## Более короткая запись — случайное двойное нажатие, она отбрасывается.
@export var min_record_ticks: int = 6

@export_group("Энергия")
@export var max_energy: float = 100.0
@export var energy_per_second: float = 9.0
@export var energy_per_hit: float = 3.0
@export var replay_cost: float = 35.0
@export var swap_cost: float = 15.0
## Пауза после исчезновения Эхо до следующего вызова.
@export var cooldown_ticks: int = 45

@export_group("Воспроизведение")
## Сколько Эхо стоит на месте после конца записи — держит плиту или рычаг.
@export var linger_ticks: int = 90
## Доля урона Рэя.
@export_range(0.0, 1.0) var damage_scale: float = 0.6
@export var swap_invulnerable_ticks: int = 14

@export_group("Синхронный удар")
## Рэй и Эхо попали почти одновременно — награда концентрацией.
@export var sync_window_ticks: int = 10
@export var sync_concentration: int = 8

@export_group("Разлом души")
## Синхронный удар с этой способностью раскалывает всё вокруг.
@export var soul_break_cost: float = 25.0
@export var soul_break_cooldown_ticks: int = 45

@export_group("Призрачная стража")
## Купол вокруг блокирующего Эхо: радиус и цена каждого принятого удара.
@export var shield_radius: float = 48.0
@export var shield_cost: float = 8.0
