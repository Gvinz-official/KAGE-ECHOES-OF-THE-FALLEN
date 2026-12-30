class_name LanSetup
extends RefCounted
## Что выбрали перед игрой по сети. Решает хозяин, гость выбирает себе оружие.

enum Mode { CHAPTERS, VERSUS }

const LOBBY := "res://scenes/net/lan_lobby.tscn"
const TITLE := "res://scenes/title.tscn"
const SCENES: Dictionary[Mode, String] = {
	Mode.CHAPTERS: "res://scenes/coop/coop.tscn",
	Mode.VERSUS: "res://scenes/versus/versus.tscn",
}

## Идёт игра по сети. null — обычная.
static var playing: LanSetup
static var last := LanSetup.new()

var mode: Mode = Mode.CHAPTERS
var chapter: int = 0
var arena: int = 0
var wins: int = 2
var weapons: Array[StringName] = [&"katana", &"katana"]


func to_dict() -> Dictionary:
	return {"mode": mode, "chapter": chapter, "arena": arena, "wins": wins, "weapons": weapons}


## Данные пришли по сети, поэтому каждое поле проверяется.
static func from_dict(data: Variant) -> LanSetup:
	var setup := LanSetup.new()
	if not data is Dictionary:
		return setup
	setup.mode = clampi(int(data.get("mode", 0)), 0, Mode.size() - 1) as Mode
	setup.chapter = clampi(int(data.get("chapter", 0)), 0, CoopChapter.PATHS.size() - 1)
	setup.arena = clampi(int(data.get("arena", 0)), 0, VersusConfig.ARENAS.size() - 1)
	setup.wins = clampi(int(data.get("wins", 2)), 1, VersusConfig.MAX_WINS)
	var chosen: Variant = data.get("weapons", [])
	if chosen is Array and chosen.size() == 2:
		for side in 2:
			setup.weapons[side] = check_weapon(chosen[side])
	return setup


static func check_weapon(id: Variant) -> StringName:
	return StringName(str(id)) if StringName(str(id)) in WeaponArsenal.ORDER else &"katana"


static func next_weapon(id: StringName) -> StringName:
	var order := WeaponArsenal.ORDER
	return order[(order.find(id) + 1) % order.size()]


## Перейти в игру. Вызывают оба: хозяин по кнопке, гость по сообщению.
static func play(setup: LanSetup, tree: SceneTree) -> void:
	playing = setup
	last = setup
	tree.paused = false
	tree.change_scene_to_file(SCENES[setup.mode])


static func go_to_lobby(tree: SceneTree) -> void:
	playing = null
	tree.paused = false
	tree.change_scene_to_file(LOBBY)


static func go_to_title(tree: SceneTree) -> void:
	playing = null
	tree.paused = false
	if is_instance_valid(LanLink.current):
		LanLink.current.close()
	tree.change_scene_to_file(TITLE)


func to_versus() -> VersusConfig:
	var config := VersusConfig.new()
	config.weapons = weapons.duplicate()
	config.arena = arena
	config.wins = wins
	return config
