class_name NetSimulation
extends RefCounted
## Всё, что считается по тикам: сводка для сверки и полный слепок.
##
## Слепок собирается сам: у узлов с кодом берутся все их переменные, поэтому
## новому врагу или боссу отдельный код для сети не нужен.

const NODE_KEY := "$n"
const RESOURCE_KEY := "$r"
const OBJECT_KEY := "$o"
const SKIP := "$skip"
## Это только картинки и свет: на бой они не влияют.
const SKIPPED: Array[StringName] = [&"Background", &"Decor", &"Tiles", &"Lid", &"Visual", &"SlashVisual",
	&"Feedback", &"Label", &"RoomLight", &"Supports"]
## Папки комнаты: своего кода нет, но внутри враги и предметы.
const FOLDERS: Array[StringName] = [&"Enemies", &"Objects"]
const CLOSE := 2.0 ## пикселей: такая разница в сводке ещё не расхождение

## Узел, от которого считаются пути. Все корни лежат под ним.
var base: Node
## Что сохранять: func() -> Array[Node]
var get_roots: Callable
## Дополнение к сводке: func() -> Array целых чисел
var get_extra: Callable
## Вызывается перед загрузкой: func(extra: Array). Например, сменить комнату.
var prepare: Callable


func get_digest() -> Array:
	var numbers: PackedInt32Array = []
	var points: PackedVector2Array = []
	if get_extra.is_valid():
		numbers.append_array(PackedInt32Array(get_extra.call()))
	for root: Node in get_roots.call():
		_add_to_digest(root, numbers, points)
	return [numbers, points]


func _add_to_digest(node: Node, numbers: PackedInt32Array, points: PackedVector2Array) -> void:
	var fighter := node as Fighter
	var enemy := node as Enemy
	if fighter != null:
		if fighter is Echo and not (fighter as Echo).is_present():
			numbers.append(-1)
			return
		numbers.append_array([fighter.health.current, fighter.combat.state])
		points.append(fighter.global_position)
	elif enemy != null:
		numbers.append_array([enemy.health.current, enemy.state])
		points.append(enemy.global_position)
	else:
		for child in node.get_children():
			if child is CharacterBody2D or child.name == &"Enemies":
				_add_to_digest(child, numbers, points)


static func is_close(one: Array, two: Array) -> bool:
	if one.size() != 2 or two.size() != 2 or one[0] != two[0] or one[1].size() != two[1].size():
		return false
	for i in (one[1] as PackedVector2Array).size():
		if (one[1][i] as Vector2).distance_to(two[1][i]) > CLOSE:
			return false
	return true


# --- Слепок -----------------------------------------------------------------

func save() -> Dictionary:
	var nodes := {}
	for root: Node in get_roots.call():
		nodes[str(base.get_path_to(root))] = _save_node(root)
	return {"extra": get_extra.call() if get_extra.is_valid() else [], "nodes": nodes}


func load(data: Dictionary) -> void:
	if prepare.is_valid():
		prepare.call(data.extra)
	# Сначала появляются все узлы, потом в них кладутся значения:
	# иначе ссылка на ещё не созданный узел потерялась бы.
	for path: String in data.nodes:
		var root := base.get_node_or_null(path)
		if root != null:
			_match_children(root, data.nodes[path])
	for path: String in data.nodes:
		var root := base.get_node_or_null(path)
		if root != null:
			_load_node(root, data.nodes[path])


func _save_node(node: Node) -> Dictionary:
	var data := {"vars": _save_variables(node), "active": node.is_physics_processing(), "mode": node.process_mode}
	if not node.scene_file_path.is_empty():
		data.scene = node.scene_file_path
	var place := node as Node2D
	if place != null:
		data.at = place.position
		data.shown = place.visible
	var body := node as CharacterBody2D
	if body != null:
		data.speed = body.velocity
		data.floor = body.is_on_floor()
	var shape := node as CollisionShape2D
	if shape != null:
		data.off = shape.disabled
	var children := {}
	for child in node.get_children():
		if _is_important(child):
			children[str(child.name)] = _save_node(child)
	data.children = children
	return data


func _is_important(node: Node) -> bool:
	return not node.name in SKIPPED and not node.is_queued_for_deletion() \
		and (node.name in FOLDERS or node.get_script() != null or node is CollisionShape2D or node is CollisionObject2D) \
		and (not node is InputSource or node is EchoInputSource) \
		and not node is EnemyVisual


## Созданные в бою узлы (волны, снаряды) на двух устройствах зовутся по-разному.
static func _is_born_in_fight(node_name: String) -> bool:
	return node_name.begins_with("@") or node_name.begins_with("Net")


func _match_children(node: Node, data: Dictionary) -> void:
	var wanted: Dictionary = data.children
	for child in node.get_children():
		if not _is_important(child) or child.scene_file_path.is_empty():
			continue
		if _is_born_in_fight(child.name) or not wanted.has(str(child.name)):
			node.remove_child(child)
			child.queue_free()
	for child_name: String in wanted.keys():
		var child_data: Dictionary = wanted[child_name]
		var child := node.get_node_or_null(NodePath(child_name)) if not _is_born_in_fight(child_name) else null
		if child == null and child_data.has("scene"):
			child = (load_resource(child_data.scene) as PackedScene).instantiate()
			# Имя с «@» задать нельзя, поэтому новое запоминается в слепке.
			child.name = "Net" + child_name.validate_node_name().replace("@", "_") \
				if _is_born_in_fight(child_name) else child_name
			var place := child as Node2D
			if place != null:
				place.position = child_data.at
			_load_exports(child, child_data.vars)
			node.add_child(child)
			child_data.made = child.get_path()
		if child != null:
			_match_children(child, child_data)


func _load_node(node: Node, data: Dictionary) -> void:
	node.process_mode = data.mode
	_load_variables(node, data.vars)
	var place := node as Node2D
	if place != null:
		place.position = data.at
		place.visible = data.shown
	var body := node as CharacterBody2D
	if body != null:
		if data.floor: # «стою на полу» нельзя присвоить, можно только встать
			body.velocity = Vector2(0.0, 30.0)
			body.move_and_slide()
			body.position = data.at
		elif body.is_on_floor(): # и так же нельзя «оторваться», не двинувшись
			body.velocity = Vector2(0.0, -30.0)
			body.move_and_slide()
			body.position = data.at
		body.velocity = data.speed
	var shape := node as CollisionShape2D
	if shape != null:
		shape.disabled = data.off
	for child_name: String in data.children:
		var child_data: Dictionary = data.children[child_name]
		var child := node.get_node_or_null(child_data.made if child_data.has("made") else NodePath(child_name))
		if child != null:
			_load_node(child, child_data)
	node.set_physics_process(data.active)


static func load_resource(path: String) -> Resource:
	return ResourceLoader.load(path) if path.begins_with("res://") else null


func _save_variables(object: Object) -> Dictionary:
	var result := {}
	for property in object.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value: Variant = _encode(object.get(property.name))
			if not value is String or value != SKIP:
				result[property.name] = value
	return result


## Снаряду нужны его данные ещё до _ready.
func _load_exports(object: Object, data: Dictionary) -> void:
	for property in object.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and data.has(property.name) \
				and property.type != TYPE_OBJECT and property.type != TYPE_ARRAY and property.type != TYPE_DICTIONARY:
			object.set(property.name, data[property.name])


func _load_variables(object: Object, data: Dictionary) -> void:
	for property_name: String in data:
		var now: Variant = object.get(property_name)
		var value: Variant = _decode(data[property_name], now)
		if value is String and value == SKIP:
			continue
		if typeof(now) != typeof(value) or now != value:
			object.set(property_name, value)


func _encode(value: Variant) -> Variant:
	match typeof(value):
		TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return SKIP
		TYPE_OBJECT:
			return _encode_object(value)
		TYPE_ARRAY:
			var list := []
			for item: Variant in value:
				var encoded: Variant = _encode(item)
				if encoded is String and encoded == SKIP:
					return SKIP
				list.append(encoded)
			return list
		TYPE_DICTIONARY:
			var result := {}
			for key: Variant in value:
				if key is Object:
					return SKIP
				var encoded: Variant = _encode(value[key])
				if encoded is String and encoded == SKIP:
					return SKIP
				result[key] = encoded
			return result
	return value


func _encode_object(object: Variant) -> Variant:
	if object == null or not is_instance_valid(object):
		return null
	var node := object as Node
	if node != null:
		return {NODE_KEY: str(base.get_path_to(node))} if node.is_inside_tree() and base.is_ancestor_of(node) else SKIP
	var resource := object as Resource
	if resource != null:
		return {RESOURCE_KEY: resource.resource_path} \
			if not resource.resource_path.is_empty() and not "::" in resource.resource_path else SKIP
	var script := (object as Object).get_script() as Script
	if object is RefCounted and script != null and script.resource_path.begins_with("res://"):
		return {OBJECT_KEY: script.resource_path, "vars": _save_variables(object)}
	return SKIP


func _decode(value: Variant, now: Variant) -> Variant:
	if value is Dictionary:
		if value.has(NODE_KEY):
			var node := base.get_node_or_null(NodePath(value[NODE_KEY]))
			return node if node != null else SKIP
		if value.has(RESOURCE_KEY):
			return load_resource(value[RESOURCE_KEY])
		if value.has(OBJECT_KEY):
			return _decode_object(value, now)
		var result: Dictionary = (now as Dictionary).duplicate() if now is Dictionary else {}
		result.clear()
		for key: Variant in value:
			result[key] = _decode(value[key], null)
		return result
	if value is Array:
		var list: Array = (now as Array).duplicate() if now is Array else []
		list.clear()
		for item: Variant in value:
			var decoded: Variant = _decode(item, null)
			if decoded is String and decoded == SKIP:
				return SKIP
			list.append(decoded)
		return list
	return value


func _decode_object(value: Dictionary, now: Variant) -> Variant:
	var script := load_resource(value[OBJECT_KEY]) as Script
	if script == null:
		return SKIP
	var object: Object = now if now is Object and is_instance_valid(now) and now.get_script() == script else script.new()
	_load_variables(object, value.vars)
	return object
