class_name WeaponRack
extends UpPrompt
## Стойка в додзё: на ней лежит всё найденное оружие, кроме того, что в руках.
## «Вверх» открывает выбор.

const HOOKS := 4
const RACK := preload("res://assets/objects/weapon_rack.png")

## Держим оружие у себя: картинку, которую никто не держит, Godot выгрузит,
## и вместо неё будет белый прямоугольник.
var _weapons: Array[WeaponData] = []


func _ready() -> void:
	super()
	for id in WeaponArsenal.ORDER:
		_weapons.append(WeaponData.find(id))
	_room.state.weapon_changed.connect(queue_redraw)


func _use() -> void:
	_room.weapons_requested.emit()


func _draw() -> void:
	draw_texture(RACK, Vector2(-26, -44))
	var free := _weapons.filter(func(weapon: WeaponData) -> bool:
		return weapon.id in _room.state.weapons and weapon.id != _room.state.weapon)
	# На стойке четыре крюка: видны последние находки, остальное лежит внизу.
	for i in mini(free.size(), HOOKS):
		var icon: Texture2D = free[free.size() - 1 - i].icon
		draw_texture(icon, Vector2(0, -38 + i * 9) - (icon.get_size() * 0.5).floor())
