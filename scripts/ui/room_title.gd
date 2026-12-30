class_name RoomTitle
extends Label
## Ненадолго показывает название комнаты или новую способность.

@export var room_manager: RoomManager
@export var quests: QuestKeeper

var _tween: Tween


func _ready() -> void:
	modulate.a = 0.0
	room_manager.room_entered.connect(func(data: RoomData) -> void: show_text(data.display_name, 1.4))
	# Место под названием занимает полоса босса.
	CombatEvents.boss_woke.connect(func(_boss: Enemy) -> void: hide())
	room_manager.boss_defeated.connect(func(data: EnemyData) -> void:
		show_text(tr("%s повержен") % tr(data.display_name), 3.5))
	room_manager.save_manager.state.ability_unlocked.connect(_show_ability)
	room_manager.save_manager.state.weapon_found.connect(_show_weapon)
	quests.advanced.connect(_show_quest)
	room_manager.save_manager.state.relic_found.connect(_show_relic)


## Чем кончилось — тоже новость: последняя строка задания говорит о награде.
func _show_quest(quest: QuestData, progress: int) -> void:
	var heading := "Задание выполнено: %s" if progress == quest.flags.size() \
		else "Новое задание: %s" if progress == 1 else "Задание: %s"
	show_text("%s\n%s" % [tr(heading) % tr(quest.title), tr(quest.steps[progress - 1])], 4.5)


func _show_ability(id: StringName) -> void:
	var ability := AbilityData.find(id)
	show_text("%s\n%s" % [tr(ability.display_name), tr(ability.description)], 5.0)


func _show_weapon(id: StringName) -> void:
	var weapon := WeaponData.find(id)
	show_text("%s\n%s\n%s" % [tr(weapon.display_name), tr(weapon.summary), tr("Сменить: стойка в додзё")], 5.0)


func _show_relic(id: StringName) -> void:
	show_text("%s\n%s" % [tr(RelicData.find(id).display_name), tr("Реликвия. Сменить: полка в додзё")], 5.0)


func show_text(message: String, seconds: float) -> void:
	text = message
	show()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, 0.4)
	_tween.tween_interval(seconds)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.8)
