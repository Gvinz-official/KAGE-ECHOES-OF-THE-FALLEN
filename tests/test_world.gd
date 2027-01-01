extends TestSuite
## Блок 4: сохранение, прогресс мира, карта, святилища, закрытые пути.

const DASH := &"shadow_dash"
const Status := WorldState.RoomStatus


# --- Сохранение -------------------------------------------------------------

func test_new_game_without_file() -> void:
	SaveStorage.delete(get_test_save())
	_check(SaveStorage.read(get_test_save()).is_empty(), "прочитано несуществующее сохранение")
	var manager := await _setup_game()
	_check(manager.current_data.id == manager.world.start_room, "новая игра не с начала")
	_check(manager.state.shards == 0 and manager.state.abilities.is_empty(), "у новой игры есть прогресс")


func test_state_survives_round_trip() -> void:
	var state := _make_state()
	_check(SaveStorage.write(get_test_save(), state.to_dict()), "не записалось")
	var loaded := WorldState.from_dict(SaveStorage.read(get_test_save()))
	_check(loaded.to_dict() == state.to_dict(), "после загрузки прогресс другой")


func test_broken_file_falls_back_to_backup() -> void:
	var path := get_test_save()
	SaveStorage.delete(path)
	SaveStorage.write(path, {"shards": 1})
	SaveStorage.write(path, {"shards": 2})
	_write_raw(path, "{ обрыв запи")
	_check(int(SaveStorage.read(path).get("shards", -1)) == 1, "запасное сохранение не использовано")
	_check(FileAccess.file_exists(path + ".broken"), "повреждённый файл стёрт")
	# Новая запись не должна портить целый запас.
	_write_raw(path, "мусор")
	SaveStorage.write(path, {"shards": 3})
	_write_raw(path, "мусор")
	_check(int(SaveStorage.read(path).get("shards", -1)) == 1, "мусор попал в запасной файл")
	DirAccess.remove_absolute(path + ".broken")


func test_edited_or_newer_file_is_rejected() -> void:
	var path := get_test_save()
	SaveStorage.delete(path)
	SaveStorage.write(path, {"shards": 5})
	var text := FileAccess.get_file_as_string(path)
	_write_raw(path, text.replace("5", "9"))
	_check(SaveStorage.read(path).is_empty(), "контрольная сумма не проверяется")
	_write_raw(path, text.replace("\"version\":2", "\"version\":99"))
	_check(SaveStorage.read(path).is_empty(), "принят файл из будущей версии")
	DirAccess.remove_absolute(path + ".broken")


func test_strange_data_gives_defaults() -> void:
	var state := WorldState.from_dict({"shards": "много", "abilities": 5, "rooms": [], "flags": [1, null],
		"drop": "нет", "checkpoint_room": 7})
	_check(state.shards == 0 and state.abilities.is_empty() and state.drop_amount == 0, "мусор попал в прогресс")
	_check(WorldState.from_dict({}).checkpoint_room.is_empty(), "пустые данные не читаются")


func test_continue_starts_at_checkpoint() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"market_street", &"west")
	_player.health.damage(40)
	var shrine := manager.current_room.find_checkpoint()
	_player.place_at(shrine.global_position, 1)
	await _ticks(10)
	_check(_player.health.current == 100, "святилище не лечит")
	manager.state.add_shards(7)
	manager.state.unlock_ability(DASH)
	await _ticks(5)
	_stage.free()

	manager = await _setup_game(false, true)
	_check(manager.current_data.id == &"market_street", "продолжение не у святилища")
	_check(absf(_player.global_position.x - manager.current_room.find_checkpoint().global_position.x) < 4.0,
		"Рэй стоит не у святилища")
	_check(manager.state.shards == 7, "осколки не сохранились")
	_check(_player.movement.can_air_dodge, "способность не вернулась")


func test_missing_checkpoint_room_is_safe() -> void:
	var state := WorldState.new()
	state.checkpoint_room = &"removed_room"
	SaveStorage.delete(get_test_save())
	SaveStorage.write(get_test_save(), state.to_dict())
	var manager := await _setup_game(false, true)
	_check(manager.current_data.id == manager.world.start_room, "нет комнаты — нужно начало")


# --- Смерть и осколки -------------------------------------------------------

func test_death_drops_half_and_can_be_recovered() -> void:
	var manager := await _setup_game()
	manager.state.set_checkpoint(&"dojo_hall")
	manager.state.set_flag(&"dojo_hatch")
	manager.state.add_shards(21)
	await manager.change_room(&"village_gate", &"west")
	await _ticks(10)
	var place := _player.global_position
	await _die(manager)
	_check(manager.current_data.id == &"dojo_hall", "возврат не к святилищу")
	_check(manager.state.shards == 10 and manager.state.drop_amount == 11, "потеряна не половина")
	_check(manager.state.has_flag(&"dojo_hatch"), "смерть закрыла дверь")

	await manager.change_room(&"village_gate", &"west")
	var drop := _find_drop(manager)
	_check(drop != null, "осколков нет на месте гибели")
	if drop == null:
		return
	_check(drop.global_position.distance_to(place) < 4.0, "осколки не на месте гибели")
	_player.place_at(drop.global_position, 1)
	await _ticks(10)
	_check(manager.state.shards == 21 and manager.state.drop_amount == 0, "осколки не вернулись")
	await manager.change_room(&"village_gate", &"west")
	_check(_find_drop(manager) == null, "осколки можно собрать дважды")


func test_second_death_replaces_drop() -> void:
	var manager := await _setup_game()
	manager.state.add_shards(20)
	await manager.change_room(&"village_gate", &"west")
	await _die(manager)
	await manager.change_room(&"market_street", &"west")
	await _die(manager)
	_check(manager.state.drop_room == &"market_street", "осколки остались в старой комнате")
	_check(manager.state.shards == 5 and manager.state.drop_amount == 5, "вторая потеря посчитана неверно")


## Осколки не должны упасть в пропасть: они остаются там, где Рэй стоял.
func test_drop_lies_on_ground() -> void:
	var manager := await _setup_game()
	manager.state.add_shards(10)
	await _ticks(5)
	var ground := _player.global_position
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, J, t, 0, 30))
	await _ticks(12)
	_check(not _player.is_on_floor(), "Рэй не прыгнул")
	_player.health.damage(1000)
	_check(manager.state.drop_position.distance_to(ground) < 2.0, "осколки повисли в воздухе")
	await _until(func() -> bool: return not manager.is_changing(), 200)


# --- Комнаты ----------------------------------------------------------------

func test_objects_stand_on_floor() -> void:
	var manager := await _setup_game(true)
	for data in manager.world.rooms:
		await manager.change_room(data.id, _first_exit(data))
		await _ticks(2)
		var space := manager.current_room.get_world_2d().direct_space_state
		var found := 0
		for node in manager.current_room.find_children("*", "Area2D", true, true):
			if not (node is Checkpoint or node is ShardCluster or node is AbilityShrine or node is FlagLever or node is MemoryShard or node is WeaponStand or node is RelicStand):
				continue
			found += 1 if node is ShardCluster or node is AbilityShrine or node is MemoryShard or node is WeaponStand or node is RelicStand else 0
			var point := (node as Node2D).global_position
			var query := PhysicsRayQueryParameters2D.create(point + Vector2(0, -6), point + Vector2(0, 3), 3)
			var hit := space.intersect_ray(query)
			_check(not hit.is_empty() and absf(hit.position.y - point.y) < 1.5, "%s/%s не на полу" % [data.id, node.name])
		for enemy in manager.current_room.get_enemies():
			found += 1 if enemy.data.unique else 0
		_check(found == data.secret_count, "%s: находок %d, в данных %d" % [data.id, found, data.secret_count])
		_check((manager.current_room.find_checkpoint() != null) == data.has_checkpoint,
			"%s: святилище не совпадает с данными" % data.id)


func test_find_is_collected_once() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"village_gate", &"west")
	var find := manager.current_room.get_node("Objects/RoofShards") as ShardCluster
	_player.place_at(find.global_position, 1)
	await _ticks(5)
	_check(manager.state.shards == 12, "находка не засчитана")
	await manager.change_room(&"village_gate", &"west")
	await _ticks(2)
	_check(manager.current_room.get_node_or_null("Objects/RoofShards") == null, "находка вернулась")


## Находки на высоте достижимы обычным прыжком с соседней крыши.
func test_high_finds_are_reachable() -> void:
	var manager := await _setup_game()
	for find: Array in [[&"village_gate", Vector2(950, 224), 12], [&"market_street", Vector2(636, 288), 15]]:
		await manager.change_room(find[0], &"west")
		var before := manager.state.shards
		_player.place_at(find[1], 1)
		_input.play(func(t: int, f: InputFrame) -> void:
			f.move_x = 1
			_button(f, J, t, 3, 30))
		await _until(func() -> bool: return manager.state.shards > before, 90)
		_check(manager.state.shards == before + find[2], "%s: находку не достать, Рэй в %s" % [find[0], _player.global_position])
		_input.play(func(_t: int, _f: InputFrame) -> void: pass)


func test_unique_enemy_stays_dead() -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"village_gate", &"west")
	var enemy := manager.current_room.get_enemies()[0]
	var total := manager.current_room.get_enemies().size()
	var original := enemy.data
	original.unique = true
	manager._on_enemy_defeated(enemy, manager.current_room.get_key(enemy))
	_check(manager.state.shards == original.shards, "за врага нет осколков")
	await manager.change_room(&"village_gate", &"west")
	_check(manager.current_room.get_enemies().size() == total - 1, "уникальный враг вернулся")
	original.unique = false


func test_hatch_opens_from_below_only() -> void:
	var manager := await _setup_game()
	var hatch := manager.current_room.get_node("Objects/Hatch") as FlagDoor
	_player.place_at(hatch.global_position + Vector2(0, -2), 1)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_y = 1
		_button(f, J, t % 20, 0, 2))
	await _ticks(60)
	_check(manager.current_data.id == &"dojo_hall", "люк проваливается без рычага")

	await manager.change_room(&"buried_passage", _first_exit(manager.world.get_room(&"buried_passage")))
	var lever := manager.current_room.get_node("Objects/HatchLever") as FlagLever
	_player.place_at(lever.global_position + Vector2(22, 0), -1)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, InputFrame.Btn.LIGHT, t, 5, 2))
	await _ticks(40)
	_check(manager.state.has_flag(&"dojo_hatch"), "удар не переключил рычаг")
	_check(not manager.current_room.get_node("Objects/Hatch").visible, "люк не открылся")


func test_shrine_gives_air_dash() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"echo_chamber", &"west")
	_check(not _player.movement.can_air_dodge, "способность есть с начала")
	var shrine := manager.current_room.get_node("Objects/DashShrine") as AbilityShrine
	_player.place_at(shrine.global_position, 1)
	await _ticks(5)
	_check(manager.state.has_ability(DASH) and _player.movement.can_air_dodge, "алтарь не дал способность")
	_check(shrine.is_taken(), "алтарь можно использовать снова")


func test_chasm_needs_air_dash() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"forgotten_chasm", &"east")
	_check(not await _try_chasm(), "провал перепрыгивается без способности")
	manager.state.unlock_ability(DASH)
	_check(await _try_chasm(), "провал не пройти с рывком, Рэй в %s" % _player.global_position)


## Упавший в провал должен суметь выбраться.
func test_chasm_bottom_is_escapable() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"forgotten_chasm", &"east")
	_player.place_at(Vector2(47 * 16, 31 * 16), 1)
	_input.play(func(t: int, f: InputFrame) -> void:
		var offset := 64.0 * 16 - _player.global_position.x
		if absf(offset) > 5.0:
			f.move_x = 1 if offset > 0.0 else -1
		_button(f, J, t % 45, 0, 30))
	await _until(func() -> bool: return _player.is_on_floor() and _player.global_position.y < 14 * 16 + 4, 1200)
	_check(_player.global_position.y < 14 * 16 + 4, "со дна не выбраться, Рэй в %s" % _player.global_position)


func test_air_dash_works_once_per_jump() -> void:
	await _setup_stage()
	_player.movement.can_air_dodge = true
	var dashes := [0]
	_player.movement.dodge_started.connect(func() -> void: dashes[0] += 1)
	_player.place_at(Vector2(0, -400), 1)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, D, t % 10, 0, 2))
	await _ticks(5)
	await _until(func() -> bool: return _player.is_on_floor(), 200)
	_check(dashes[0] == 1, "рывков в воздухе: %d" % dashes[0])


# --- Карта ------------------------------------------------------------------

func test_discovery_grows_with_visits() -> void:
	var manager := await _setup_game()
	var state := manager.state
	_check(state.get_room_status(&"dojo_hall") >= Status.VISITED, "начальная комната не посещена")
	_check(state.get_room_status(&"village_gate") == Status.DISCOVERED, "сосед не замечен")
	_check(state.get_room_status(&"buried_passage") == Status.UNKNOWN, "видно комнату за запертым люком")
	_check(state.get_room_status(&"old_well") == Status.UNKNOWN, "видно далёкую комнату")
	await manager.change_room(&"village_gate", &"west")
	_check(state.get_room_status(&"village_gate") == Status.VISITED, "комната с находкой уже пройдена")
	state.set_flag(&"village_gate/RoofShards")
	manager._update_discovery()
	_check(state.get_room_status(&"village_gate") == Status.VISITED, "воспоминание ещё не найдено")
	state.set_flag(&"village_gate/MemoryGate")
	manager._update_discovery()
	_check(state.get_room_status(&"village_gate") == Status.COMPLETED, "комната не стала пройденной")
	state.raise_room_status(&"village_gate", Status.DISCOVERED)
	_check(state.get_room_status(&"village_gate") == Status.COMPLETED, "состояние понизилось")


func test_exploration_reaches_full() -> void:
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	var state := WorldState.new()
	_check(is_zero_approx(world.get_exploration(state)), "в начале не 0%")
	for data in world.rooms:
		state.raise_room_status(data.id, Status.VISITED)
		for i in data.secret_count:
			state.set_flag(StringName("%s/find_%d" % [data.id, i]))
	_check(is_equal_approx(world.get_exploration(state), 1.0), "в конце не 100%")


func test_map_rooms_do_not_overlap() -> void:
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	for a in world.rooms:
		_check(world.get_region(a.region_id) != null, "%s: нет региона" % a.id)
		_check(a.map_rect.has_area(), "%s: нет места на карте" % a.id)
		for b in world.rooms:
			_check(a == b or not a.map_rect.intersects(b.map_rect), "на карте пересеклись %s и %s" % [a.id, b.id])


func test_map_screen_pauses_and_navigates() -> void:
	var manager := await _setup_game()
	var screen := _stage.find_child("MapScreen", true, false) as MapScreen
	screen.open()
	_check(screen.visible and get_tree().paused, "карта не ставит паузу")
	var view := screen.view
	_check(view.is_room_visible(&"dojo_hall") and not view.is_room_visible(&"village_gate"), "видны не те комнаты")
	_check(Rect2(manager.current_data.map_rect).has_point(view.get_player_point()), "метка Рэя вне комнаты")

	var finger := view.size * 0.3
	var before := view._to_map(finger)
	view.zoom_at(1.2, finger)
	_check(view._to_map(finger).distance_to(before) < 0.6, "масштаб уводит карту из-под пальца")
	view.pan(Vector2(100000, 0))
	_check(view.center.x >= view._get_known_bounds().position.x - 0.01, "карту можно потерять")
	for i in 40:
		view.zoom_at(1.3, finger)
	_check(view.zoom <= MapView.MAX_ZOOM, "масштаб не ограничен")
	screen.close()
	_check(not screen.visible and not get_tree().paused, "пауза осталась")


## Карта, открытая сразу после перехода, не должна остаться под чёрным экраном.
func test_map_opens_during_fade() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"village_gate", &"west")
	var screen := _stage.find_child("MapScreen", true, false) as MapScreen
	screen.open()
	await _frames(30)
	_check(manager.fader.color.a * manager.fader.modulate.a < 0.05, "экран остался чёрным")
	screen.close()


func test_map_button_reaches_action() -> void:
	await _setup_game()
	var screen := _stage.find_child("MapScreen", true, false) as MapScreen
	_key(KEY_M, true)
	await _frames(3)
	_key(KEY_M, false)
	_check(screen.visible, "клавиша M не открыла карту")
	screen.close()


# --- Начальный экран --------------------------------------------------------

func test_new_game_asks_before_erasing() -> void:
	var path := get_test_save()
	SaveStorage.delete(path)
	var title := _make_title()
	_check(not (title.get_node("Menu/Continue") as Button).visible, "«Продолжить» без сохранения")
	title.free()
	SaveStorage.write(path, {"shards": 3})
	title = _make_title()
	_check((title.get_node("Menu/Continue") as Button).visible, "нет «Продолжить»")
	(title.get_node("Menu/NewGame") as Button).pressed.emit()
	_check(SaveStorage.exists(path), "прогресс стёрт с первого нажатия")
	title.free()


# --- Помощники --------------------------------------------------------------

func _make_state() -> WorldState:
	var state := WorldState.new()
	state.add_shards(33)
	state.set_checkpoint(&"market_street")
	state.unlock_ability(DASH)
	state.set_flag(&"dojo_hatch")
	state.raise_room_status(&"old_well", Status.VISITED)
	state.lose_shards_at(&"old_well", Vector2(120, 64))
	return state


func _make_title() -> TitleScreen:
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate() as TitleScreen
	title.save_path = get_test_save()
	add_child(title)
	return title


func _write_raw(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _die(manager: RoomManager) -> void:
	_player.health.damage(1000)
	await _ticks(5)
	await _until(func() -> bool: return not manager.is_changing(), 300)
	await _ticks(5)


func _find_drop(manager: RoomManager) -> ShardDrop:
	for child in manager.current_room.get_children():
		if child is ShardDrop:
			return child
	return null


## Разбежаться влево, прыгнуть у края и сделать рывок на вершине прыжка.
func _try_chasm() -> bool:
	_player.place_at(Vector2(58 * 16, 14 * 16), -1)
	var jump_at := [-1]
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = -1
		if jump_at[0] < 0 and _player.global_position.x < 53 * 16 + 10:
			jump_at[0] = t
		if jump_at[0] >= 0:
			_button(f, J, t, jump_at[0], 30)
			_button(f, D, t, jump_at[0] + 24, 2))
	await _ticks(150)
	return _player.global_position.x < 42 * 16 and _player.global_position.y < 15 * 16


func _first_exit(data: RoomData) -> StringName:
	var room := (load(data.scene_path) as PackedScene).instantiate() as Room
	var id := room.get_exits()[0].exit_id
	room.free()
	return id


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _until(condition: Callable, limit: int) -> void:
	for i in limit:
		if condition.call():
			return
		await get_tree().physics_frame


# --- Путь между святилищами -------------------------------------------------

func test_travel_between_shrines() -> void:
	var manager := await _setup_game()
	var screen := _stage.find_child("MapScreen", true, false) as MapScreen
	var shrine := manager.current_room.find_checkpoint()
	var up := func(t: int, f: InputFrame) -> void: f.move_y = -1 if t in range(10, 14) else 0
	_player.place_at(shrine.global_position, 1)
	_input.play(up)
	await _ticks(20)
	_check(not screen.visible, "путь открылся, хотя святилище одно")
	manager.state.raise_room_status(&"monastery", WorldState.RoomStatus.VISITED)
	manager.state.raise_room_status(&"bell_temple", WorldState.RoomStatus.VISITED)
	manager.state.light_shrine(&"monastery")
	_input.play(up)
	await _until(func() -> bool: return screen.visible, 30)
	_check(screen.visible and screen.is_travelling and get_tree().paused, "«вверх» у святилища не открыл путь")
	_check(str(screen.get_destinations()) == str([&"monastery"]), "куда можно: %s" % [screen.get_destinations()])
	screen._pick_room_at(screen.view._to_screen(screen.view._get_center(&"monastery")))
	_check(screen.view.destination == &"monastery", "цель не выбрана")
	(screen.get_node("Buttons/Go") as Button).pressed.emit()
	await _until(func() -> bool: return manager.current_data.id == &"monastery" and not manager.is_changing(), 120)
	_check(manager.current_data.id == &"monastery", "Рэй никуда не перешёл")
	_check(_player.global_position.distance_to(manager.current_room.find_checkpoint().global_position) < 6.0, "Рэй не у святилища")
	_check(manager.state.checkpoint_room == &"monastery" and not get_tree().paused, "место возрождения прежнее")
	screen.open()
	_check(not screen.is_travelling and screen.view.destination.is_empty(), "обычная карта осталась в режиме пути")
	screen.close()
	manager.travel(&"bell_temple")
	await _ticks(30)
	_check(manager.current_data.id == &"monastery", "можно уйти к незажжённому святилищу")


func test_old_save_lights_visited_shrines() -> void:
	SaveStorage.write(get_test_save(), {"checkpoint_room": "market_street",
		"rooms": {"dojo_hall": 2, "market_street": 2, "village_gate": 2, "shrine_path": 1}})
	var manager := await _setup_game(false, true)
	_check(manager.state.shrines.size() == 2 and &"dojo_hall" in manager.state.shrines and &"market_street" in manager.state.shrines, "зажжены: %s" % [manager.state.shrines])
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(manager.state.to_dict())))
	_check(copy.shrines == manager.state.shrines, "святилища не сохранились")


# --- Преграды ---------------------------------------------------------------

## Закрытая дверь, стена или решётка должна целиком перекрывать проход:
## между её сторонами не остаётся пустого пути ни сверху, ни снизу.
func test_barriers_leave_no_way_around() -> void:
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	var count := 0
	for data in world.rooms:
		var room := (load(data.scene_path) as PackedScene).instantiate() as Room
		var tiles := room.get_node("Tiles") as TileMapLayer
		var barriers: Array[Rect2] = []
		var names: Array[String] = []
		for node in room.get_node("Objects").get_children() if room.has_node("Objects") else []:
			if node is FlagDoor or node is CrackedWall or node is LightWall:
				var box: Vector2 = node.size
				barriers.append(Rect2(node.position - Vector2(box.x * 0.5, 0.0), box))
				names.append(node.name)
			elif node is Gate or node is SpiritVeil:
				barriers.append(Rect2(node.position - Vector2(8.0, node.height), Vector2(16.0, node.height)))
				names.append(node.name)
		for i in barriers.size():
			count += 1
			var gap := _find_way_around(room, tiles, barriers[i])
			_check(gap.is_empty(), "%s/%s можно обойти" % [data.id, names[i]])
		room.free()
	_check(count > 20, "проверено преград: %d" % count)


## Заливка по клеткам от одной стороны преграды. Дошла до другой — есть обход.
func _find_way_around(room: Room, tiles: TileMapLayer, barrier: Rect2) -> Array[Vector2i]:
	var bounds := Rect2i(Vector2i.ZERO, room.size / 16)
	var middle := Vector2i((barrier.get_center() / 16.0).floor())
	var is_door := barrier.size.y >= barrier.size.x
	var side := Vector2i(1, 0) if is_door else Vector2i(0, 1)
	# Крыша, которая рухнет только в конце дуэли, пока держит.
	var roofs: Array[Rect2] = []
	for node in room.find_children("*", "Node2D", true, true):
		if node is RoofFall:
			roofs.append(Rect2(node.position, node.size))
	var blocked := func(cell: Vector2i) -> bool:
		if not bounds.has_point(cell) or roofs.any(func(roof: Rect2) -> bool: return roof.has_point(Vector2(cell) * 16.0 + Vector2(8, 8))):
			return true
		# Щель над башней ворот — одна клетка под невидимым потолком, боец в неё не пролезет.
		if cell.y == 0 and tiles.get_cell_atlas_coords(Vector2i(cell.x, 1)).x in range(16):
			return true
		var atlas := tiles.get_cell_atlas_coords(cell)
		# Тонкие платформы (столбцы 16–18) пропускают снизу.
		return (atlas.x >= 0 and atlas.x < 16) or barrier.intersects(Rect2(Vector2(cell) * 16.0 + Vector2.ONE, Vector2(14, 14)))
	var start := middle - side
	var goal := middle + side
	while bounds.has_point(start) and barrier.intersects(Rect2(Vector2(start) * 16.0 + Vector2.ONE, Vector2(14, 14))):
		start -= side
	while bounds.has_point(goal) and barrier.intersects(Rect2(Vector2(goal) * 16.0 + Vector2.ONE, Vector2(14, 14))):
		goal += side
	if blocked.call(start) or blocked.call(goal):
		return []
	var queue: Array[Vector2i] = [start]
	var seen := {start: true}
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if cell == goal:
			return [start, goal]
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not seen.has(cell + step) and not blocked.call(cell + step):
				seen[cell + step] = true
				queue.append(cell + step)
	return []
