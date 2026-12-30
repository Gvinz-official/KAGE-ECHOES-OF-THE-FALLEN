class_name CoopBot
extends InputSource
## Бот для глав на двоих: ходит по точкам или дерётся с боссом вместе со вторым.

const J := InputFrame.Btn.JUMP
const D := InputFrame.Btn.DODGE
const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK

var run: CoopRun
var side: int = 0
## Куда идти, в пикселях. Пока не задано — дерётся.
var goal := Vector2.INF
## Не дерётся и не ходит.
var is_idle: bool = false

var _tick: int = 0
var _jumps: int = 0


func next_frame() -> InputFrame:
	var frame := InputFrame.new()
	_tick += 1
	if run.phase == CoopRun.Phase.TALK:
		if _tick % 30 == 0:
			frame.pressed = L
	elif run.phase == CoopRun.Phase.PLAY and not is_idle and not run.is_down(side):
		if goal != Vector2.INF:
			_walk(frame, goal)
		else:
			_fight(frame)
	return frame


func has_arrived() -> bool:
	var me := run.players[side]
	return me.is_on_floor() and absf(me.global_position.x - goal.x) < 7.0 and absf(me.global_position.y - goal.y) < 5.0


func _walk(frame: InputFrame, to: Vector2) -> void:
	var me := run.players[side]
	var offset := to - me.global_position
	if absf(offset.x) > 4.0:
		frame.move_x = 1 if offset.x > 0.0 else -1
	var is_above := offset.y < -8.0
	if me.is_on_floor():
		_jumps = 0
		if _tick % 4 != 0:
			return
		var is_blocked := frame.move_x != 0 and me.test_move(me.global_transform, Vector2(frame.move_x * 4.0, -1.0))
		if is_above and absf(offset.x) < 90.0 or is_blocked or offset.y < 8.0 and _is_edge(me, frame.move_x):
			frame.pressed = J
			frame.held = J
		return
	frame.held = J if me.velocity.y < 0.0 else 0
	if me.velocity.y > 20.0 and (offset.y < 4.0) and not _has_floor(me, frame.move_x):
		if _jumps == 0:
			_jumps = 1
			frame.pressed = J
			frame.held = J
		elif _jumps == 1 and me.velocity.y > 120.0 and absf(offset.x) > 50.0:
			_jumps = 2
			frame.pressed = D


func _is_edge(me: Player, way: int) -> bool:
	return way != 0 and not _cast(me.global_position + Vector2(way * 12.0, -4.0), 14.0)


func _has_floor(me: Player, way: int) -> bool:
	return _cast(me.global_position + Vector2(way * 10.0, -2.0), 40.0)


func _cast(from: Vector2, depth: float) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, depth), 3)
	return not run.players[side].get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


# --- Бой --------------------------------------------------------------------

func _fight(frame: InputFrame) -> void:
	var me := run.players[side]
	var here := me.global_position
	if me.combat.state == PlayerCombat.State.HURT:
		return
	if _dodge_dangers(frame, me):
		return
	var bosses := run.get_bosses()
	for boss in bosses:
		if _parry(frame, me, boss):
			return
	if run.is_down(1 - side):
		_go(frame, me, run.players[1 - side].global_position.x, 14.0)
		return
	var target := _get_target(bosses)
	if target == Vector2.INF:
		return
	var is_near := _go(frame, me, target.x, 30.0)
	if is_near and target.y < here.y - 60.0 and me.is_on_floor() and _tick % 12 == 0:
		frame.pressed = J
		frame.held = J
	elif is_near and (target.y >= here.y - 60.0) and _tick % 6 == 0:
		frame.pressed |= [L, 0, L, H, 0, 0][_tick / 6 % 6]
	elif not me.is_on_floor():
		frame.held |= J


func _get_target(bosses: Array[Boss]) -> Vector2:
	for node in run.room.get_node(^"Enemies").get_children():
		if node is SoulChain and (node as SoulChain).prisoner != run.players[side]:
			return (node as SoulChain).global_position
	var best := Vector2.INF
	for boss in bosses:
		if boss.state == Enemy.State.DEAD or boss is GateBrother and (boss as GateBrother).is_kneeling:
			continue
		var keeper := boss as SealKeeper
		if keeper != null and not keeper.is_open and not keeper.is_roaring:
			var mine := keeper.seals[side]
			var other := keeper.seals[1 - side]
			var partner := run.players[1 - side].global_position
			if other.is_cut() or absf(partner.x - other.global_position.x) < 50.0:
				return mine.global_position
			# Напарник ещё не дошёл: ждём у своей печати.
			return Vector2(mine.global_position.x, -INF)
		if best == Vector2.INF or boss is GateBrother and (boss as GateBrother).prey_side == side:
			best = boss.global_position
	return best




func _go(frame: InputFrame, me: Player, x: float, reach: float) -> bool:
	var offset := x - me.global_position.x
	var toward := 1 if offset > 0.0 else -1
	if absf(offset) > reach or (me.movement.facing != toward and absf(offset) > 6.0):
		frame.move_x = toward
		return false
	return true


## Парирует в самый последний миг.
func _parry(frame: InputFrame, me: Player, boss: Boss) -> bool:
	if boss.state != Enemy.State.ATTACK or not boss.runner.is_running():
		return false
	var runner := boss.runner
	var offset := boss.global_position.x - me.global_position.x
	if absf(offset) > runner.attack.hitbox.end.x + 16.0 or offset * boss.facing > 20.0:
		return false
	var left := runner.attack.startup - runner.phase_tick
	if runner.phase == AttackRunner.Phase.STARTUP and left > 14 or runner.phase == AttackRunner.Phase.RECOVERY:
		return false
	var toward := 1 if offset > 0.0 else -1
	if me.movement.facing != toward:
		frame.move_x = toward
	if runner.phase == AttackRunner.Phase.ACTIVE or left <= 4:
		frame.held |= B
		frame.pressed |= B if left == 4 and runner.phase == AttackRunner.Phase.STARTUP else 0
	return true


func _dodge_dangers(frame: InputFrame, me: Player) -> bool:
	for node in run.room.get_node(^"Enemies").get_children():
		if node is Shockwave:
			var gap := me.global_position.x - (node as Shockwave).global_position.x
			if gap * node.direction > 0.0 and absf(gap) < 62.0:
				frame.held |= J
				frame.pressed |= J if me.is_on_floor() else 0
				return true
		elif node is ThreadStrike:
			var gap := me.global_position.x - (node as ThreadStrike).global_position.x
			if absf(gap) < 24.0:
				frame.move_x = 1 if gap >= 0.0 else -1
				return true
	return false
