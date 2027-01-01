extends TestSuite
## Блок 7: графика и звук. Проверяет то, что глазами легко пропустить:
## все ли кадры и звуки на месте и не меняет ли красота саму игру.

const FRAMES: Dictionary[String, Array] = {
	"res://resources/player/rei_frames.tres": [&"idle", &"run", &"jump", &"fall", &"land", &"dodge", &"guard", &"hurt", &"death", &"cling"],
	"res://resources/enemies/fallen_warrior_frames.tres": [&"idle", &"walk", &"stagger", &"death"],
	"res://resources/enemies/duelist_frames.tres": [&"idle", &"walk", &"stagger", &"death"],
	"res://resources/enemies/echo_hunter_frames.tres": [&"idle", &"walk", &"stagger", &"death"],
	"res://resources/enemies/fallen_guardian_frames.tres": [&"idle", &"idle_2", &"walk", &"walk_2", &"stagger", &"stagger_2", &"roar", &"death"],
	"res://resources/enemies/faceless_spearman_frames.tres": [&"idle", &"walk", &"stagger", &"death", &"thrust", &"sweep"],
	"res://resources/enemies/voice_spirit_frames.tres": [&"idle", &"walk", &"stagger", &"death", &"voice"],
	"res://resources/enemies/blind_master_frames.tres": [&"idle", &"walk", &"rest", &"stagger", &"roar", &"death", &"slash", &"slash_up", &"iai", &"tap", &"voices"],
	"res://resources/enemies/executioner_frames.tres": [&"idle", &"walk", &"rest", &"stagger", &"roar", &"slash", &"slash_up", &"slash_wide", &"dodge", &"thrust", &"jump", &"air_slam", &"stance", &"riposte"],
}
const FIGHTER_SCENES: Array[String] = [
	"res://scenes/player/fighter.tscn", "res://scenes/enemies/fallen_warrior.tscn",
	"res://scenes/enemies/duelist.tscn", "res://scenes/enemies/echo_hunter.tscn",
	"res://scenes/enemies/fallen_guardian.tscn", "res://scenes/enemies/faceless_spearman.tscn",
	"res://scenes/enemies/blind_master.tscn", "res://scenes/enemies/executioner.tscn",
]


func test_every_character_has_its_animations() -> void:
	for path in FRAMES:
		var frames := load(path) as SpriteFrames
		for animation: StringName in FRAMES[path]:
			_check(frames.has_animation(animation) and frames.get_frame_count(animation) > 0, "%s: нет %s" % [path, animation])


func test_every_katana_attack_is_drawn() -> void:
	var frames := load("res://resources/player/rei_frames.tres") as SpriteFrames
	for file in ResourceLoader.list_directory("res://resources/attacks/katana"):
		var attack := load("res://resources/attacks/katana/" + file) as AttackData
		if attack == null:
			continue
		_check(frames.has_animation(attack.animation), "нет анимации удара %s" % attack.animation)
		if frames.has_animation(attack.animation):
			_check(frames.get_frame_count(attack.animation) >= 3, "мало кадров: %s" % attack.animation)


## Ступни на картинке должны стоять на полу, а не висеть или тонуть.
func test_feet_touch_the_ground() -> void:
	for path in FIGHTER_SCENES:
		var fighter := (load(path) as PackedScene).instantiate()
		var visual := fighter.get_node("Visual") as AnimatedSprite2D
		var image := visual.sprite_frames.get_frame_texture(&"idle", 0).get_image()
		var feet := image.get_used_rect().end.y - image.get_height() * 0.5 + visual.position.y
		_check(absf(feet) <= 2.0, "%s: ступни на высоте %.0f" % [path, -feet])
		fighter.free()


func test_attack_frame_follows_the_phase() -> void:
	await _setup_game()
	var runner := _player.combat.runner
	var frames := load("res://resources/player/rei_frames.tres") as SpriteFrames
	_input.play(func(tick: int, frame: InputFrame) -> void:
		if tick == 1:
			frame.pressed = InputFrame.Btn.HEAVY)
	var seen: Dictionary[int, bool] = {}
	for i in 60:
		await get_tree().physics_frame
		if runner.phase == AttackRunner.Phase.NONE:
			continue
		var total := frames.get_frame_count(runner.attack.animation)
		var index := runner.get_frame(total)
		_check(index >= 0 and index < total, "кадр %d из %d" % [index, total])
		seen[runner.phase] = true
	_check(seen.size() == 3, "видны не все фазы удара: %d" % seen.size())


func test_all_sounds_exist() -> void:
	for sound in SoundBank.VOLUMES:
		_check(ResourceLoader.exists(SoundBank.FOLDER + sound + ".wav"), "нет звука %s" % sound)


## Каждый звук, который просит код, должен быть в списке, иначе игра упадёт.
func test_requested_sounds_are_listed() -> void:
	var pattern := RegEx.create_from_string("sound_requested\\.emit\\(&\"(\\w+)\"")
	var found := 0
	for folder: String in ["world/objects", "enemies", "combat", "ui"]:
		var path := "res://scripts/%s/" % folder
		for file in DirAccess.get_files_at(path):
			if file.ends_with(".gd"):
				for result in pattern.search_all(FileAccess.get_file_as_string(path + file)):
					found += 1
					_check(SoundBank.VOLUMES.has(StringName(result.get_string(1))), "%s: %s" % [file, result.get_string(1)])
	_check(found >= 8, "найдено всего %d звуков" % found)


func test_music_loops_and_every_region_has_it() -> void:
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	for region in world.regions:
		_check(region.music != null, "нет музыки: %s" % region.id)
	for file in ResourceLoader.list_directory("res://assets/audio/music"):
		var music := load("res://assets/audio/music/" + file) as AudioStreamOggVorbis
		_check(music.loop, "%s не повторяется" % file)


func test_music_follows_rooms_and_boss() -> void:
	var manager := await _setup_game(true)
	var music := manager.get_node("../MusicPlayer") as MusicPlayer
	_check(_song(music) == "dojo", "в додзё играет %s" % _song(music))
	await manager.change_room(&"village_gate", &"west")
	_check(_song(music) == "village", "в деревне играет %s" % _song(music))
	await manager.change_room(&"old_well", _any_exit(manager, &"old_well"))
	_check(_song(music) == "cave", "в колодце играет %s" % _song(music))
	await manager.change_room(&"guardian_arena", &"east")
	CombatEvents.boss_woke.emit(null)
	_check(_song(music) == "boss", "в бою играет %s" % _song(music))
	await manager.change_room(&"shrine_path", _any_exit(manager, &"shrine_path"))
	_check(_song(music) == "village", "после арены играет %s" % _song(music))


func test_music_volume_is_saved() -> void:
	var settings := GameSettings.get_current()
	settings.music_volume = 0.0
	settings.save()
	GameSettings._current = null
	var bus := AudioServer.get_bus_index(&"Music")
	_check(bus > 0, "нет шины Music")
	_check(is_zero_approx(GameSettings.get_current().music_volume), "громкость не сохранилась")
	_check(AudioServer.is_bus_mute(bus), "музыка не выключилась")
	GameSettings.get_current().music_volume = 0.8
	GameSettings.get_current().save()
	_check(not AudioServer.is_bus_mute(bus), "музыка не включилась")


## Украшения не должны ни добавлять стены, ни менять рисунок комнаты.
func test_decor_never_collides() -> void:
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	for data in world.rooms:
		var room := (load(data.scene_path) as PackedScene).instantiate()
		var tiles := room.get_node("Tiles") as TileMapLayer
		var before := tiles.get_used_cells().size()
		RoomDresser.dress(room as Room)
		_check(tiles.get_used_cells().size() == before, "%s: изменились стены" % data.id)
		_check(tiles.get_child_count() == 3, "%s: нет украшений" % data.id)
		for layer: TileMapLayer in tiles.get_children():
			_check(not layer.collision_enabled, "%s: украшение с коллизией" % data.id)
			_check(layer.name == &"Front" or layer.get_used_cells().size() > 0, "%s: пустой слой" % data.id)
			for cell in layer.get_used_cells():
				var source := layer.tile_set.get_source(0) as TileSetAtlasSource
				_check(source.has_tile(layer.get_cell_atlas_coords(cell)), "%s: нет плитки %s" % [data.id, layer.get_cell_atlas_coords(cell)])
		room.free()


func _song(music: MusicPlayer) -> String:
	return music.current.resource_path.get_file().get_basename() if music.current != null else "тишина"


func _any_exit(manager: RoomManager, room_id: StringName) -> StringName:
	var link := manager.world.get_links(room_id)[0]
	return link.exit_a if link.room_a == room_id else link.exit_b


## У каждого бойца есть подробный лист с теми же анимациями, и подмена обратима.
func test_fine_art_matches_plain() -> void:
	var was := FineArt.is_on
	var checked := 0
	for folder: String in ["res://resources/player/", "res://resources/enemies/"]:
		for file in ResourceLoader.list_directory(folder):
			if not file.ends_with("_frames.tres"):
				continue
			checked += 1
			FineArt.set_enabled(false)
			var frames := (load(folder + file) as SpriteFrames)
			var plain := frames.get_frame_texture(&"idle", 0) as AtlasTexture
			var before := [plain.atlas, plain.region, plain.margin, plain.get_size()]
			FineArt.set_enabled(true)
			FineArt.refine(frames)
			_check(plain.atlas != before[0], "%s: нет подробного листа" % file)
			_check(plain.get_size() == before[3], "%s: размер кадра изменился" % file)
			if plain.atlas != before[0]:
				var sheet := load(FineArt.FOLDER + file.replace("_frames", "")) as FineSheet
				for animation in frames.get_animation_names():
					_check(sheet.cells[animation].size() == frames.get_frame_count(animation) * 6, "%s: другое число кадров %s" % [file, animation])
			FineArt.set_enabled(false)
			_check([plain.atlas, plain.region, plain.margin, plain.get_size()] == before, "%s: обычный вид не вернулся" % file)
	_check(checked >= 32, "проверено листов: %d" % checked)
	FineArt.set_enabled(was)


## Подробный предмет ровно вдвое больше обычного, а в игре занимает то же место.
func test_fine_props_match_plain() -> void:
	var was := FineArt.is_on
	FineArt.set_enabled(false)
	var sheet := load(FineArt.PROPS) as FineProps
	_check(sheet.cells.size() >= 70, "подробных предметов: %d" % sheet.cells.size())
	var inside := Rect2i(Vector2i.ZERO, sheet.image.get_size())
	for folder: String in ["res://assets/props/", "res://assets/objects/"]:
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".png"):
				_check(sheet.cells.has(folder + file), "%s: нет подробной картинки" % file)
	for path in sheet.cells:
		var plain := load(path) as Texture2D
		var size := plain.get_size()
		_check(sheet.cells[path].size == Vector2i(size) * 2 and inside.encloses(sheet.cells[path]), "%s: не тот размер" % path)
	FineArt.set_enabled(true)
	_check((load("res://assets/props/house.png") as Texture2D).get_size() == Vector2(192, 80), "дом изменил размер")
	FineArt.set_enabled(false)
	FineArt.set_enabled(was)


## Под открытым небом камень не висит: столбы ворот с крышей, потолка нет.
func test_stone_does_not_hang_from_the_sky() -> void:
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	var paths: Array[String] = []
	for data in world.rooms:
		paths.append(data.scene_path)
	for file in ResourceLoader.list_directory("res://scenes/coop/rooms"): # главы на двоих
		paths.append("res://scenes/coop/rooms/" + file)
	for path in paths:
		var room: Room = (load(path) as PackedScene).instantiate()
		var background := room.get_node_or_null(^"Background")
		var tiles := room.get_node_or_null(^"Tiles") as TileMapLayer
		var is_open := background != null and not room.has_node(^"Interior") \
				and not background.scene_file_path.get_file().get_basename() in RoomDresser.CLOSED
		if tiles != null and is_open:
			var solid: Dictionary[Vector2i, Vector2i] = {}
			for cell in tiles.get_used_cells():
				var kind := tiles.get_cell_atlas_coords(cell)
				if kind.x >= 0 and kind.x < RoomDresser.SOLID_COLUMNS:
					solid[cell] = kind
			var masonry := Masonry.create(solid, room.size)
			for tower in masonry.get_towers():
				_check(tower.position.y == 1, "%s: над башней должно быть место для крыши" % path.get_file())
				for room_exit in room.get_exits(): # там невидимого потолка нет, башню бы перелезли
					var gap := Rect2(room_exit.position.x - 80.0, -16.0, 160.0, 48.0)
					_check(room_exit.position.y > 0.0 or not gap.intersects(Rect2(tower.position * 16, tower.size * 16)), "%s: башня у выхода наверх" % path.get_file())
			for block in masonry.get_blocks():
				_check(block.position.y > 1 or masonry.get_towers().has(block), "%s: камень свисает с неба" % path.get_file())
			masonry.free()
		room.free()
