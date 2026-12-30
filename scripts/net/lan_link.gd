class_name LanLink
extends Node
## Связь двух устройств в одной сети Wi-Fi. Один создаёт игру, второй входит.
## Только передаёт сообщения; что с ними делать, решают LanLobby и NetSession.
##
## Живёт в корне дерева, поэтому переживает смену сцен.

signal joined ## второй игрок на связи, версии совпали
signal lost(reason: String)
signal received(kind: Kind, data: Variant)

enum Kind { HELLO, SETUP, CHOICE, START, READY, INPUT, HOLD, DIGEST, STATE_REQUEST, STATE, LEAVE }

const PORT := 47800
const PORT_TRIES := 4 ## на одном компьютере могут создать несколько игр
const CONNECT_SECONDS := 6.0
## Через сколько секунд молчания считать связь потерянной.
const SILENCE_SECONDS := 8.0

static var current: LanLink

var is_host: bool = false
var is_joined: bool = false
## Второй уже загрузил игру и ждёт первого тика.
var is_partner_ready: bool = false
var port: int = PORT
## Для проверок: доля потерянных пакетов с командами.
var fake_loss: float = 0.0

var _peer: ENetMultiplayerPeer
var _partner: int = 0
## Когда перестать ждать ответа. По часам, а не по кадрам: на медленном устройстве кадры реже.
var _wait_until: int = 0


static func open(tree: SceneTree) -> LanLink:
	if current == null or not is_instance_valid(current):
		current = LanLink.new()
		current.name = "LanLink"
		current.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(current)
	return current


## Кто я в игре: 0 — создал игру, 1 — вошёл.
func get_side() -> int:
	return 0 if is_host else 1


func host() -> Error:
	close()
	is_host = true
	for i in PORT_TRIES:
		var peer := ENetMultiplayerPeer.new()
		var error := peer.create_server(PORT + i, 1)
		if error == OK:
			port = PORT + i
			_use(peer)
			return OK
	return ERR_CANT_CREATE


func join(address: String, at_port: int = PORT) -> Error:
	close()
	is_host = false
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, at_port)
	if error == OK:
		_wait_until = Time.get_ticks_msec() + int(CONNECT_SECONDS * 1000.0)
		_use(peer)
	return error


func is_open() -> bool:
	return _peer != null


func close() -> void:
	if _peer == null:
		return
	if is_joined:
		send(Kind.LEAVE, null)
		_peer.host.flush()
	_peer.close()
	_peer = null
	_partner = 0
	is_joined = false
	_wait_until = 0


## is_sure — дойдёт обязательно и по порядку. Команды шлются без этого:
## потерянный пакет всё равно повторится в следующем.
func send(kind: Kind, data: Variant, is_sure: bool = true) -> void:
	if _peer == null or _partner == 0:
		return
	if not is_sure and fake_loss > 0.0 and randf() < fake_loss:
		return
	if kind == Kind.START:
		is_partner_ready = false
	var packet := PackedByteArray([kind])
	packet.append_array(var_to_bytes(data))
	_peer.set_target_peer(_partner)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if is_sure \
		else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_peer.put_packet(packet)
	if not is_sure:
		_peer.host.flush() # команды ждать конца кадра не должны


func poll() -> void:
	if _peer == null:
		return
	_peer.poll()
	while _peer != null and _peer.get_available_packet_count() > 0:
		var packet := _peer.get_packet()
		if packet.size() < 2 or packet[0] >= Kind.size():
			continue
		_receive(packet[0] as Kind, bytes_to_var(packet.slice(1)))
	if _peer != null and not is_host \
			and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_drop("Связь потеряна")


func _process(_delta: float) -> void:
	poll()
	if _wait_until > 0 and Time.get_ticks_msec() > _wait_until:
		_wait_until = 0
		if not is_joined:
			_drop("Игра не отвечает. Проверьте, что оба в одной сети Wi-Fi")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close()


func _use(peer: ENetMultiplayerPeer) -> void:
	_peer = peer
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(func(_id: int) -> void: _on_partner_gone())


func _on_peer_connected(id: int) -> void:
	if _partner != 0:
		return
	_partner = id
	var milliseconds := int(SILENCE_SECONDS * 1000.0)
	var partner := _peer.get_peer(id)
	if partner != null:
		partner.set_timeout(0, milliseconds / 2, milliseconds)
	send(Kind.HELLO, get_version())


## Разные версии игры считают бой по-разному, вместе им нельзя.
static func get_version() -> String:
	return ProjectSettings.get_setting("application/config/version", "")


func _receive(kind: Kind, data: Variant) -> void:
	match kind:
		Kind.HELLO:
			if not data is String or data != get_version():
				_drop("У вас разные версии игры. Обновите обе")
				return
			is_joined = true
			_wait_until = 0
			joined.emit()
		Kind.LEAVE:
			_on_partner_gone()
		_:
			if not is_joined:
				return
			if kind == Kind.READY:
				is_partner_ready = true
			elif kind == Kind.START:
				is_partner_ready = false
			received.emit(kind, data)


func _on_partner_gone() -> void:
	is_joined = false
	_drop("Второй игрок вышел")


func _drop(reason: String) -> void:
	# Прощаться уже не с кем, а закрывать связь внутри её же сигнала нельзя.
	is_joined = false
	_partner = 0
	_wait_until = 0
	var peer := _peer
	_peer = null
	if peer != null:
		_finish.call_deferred(peer)
	lost.emit(reason)


func _finish(peer: ENetMultiplayerPeer) -> void:
	peer.close()
