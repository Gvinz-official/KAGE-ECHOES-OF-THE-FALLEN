extends TestSuite
## Блок 8, часть 2: воспоминания и комната воспоминаний.

const FONT_WIDTH := 16


func test_every_memory_is_in_its_room() -> void:
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	_check(world.memories.size() == 29, "воспоминаний %d" % world.memories.size())
	for memory in world.memories:
		var parts := memory.flag.split("/")
		var data := world.get_room(parts[0])
		_check(data != null, "%s: нет комнаты" % memory.title)
		var room := (load(data.scene_path) as PackedScene).instantiate()
		var shard := room.get_node_or_null("Objects/" + parts[1]) as MemoryShard
		_check(shard != null and shard.memory == memory, "%s: осколка нет в комнате" % memory.title)
		_check(memory.place == world.get_region(data.region_id).display_name, "%s: место не совпадает" % memory.title)
		room.free()


func test_memories_are_short_and_drawable() -> void:
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	for memory in world.memories:
		var length := memory.get_duration()
		_check(length >= 10.0 and length <= 22.0, "%s: длится %.0f с" % [memory.title, length])
		for line in memory.lines:
			_check(line.length() * FONT_WIDTH <= 624, "%s: строка не помещается: %s" % [memory.title, line])
		for actor in memory.actors:
			for i in 200:
				_check(actor.get_texture(i * 0.1) != null, "%s: пустой кадр" % memory.title)


func test_memory_plays_once_and_returns_control() -> void:
	var manager := await _setup_game()
	var scene := _get_scene()
	await manager.change_room(&"village_gate", &"west")
	await _touch_shard(manager, "MemoryGate")
	_check(scene.is_playing() and scene.visible and get_tree().paused, "сцена не началась")
	_check(manager.state.has_flag(&"village_gate/MemoryGate"), "воспоминание не сохранено")
	await _ticks(int(scene.data.get_duration() * 60.0) + 10)
	_check(not scene.is_playing() and not scene.visible and not get_tree().paused, "сцена не закончилась")
	await manager.change_room(&"village_gate", &"west")
	await _ticks(2)
	_check(manager.current_room.get_node_or_null("Objects/MemoryGate") == null, "осколок вернулся")


## Одно случайное нажатие не должно пропускать сцену.
func test_skip_needs_two_presses() -> void:
	var manager := await _setup_game()
	var scene := _get_scene()
	await manager.change_room(&"village_gate", &"west")
	await _touch_shard(manager, "MemoryGate")
	_tap(KEY_J)
	await _ticks(3)
	await _ticks(50)
	_check(scene.is_playing(), "зажатая в бою кнопка пропустила сцену")
	_tap(KEY_J)
	await _ticks(3)
	_check(scene.is_playing() and (scene.get_node("Hint") as Label).visible, "нет подсказки после первого нажатия")
	_tap(KEY_M)
	await _ticks(3)
	_check(not scene.is_playing() and not get_tree().paused, "второе нажатие не пропустило")
	_check(not (_stage.find_child("MapScreen", true, false) as Control).visible, "вместе со сценой открылась карта")


func test_scroll_replays_only_found_memory() -> void:
	var manager := await _setup_game()
	var scene := _get_scene()
	manager.state.set_flag(&"village_gate/MemoryGate")
	await manager.change_room(&"memory_room", &"east")
	for find: Array in [["ScrollNames", false], ["ScrollGate", true]]:
		var scroll := manager.current_room.get_node("Objects/" + String(find[0])) as MemoryScroll
		_input.play(func(_t: int, _f: InputFrame) -> void: pass)
		_player.place_at(scroll.global_position, 1)
		await _ticks(10)
		_check(scroll.is_found() == find[1], "%s: найдено неверно" % find[0])
		_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 4 else 0)
		await _ticks(10)
		_check(scene.is_playing() == find[1], "%s: сцена %s" % [find[0], scene.is_playing()])
	await _ticks(60)
	for i in 2:
		_tap(KEY_J)
		await _ticks(3)
	_check(not get_tree().paused, "пауза осталась")


func test_every_scroll_has_its_memory() -> void:
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	var room := (load("res://scenes/rooms/dojo/memory_room.tscn") as PackedScene).instantiate()
	var shown: Array[MemoryData] = []
	for node in room.get_node("Objects").get_children():
		if node is MemoryScroll:
			shown.append((node as MemoryScroll).memory)
	for memory in world.memories:
		_check(shown.count(memory) == 1, "%s: свитков %d" % [memory.title, shown.count(memory)])
	room.free()


## Из додзё в комнату и обратно только кнопками, без способностей.
func test_memory_room_is_reachable_from_dojo() -> void:
	var manager := await _setup_game()
	_player.place_at(Vector2(7 * 16, 288), -1)
	_input.play(func(t: int, f: InputFrame) -> void:
		var is_up := _player.global_position.y < 230.0
		f.move_x = -1 if is_up or _player.global_position.x > 90.0 else 0
		_button(f, InputFrame.Btn.JUMP, t % 45, 0, 30))
	await _until_room(manager, &"memory_room")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _until_room(manager, &"dojo_hall")


# --- Помощники --------------------------------------------------------------

func _get_scene() -> MemoryScene:
	return _stage.find_child("MemoryScene", true, false) as MemoryScene


func _touch_shard(manager: RoomManager, shard: String) -> void:
	_player.place_at((manager.current_room.get_node("Objects/" + shard) as Node2D).global_position, 1)
	await _ticks(6)


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _until_room(manager: RoomManager, id: StringName) -> void:
	for i in 700:
		if manager.current_data.id == id and not manager.is_changing():
			break
		await get_tree().physics_frame
	_check(manager.current_data.id == id, "не дошёл до %s: %s в %s" % [id, manager.current_data.id, _player.global_position])
