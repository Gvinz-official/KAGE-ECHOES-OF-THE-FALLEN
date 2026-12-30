class_name VersusConfig
extends RefCounted
## Что выбрали перед боем. Живёт, пока игра запущена, в сохранение не попадает.

const ARENAS: Array[ArenaData] = [
	preload("res://resources/versus/dojo.tres"),
	preload("res://resources/versus/roofs.tres"),
	preload("res://resources/versus/moon_bridge.tres"),
]
const MAX_WINS := 3

static var last: VersusConfig

var weapons: Array[StringName] = [&"katana", &"katana"]
var schemes: Array[VersusInputSource.Scheme] = []
var arena: int = 0
## Сколько раундов нужно выиграть.
var wins: int = 2


## Прошлый выбор, если он ещё возможен: геймпад могли отключить.
static func get_last() -> VersusConfig:
	if last == null:
		last = VersusConfig.new()
	last.check_schemes()
	return last


func check_schemes() -> void:
	if schemes.size() == 2 and not VersusInputSource.is_conflict(schemes[0], schemes[1]) \
			and schemes.all(VersusInputSource.is_available):
		return
	schemes = get_default_schemes(Input.get_connected_joypads().size(),
		VersusInputSource.is_available(VersusInputSource.Scheme.TOUCH) and OS.has_feature("mobile"))


static func get_default_schemes(pads: int, is_phone: bool) -> Array[VersusInputSource.Scheme]:
	if pads >= 2:
		return [VersusInputSource.Scheme.PAD_1, VersusInputSource.Scheme.PAD_2]
	if is_phone:
		return [VersusInputSource.Scheme.TOUCH, VersusInputSource.Scheme.PAD_1]
	if pads == 1:
		return [VersusInputSource.Scheme.KEYBOARD, VersusInputSource.Scheme.PAD_1]
	return [VersusInputSource.Scheme.KEYS_LEFT, VersusInputSource.Scheme.KEYS_RIGHT]


## Можно ли начинать: на телефоне без геймпада второму играть нечем.
func is_ready() -> bool:
	return schemes.all(VersusInputSource.is_available) \
		and not VersusInputSource.is_conflict(schemes[0], schemes[1])


func next_weapon(side: int) -> void:
	var order := WeaponArsenal.ORDER
	weapons[side] = order[(order.find(weapons[side]) + 1) % order.size()]


func next_scheme(side: int) -> void:
	var count := VersusInputSource.Scheme.size()
	for step in range(1, count):
		var scheme := (schemes[side] + step) % count as VersusInputSource.Scheme
		if VersusInputSource.is_available(scheme) and not VersusInputSource.is_conflict(scheme, schemes[1 - side]):
			schemes[side] = scheme
			return


func next_arena() -> void:
	arena = (arena + 1) % ARENAS.size()


func next_wins() -> void:
	wins = wins % MAX_WINS + 1
