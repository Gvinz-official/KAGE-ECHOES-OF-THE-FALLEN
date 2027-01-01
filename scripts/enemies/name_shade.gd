class_name NameShade
extends Enemy
## Тень имени в Колодце. Бьётся так, как бился человек, которого так звали.
##
## Её можно победить мечом, но есть путь лучше: узнать имя из ниши (NameNiche),
## подойти и назвать его. Удар останавливается, тень кланяется и уходит навсегда.
const TOUCH := Vector2(92.0, 52.0)
const BOW_TICKS := 80
const KNOWN := "well_known/"
const FREED := "well_freed/"
const VOICE := &"name_aloud"

@export var id: StringName
@export var word: String

var is_bowing: bool = false
var _was_up: bool = true

@onready var _room := owner as Room


func _ready() -> void:
	super()
	if _room != null and _room.state.has_flag(get_freed_flag(id)):
		queue_free()


static func get_known_flag(name_id: StringName) -> StringName:
	return StringName(KNOWN + name_id)


static func get_freed_flag(name_id: StringName) -> StringName:
	return StringName(FREED + name_id)


func is_known() -> bool:
	return _room != null and _room.state.has_flag(get_known_flag(id)) and _room.state.has_ability(VOICE)


## Рэй рядом, знает имя и может его произнести.
func can_be_called() -> bool:
	if state == State.DEAD or _player == null or _player.health.current == 0 or not is_known():
		return false
	var offset := (_player.global_position - global_position).abs()
	return offset.x <= TOUCH.x and offset.y <= TOUCH.y


func _physics_process(delta: float) -> void:
	super(delta)
	var is_up := can_be_called() and _player.movement.input_y < 0
	if is_up and not _was_up and _player.combat.state == PlayerCombat.State.FREE:
		call_by_name()
	_was_up = is_up


func call_by_name() -> void:
	runner.stop()
	is_bowing = true
	state = State.DEAD
	_stun_left = BOW_TICKS
	velocity = Vector2.ZERO
	_face(1 if _player.global_position.x > global_position.x else -1)
	CombatEvents.sound_requested.emit(&"call_name", global_position)
	_room.state.set_flag(get_freed_flag(id))
	defeated.emit()
