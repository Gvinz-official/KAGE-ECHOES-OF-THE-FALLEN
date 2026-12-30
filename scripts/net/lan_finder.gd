class_name LanFinder
extends Node
## Ищет игры в своей сети: ищущий спрашивает «кто здесь?», создавший отвечает.
## Не нашлось — адрес можно ввести руками, он написан на экране создавшего.

signal changed

const PORT := 47810
const QUESTION := "KAGE?"
const ANSWER := "KAGE!"
const ASK_SECONDS := 1.0
const FORGET_SECONDS := 4.0
## Некоторые роутеры не пропускают широкие рассылки. Тогда спрашиваем
## каждый адрес сети отдельно, понемногу за кадр.
const SWEEP_PER_FRAME := 8

class Game:
	var address: String
	var port: int
	var version: String
	var title: String
	var mode: LanSetup.Mode
	var age: float = 0.0

var games: Array[Game] = []
## Во что играет создавший: видно в списке.
var mode: LanSetup.Mode = LanSetup.Mode.CHAPTERS

var _socket: PacketPeerUDP
var _is_answering: bool = false
var _port: int = 0
var _title: String = ""
var _ask_left: float = 0.0
var _sweep: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Отвечать тем, кто ищет.
func announce(game_port: int, title: String, game_mode: LanSetup.Mode = LanSetup.Mode.CHAPTERS) -> void:
	stop()
	mode = game_mode
	_port = game_port
	_title = title
	_socket = PacketPeerUDP.new()
	_socket.set_broadcast_enabled(true) # на Android без этого рассылки не слышны
	_is_answering = _socket.bind(PORT) == OK
	if not _is_answering:
		_socket = null


func search() -> void:
	stop()
	_socket = PacketPeerUDP.new()
	_socket.set_broadcast_enabled(true)
	if _socket.bind(0) != OK:
		_socket = null
		return
	_ask_left = 0.0
	for address in get_addresses():
		var network := address.substr(0, address.rfind(".") + 1)
		for i in range(1, 255):
			_sweep.append(network + str(i))


func stop() -> void:
	if _socket != null:
		_socket.close()
	_socket = null
	_is_answering = false
	_sweep.clear()
	games.clear()


## Адреса этого устройства в домашней сети: их видно второму игроку.
static func get_addresses() -> PackedStringArray:
	var result: PackedStringArray = []
	for address in IP.get_local_addresses():
		var parts := address.split(".")
		if parts.size() != 4:
			continue
		var second := int(parts[1])
		if parts[0] == "192" and second == 168 or parts[0] == "10" \
				or parts[0] == "172" and second >= 16 and second < 32:
			result.append(address)
	# 192.168 — почти всегда Wi-Fi, остальное бывает служебным.
	var sorted := Array(result)
	sorted.sort_custom(func(a: String, b: String) -> bool:
		return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return PackedStringArray(sorted)


func _process(delta: float) -> void:
	if _socket == null:
		return
	while _socket.get_available_packet_count() > 0:
		var text := _socket.get_packet().get_string_from_utf8()
		_hear(text, _socket.get_packet_ip(), _socket.get_packet_port())
	if _is_answering:
		return
	_ask_left -= delta
	if _ask_left <= 0.0:
		_ask_left = ASK_SECONDS
		_ask("255.255.255.255")
		_ask("127.0.0.1") # две игры на одном компьютере
		for address in get_addresses():
			_ask(address.substr(0, address.rfind(".") + 1) + "255")
	for i in mini(SWEEP_PER_FRAME, _sweep.size()):
		_ask(_sweep[_sweep.size() - 1])
		_sweep.remove_at(_sweep.size() - 1)
	var before := games.size()
	for game in games:
		game.age += delta
	games.assign(games.filter(func(game: Game) -> bool: return game.age < FORGET_SECONDS))
	if games.size() != before:
		changed.emit()


func _ask(address: String) -> void:
	_socket.set_dest_address(address, PORT)
	_socket.put_packet(QUESTION.to_utf8_buffer())


func _hear(text: String, address: String, from_port: int) -> void:
	if _is_answering:
		if text == QUESTION:
			_socket.set_dest_address(address, from_port)
			_socket.put_packet("|".join([ANSWER, str(_port), LanLink.get_version(), _title, str(mode)]).to_utf8_buffer())
		return
	var parts := text.split("|")
	if parts.size() != 5 or parts[0] != ANSWER or not parts[1].is_valid_int() or not parts[4].is_valid_int():
		return
	var found_mode := clampi(int(parts[4]), 0, LanSetup.Mode.size() - 1) as LanSetup.Mode
	for game in games:
		# Один и тот же компьютер отвечает и на свой общий, и на внутренний адрес.
		if game.port == int(parts[1]) and (game.address == address or game.title == parts[3]):
			game.age = 0.0
			if game.mode != found_mode:
				game.mode = found_mode
				changed.emit()
			return
	var found := Game.new()
	found.address = address
	found.port = int(parts[1])
	found.version = parts[2]
	found.title = parts[3]
	found.mode = found_mode
	games.append(found)
	changed.emit()


func _exit_tree() -> void:
	stop()
