extends TestSuite
## Блок 8: парные клинки, нодати и кусаригама.

const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK
const R := InputFrame.Btn.RECORD
const E := InputFrame.Btn.ECHO
const WARRIOR := preload("res://scenes/enemies/fallen_warrior.tscn")
const DUMMY := preload("res://scenes/enemies/training_dummy.tscn")
const CHAINS: Dictionary[StringName, Array] = {
	&"katana": [&"light_1", &"light_2", &"light_3", &"finisher"],
	&"twin_blades": [&"light_1", &"light_2", &"light_3", &"light_4", &"light_5", &"finisher"],
	&"nodachi": [&"light_1", &"light_2", &"finisher"],
	&"kusarigama": [&"light_1", &"light_2", &"light_3", &"finisher"],
	&"umbrella": [&"light_1", &"light_2", &"light_3", &"finisher"],
	&"naginata": [&"light_1", &"light_2", &"light_3", &"finisher"],
	&"claws": [&"light_1", &"light_2", &"light_3", &"light_4", &"finisher"],
	&"fans": [&"light_1", &"light_2", &"light_3", &"light_4", &"finisher"],
	&"bow": [&"light_1", &"light_2", &"light_3", &"finisher"],
	&"kanabo": [&"light_1", &"light_2", &"finisher"],
}


# --- Данные -----------------------------------------------------------------

func test_every_attack_is_linked_and_drawn() -> void:
	for id in WeaponArsenal.ORDER:
		var weapon := WeaponData.find(id)
		_check(weapon != null and weapon.id == id and weapon.icon != null, "%s: нет данных" % id)
		for start: StringName in [weapon.ground_light, weapon.ground_heavy, weapon.air_light, weapon.air_heavy,
				weapon.dodge_heavy, weapon.parry_heavy, weapon.launcher, weapon.technique]:
			_check(weapon.get_attack(start) != null, "%s: нет удара %s" % [id, start])
		for attack in weapon.attacks:
			for next: StringName in [attack.next_light, attack.next_heavy, attack.follow_up]:
				_check(next.is_empty() or weapon.get_attack(next) != null, "%s: %s ведёт в %s" % [id, attack.id, next])
			_check(weapon.frames.has_animation(attack.animation), "%s: не нарисован %s" % [id, attack.animation])
			_check(attack.concentration_cost < Concentration.MAXIMUM, "%s: %s не оплатить" % [id, attack.id])
		for animation in WeaponData.find(&"katana").frames.get_animation_names():
			_check(weapon.frames.has_animation(animation), "%s: нет анимации %s" % [id, animation])


## Серия утяжеляется от удара к удару у любого оружия.
func test_every_combo_grows_heavier() -> void:
	for id in WeaponArsenal.ORDER:
		var weapon := WeaponData.find(id)
		var chain: Array = CHAINS[id]
		for i in range(1, chain.size()):
			var before := weapon.get_attack(chain[i - 1])
			var after := weapon.get_attack(chain[i])
			_check(after.get_total_ticks() > before.get_total_ticks(), "%s: %s не дольше" % [id, after.id])
			_check(after.damage > before.damage, "%s: %s не сильнее" % [id, after.id])
			_check(after.hitstop > before.hitstop, "%s: %s не весомее" % [id, after.id])
			_check(after.shake > before.shake, "%s: %s трясёт не сильнее" % [id, after.id])
		_check(weapon.get_attack(chain[-1]).startup < weapon.get_attack(weapon.ground_heavy).startup,
			"%s: тяжёлый из серии медленнее одиночного" % id)


## Новым оружием нельзя перелететь то, чего не перелететь с катаной.
func test_air_attacks_do_not_extend_jumps() -> void:
	var katana := WeaponData.find(&"katana")
	for id in WeaponArsenal.ORDER:
		var weapon := WeaponData.find(id)
		var light := weapon.get_attack(weapon.air_light)
		_check(light.get_total_ticks() <= katana.get_attack(katana.air_light).get_total_ticks() and light.lunge_speed <= 60.0,
			"%s: удар в воздухе удлиняет прыжок" % id)
		_check(weapon.get_attack(weapon.air_heavy).self_velocity_y >= 400.0, "%s: удар вниз не падает" % id)


## Лёд, руда и стойка ронина поддаются тяжёлым ударам любого оружия и не поддаются лёгким.
func test_heavy_and_light_are_told_apart() -> void:
	for id in WeaponArsenal.ORDER:
		var weapon := WeaponData.find(id)
		_check(weapon.get_attack(weapon.ground_light).poise_damage < MirrorRonin.HEAVY_POISE, "%s: лёгкий как тяжёлый" % id)
		for heavy: StringName in [weapon.ground_heavy, weapon.dodge_heavy, weapon.parry_heavy, weapon.air_heavy]:
			_check(weapon.get_attack(heavy).poise_damage >= MirrorRonin.HEAVY_POISE, "%s: %s слишком лёгкий" % [id, heavy])


# --- Бой --------------------------------------------------------------------

func test_every_combo_plays_through() -> void:
	for id in WeaponArsenal.ORDER:
		await _start(id)
		var used := _record()
		var chain: Array = CHAINS[id]
		_input.play(func(t: int, f: InputFrame) -> void:
			var button := H if used.size() >= chain.size() - 1 else L
			if used.size() < chain.size():
				_button(f, button, t % 6, 0, 2))
		await _ticks(200)
		_check(used == chain, "%s: получилось %s" % [id, used])
		_check(_player.combat.state == PlayerCombat.State.FREE, "%s: Рэй не освободился" % id)
		_clear()


## Приём из многих ударов: одна оплата, одно нажатие, все удары попадают.
func test_techniques_pay_once() -> void:
	for id in WeaponArsenal.ORDER:
		await _start(id)
		var weapon := WeaponData.find(id)
		await _spawn(DUMMY, 30)
		var used := _record()
		var landed: Array[StringName] = []
		_player.combat.runner.connected.connect(func(hit: HitInfo, _result: HitInfo.Result) -> void:
			if not hit.attack.id in landed: # стрел может быть несколько
				landed.append(hit.attack.id))
		_player.concentration.add(100)
		_input.play(func(t: int, f: InputFrame) -> void:
			f.move_y = 1
			_button(f, H, t, 2, 2))
		await _ticks(130)
		var expected: Array[StringName] = []
		var next := weapon.technique
		while not next.is_empty():
			var attack := weapon.get_attack(next)
			expected.append(next)
			next = attack.follow_up
		_check(used == expected, "%s: удары приёма %s" % [id, used])
		# Манекен лечится, поэтому считаем попадания, а не здоровье.
		_check(landed == expected, "%s: попали только %s" % [id, landed])
		_check(_player.concentration.current == 100 - weapon.get_attack(weapon.technique).concentration_cost,
			"%s: осталось %d концентрации" % [id, _player.concentration.current])
		_clear()


func test_only_nodachi_swings_through_pain() -> void:
	for id: StringName in [&"katana", &"nodachi"]:
		await _start(id)
		var used := _record()
		_press(H)
		await _ticks(6)
		var hit := HitInfo.new()
		var foe := Node2D.new()
		foe.position = Vector2(200, 0)
		_stage.add_child(foe)
		hit.attacker = foe
		hit.attack = AttackData.new()
		hit.facing = -1
		hit.damage = 10
		_player.combat.receive_hit(hit)
		_check(_player.health.current == 90, "%s: урон не прошёл" % id)
		await _ticks(40)
		_check(used.is_empty() == (id == &"katana"), "%s: после раны удары %s" % [id, used])
		_clear()


func test_chain_pulls_enemy() -> void:
	await _start(&"kusarigama")
	var enemy := await _spawn(WARRIOR, 90)
	_player.set_physics_process(true)
	var before := enemy.global_position.x
	enemy.state = Enemy.State.STAGGER
	enemy._stun_left = 200
	_press(H)
	await _ticks(50)
	_check(enemy.health.current < enemy.health.maximum, "цепь не достала")
	_check(enemy.global_position.x < before - 12.0, "враг не подтянут: %.0f" % (before - enemy.global_position.x))
	_check(enemy.global_position.x > _player.global_position.x, "враг пролетел сквозь Рэя")


func test_chain_stops_at_walls() -> void:
	await _start(&"kusarigama")
	var x := _player.global_position.x
	var enemy := await _spawn(DUMMY, 90)
	_add_box(Rect2(x + 40, -80, 16, 80), 1, false)
	await _ticks(2)
	_press(H)
	await _ticks(50)
	_check(enemy.health.current == enemy.health.maximum, "цепь прошла сквозь стену")


func test_weapons_guard_differently() -> void:
	var lost: Dictionary[StringName, int] = {}
	for id in WeaponArsenal.ORDER:
		await _start(id)
		await _spawn(WARRIOR, 34)
		_input.play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 0, 1000))
		await _until(func() -> bool: return _player.health.current < 100, 200)
		lost[id] = 100 - _player.health.current
		_clear()
	_check(lost[&"nodachi"] < lost[&"katana"] and lost[&"katana"] < lost[&"twin_blades"], "урон сквозь блок: %s" % lost)


# --- Эхо --------------------------------------------------------------------

## Эхо бьёт тем оружием, с которым сделана запись, даже если Рэй его сменил.
func test_echo_keeps_recorded_weapon() -> void:
	await _start(&"nodachi")
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 0, 1)
		_button(f, L, t, 4, 2)
		_button(f, R, t, 44, 1))
	await _ticks(60)
	_player.combat.equip(WeaponData.find(&"twin_blades"), 0)
	var used: Array[StringName] = []
	var on_swing := func(attack: AttackData, attacker: Node2D) -> void:
		if attacker is Echo:
			used.append(attack.resource_path)
	CombatEvents.attack_swung.connect(on_swing)
	_press(E)
	await _ticks(40)
	CombatEvents.attack_swung.disconnect(on_swing)
	_check(used.size() == 1 and "nodachi" in String(used[0]), "Эхо ударило: %s" % [used])
	_check(_player.combat.combo.weapon.id == &"twin_blades", "оружие Рэя сменилось")


func test_echo_prices_depend_on_weapon() -> void:
	await _start(&"katana")
	var echo := _player.echo
	var prices: Dictionary[StringName, Vector2] = {}
	for id in WeaponArsenal.ORDER:
		echo.recording = EchoRecording.new()
		echo.recording.weapon = WeaponData.find(id)
		prices[id] = Vector2(echo.get_call_cost(), echo.get_swap_cost())
	_check(prices[&"twin_blades"].x < prices[&"katana"].x, "клинки не удешевляют вызов")
	_check(prices[&"nodachi"].x > prices[&"katana"].x, "нодати не удорожает вызов")
	_check(prices[&"kusarigama"].y < prices[&"katana"].y * 0.5, "кусаригама не удешевляет обмен")


# --- Владение ---------------------------------------------------------------

func test_mastery_grows_only_in_real_fights() -> void:
	var manager := await _setup_game()
	var room := manager.current_room
	for scene: PackedScene in [DUMMY, WARRIOR]:
		var enemy := scene.instantiate() as Enemy
		enemy.position = _player.global_position + Vector2(30, 0)
		room.add_child(enemy)
		await _ticks(3)
		_press(L)
		await _ticks(60)
		if scene == DUMMY:
			_check(manager.state.mastery.is_empty(), "манекен учит владению")
			enemy.free()
	_check(manager.state.mastery.get(&"katana", 0) == 8, "засчитано %s" % manager.state.mastery)


func test_mastery_gives_perks() -> void:
	await _start(&"katana")
	var weapon := WeaponData.find(&"katana")
	var full := _player.combat.get_technique_cost()
	_player.combat.equip(weapon, 1)
	_check(_player.combat.get_technique_cost() == full - WeaponData.MASTERY_DISCOUNT, "приём не подешевел")
	_check(WeaponData.get_mastery_level(0) == 0 and WeaponData.get_mastery_level(600) == 1
		and WeaponData.get_mastery_level(1999) == 1 and WeaponData.get_mastery_level(99999) == 3, "уровни владения")
	# Второй уровень: серию можно продолжить позже обычного.
	for mastery: int in [0, 2]:
		_player.combat.equip(weapon, mastery)
		var used := _record()
		_input.play(func(t: int, f: InputFrame) -> void:
			_button(f, L, t, 0, 2)
			_button(f, L, t, 38, 2))
		await _ticks(90)
		_check(used == ([&"light_1", &"light_1"] if mastery == 0 else [&"light_1", &"light_2"]), "владение %d: %s" % [mastery, used])


# --- Мир и сохранение -------------------------------------------------------

## После перехода Рэй не должен задевать находку, рядом с которой стоял бы на старом месте.
func test_room_change_does_not_touch_old_spot() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"shadow_theatre", _first_exit(manager, &"shadow_theatre"))
	_player.place_at(Vector2(576, 320), 1) # здесь в хранилище лежит осколок памяти
	await _ticks(5)
	await manager.change_room(&"blade_vault", _first_exit(manager, &"blade_vault"))
	await _ticks(5)
	var is_touched := get_tree().paused
	get_tree().paused = false
	_check(not is_touched, "находка взята издалека")


func test_weapon_is_found_and_saved() -> void:
	var manager := await _setup_game()
	for find: Array in [[&"voice_nest", "TwinBlades", &"twin_blades"], [&"shadow_theatre", "Kusarigama", &"kusarigama"],
			[&"blade_vault", "Nodachi", &"nodachi"]]:
		await manager.change_room(find[0], _first_exit(manager, find[0]))
		var stand := manager.current_room.get_node("Objects/%s" % find[1]) as WeaponStand
		_player.place_at(stand.global_position, 1)
		await _ticks(5)
		_check(stand.is_taken() and manager.state.weapon == find[2], "%s не взято" % find[1])
		_check(_player.combat.combo.weapon.id == find[2], "%s не в руках" % find[1])
	manager.state.add_mastery(&"nodachi", 700)
	manager.save_manager.save_if_needed()
	_clear()
	manager = await _setup_game(false, true)
	_check(manager.state.weapons.size() == 4 and manager.state.weapon == &"nodachi", "оружие не сохранилось")
	_check(_player.combat.combo.weapon.id == &"nodachi" and _player.combat.combo.mastery == 1, "Рэй проснулся с другим оружием")


func test_broken_weapon_save_gives_katana() -> void:
	for data: Dictionary in [{}, {"weapon": "nodachi"}, {"weapon": 5, "weapons": "x", "mastery": []},
			{"weapon": "../katana", "weapons": ["../katana", "нет", 7], "mastery": {"katana": "много"}}]:
		var state := WorldState.from_dict(data)
		_check(state.weapon == &"katana" and state.weapons == [&"katana"], "из %s вышло %s" % [data, state.weapons])


func test_dojo_rack_changes_weapon() -> void:
	var manager := await _setup_game()
	manager.state.unlock_weapon(&"kusarigama")
	manager.state.equip_weapon(&"katana")
	var rack := manager.current_room.get_node("Objects/WeaponRack") as WeaponRack
	_player.place_at(rack.global_position, 1)
	await _ticks(5)
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t in range(3, 6) else 0)
	await _ticks(10)
	var screen := _stage.find_child("WeaponScreen", true, false) as WeaponScreen
	_check(screen.visible and get_tree().paused, "стойка не открыла выбор")
	screen._equip(&"nodachi")
	_check(manager.state.weapon == &"katana", "выдано ненайденное оружие")
	screen._equip(&"kusarigama")
	screen.close()
	await _ticks(3)
	_check(not get_tree().paused and _player.combat.combo.weapon.id == &"kusarigama", "оружие не сменилось")
	_check(_player.get_node("Visual").sprite_frames == WeaponData.find(&"kusarigama").frames, "вид не сменился")


# --- Помощники --------------------------------------------------------------

func _start(id: StringName) -> void:
	await _setup_stage()
	_player.combat.equip(WeaponData.find(id), 0)


func _clear() -> void:
	_stage.free()
	_stage = null


func _press(button: InputFrame.Btn) -> void:
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, button, t, 0, 2))


func _spawn(scene: PackedScene, x: float) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	enemy.position = Vector2(_player.global_position.x + x, 0)
	_stage.add_child(enemy)
	await _ticks(3)
	return enemy


func _record() -> Array[StringName]:
	var used: Array[StringName] = []
	var player := _player
	var on_swing := func(attack: AttackData, attacker: Node2D) -> void:
		if attacker == player:
			used.append(attack.id)
	CombatEvents.attack_swung.connect(on_swing)
	_stage.tree_exiting.connect(func() -> void: CombatEvents.attack_swung.disconnect(on_swing))
	return used


func _first_exit(manager: RoomManager, room: StringName) -> StringName:
	for link in manager.world.connections:
		if link.room_a == room:
			return link.exit_a
		if link.room_b == room:
			return link.exit_b
	return &""


func _until(condition: Callable, limit: int) -> void:
	for i in limit:
		if condition.call():
			return
		await get_tree().physics_frame
