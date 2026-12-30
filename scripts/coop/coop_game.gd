class_name CoopGame
extends Node
## Сцена глав на двоих. Каждый игрок видит мир своей камерой, а ход главы
## (CoopRun) на обоих устройствах одинаков — за этим следит NetSession.

var my_side: int = 0

var _simulation := NetSimulation.new()

@onready var run: CoopRun = $Run
@onready var _camera: RoomCamera = $RoomCamera
@onready var _hud: PlayerHud = $UI/PlayerHud
@onready var _coop_hud: CoopHud = $UI/CoopHud
@onready var _touch: TouchControls = $UI/TouchControls
@onready var _screen: NetScreen = $UI/NetScreen
@onready var _fader: ColorRect = $FadeLayer/Shade
@onready var _music: MusicPlayer = $MusicPlayer
@onready var _sounds: GameSounds = $GameSounds


func _ready() -> void:
	run.room_opened.connect(_on_room_opened)
	run.finished.connect(_on_finished)
	CombatEvents.boss_woke.connect(_on_boss_woke)
	_simulation.base = self
	_simulation.get_roots = _get_roots
	_simulation.get_extra = func() -> Array: return [run.phase, run.ticks_left, run.room_index, run.line]
	_simulation.prepare = func(extra: Array) -> void:
		if run.room == null or run.room_index != extra[2]:
			run.open_room(extra[2])
	if LanSetup.playing != null and is_instance_valid(LanLink.current) and LanLink.current.is_joined:
		_start_by_net(LanSetup.playing)


func _start_by_net(setup: LanSetup) -> void:
	var session := _screen.open(_simulation)
	for side in 2:
		var source := NetInputSource.new()
		source.session = session
		source.side = side
		run.players[side].add_child(source)
		run.players[side].input_source = source
	start(CoopChapter.find(setup.chapter), setup.weapons, LanLink.current.get_side())


## Без сети главу запускают только тесты.
func start(chapter: CoopChapter, weapons: Array[StringName], side: int) -> void:
	my_side = side
	_camera.target = run.players[side]
	_hud.player = run.players[side]
	_coop_hud.my_side = side
	_music.play(chapter.music, 0.8)
	run.start(chapter, weapons)


func _get_roots() -> Array[Node]:
	var roots: Array[Node] = [run]
	if run.room != null:
		roots.append(run.room)
	for player in run.players:
		roots.append(player)
		if player.echo.echo.is_inside_tree():
			roots.append(player.echo.echo)
	return roots


func _on_room_opened(room: Room) -> void:
	_camera.set_room_bounds(Rect2(Vector2.ZERO, room.size))
	_sounds.is_floor_wooden = false
	if _music.current != run.chapter.music:
		_music.play(run.chapter.music, 0.8)


func _on_boss_woke(boss: Enemy) -> void:
	if boss != null and boss.data.music != null:
		_music.play(boss.data.music, 0.4)
	else:
		_music.play(preload("res://assets/audio/music/boss.ogg"), 0.4)


func _on_finished() -> void:
	CoopChapter.mark_done(run.chapter.id)
	_touch.release_all()
	_touch.hide()
	if _screen.session != null:
		_screen.show_result(tr("Глава пройдена"), tr(run.chapter.title), Color(1.0, 0.86, 0.5))


func _process(_delta: float) -> void:
	_fader.color.a = run.get_shade()
	var is_playing := run.phase == CoopRun.Phase.PLAY or run.phase == CoopRun.Phase.LOST
	_hud.visible = is_playing
	_coop_hud.is_playing = is_playing


## Камера прыгает на место, пока экран ещё чёрный.
func _physics_process(_delta: float) -> void:
	if run.phase == CoopRun.Phase.LOADING and run.ticks_left < 6:
		_camera.snap_to_target()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"map") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _screen.session != null:
			_screen.go_back()


func _notification(what: int) -> void:
	if not is_node_ready() or not is_instance_valid(_screen) or not is_instance_valid(_screen.session):
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_screen.go_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED and _screen.session.is_running:
		_screen.session.set_hold(true)
