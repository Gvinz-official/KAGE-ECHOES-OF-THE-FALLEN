class_name RegionSuite
extends TestSuite
## Общие помощники для проверки регионов: боты, прыжки между ярусами, купол Эхо.

const R := InputFrame.Btn.RECORD
const E := InputFrame.Btn.ECHO
const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK

const BLOW := preload("res://resources/attacks/enemies/novice_palm.tres")

var _bot_ticks: int = 0


func _idle() -> void:
	_input.play(func(_t: int, _f: InputFrame) -> void: pass)


func _press(button: InputFrame.Btn) -> void:
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, button, t, 0, 2))


func _walk(side: int) -> void:
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = side)


func _until(condition: Callable, limit: int) -> void:
	for i in limit:
		if condition.call():
			return
		await get_tree().physics_frame


func _clear_stage() -> void:
	_stage.free()
	_stage = null


func _spawn(scene: PackedScene, x: float, y: float = 0.0) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	enemy.position = Vector2(_player.global_position.x + x, y)
	_stage.add_child(enemy)
	await _ticks(3)
	return enemy


func _find(type: GDScript) -> Node:
	for node in _stage.get_children():
		if is_instance_of(node, type) and not node.is_queued_for_deletion():
			return node
	return null


## Удар Рэя по врагу в обход анимаций: проверяется только ответ врага.
func _hit_enemy(enemy: Enemy, attack_id: String, facing: int = 1) -> HitInfo.Result:
	var hit := HitInfo.new()
	hit.attack = load("res://resources/attacks/katana/%s.tres" % attack_id)
	hit.damage = hit.attack.damage
	hit.attacker = _player
	hit.facing = facing
	return enemy.hurtbox.receive(hit)


## Записать удержанный блок и вызвать Эхо, которое его повторит.
func _raise_dome() -> void:
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		_button(f, B, t, 6, 150)
		_button(f, R, t, 160, 2))
	await _ticks(175)
	_press(E)
	await _ticks(24)


## Воспоминания ставят игру на паузу, в обходе комнат они мешают.
func _skip_memories(manager: RoomManager) -> void:
	for memory in manager.world.memories:
		manager.state.set_flag(memory.flag)


func _leave(manager: RoomManager, from: StringName, to: StringName, limit: int = 2000) -> void:
	await _until(func() -> bool: return manager.current_data.id != from, limit)
	_check(manager.current_data.id == to, "%s -> %s: бот застрял в %s" % [from, manager.current_data.id, _player.global_position / 16.0])
	_idle()
	await _until(func() -> bool: return not manager.is_changing(), 200)


## Прыжок с места к точке: сначала вверх, над целью — к ней. doubles — со вторым прыжком.
func _hop_bot(goal: Vector2, doubles: bool = false) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		var offset := goal.x - _player.global_position.x
		if absf(offset) > 6.0:
			f.move_x = 1 if offset > 0.0 else -1
		var part := t % 80
		_button(f, J, part, 4, 20)
		if doubles:
			_button(f, J, part, 25, 34)


## Каждый прыжок между ярусами. Строка: комната, вход, нужен ли второй прыжок, точки.
func _check_climbs(manager: RoomManager, climbs: Array[Array]) -> void:
	for climb in climbs:
		if manager.current_data.id != climb[0]:
			await manager.change_room(climb[0], climb[1])
		var steps: Array = climb[3]
		for i in steps.size() - 1:
			var from: Vector2i = steps[i]
			var to: Vector2i = steps[i + 1]
			_player.place_at(_find_edge(from, to), 1)
			await _ticks(3)
			_input.play(_hop_bot(Vector2(to.x * 16 + 8, to.y * 16), climb[2]))
			var goal := func() -> bool: return _player.is_on_floor() and _player.global_position.y < to.y * 16 + 2.0 \
				and absf(_player.global_position.x - to.x * 16 - 8) < 70.0
			await _until(goal, 240)
			_check(goal.call(), "%s: с %s не допрыгнуть до %s, Рэй в %s" % [climb[0], from, to, _player.global_position / 16.0])
			_idle()


## Подъём в узкую шахту: войти в неё посередине и только потом прижаться к левой стене.
func _get_shaft_move(wall_x: float, bottom_y: float) -> int:
	if _player.global_position.y < bottom_y + 16.0:
		return -1
	var offset := wall_x + 40.0 - _player.global_position.x
	return 0 if absf(offset) < 6.0 else signi(int(offset))


## Крайняя точка опоры со стороны цели: оттуда игрок и прыгает.
func _find_edge(from: Vector2i, to: Vector2i) -> Vector2:
	var space := _player.get_world_2d().direct_space_state
	var side := signi(to.x - from.x)
	var x := from.x
	while x != to.x:
		var chest := Vector2((x + side) * 16 + 8, from.y * 16 - 10)
		var ground := space.intersect_ray(PhysicsRayQueryParameters2D.create(chest, chest + Vector2(0.0, 14.0), 3))
		var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(chest - Vector2(side * 16.0, 0.0), chest, 1))
		if ground.is_empty() or not wall.is_empty():
			break
		x += side
	return Vector2(x * 16 + 8, from.y * 16)


## Бежит в сторону и прыгает у стен и обрывов. Второй прыжок и рывок — над пропастью.
func _run_bot(side: int) -> Callable:
	var press := {"at": -100}
	return func(t: int, f: InputFrame) -> void:
		f.move_x = side
		var space := _player.get_world_2d().direct_space_state
		var chest := _player.global_position + Vector2(0.0, -8.0)
		var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(chest, chest + Vector2(side * 26.0, 0.0), 1))
		var edge := chest + Vector2(side * 14.0, 0.0)
		var ground := space.intersect_ray(PhysicsRayQueryParameters2D.create(edge, edge + Vector2(0.0, 70.0), 3))
		if _player.is_on_floor() or _player.movement.is_clinging():
			if (not wall.is_empty() or ground.is_empty()) and t - press.at > 10:
				press.at = t
				f.pressed |= J
		elif _player.velocity.y > 60.0 and ground.is_empty():
			if _player.movement._air_jump_ready and _player.movement.can_air_jump:
				press.at = t
				f.pressed |= J
			elif _player.movement._air_dodge_ready:
				f.pressed |= InputFrame.Btn.DODGE
		if t - press.at < 22:
			f.held |= J


## Общее для ботов: перепрыгнуть волну, отойти от кристалла и нити. true — занят.
func _avoid_hazards(boss: Enemy, f: InputFrame) -> bool:
	for node in boss.get_parent().get_children():
		if node is Shockwave:
			var gap: float = _player.global_position.x - (node as Shockwave).global_position.x
			if gap * node.direction > 0.0 and absf(gap) < 62.0:
				f.held |= J
				f.pressed |= J if _player.is_on_floor() else 0
				return true
		elif node is FallingCrystal or (node is ThreadStrike and (node as ThreadStrike)._runner.phase != AttackRunner.Phase.RECOVERY):
			var gap := _player.global_position.x - (node as Node2D).global_position.x
			if absf(gap) < 25.0:
				f.move_x = 1 if gap >= 0.0 else -1
				return true
	return false


## Парировать удар, замах которого вот-вот кончится.
func _parry(runner: AttackRunner, f: InputFrame) -> void:
	var left := runner.attack.startup - runner.phase_tick
	if runner.phase == AttackRunner.Phase.ACTIVE or (runner.phase == AttackRunner.Phase.STARTUP and left <= 4):
		f.held |= B
		f.pressed |= B if left == 4 and runner.phase == AttackRunner.Phase.STARTUP else 0


func _get_dialogue_screen() -> DialogueScreen:
	return _stage.find_children("*", "DialogueScreen", true, false)[0] as DialogueScreen


func _get_npc(manager: RoomManager, npc_name: String) -> Npc:
	return manager.current_room.get_node("Objects/" + npc_name) as Npc


## Подойти, нажать «вверх» и дослушать до конца.
## pick — какой ответ выбрать, если Рэя о чём-то спросят.
func _talk(manager: RoomManager, npc_name: String, pick: int = 0) -> DialogueData:
	var npc := _get_npc(manager, npc_name)
	_player.place_at(npc.global_position + Vector2(-26, 0), 1)
	_idle()
	await _ticks(6)
	var screen := _get_dialogue_screen()
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 3 else 0)
	await _until(func() -> bool: return screen.data != null, 30)
	var dialogue := screen.data
	_check(dialogue != null, "%s: разговор не начался" % npc_name)
	if dialogue == null:
		return null
	_check(get_tree().paused, "%s: игра идёт во время разговора" % npc_name)
	await _read(screen, pick)
	_check(screen.data == null and not get_tree().paused, "%s: разговор не закрылся" % npc_name)
	await _ticks(2)
	return dialogue


func _any_exit(manager: RoomManager, room_id: StringName) -> StringName:
	for link in manager.world.connections:
		if link.room_a == room_id:
			return link.exit_a
		if link.room_b == room_id:
			return link.exit_b
	return &""


## Дочитывает разговор до конца, вместе с тем, что идёт после выбора.
func _read(screen: DialogueScreen, pick: int = 0) -> void:
	for i in 60:
		if screen.data == null:
			break
		if screen.is_choosing():
			screen.choose(pick)
		screen.advance()
		await get_tree().process_frame
		await get_tree().process_frame
