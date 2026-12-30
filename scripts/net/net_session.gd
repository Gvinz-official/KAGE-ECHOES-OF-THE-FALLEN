class_name NetSession
extends Node
## Держит две игры в одном ритме.
##
## Оба устройства считают бой сами и пересылают друг другу только кнопки.
## Тик начинается, когда известны команды обоих; если чужая ещё в пути, игра
## на миг замирает (дерево на паузе). Свои команды исполняются с задержкой
## в несколько тиков: за это время они успевают дойти.
##
## Раз в полсекунды хозяин присылает сводку (кто где и сколько здоровья).
## Не совпала — гость берёт у хозяина полное состояние и доигрывает от него.

signal started
signal hold_changed ## кто-то открыл паузу
signal waiting_changed(is_waiting: bool) ## долго нет вестей от второго
signal corrected ## состояние взято у хозяина

const START_DELAY := 3
const MIN_DELAY := 2
const MAX_DELAY := 9
const DIGEST_EVERY := 30
const TUNE_EVERY := 60
const CORRECTION_PAUSE := 60
const WAITING_TICKS := 40
const MAX_SENT := 90

var link: LanLink
var simulation: NetSimulation
var side: int = 0
var tick: int = 0
var is_running: bool = false
var corrections: int = 0
var stalls: int = 0
## Кто держит паузу.
var holds: Array[bool] = [false, false]
var delay: int = START_DELAY

## Команды каждого по тикам, с самого начала.
var _inputs: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _frames: Array[int] = [0, 0]
var _is_ready: bool = false
var _live := LiveInputSource.new()
## Источник своих команд. В тестах — сценарий.
var local_source: InputSource
var _pressed: int = 0
var _held: int = 0
var _axis := Vector2i.ZERO
var _acknowledged: int = 0 ## сколько моих команд дошло до второго
var _partner_lead: int = 0
var _low_lead: int = 99
var _partner_low_lead: int = 99
var _skip_cooldown: int = 0
var _tune_left: int = TUNE_EVERY
var _waited: int = 0
var _digests: Dictionary[int, Array] = {}
var _host_digests: Dictionary[int, Array] = {}
var _correction_left: int = 0
var _is_state_wanted: bool = false
var _state: Dictionary = {}


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000 # раньше всех: решает, быть ли тику


func _ready() -> void:
	add_child(_live)
	if local_source == null:
		local_source = _live


## Комната загружена, можно играть. Первый тик — когда готовы оба.
func begin(new_link: LanLink, new_simulation: NetSimulation) -> void:
	link = new_link
	simulation = new_simulation
	side = link.get_side()
	for array in _inputs:
		array.clear()
	link.received.connect(_on_received)
	_is_ready = true
	link.send(LanLink.Kind.READY, null)
	get_tree().paused = true
	_try_start()


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false


func get_frame(of_side: int) -> InputFrame:
	return unpack(_frames[of_side])


func set_hold(on: bool) -> void:
	if holds[side] == on:
		return
	holds[side] = on
	link.send(LanLink.Kind.HOLD, on)
	hold_changed.emit()


func is_held() -> bool:
	return holds[0] or holds[1]


static func pack(frame: InputFrame) -> int:
	return frame.pressed | frame.held << 8 | (frame.move_x + 1) << 16 | (frame.move_y + 1) << 18


static func unpack(packed: int) -> InputFrame:
	var frame := InputFrame.new()
	frame.pressed = packed & 0xFF
	frame.held = packed >> 8 & 0xFF
	frame.move_x = clampi((packed >> 16 & 3) - 1, -1, 1)
	frame.move_y = clampi((packed >> 18 & 3) - 1, -1, 1)
	return frame


func _physics_process(_delta: float) -> void:
	if link == null:
		return
	link.poll()
	if not is_running:
		get_tree().paused = true
		return
	_load_waiting_state()
	if is_held():
		# Команды не копятся, поэтому после паузы никто сам не прыгнет.
		_pressed = 0
		_send_inputs()
		_stop(false)
		return
	_collect()
	_send_inputs()
	if side == 0 and _is_state_wanted:
		_is_state_wanted = false
		_send_state()
	var lead := _inputs[1 - side].size() - tick
	_low_lead = mini(_low_lead, lead)
	_tune()
	if lead <= 0 or _should_skip(lead):
		stalls += 1 if lead <= 0 else 0
		_stop(lead <= 0)
		return
	if _waited >= WAITING_TICKS:
		waiting_changed.emit(false)
	_waited = 0
	_advance()


func _stop(is_waiting: bool) -> void:
	get_tree().paused = true
	if not is_waiting:
		return
	_waited += 1
	if _waited == WAITING_TICKS:
		waiting_changed.emit(true)


func _advance() -> void:
	if tick % DIGEST_EVERY == 0:
		_compare()
	for of_side in 2:
		_frames[of_side] = _inputs[of_side][tick]
	tick += 1
	_correction_left = maxi(_correction_left - 1, 0)
	get_tree().paused = false


# --- Команды ----------------------------------------------------------------

func _collect() -> void:
	var frame := local_source.next_frame()
	_pressed |= frame.pressed
	_held = frame.held
	_axis = Vector2i(frame.move_x, frame.move_y)
	var mine := _inputs[side]
	while mine.size() <= tick + delay:
		var next := InputFrame.new()
		if mine.size() >= START_DELAY: # первые тики ещё пусты у обоих
			next.pressed = _pressed
			next.held = _held | _pressed
			next.move_x = _axis.x
			next.move_y = _axis.y
			_pressed = 0
		mine.append(pack(next))
	_inputs[side] = mine


func _send_inputs() -> void:
	var from := _acknowledged
	var to := mini(_inputs[side].size(), from + MAX_SENT)
	link.send(LanLink.Kind.INPUT, [_inputs[1 - side].size(), from, _inputs[side].slice(from, to),
		_inputs[1 - side].size() - tick, _low_lead], false)


func _receive_inputs(data: Array) -> void:
	if data.size() != 5 or not data[2] is PackedInt32Array:
		return
	_acknowledged = clampi(data[0], _acknowledged, _inputs[side].size())
	_partner_lead = data[3]
	_partner_low_lead = data[4]
	var from: int = data[1]
	var frames: PackedInt32Array = data[2]
	var theirs := _inputs[1 - side]
	if from > theirs.size():
		return
	for i in range(theirs.size() - from, frames.size()):
		theirs.append(frames[i])
	_inputs[1 - side] = theirs


## Кто убежал вперёд, тот пропускает тик: иначе он стоял бы и ждал постоянно.
func _should_skip(lead: int) -> bool:
	_skip_cooldown = maxi(_skip_cooldown - 1, 0)
	if _skip_cooldown > 0 or _partner_lead - lead < 3:
		return false
	_skip_cooldown = 15
	return true


## Сеть хуже — задержка больше, сеть хорошая — меньше. Каждый правит свою.
func _tune() -> void:
	_tune_left -= 1
	if _tune_left > 0:
		return
	_tune_left = TUNE_EVERY
	var total := _low_lead + _partner_low_lead
	if total < 2:
		delay = mini(delay + 1, MAX_DELAY)
	elif total > 5:
		delay = maxi(delay - 1, MIN_DELAY)
	_low_lead = 99


# --- Сверка -----------------------------------------------------------------

func _compare() -> void:
	var digest := simulation.get_digest()
	if side == 0:
		link.send(LanLink.Kind.DIGEST, [tick, digest])
		return
	_digests[tick] = digest
	_check_digests()


func _check_digests() -> void:
	for at: int in _host_digests.keys():
		if not _digests.has(at):
			if at < tick - DIGEST_EVERY * 20:
				_host_digests.erase(at)
			continue
		var is_same := NetSimulation.is_close(_digests[at], _host_digests[at])
		_digests.erase(at)
		_host_digests.erase(at)
		if not is_same and _correction_left == 0:
			_correction_left = CORRECTION_PAUSE
			link.send(LanLink.Kind.STATE_REQUEST, null)


func _send_state() -> void:
	var bytes := var_to_bytes(simulation.save())
	link.send(LanLink.Kind.STATE, [tick, bytes.size(), bytes.compress(FileAccess.COMPRESSION_ZSTD)])


func _load_waiting_state() -> void:
	if _state.is_empty() or _inputs[side].size() < _state.tick:
		return
	var bytes: PackedByteArray = (_state.bytes as PackedByteArray).decompress(_state.size, FileAccess.COMPRESSION_ZSTD)
	tick = _state.tick
	_state = {}
	simulation.load(bytes_to_var(bytes))
	_digests.clear()
	_host_digests.clear()
	corrections += 1
	corrected.emit()


func _on_received(kind: LanLink.Kind, data: Variant) -> void:
	match kind:
		LanLink.Kind.READY:
			_try_start()
		LanLink.Kind.INPUT:
			if is_running and data is Array:
				_receive_inputs(data)
		LanLink.Kind.HOLD:
			holds[1 - side] = data == true
			hold_changed.emit()
		LanLink.Kind.DIGEST:
			if data is Array and data.size() == 2 and side == 1:
				_host_digests[int(data[0])] = data[1]
				_check_digests()
		LanLink.Kind.STATE_REQUEST:
			_is_state_wanted = side == 0
		LanLink.Kind.STATE:
			if data is Array and data.size() == 3 and side == 1:
				_state = {"tick": int(data[0]), "size": int(data[1]), "bytes": data[2]}


func _try_start() -> void:
	if not _is_ready or not link.is_partner_ready or is_running:
		return
	is_running = true
	started.emit()
