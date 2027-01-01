class_name LessonGuide
extends Label
## Подсказки новому игроку: по одной строке, когда приём впервые нужен.
## Сделал — подсказка гаснет навсегда. Сделал раньше, чем она появилась, —
## игрок её и не увидит. Пройденное хранится флагами «lesson/…» в сохранении.

const FLAG := "lesson/"
## С таким флагом подсказок нет: сохранение старше, чем они.
const VETERAN := &"lesson/veteran"
const NEAR := 150.0
const CALM := 260.0
const FADE_SPEED := 4.0
## Пауза между подсказками и сколько секунд всего ждать тех, кто не хочет пробовать.
const PAUSE := 0.7
const PATIENCE := 25.0
## Эти ждут сколько угодно: без них не сыграть.
## Эти говорят о самом бое с боссом, поэтому нужны и опытным.
const BOSS_LESSONS: Array[StringName] = [&"spools", &"embrace", &"habit", &"bell", &"name", &"grip", &"chair", &"refusal", &"brush", &"bite"]
const BOSS_LESSON_TIME := 4.0
const BASICS: Array[StringName] = [&"move", &"jump", &"light", &"series", &"dodge"]
## Порядок важен: показывается первая, для которой пришло время.
const TEXTS: Dictionary[StringName, String] = {
	&"spools": "Вдову держат две нити. Перерубите обе катушки на полу",
	&"embrace": "Она тянет к себе. {heavy_attack} разорвёт объятие",
	&"habit": "Он прочёл ваш удар. Чередуйте {light_attack} и {heavy_attack}",
	&"bell": "Колокол зовёт прилив. {heavy_attack} оборвёт звон",
	&"name": "Волна показала лицо. Подойдите к нему и нажмите {up}",
	&"grip": "Он живой, его не ранить. {block} в миг удара выбьет меч",
	&"chair": "Она бережёт стул. Ударьте по нему — и она откроется",
	&"refusal": "Одному её не взять. {echo} — позовите Эхо",
	&"brush": "Он вычёркивает ваш экран. {block} в миг удара вернёт отнятое",
	&"bite": "Свиток застрял в земле. Бейте, пока он не взлетел",
	&"wing": "{jump} в воздухе и держать — раскрыть крыло",
	&"dive": "Нырнуть — {down}, гребок вверх — {jump}",
	&"swap": "{echo} ещё раз — поменяться местами с Эхо",
	&"guard": "Держать {block} — блок. Нажать в миг удара — парирование",
	&"technique": "Концентрации хватает на приём: {down} + {heavy_attack}",
	&"move": "Идти — {move}",
	&"jump": "Прыжок — {jump}. Держать — прыгнуть выше",
	&"light": "Быстрый удар — {light_attack}",
	&"series": "Серия — {light_attack} несколько раз, в конце {heavy_attack}",
	&"dodge": "Рывок — {dodge}. Удары проходят сквозь него",
	&"map": "Карта и пауза — {map}",
	&"call": "Запись готова. {echo} — Эхо повторит её рядом с вами",
	&"record": "{echo_record} — начать запись. Ударьте и нажмите {echo_record} ещё раз",
}
## Какую кнопку подсветить на экране телефона.
const BUTTONS: Dictionary[StringName, StringName] = {
	&"spools": &"light_attack", &"embrace": &"heavy_attack", &"habit": &"heavy_attack",
	&"bell": &"heavy_attack", &"name": &"move", &"grip": &"block", &"chair": &"light_attack", &"refusal": &"echo", &"brush": &"block", &"bite": &"light_attack", &"wing": &"jump", &"dive": &"jump",
	&"swap": &"echo", &"guard": &"block", &"technique": &"heavy_attack", &"move": &"move", &"jump": &"jump",
	&"light": &"light_attack", &"series": &"light_attack", &"dodge": &"dodge", &"map": &"map",
	&"call": &"echo", &"record": &"echo_record",
}

@export var room_manager: RoomManager
@export var player: Player
@export var touch_controls: TouchControls

var current: StringName = &""

var _state: WorldState
var _walked: float = 0.0
var _glided: float = 0.0
var _pause_left: float = PAUSE
var _shown: Dictionary[StringName, float] = {}


func _ready() -> void:
	modulate.a = 0.0
	_state = room_manager.save_manager.state
	if not _state.abilities.is_empty() and _state.count_room_flags(&"lesson") == 0:
		_state.set_flag(VETERAN)
	if touch_controls.visible:
		InputNames.device = InputNames.Device.TOUCH
	player.movement.jumped.connect(finish.bind(&"jump"))
	player.movement.dodge_started.connect(finish.bind(&"dodge"))
	player.combat.parried.connect(finish.bind(&"guard"))
	CombatEvents.attack_swung.connect(_on_attack_swung)
	CombatEvents.echo_appeared.connect(func(_point: Vector2) -> void: finish(&"call"))
	CombatEvents.echo_swapped.connect(func(_from: Vector2, _to: Vector2) -> void: finish(&"swap"))


func _input(event: InputEvent) -> void:
	InputNames.notice(event)
	if event.is_action_pressed(&"map"):
		finish(&"map")


func is_done(id: StringName) -> bool:
	return _state.has_flag(StringName(FLAG + id))


func finish(id: StringName) -> void:
	if id in BOSS_LESSONS or not _state.has_flag(VETERAN):
		_state.set_flag(StringName(FLAG + id))


func _on_attack_swung(attack: AttackData, attacker: Node2D) -> void:
	if attacker != player:
		return
	finish(&"light")
	if attack.id == &"finisher":
		finish(&"series")
	if attack.id == player.combat.combo.weapon.technique:
		finish(&"technique")


func _process(delta: float) -> void:
	if not is_done(&"move"):
		_walked += absf(player.velocity.x) * delta
		if _walked > 40.0:
			finish(&"move")
	if player.movement.is_under_water() and not is_done(&"dive"):
		finish(&"dive")
	if player.movement.is_winging() and not is_done(&"wing"):
		_glided += delta
		if _glided > 1.0:
			finish(&"wing")
	if player.echo.recording != null and not is_done(&"record"):
		finish(&"record")
	_pause_left = maxf(_pause_left - delta, 0.0)
	touch_controls.is_echo_erased = player.is_erased(Player.Erased.ECHO)
	var next: StringName = &"" if player.is_erased(Player.Erased.HINTS) else _choose()
	if current.is_empty():
		if _pause_left == 0.0:
			current = next
	elif next != current:
		modulate.a = move_toward(modulate.a, 0.0, FADE_SPEED * delta)
		if modulate.a == 0.0:
			current = &""
			_pause_left = PAUSE
	if not current.is_empty() and next == current:
		text = InputNames.fill(TEXTS[current])
		modulate.a = move_toward(modulate.a, 1.0, FADE_SPEED * delta)
		_shown[current] = _shown.get(current, 0.0) + delta
		if _shown[current] > PATIENCE and not current in BASICS and not current in BOSS_LESSONS:
			finish(current)
	touch_controls.highlight(BUTTONS[current] if next == current and not current.is_empty() else &"")


func _choose() -> StringName:
	if room_manager.is_changing() or room_manager.current_room == null or player.health.current == 0:
		return &""
	for enemy in room_manager.current_room.get_enemies():
		if enemy is Boss and (enemy as Boss).is_awake:
			return _choose_for_boss(enemy as Boss)
	# В учебном дворе говорят таблички.
	if _state.has_flag(VETERAN) or room_manager.current_data.id == room_manager.world.intro_room:
		return &""
	var distance := INF
	for enemy in room_manager.current_room.get_enemies():
		if enemy.data.immortal or enemy.health.current == 0:
			continue
		distance = minf(distance, enemy.global_position.distance_to(player.global_position))
	for id in TEXTS:
		if not is_done(id) and not id in BOSS_LESSONS and _is_time(id, distance):
			return id
	return &""


## Посреди боя с боссом — только о том, что иначе не понять.
func _choose_for_boss(boss: Boss) -> StringName:
	var widow := boss as RedWidow
	if widow != null and not is_done(&"spools"):
		if widow.is_aloft:
			return &"spools"
		if widow.is_fallen:
			finish(&"spools")
	var mother := boss as HarvestMother
	if mother != null and not is_done(&"embrace"):
		if mother.is_embracing():
			return &"embrace"
		if _shown.get(&"embrace", 0.0) > BOSS_LESSON_TIME:
			finish(&"embrace")
	var captain := boss as DrownedCaptain
	if captain != null and not is_done(&"bell"):
		if captain.is_ringing():
			return &"bell"
		if _shown.get(&"bell", 0.0) > BOSS_LESSON_TIME:
			finish(&"bell")
	var sea := boss as Umibozu
	if sea != null and not is_done(&"name"):
		if sea.called > 0:
			finish(&"name")
		elif sea.is_open():
			return &"name"
	var hunter := boss as Hayao
	if hunter != null and not is_done(&"grip"):
		if not hunter.is_armed() or _shown.get(&"grip", 0.0) > BOSS_LESSON_TIME * 1.5:
			finish(&"grip")
		elif hunter.has_felt_hit():
			return &"grip"
	var abbess := boss as OSei
	if abbess != null and not is_done(&"chair"):
		if abbess.saved > 0:
			finish(&"chair")
		elif abbess.has_felt_hit():
			return &"chair"
	var rival := boss as HillMask
	if rival != null and rival.is_unbeatable:
		return &"refusal"
	var scribe := boss as ScribeBoss
	if scribe != null and not is_done(&"brush"):
		if _shown.get(&"brush", 0.0) > BOSS_LESSON_TIME * 1.5:
			finish(&"brush")
		elif scribe.erased != 0:
			return &"brush"
	var dragon := boss as Thousand
	if dragon != null and not is_done(&"bite"):
		if _shown.get(&"bite", 0.0) > BOSS_LESSON_TIME:
			finish(&"bite")
		elif dragon.is_lying():
			return &"bite"
	if not is_done(&"habit"):
		var shown: float = _shown.get(&"habit", 0.0)
		if shown > BOSS_LESSON_TIME:
			finish(&"habit")
		elif shown > 0.0 or boss.is_reading():
			return &"habit"
	return &""


func _is_time(id: StringName, distance: float) -> bool:
	match id:
		&"dive":
			return player.movement.can_dive and player.movement.is_swimming()
		&"wing":
			return player.movement.can_glide
		&"swap":
			return player.echo.echo.is_present()
		&"guard":
			return distance < NEAR
		&"technique":
			return distance < CALM and player.concentration.has(player.combat.get_technique_cost())
		&"call":
			return player.echo.recording != null and player.echo.can_summon()
		&"record", &"map":
			return is_done(&"dodge") and distance > CALM and not room_manager.current_data.id == &"dojo_hall"
	var place := BASICS.find(id)
	return place == 0 or is_done(BASICS[place - 1])
