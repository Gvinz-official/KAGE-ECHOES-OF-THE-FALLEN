extends TestSuite
## Блок 2: удары, серии, защита, враги.

const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK
const KATANA: WeaponData = preload("res://resources/weapons/katana.tres")
const WARRIOR := preload("res://scenes/enemies/fallen_warrior.tscn")
const DUMMY := preload("res://scenes/enemies/training_dummy.tscn")


# --- Данные -----------------------------------------------------------------

func test_weapon_links_exist() -> void:
	var starts: Array[StringName] = [KATANA.ground_light, KATANA.ground_heavy, KATANA.air_light,
		KATANA.air_heavy, KATANA.dodge_heavy, KATANA.parry_heavy, KATANA.launcher, KATANA.technique]
	for id in starts:
		_check(KATANA.get_attack(id) != null, "нет удара %s" % id)
	for attack in KATANA.attacks:
		for next: StringName in [attack.next_light, attack.next_heavy]:
			_check(next.is_empty() or KATANA.get_attack(next) != null, "%s ведёт в %s" % [attack.id, next])


## Главное требование к ощущению боя: серия плавно утяжеляется.
func test_combo_grows_heavier() -> void:
	var chain: Array[StringName] = [&"light_1", &"light_2", &"light_3", &"finisher"]
	for i in range(1, chain.size()):
		var before := KATANA.get_attack(chain[i - 1])
		var after := KATANA.get_attack(chain[i])
		_check(after.get_total_ticks() > before.get_total_ticks(), "%s не дольше предыдущего" % after.id)
		_check(after.damage > before.damage, "%s не сильнее" % after.id)
		_check(after.hitstop > before.hitstop, "%s не весомее" % after.id)
		_check(after.shake > before.shake, "%s трясёт не сильнее" % after.id)
	_check(KATANA.get_attack(&"finisher").startup < KATANA.get_attack(&"heavy").startup,
		"тяжёлый из серии должен начинаться быстрее одиночного")


# --- Серии ------------------------------------------------------------------

func test_combo_light_light_heavy() -> void:
	await _expect_combo([[2, L], [14, L], [30, H]], [&"light_1", &"light_2", &"finisher"])


func test_combo_full_ramp() -> void:
	await _expect_combo([[2, L], [14, L], [30, L], [50, H]], [&"light_1", &"light_2", &"light_3", &"finisher"])


func test_combo_light_heavy_light() -> void:
	await _expect_combo([[2, L], [14, H], [44, L]], [&"light_1", &"flow_heavy", &"follow_light"])


func test_combo_heavy_light() -> void:
	await _expect_combo([[2, H], [36, L]], [&"heavy", &"follow_light"])


func test_combo_dodge_heavy() -> void:
	await _expect_combo([[2, D], [10, H]], [&"dodge_thrust"])


func test_combo_jump_light_heavy() -> void:
	await _expect_combo([[2, J], [12, L], [22, H]], [&"air_light", &"air_slam"])
	_check(_player.is_on_floor(), "удар в падении не закончился на земле")


func test_slow_presses_restart_combo() -> void:
	await _expect_combo([[2, L], [60, L]], [&"light_1", &"light_1"])


func test_mashing_never_sticks() -> void:
	await _setup_stage()
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = 1 if t % 80 < 40 else -1
		for button: InputFrame.Btn in [L, H, B, J, D]:
			_button(f, button, t % (7 + button), 0, 3))
	await _ticks(600)
	_input.play(Callable())
	await _ticks(90)
	_check(_player.combat.state == PlayerCombat.State.FREE, "бой завис: %d" % _player.combat.state)
	_check(not _player.movement.locked, "движение осталось заблокированным")


func test_technique_costs_concentration() -> void:
	await _setup_stage()
	var used := _record_attacks()
	var press := func(t: int, f: InputFrame) -> void:
		f.move_y = 1
		_button(f, H, t, 2, 2)
	_input.play(press)
	await _ticks(70)
	_player.concentration.add(60)
	_input.play(press)
	await _ticks(70)
	_check(used == [&"heavy", &"moon_cut"], "приём без оплаты или не сработал: %s" % [used])
	_check(_player.concentration.current == 10, "осталось %d концентрации" % _player.concentration.current)


# --- Попадания --------------------------------------------------------------

func test_each_swing_hits_once() -> void:
	await _setup_stage()
	var enemy := await _spawn(DUMMY, 30)
	_press(L)
	await _ticks(30)
	_check(enemy.health.maximum - enemy.health.current == KATANA.get_attack(&"light_1").damage,
		"урон %d" % (enemy.health.maximum - enemy.health.current))


func test_hits_only_in_front() -> void:
	await _setup_stage()
	var enemy := await _spawn(DUMMY, -30)
	_press(L)
	await _ticks(30)
	_check(enemy.health.current == enemy.health.maximum, "удар вправо задел врага слева")


## Лёгкие не прерывают атаку врага, тяжёлый ломает стойку.
func test_heavy_breaks_stance() -> void:
	await _setup_stage()
	var enemy := await _spawn(WARRIOR, 34)
	await _until(func() -> bool: return enemy.state == Enemy.State.ATTACK, 120)
	_press(L)
	await _ticks(10)
	_check(enemy.state == Enemy.State.ATTACK, "лёгкий удар прервал атаку")
	_player.combat.reset()
	enemy.free()
	enemy = await _spawn(WARRIOR, 34)
	_press(H)
	await _until(func() -> bool: return enemy.state == Enemy.State.STAGGER, 40)
	_check(enemy.state == Enemy.State.STAGGER, "тяжёлый удар не сломал стойку")


func test_launcher_lifts_enemy() -> void:
	await _setup_stage()
	var enemy := await _spawn(WARRIOR, 34)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_y = -1
		_button(f, H, t, 0, 2))
	var top := 0.0
	for i in 60:
		await get_tree().physics_frame
		top = minf(top, enemy.global_position.y)
	_check(top < -30.0, "враг подлетел только на %.0f px" % -top)


func test_enemy_dies() -> void:
	await _setup_stage()
	var enemy := await _spawn(WARRIOR, 34)
	enemy.health.damage(enemy.health.current - 1)
	var defeated := [false]
	enemy.defeated.connect(func() -> void: defeated[0] = true)
	_press(L)
	await _ticks(90)
	_check(defeated[0], "враг не умер")
	_check(not is_instance_valid(enemy), "мёртвый враг не исчез")


# --- Защита -----------------------------------------------------------------

func test_unguarded_hit_hurts() -> void:
	await _setup_stage()
	await _spawn(WARRIOR, 34)
	await _until(func() -> bool: return _player.combat.state == PlayerCombat.State.HURT, 200)
	_check(_player.health.current == 82, "здоровье %d вместо 82" % _player.health.current)
	_check(_player.combat.is_invulnerable(), "нет неуязвимости после удара")


func test_block_reduces_damage() -> void:
	await _setup_stage()
	await _spawn(WARRIOR, 34)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 0, 1000))
	await _until(func() -> bool: return _player.health.current < 100, 200)
	_check(_player.health.current >= 95, "блок пропустил %d урона" % (100 - _player.health.current))
	_check(_player.combat.state == PlayerCombat.State.GUARD, "блок пробит")


func test_block_does_not_cover_back() -> void:
	await _setup_stage()
	await _spawn(WARRIOR, -34)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 0, 1000))
	await _until(func() -> bool: return _player.health.current < 100, 200)
	_check(_player.health.current == 82, "блок защитил спину: %d" % _player.health.current)


func test_parry_then_counter() -> void:
	await _setup_stage()
	var enemy := await _spawn(WARRIOR, 34)
	var used := _record_attacks()
	await _until(func() -> bool: return enemy.runner.phase == AttackRunner.Phase.STARTUP \
		and enemy.runner.phase_tick >= 26, 200)
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, B, t, 0, 10)
		_button(f, H, t, 14, 2))
	await _until(func() -> bool: return enemy.state == Enemy.State.STAGGER, 20)
	_check(enemy.state == Enemy.State.STAGGER, "парирование не оглушило врага")
	_check(_player.health.current == 100, "парирование пропустило урон")
	_check(_player.concentration.current == 25, "концентрация %d" % _player.concentration.current)
	await _ticks(40)
	_check(used == [&"counter"], "контратака: %s" % [used])


func test_dodge_avoids_hit() -> void:
	await _setup_stage()
	var enemy := await _spawn(WARRIOR, 34)
	await _until(func() -> bool: return enemy.runner.phase == AttackRunner.Phase.STARTUP \
		and enemy.runner.phase_tick >= 27, 200)
	_press(D)
	await _ticks(30)
	_check(_player.health.current == 100, "уклонение не спасло")
	_check(_player.concentration.current == 15, "нет награды за точное уклонение")


# --- Враги и игра -----------------------------------------------------------

func test_enemy_stays_on_ledge() -> void:
	await _setup_stage()
	_player.place_at(Vector2(-190, -300), 1)
	_player.set_active(false)
	var enemy := await _spawn(WARRIOR, 340)
	await _ticks(900)
	_check(enemy.is_on_floor() and absf(enemy.global_position.x) <= 200.0, "враг упал с края")


func test_enemy_attack_has_telegraph() -> void:
	var data: EnemyData = load("res://resources/enemies/fallen_warrior.tres")
	_check(data.attack.startup >= 24, "замах короче 0.4 с — нечестно")


func test_death_returns_player() -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"village_gate", &"west")
	_player.health.damage(1000)
	await _ticks(20)
	_player.health.damage(10) # удар по уже мёртвому ничего не ломает
	await _until(func() -> bool: return not manager.is_changing(), 200)
	await _ticks(30)
	_check(_player.health.current == 100, "здоровье не восстановлено")
	_check(_player.combat.state == PlayerCombat.State.FREE, "остался мёртвым")
	_check(manager.current_data.id == manager.world.start_room, "без святилища нужно вернуться в начало")
	await manager.change_room(&"village_gate", &"west")
	_check(manager.current_room.get_node("Enemies").get_child_count() > 0, "враги не вернулись")


func test_enemies_stand_on_floor_in_rooms() -> void:
	var manager := await _setup_game(true)
	for data in manager.world.rooms:
		await manager.change_room(data.id, manager.current_room.get_exits()[0].exit_id \
			if data.id == manager.current_data.id else _first_exit(data))
		_player.set_active(false)
		await _ticks(40)
		var enemies := manager.current_room.get_node_or_null("Enemies")
		if enemies == null:
			continue
		for enemy: Enemy in enemies.get_children():
			if enemy is RoofShade and (enemy as RoofShade).is_perched:
				# Над головой должен быть карниз, а под ним — свободное место.
				var ray := PhysicsRayQueryParameters2D.create(enemy.global_position, enemy.global_position + Vector2(0, -46), 3)
				ray.hit_from_inside = false
				_check(not enemy.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(), "%s/%s висит в воздухе" % [data.id, enemy.name])
				continue
			_check(enemy.is_on_floor() or enemy is VoiceSpirit or enemy is CrystalLens or enemy is SnowRaven or enemy is Umibozu or enemy is Thousand, "%s/%s не на полу" % [data.id, enemy.name])
			_check(not enemy.test_move(enemy.global_transform.translated(Vector2(0, -1)), Vector2.ZERO),
				"%s/%s застрял в стене" % [data.id, enemy.name])


func test_same_combat_input_same_result() -> void:
	var results: Array[Array] = []
	for run in 2:
		await _setup_stage()
		var enemy := await _spawn(DUMMY, 40)
		_input.play(func(t: int, f: InputFrame) -> void:
			_button(f, L, t % 50, 2, 2)
			_button(f, L, t % 50, 14, 2)
			_button(f, H, t % 50, 28, 2))
		await _ticks(200)
		results.append([_player.global_position, enemy.health.current, _player.concentration.current])
		_stage.free()
		_stage = null
	_check(results[0] == results[1], "бой разошёлся: %s" % [results])


# --- Помощники --------------------------------------------------------------

func _spawn(scene: PackedScene, x: float) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	enemy.position = Vector2(_player.global_position.x + x, 0)
	_stage.add_child(enemy)
	await _ticks(3)
	return enemy


func _press(button: InputFrame.Btn) -> void:
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, button, t, 0, 2))


## Список id ударов, которые начал игрок (пополняется по ходу боя).
func _record_attacks() -> Array[StringName]:
	var used: Array[StringName] = []
	var on_swing := func(attack: AttackData, _attacker: Node2D) -> void:
		if attack in KATANA.attacks:
			used.append(attack.id)
	CombatEvents.attack_swung.connect(on_swing)
	_stage.tree_exiting.connect(func() -> void: CombatEvents.attack_swung.disconnect(on_swing))
	return used


func _expect_combo(presses: Array, expected: Array) -> void:
	await _setup_stage()
	var used := _record_attacks()
	_input.play(func(t: int, f: InputFrame) -> void:
		for press: Array in presses:
			_button(f, press[1], t, press[0], 8))
	await _ticks(130)
	_check(used == expected, "получилось %s вместо %s" % [used, expected])
	_check(_player.combat.state == PlayerCombat.State.FREE, "после серии Рэй не освободился")


func _first_exit(data: RoomData) -> StringName:
	var room := (load(data.scene_path) as PackedScene).instantiate() as Room
	var id := room.get_exits()[0].exit_id
	room.free()
	return id


func _until(condition: Callable, limit: int) -> void:
	for i in limit:
		if condition.call():
			return
		await get_tree().physics_frame
