class_name RoomTitle
extends Label
## Ненадолго показывает название комнаты или новую способность.

const DETAILS_WIDTH := 480.0

@export var room_manager: RoomManager
@export var quests: QuestKeeper

## Мелкая строка под названием: шаг задания бывает длинным и переносится.
var details: Label

var _tween: Tween


func _ready() -> void:
	modulate.a = 0.0
	details = Label.new()
	details.position = Vector2((size.x - DETAILS_WIDTH) * 0.5, 24.0)
	details.size = Vector2(DETAILS_WIDTH, 32.0)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.add_theme_font_size_override(&"font_size", 8)
	details.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.75))
	details.add_theme_color_override(&"font_outline_color", Color(0.04, 0.04, 0.09))
	details.add_theme_constant_override(&"outline_size", 4)
	add_child(details)
	room_manager.room_entered.connect(func(data: RoomData) -> void: show_text(data.display_name, 1.4))
	# Место под названием занимает полоса босса.
	CombatEvents.boss_woke.connect(func(_boss: Enemy) -> void: hide())
	room_manager.boss_defeated.connect(func(data: EnemyData) -> void:
		# Маска не бывает повержена: она останавливается сама.
		var text := tr("Дуэль окончена") if data.leaves_alive else tr("%s повержен") % tr(data.display_name)
		show_text(text if data.victory.is_empty() else tr(data.victory), 3.5))
	room_manager.save_manager.state.ability_unlocked.connect(_show_ability)
	room_manager.save_manager.state.weapon_found.connect(_show_weapon)
	quests.advanced.connect(_show_quest)
	CombatEvents.battle_started.connect(func(_music: AudioStream) -> void: show_text("Чернильный прилив", 2.0))
	CombatEvents.battle_ended.connect(_show_tide)
	room_manager.save_manager.state.relic_found.connect(_show_relic)


## Чем кончилось — тоже новость: последняя строка задания говорит о награде.
func _show_quest(quest: QuestData, task: String, is_new: bool, is_done: bool) -> void:
	var heading := "Задание выполнено: %s" if is_done else "Новое задание: %s" if is_new else "Задание: %s"
	var note := tr(task)
	if is_new: # где перечитать, напоминаем один раз
		note += " " + InputNames.fill("Перечитать — {journal}")
	show_text(tr(heading) % tr(quest.title), 4.5, note)


## Если это был последний прилив, о рассвете скажет задание.
func _show_tide() -> void:
	var state := room_manager.save_manager.state
	var count := RegionMood.TIDES.values().filter(state.has_flag).size()
	if count < RegionMood.TIDES.size():
		show_text("Чернила отступили", 4.0, tr("Рассвело: %d из %d") % [count, RegionMood.TIDES.size()])


func _show_ability(id: StringName) -> void:
	var ability := AbilityData.find(id)
	show_text("%s\n%s" % [tr(ability.display_name), tr(ability.description)], 5.0)


func _show_weapon(id: StringName) -> void:
	var weapon := WeaponData.find(id)
	show_text("%s\n%s\n%s" % [tr(weapon.display_name), tr(weapon.summary), tr("Сменить: стойка в додзё")], 5.0)


func _show_relic(id: StringName) -> void:
	show_text("%s\n%s" % [tr(RelicData.find(id).display_name), tr("Реликвия. Сменить: полка в додзё")], 5.0)


func show_text(message: String, seconds: float, note: String = "") -> void:
	text = message
	details.text = note
	show()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, 0.4)
	_tween.tween_interval(seconds)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.8)
