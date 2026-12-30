extends RegionSuite
## Блок 8: реликвии.

const DUMMY := preload("res://scenes/enemies/training_dummy.tscn")
const WARRIOR := preload("res://scenes/enemies/fallen_warrior.tscn")
## Комната, узел, реликвия.
const FINDS: Array[Array] = [
	[&"forgotten_chasm", "CrackedTsuba", &"cracked_tsuba"], [&"silent_archive", "HomeAsh", &"home_ash"],
	[&"bell_temple", "MuteBell", &"mute_bell"], [&"rooftops", "RedThread", &"red_thread"],
	[&"ore_tunnels", "EmptyCup", &"empty_cup"], [&"wind_pass", "RavenFeather", &"raven_feather"],
	[&"avalanche_shrine", "PilgrimBeads", &"pilgrim_beads"], [&"executioner_room", "MaskShard", &"mask_shard"],
	[&"field_road", "LastGrain", &"last_grain"], [&"ferry_pier", "UnsentLetter", &"unsent_letter"],
	[&"outer_palace", "KiteReel", &"kite_reel"], [&"chair_hall", "Seat", &"empty_seat"]]


func test_relic_data_is_complete() -> void:
	for id in RelicKeeper.ORDER:
		var relic := RelicData.find(id)
		_check(relic != null and relic.id == id and relic.icon != null, "%s: нет данных" % id)
		_check(not relic.description.is_empty() and not relic.hint.is_empty(), "%s: нет описания" % id)
	_check(RelicData.find(RelicData.THREAD).attack != null, "нить без удара")


# --- Действие ---------------------------------------------------------------

func test_tsuba_strengthens_one_blow_after_parry() -> void:
	await _wear([RelicData.TSUBA])
	var dealt := await _track(DUMMY)
	_check(_receive(20, B) == HitInfo.Result.PARRIED, "удар не парирован")
	await _ticks(40)
	for i in 2:
		_press(L)
		await _ticks(60)
	_check(dealt == [13, 8], "урон %s" % [dealt])


func test_feather_helps_only_in_air() -> void:
	for is_worn: bool in [false, true]:
		await _wear([RelicData.FEATHER] if is_worn else [])
		var dealt := await _track(DUMMY)
		_press(L)
		await _ticks(60)
		var ground := _player.concentration.current
		_input.play(func(t: int, f: InputFrame) -> void:
			_button(f, J, t, 0, 8)
			_button(f, L, t, 22, 2))
		await _ticks(70)
		var air := _player.concentration.current - ground
		var blow := WeaponData.find(&"katana").get_attack(&"air_light")
		_check(dealt.size() == 2 and dealt[0] == 8, "урон %s" % [dealt])
		_check(dealt[-1] == roundi(blow.damage * (1.4 if is_worn else 1.0)), "в воздухе %s" % [dealt])
		_check(air == blow.concentration_gain * (2 if is_worn else 1), "концентрация %d" % air)
		_clear_stage()


func test_mask_wakes_at_low_health() -> void:
	await _wear([RelicData.MASK])
	var dealt := await _track(DUMMY)
	for health: int in [60, 30]:
		_player.health.damage(_player.health.current - health)
		_press(L)
		await _ticks(60)
	_check(dealt == [8, 11], "урон %s" % [dealt])


func test_cup_heals_once_per_technique() -> void:
	for weapon: StringName in [&"katana", &"twin_blades"]:
		await _wear([RelicData.CUP], weapon)
		await _track(DUMMY)
		_player.health.damage(60)
		_press(L)
		await _ticks(60)
		_check(_player.health.current == 40, "простой удар лечит")
		_player.concentration.add(100)
		_input.play(func(t: int, f: InputFrame) -> void:
			f.move_y = 1
			_button(f, H, t, 2, 2))
		await _ticks(130)
		_check(_player.health.current == 52, "%s: здоровье %d" % [weapon, _player.health.current])
		_clear_stage()


func test_ash_saves_once_until_shrine() -> void:
	await _wear([RelicData.ASH])
	_receive(500)
	_check(_player.health.current == 1, "пепел не спас: %d" % _player.health.current)
	_receive(500)
	_check(_player.health.current == 1, "нет передышки после спасения")
	await _ticks(PlayerCombat.ASH_INVULNERABLE_TICKS + 5)
	_receive(500)
	_check(_player.health.current == 0, "пепел спас дважды")
	_player.revive()
	_check(not _player.combat.is_ash_spent, "пепел не вернулся")


func test_bell_shortens_echo_pause() -> void:
	for worn: Array in [[], [RelicData.BELL]]:
		await _wear(worn)
		_input.play(func(t: int, f: InputFrame) -> void:
			_button(f, R, t, 0, 1)
			_button(f, L, t, 4, 2)
			_button(f, R, t, 30, 1))
		await _ticks(40)
		_press(E)
		await _ticks(10)
		_player.echo.interrupt()
		await _until(func() -> bool: return _player.echo._cooldown_left > 0, 60)
		var full := _player.echo.stats.cooldown_ticks
		_check(_player.echo._cooldown_left <= (full if worn.is_empty() else full / 4)
			and (not worn.is_empty() or _player.echo._cooldown_left > full / 2), "пауза %d" % _player.echo._cooldown_left)
		_clear_stage()


func test_thread_hurts_where_rei_stood() -> void:
	for worn: Array in [[], [RelicData.THREAD]]:
		await _wear(worn)
		_input.play(func(t: int, f: InputFrame) -> void:
			_button(f, R, t, 0, 1)
			f.move_x = 1 if t in range(2, 42) else 0
			_button(f, R, t, 44, 1))
		await _ticks(50)
		_player.place_at(Vector2(-100, 0), 1)
		await _ticks(5)
		var dealt := await _track(DUMMY, -22.0)
		var foe := _find(Enemy) as Enemy
		var before := foe.health.current
		var lowest := [before]
		foe.health.changed.connect(func(current: int, _maximum: int) -> void: lowest[0] = mini(lowest[0], current))
		_press(E)
		await _ticks(50)
		_press(E)
		await _ticks(20)
		_check(dealt.is_empty(), "Рэй ударил сам")
		_check(before - lowest[0] == (0 if worn.is_empty() else 16), "нить нанесла %d" % (before - lowest[0]))
		_clear_stage()


## Запись помнит реликвии: повтор не зависит от того, что надето сейчас.
func test_echo_keeps_recorded_relics() -> void:
	await _wear([RelicData.FEATHER])
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 0, 1)
		_button(f, L, t, 4, 2)
		_button(f, R, t, 30, 1))
	await _ticks(40)
	_player.combat.relics = []
	_press(E)
	await _ticks(4)
	var echo := _player.echo.echo
	_check(echo != null and echo.combat.get_relic(RelicData.FEATHER) != null, "Эхо забыло реликвию")


func test_beads_reward_clean_room() -> void:
	for is_hurt: bool in [false, true]:
		var manager := await _setup_game(true)
		manager.state.unlock_relic(RelicData.BEADS)
		await manager.change_room(&"market_street", _first_exit(manager, &"market_street"))
		_idle()
		if is_hurt:
			_player.health.damage(5)
		var expected := 0
		var before := manager.state.shards
		for enemy in manager.current_room.get_enemies():
			if not enemy.data.unique:
				expected += enemy.data.shards
				enemy.health.damage(enemy.health.current - 1)
				_hit_enemy(enemy, "finisher", enemy.facing)
		await _ticks(5)
		var bonus := 0 if is_hurt else ceili(expected * 0.5)
		_check(expected > 0 and manager.state.shards - before == expected + bonus,
			"осколков %d вместо %d" % [manager.state.shards - before, expected + bonus])
		_clear_stage()


# --- Находки, места, сохранение ---------------------------------------------

func test_relics_are_found_worn_and_saved() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	manager.state.set_flag(&"quest_sack/done") # зерно дарит старик Току
	manager.state.set_flag(&"quest_kite/done") # катушку дарит Тэру
	manager.state.set_flag(&"quest_letter/done") # письмо отдаёт О-Тами
	manager.state.set_flag(&"quest_chair/done") # подушку отдаёт О-Сэй
	for find in FINDS:
		await manager.change_room(find[0], _first_exit(manager, find[0]))
		var stand := manager.current_room.get_node("Objects/%s" % find[1]) as RelicStand
		_player.place_at(stand.global_position, 1)
		await _ticks(5)
		_check(stand.is_taken() and find[2] in manager.state.relics, "%s не взята" % find[1])
	_check(manager.state.relics.size() == RelicKeeper.ORDER.size(), "найдено %s" % [manager.state.relics])
	_check(manager.state.worn_relics == [&"cracked_tsuba", &"home_ash", &"empty_cup"],
		"надето %s" % [manager.state.worn_relics])
	manager.save_manager.save_if_needed()
	_clear_stage()
	manager = await _setup_game(false, true)
	_check(manager.state.relics.size() == RelicKeeper.ORDER.size() and manager.state.worn_relics.size() == 3, "реликвии не сохранились")
	_check(_player.combat.relics.size() == 3 and _player.combat.get_relic(RelicData.ASH) != null, "Рэй проснулся без реликвий")


func test_slots_are_limited() -> void:
	var state := WorldState.new()
	for id in RelicKeeper.ORDER.slice(0, 3):
		state.unlock_relic(id)
	_check(state.worn_relics.size() == 2 and not state.toggle_relic(RelicKeeper.ORDER[2]), "лишнее место")
	_check(state.toggle_relic(RelicKeeper.ORDER[0]) and state.toggle_relic(RelicKeeper.ORDER[2]), "не сменить")
	_check(state.worn_relics == [RelicKeeper.ORDER[1], RelicKeeper.ORDER[2]], "надето %s" % [state.worn_relics])
	_check(not state.toggle_relic(RelicKeeper.ORDER[7]), "надета ненайденная")


func test_broken_relic_save_is_safe() -> void:
	for data: Dictionary in [{}, {"relics": 5, "worn_relics": "x"}, {"worn_relics": ["home_ash"]},
			{"relics": ["../home_ash", "нет", 7], "worn_relics": [[], "нет"]}]:
		var state := WorldState.from_dict(data)
		_check(state.relics.is_empty() and state.worn_relics.is_empty(), "из %s вышло %s" % [data, state.relics])
	var many := WorldState.from_dict({"relics": ["home_ash", "home_ash", "mute_bell", "red_thread"],
		"worn_relics": ["home_ash", "home_ash", "mute_bell", "red_thread"]})
	_check(many.relics.size() == 3 and many.worn_relics.size() == 2, "лишние: %s" % [many.worn_relics])


func test_dojo_shelf_changes_relics() -> void:
	var manager := await _setup_game()
	for id: StringName in [RelicData.ASH, RelicData.BELL, RelicData.CUP]:
		manager.state.unlock_relic(id)
	var shelf := manager.current_room.get_node("Objects/RelicShelf") as RelicShelf
	_player.place_at(shelf.global_position, 1)
	await _ticks(5)
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t in range(3, 6) else 0)
	await _ticks(10)
	var screen := _stage.find_child("RelicScreen", true, false) as RelicScreen
	_check(screen.visible and get_tree().paused, "полка не открыла выбор")
	screen._toggle(RelicData.CUP)
	_check(_player.combat.get_relic(RelicData.CUP) == null, "надето сверх мест")
	screen._toggle(RelicData.ASH)
	screen._toggle(RelicData.CUP)
	screen.close()
	await _ticks(3)
	_check(not get_tree().paused and _player.combat.get_relic(RelicData.CUP) != null
		and _player.combat.get_relic(RelicData.ASH) == null, "набор не сменился")


# --- Помощники --------------------------------------------------------------

func _wear(ids: Array, weapon: StringName = &"katana") -> void:
	await _setup_stage()
	_player.combat.equip(WeaponData.find(weapon), 0)
	var worn: Array[RelicData] = []
	for id: StringName in ids:
		worn.append(RelicData.find(id))
	_player.combat.relics = worn


## Ставит врага рядом и записывает урон каждого попадания Рэя.
func _track(scene: PackedScene, x: float = 26.0) -> Array[int]:
	await _spawn(scene, x)
	var dealt: Array[int] = []
	_player.combat.runner.connected.connect(func(hit: HitInfo, _result: HitInfo.Result) -> void: dealt.append(hit.damage))
	return dealt


## Удар по Рэю спереди. С кнопкой блока — в окно парирования.
func _receive(damage: int, button: int = 0) -> HitInfo.Result:
	if button != 0:
		_player.combat.state = PlayerCombat.State.GUARD
		_player.combat.guard._parry_left = 5
	var foe := Node2D.new()
	foe.position = _player.global_position + Vector2(30, 0)
	_stage.add_child(foe)
	var hit := HitInfo.new()
	hit.attacker = foe
	hit.attack = AttackData.new()
	hit.facing = -1
	hit.damage = damage
	return _player.combat.receive_hit(hit)


func _first_exit(manager: RoomManager, room: StringName) -> StringName:
	for link in manager.world.connections:
		if link.room_a == room:
			return link.exit_a
		if link.room_b == room:
			return link.exit_b
	return &""
