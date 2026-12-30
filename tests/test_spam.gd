extends RegionSuite
## Замечания тестеров: боссы не поддаются одной кнопке, Тени падают на каждого,
## кто прошёл внизу, учебный двор проходится и учит всем приёмам.

const BOSSES: Array[String] = ["fallen_guardian", "blind_master", "red_widow", "iron_monk", "mirror_ronin", "shadow_emperor", "executioner"]
const SHADES: Dictionary[StringName, StringName] = {
	&"city_gate": &"west", &"lantern_street": &"west", &"rooftops": &"west", &"watchtower": &"west"}


## Играет человек, который подходит и жмёт одну кнопку.
func _spam_bot(boss: Boss, button: InputFrame.Btn) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		if not is_instance_valid(boss):
			return
		var offset := boss.global_position.x - _player.global_position.x
		if absf(offset) > 40.0 or _player.movement.facing != signi(int(offset)):
			f.move_x = 1 if offset > 0.0 else -1
		if t % 6 == 0 and absf(offset) < 60.0:
			f.pressed |= button


func test_one_button_never_beats_a_boss() -> void:
	for boss_name in BOSSES:
		for button: InputFrame.Btn in [H, L]:
			await _setup_stage()
			var boss := await _spawn(load("res://scenes/enemies/%s.tscn" % boss_name), 90) as Boss
			boss.wake()
			_input.play(_spam_bot(boss, button))
			var ticks := 0
			var stunned := 0
			while ticks < 60 * 90 and is_instance_valid(boss) and boss.state != Enemy.State.DEAD and _player.health.current > 0:
				await get_tree().physics_frame
				ticks += 1
				if is_instance_valid(boss) and boss.state == Enemy.State.STAGGER and not boss.is_roaring:
					stunned += 1
			var where := "%s, %s удар" % [boss_name, "тяжёлый" if button == H else "быстрый"]
			_check(is_instance_valid(boss) and boss.state != Enemy.State.DEAD, "%s: босс побеждён одной кнопкой за %d с" % [where, ticks / 60])
			_check(stunned * 100 < ticks * 35, "%s: босс оглушён %d%% боя" % [where, stunned * 100 / ticks])
			_clear_stage()


## Чередовать удары — честно: босс не блокирует, пока они разные.
func test_boss_reads_only_repeated_attacks() -> void:
	await _setup_stage()
	var boss := await _spawn(load("res://scenes/enemies/shadow_emperor.tscn"), 60) as Boss
	boss.wake()
	boss._cooldown_left = 10000
	for id: String in ["light_1", "light_2", "finisher", "light_1", "light_2", "finisher", "light_1"]:
		_check(_hit_enemy(boss, id) == HitInfo.Result.HIT, "заблокирован удар из серии: %s" % id)
	_clear_stage()
	await _setup_stage()
	boss = await _spawn(load("res://scenes/enemies/shadow_emperor.tscn"), 60) as Boss
	boss.wake()
	var results: Array[HitInfo.Result] = []
	for i in 3:
		boss.state = Enemy.State.CHASE
		results.append(_hit_enemy(boss, "heavy"))
	_check(results == [HitInfo.Result.HIT, HitInfo.Result.HIT, HitInfo.Result.BLOCKED], "третий тяжёлый удар: %s" % [results])
	_check(boss.is_reading(), "босс не показывает, что прочёл удар")
	_check(_hit_enemy(boss, "light_1") == HitInfo.Result.HIT and not boss.is_reading(), "смена удара не помогла")


## Под каждой висящей Тенью проходит Рэй — она обязана упасть.
func test_every_shade_drops() -> void:
	var manager := await _setup_game(true)
	var count := 0
	for room_id in SHADES:
		var data := manager.world.get_room(room_id)
		var names := (load(data.scene_path) as PackedScene).instantiate() as Room
		var perched := names.get_enemies().filter(func(enemy: Enemy) -> bool: return enemy is RoofShade and (enemy as RoofShade).is_perched) \
			.map(func(enemy: Enemy) -> String: return enemy.name)
		names.free()
		for shade_name: String in perched:
			await manager.change_room(room_id, _any_exit(manager, room_id))
			_player.combat.grant_invulnerability(100000)
			var shade := manager.current_room.get_node("Enemies/" + shade_name) as RoofShade
			for enemy in manager.current_room.get_enemies():
				if enemy != shade:
					enemy.free()
			await _ticks(3)
			var ground := shade.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(
				shade.global_position + Vector2(0.0, -10.0), shade.global_position + Vector2(0.0, 300.0), 3))
			_player.place_at(ground.position + Vector2(-60.0, 0.0), 1)
			_walk(1)
			await _until(func() -> bool: return not shade.is_perched, 150)
			_check(not shade.is_perched, "%s/%s: Рэй прошёл внизу, а Тень висит" % [room_id, shade_name])
			count += 1
	_check(count >= 9, "проверено Теней: %d" % count)


func _any_exit(manager: RoomManager, room_id: StringName) -> StringName:
	var link := manager.world.get_links(room_id)[0]
	return link.exit_a if link.room_a == room_id else link.exit_b


# --- Учебный двор -----------------------------------------------------------

func _start_training() -> RoomManager:
	SaveStorage.delete(get_test_save())
	var fresh := WorldState.new()
	fresh.set_flag(WorldState.TRAINING)
	SaveStorage.write(get_test_save(), fresh.to_dict())
	return await _setup_game(true, true)


func test_new_game_starts_in_the_yard() -> void:
	var manager := await _start_training()
	_check(manager.current_data.id == manager.world.intro_room, "новая игра началась в %s" % manager.current_data.id)
	_player.health.damage(_player.health.current)
	_player.died.emit()
	await _ticks(150)
	_check(manager.current_data.id == manager.world.intro_room, "смерть выбросила из обучения")
	_player.place_at(Vector2(72, 288), 1)
	_idle()
	await _ticks(10)
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t in range(5, 12) else 0)
	await _until(func() -> bool: return manager.current_data.id == manager.world.start_room, 200)
	_check(manager.current_data.id == manager.world.start_room, "обучение не пропускается")
	await _until(func() -> bool: return not manager.is_changing(), 100)
	manager.save_manager.save_if_needed()
	_clear_stage()
	manager = await _setup_game(false, true)
	_check(manager.current_data.id == manager.world.start_room, "после додзё игра вернула в обучение")


func test_yard_teaches_every_move() -> void:
	var manager := await _start_training()
	var room := manager.current_room
	_input.play(_run_bot(1))
	await _until(func() -> bool: return _player.global_position.x > 61 * 16, 900)
	_check(_player.global_position.x > 61 * 16, "провал не перелететь, Рэй в %s" % (_player.global_position / 16.0))
	_player.place_at(Vector2(61 * 16, 18 * 16), 1)
	var gates: Array[Node] = [room.get_node("Objects/GateSeries"), room.get_node("Objects/GateGuard"), room.get_node("Objects/GateEcho")]
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, H, t % 60, 0, 2))
	await _ticks(150)
	_check(not gates[0].is_open(), "решётка серии открылась одним тяжёлым ударом")
	_player.place_at(Vector2(61 * 16, 18 * 16), 1)
	_input.play(func(t: int, f: InputFrame) -> void:
		var part := t % 150
		if part < 90:
			_button(f, L if part < 40 else H, part % 20, 0, 2)
		else: # вернуться к манекену и повернуться к нему
			var offset := 61.3 * 16 - _player.global_position.x
			f.move_x = signi(int(offset)) if absf(offset) > 8.0 else 1)
	await _until(func() -> bool: return gates[0].is_open(), 400)
	_check(gates[0].is_open(), "серия не открыла решётку, Рэй в %s" % (_player.global_position / 16.0))
	_walk(1)
	await _until(func() -> bool: return _player.global_position.x > 81 * 16, 400)
	_input.play(func(_t: int, f: InputFrame) -> void: f.held |= B)
	await _until(func() -> bool: return gates[1].is_open(), 400)
	_check(gates[1].is_open(), "блок не открыл решётку, Рэй в %s" % (_player.global_position / 16.0))
	_walk(1)
	await _until(func() -> bool: return _player.global_position.x > 106.3 * 16, 500)
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		_button(f, L, t, 10, 2)
		_button(f, R, t, 50, 2)
		_button(f, E, t, 70, 2))
	await _until(func() -> bool: return gates[2].is_open(), 300)
	_check(gates[2].is_open(), "удар Эхо не открыл решётку, Рэй в %s" % (_player.global_position / 16.0))
	_walk(1)
	await _leave(manager, &"training_yard", &"dojo_hall", 600)


func test_widow_shows_her_spools() -> void:
	var manager := await _setup_game(true)
	manager.state.set_flag(LessonGuide.VETERAN)
	await manager.change_room(&"widow_hall", &"west")
	var guide := _stage.find_children("*", "LessonGuide", true, false)[0] as LessonGuide
	var widow := manager.current_room.get_node("Enemies/RedWidow") as RedWidow
	_player.combat.grant_invulnerability(3000)
	_idle()
	widow.wake()
	widow._rise()
	await _ticks(100)
	_check(guide.current == &"spools", "о катушках не сказано: %s" % guide.current)
	_check(widow.state != Enemy.State.ATTACK and widow.spools[0].is_marked, "вдова бьёт раньше, чем игрок осмотрелся")


# --- Вид --------------------------------------------------------------------

## Свет: внутри камня темнее, чем на поверхности; у фонаря светлее, чем вдали.
func test_room_light() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"mine_gate", _any_exit(manager, &"mine_gate"))
	var light := manager.current_room.get_node("Light") as RoomLight
	var image := light.texture.get_image()
	var lamp := manager.current_room.get_node("Decor/Lantern_12") as Sprite2D
	var near := image.get_pixelv(Vector2i(lamp.position / 16.0) + Vector2i.ONE)
	var deep := image.get_pixel(int(lamp.position.x / 16.0) + 1, image.get_height() - 1)
	_check(near.r > 0.15 and near.a < 0.05, "фонарь не светит: %s" % near)
	_check(deep.a > 0.5, "в толще камня светло: %s" % deep)


## Середина пятна света там же, где огонь, даже если он на границе клеток.
func test_light_is_centered_on_its_lamp() -> void:
	for x: float in [160.0, 164.0, 168.0, 175.0]:
		var point := Vector2(x, x)
		var lamps: Array[RoomLight.Lamp] = [RoomLight.Lamp.new(point, Color(1.0, 0.5, 0.2, 0.5), 8.0)]
		var light := RoomLight.create(Vector2i(336, 336), {}, lamps, 0.5)
		var image := light.texture.get_image()
		var sum := Vector2.ZERO
		var weight := 0.0
		for py in image.get_height():
			for px in image.get_width():
				var power := image.get_pixel(px, py).r
				sum += (light.position + (Vector2(px, py) + Vector2(0.5, 0.5)) * RoomLight.CELL) * power
				weight += power
		_check((sum / weight).distance_to(point) < 1.5, "огонь в %s, а свет в %s" % [point, sum / weight])
		light.free()
