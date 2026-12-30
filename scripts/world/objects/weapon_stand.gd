class_name WeaponStand
extends Area2D
## Подставка с оружием: один раз даёт его и сразу вкладывает в руки.

const PEDESTAL := preload("res://assets/objects/ability_pedestal.png")

@export var weapon: WeaponData
## Пока этого флага нет, подставка пуста: оружие ещё не подарили.
@export var needs: StringName

@onready var _room := owner as Room


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func is_taken() -> bool:
	return _room.state.has_flag(_room.get_key(self))


func is_given() -> bool:
	return needs.is_empty() or _room.state.has_flag(needs)


func _on_body_entered(_body: Node2D) -> void:
	if is_taken() or not is_given():
		return
	_room.state.set_flag(_room.get_key(self))
	_room.state.unlock_weapon(weapon.id)
	CombatEvents.sound_requested.emit(&"ability", global_position)
	CombatEvents.pickup_collected.emit(global_position + Vector2(0, -34))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_texture(PEDESTAL, Vector2(-20, -22))
	if is_taken() or not is_given():
		return
	var time := Time.get_ticks_msec() * 0.002
	var center := Vector2(0, -42 + roundf(sin(time) * 2.0))
	Glow.draw(self, center, 38.0 + sin(time * 1.7) * 3.0, Color(1.0, 0.75, 0.4, 0.45))
	draw_texture(weapon.icon, center - weapon.icon.get_size() * 0.5)
