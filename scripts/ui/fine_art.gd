class_name FineArt
extends RefCounted
## Подробные бойцы и предметы: настройка «Подробная графика».
##
## Подменяет картинки внутри общих SpriteFrames, поэтому сцены, анимации и бой
## ничего об этом не знают: кадры те же, размер в игре тот же, точек вдвое больше.
## Экран при этом рисуется в родном разрешении, а не в 640×360.

const FOLDER := "res://assets/characters_fine/"
const PROPS := "res://assets/props_fine/props.tres" ## дома, деревья, фонари и прочие предметы
const META := &"plain_atlas" ## путь обычного листа, пока стоит подробный

static var is_on: bool = false
static var _tree: SceneTree
static var _changed: Array[WeakRef] = []
## Обычные картинки предметов, пока под ними лежат подробные. Держим их, чтобы подмена не пропала.
static var _props: Array[Texture2D] = []


static func set_enabled(on: bool) -> void:
	is_on = on
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	if _tree != tree:
		_tree = tree
		tree.node_added.connect(_on_node_added)
	tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if on else Window.CONTENT_SCALE_MODE_VIEWPORT
	_set_props(on)
	for ref in _changed:
		if ref.get_ref() and not on:
			_restore(ref.get_ref() as SpriteFrames)
	if not on:
		_changed.clear()
	for node in tree.root.find_children("*", "AnimatedSprite2D", true, false):
		_update(node as AnimatedSprite2D)


## Для тех, кто берёт кадры без узла AnimatedSprite2D (воспоминания).
static func refine(frames: SpriteFrames) -> void:
	if not is_on or frames == null or frames.has_meta(META):
		return
	var plain := _get_atlas(frames)
	if plain == null:
		return
	var path := FOLDER + plain.resource_path.get_file().get_basename() + ".tres"
	if not ResourceLoader.exists(path):
		return
	var sheet := load(path) as FineSheet
	var zoom := float(sheet.zoom)
	# Листу говорим, что он вдвое меньше: тогда кадр займёт прежнее место на экране.
	RenderingServer.texture_set_size_override(sheet.texture.get_rid(),
		sheet.texture.get_width() / sheet.zoom, sheet.texture.get_height() / sheet.zoom)
	for animation in frames.get_animation_names():
		for i in frames.get_frame_count(animation):
			var part := frames.get_frame_texture(animation, i) as AtlasTexture
			var cell := sheet.get_cell(animation, i)
			part.set_meta(META, part.region)
			part.atlas = sheet.texture
			part.region = Rect2(cell.position / zoom, cell.size / zoom)
			part.margin = Rect2(sheet.get_offset(animation, i) / zoom, Vector2(sheet.frame_size) - cell.size / zoom)
	frames.set_meta(META, plain.resource_path)
	_changed.append(weakref(frames))


static func _restore(frames: SpriteFrames) -> void:
	var plain := load(frames.get_meta(META) as String) as Texture2D
	for animation in frames.get_animation_names():
		for i in frames.get_frame_count(animation):
			var part := frames.get_frame_texture(animation, i) as AtlasTexture
			part.atlas = plain
			part.region = part.get_meta(META)
			part.margin = Rect2()
			part.remove_meta(META)
	frames.remove_meta(META)


static func _get_atlas(frames: SpriteFrames) -> Texture2D:
	for animation in frames.get_animation_names():
		if frames.get_frame_count(animation) > 0:
			var part := frames.get_frame_texture(animation, 0) as AtlasTexture
			return part.atlas if part else null
	return null


static func _on_node_added(node: Node) -> void:
	var sprite := node as AnimatedSprite2D
	if sprite == null:
		return
	if not sprite.sprite_frames_changed.is_connected(_update):
		sprite.sprite_frames_changed.connect(_update.bind(sprite))
	_update(sprite)


static func _update(sprite: AnimatedSprite2D) -> void:
	refine(sprite.sprite_frames)


## Предметы подменяются прямо в видеопамяти: сцены и код рисуют ту же картинку
## того же размера, но точек в ней вдвое больше.
static func _set_props(on: bool) -> void:
	if on == not _props.is_empty():
		return
	if on:
		var sheet := load(PROPS) as FineProps
		for path in sheet.cells:
			var plain := load(path) as Texture2D
			_put_image(plain, sheet.image.get_region(sheet.cells[path]))
			_props.append(plain)
		return
	for plain in _props:
		var fresh := ResourceLoader.load(plain.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
		_put_image(plain, fresh.get_image())
	_props.clear()


static func _put_image(texture: Texture2D, image: Image) -> void:
	RenderingServer.texture_replace(texture.get_rid(), RenderingServer.texture_2d_create(image))
	RenderingServer.texture_set_size_override(texture.get_rid(), texture.get_width(), texture.get_height())
