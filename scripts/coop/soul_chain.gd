class_name SoulChain
extends Hurtbox
## Цепь Тюремщика: держит одного игрока, разбить её может только второй.
## Если напарник лежит, спасать некому, и цепь скоро спадает сама.

const HITS := 3
const HOLD_TICKS := 330
const ALONE_TICKS := 80
const PULL_DAMAGE := 34
const CHEST := Vector2(0.0, -18.0)
const HAND := Vector2(0.0, -34.0)

var jailer: Jailer
var prisoner: Player

var hits_left: int = HITS
var _ticks: int = 0
var _flash: int = 0


func _ready() -> void:
	handler = _on_hit
	z_index = 3
	CombatEvents.sound_requested.emit(&"lever", global_position)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(jailer) or jailer.state == Enemy.State.DEAD or prisoner.health.current == 0:
		_let_go()
		return
	_ticks += 1
	_flash = maxi(_flash - 1, 0)
	prisoner.combat.bind(4) # пока цепь цела, оглушение не кончается
	prisoner.velocity.x = 0.0
	global_position = (prisoner.global_position + CHEST + jailer.global_position + HAND) * 0.5
	var is_alone := true
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		if player != prisoner and player.health.current > 0:
			is_alone = false
	if is_alone and _ticks >= ALONE_TICKS:
		_let_go()
	elif _ticks >= HOLD_TICKS:
		prisoner.health.damage(PULL_DAMAGE)
		if prisoner.health.current == 0:
			prisoner.combat.state = PlayerCombat.State.DEAD
		CombatEvents.impact.emit(prisoner.global_position + CHEST, 6.0)
		_let_go()
	queue_redraw()


func _on_hit(hit: HitInfo) -> HitInfo.Result:
	if is_queued_for_deletion() or hit.attacker == prisoner:
		return HitInfo.Result.IGNORED
	hits_left -= 1
	_flash = 6
	CombatEvents.sound_requested.emit(&"iron_crack", global_position)
	if hits_left <= 0:
		if is_instance_valid(jailer):
			jailer.chain_broken()
		_let_go()
	return HitInfo.Result.HIT


func _let_go() -> void:
	if is_instance_valid(prisoner) and prisoner.health.current > 0:
		prisoner.combat.release()
		prisoner.combat.grant_invulnerability(40)
	queue_free()


func _draw() -> void:
	if not is_instance_valid(jailer) or not is_instance_valid(prisoner):
		return
	var from := to_local(jailer.global_position + HAND)
	var to := to_local(prisoner.global_position + CHEST)
	var count := maxi(int(from.distance_to(to) / 7.0), 2)
	var danger := float(_ticks) / HOLD_TICKS
	var color := Color(0.72, 0.76, 0.9).lerp(Color(1.0, 0.3, 0.26), danger) if _flash == 0 else Color.WHITE
	for i in count + 1:
		var point := from.lerp(to, float(i) / count) + Vector2(0.0, sin(PI * i / count) * 6.0)
		draw_rect(Rect2(point.round() - Vector2(3.0, 1.5 if i % 2 == 0 else 2.5), Vector2(6.0, 3.0 if i % 2 == 0 else 5.0)), Color(0.05, 0.05, 0.1))
		draw_rect(Rect2(point.round() - Vector2(2.0, 0.5 if i % 2 == 0 else 1.5), Vector2(4.0, 1.0 if i % 2 == 0 else 3.0)), color)
	# Замок посередине: сюда и бить. Огоньки — сколько ударов осталось.
	Glow.draw(self, Vector2.ZERO, 30.0, Color(1.0, 0.75, 0.35, 0.55))
	draw_rect(Rect2(-7.0, -6.0, 14.0, 13.0), Color(0.05, 0.05, 0.1))
	draw_rect(Rect2(-6.0, -5.0, 12.0, 11.0), Color(1.0, 0.78, 0.4) if _flash == 0 else Color.WHITE)
	draw_rect(Rect2(-1.0, -2.0, 2.0, 5.0), Color(0.2, 0.1, 0.05))
	for i in hits_left:
		draw_circle(Vector2(-8.0 + i * 8.0, -14.0), 2.5, Color(1.0, 0.9, 0.7))
