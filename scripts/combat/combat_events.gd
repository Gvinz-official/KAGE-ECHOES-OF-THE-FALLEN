extends Node
## AutoLoad «CombatEvents». Нужен, потому что бойцы появляются вместе с
## комнатами, а камера, искры и звук живут постоянно и о бойцах не знают.
## Только для вида и звука: игровую логику сюда не добавлять.

@warning_ignore_start("unused_signal")
signal attack_swung(attack: AttackData, attacker: Node2D)
signal attack_connected(hit: HitInfo, result: HitInfo.Result, point: Vector2)
## Удар о стену или землю: искры, тряска, звук. strength — тряска в пикселях.
signal impact(point: Vector2, strength: float)
## Шаг, прыжок, приземление, рывок, боль, гибель Рэя или Эхо: step, jump, land, dodge, hurt, death.
signal fighter_acted(action: StringName, point: Vector2, is_echo: bool)
signal enemy_died(point: Vector2, is_boss: bool)
## Звук предмета или врага: имя файла из assets/audio/sfx без расширения.
signal sound_requested(sound: StringName, point: Vector2)
signal boss_woke(boss: Enemy)
## Большой бой без босса, например чернильный прилив: своя музыка до конца.
signal battle_started(music: AudioStream)
signal battle_ended
signal pickup_collected(point: Vector2)
signal echo_record_changed(is_recording: bool)
signal echo_appeared(point: Vector2)
signal echo_vanished(point: Vector2)
signal echo_swapped(from: Vector2, to: Vector2)
