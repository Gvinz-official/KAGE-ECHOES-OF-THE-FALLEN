extends Node
## AutoLoad «CombatEvents». Нужен, потому что бойцы появляются вместе с
## комнатами, а камера, искры и звук живут постоянно и о бойцах не знают.
## Только для вида и звука: игровую логику сюда не добавлять.

@warning_ignore_start("unused_signal")
signal attack_swung(attack: AttackData)
signal attack_connected(hit: HitInfo, result: HitInfo.Result, point: Vector2)
## Удар о стену или землю: искры, тряска, звук. strength — тряска в пикселях.
signal impact(point: Vector2, strength: float)
signal boss_woke(boss: Enemy)
signal pickup_collected(point: Vector2)
signal echo_record_changed(is_recording: bool)
signal echo_appeared(point: Vector2)
signal echo_vanished(point: Vector2)
signal echo_swapped(from: Vector2, to: Vector2)
