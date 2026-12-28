class_name Haptics
extends Node
## Короткая вибрация телефона на важные попадания.

const HURT_MS := 70
const PARRY_MS := 40
const BLOCK_MS := 20
const HEAVY_MS := 25
const IMPACT_MS := 45


func _ready() -> void:
	CombatEvents.attack_connected.connect(_on_attack_connected)
	CombatEvents.impact.connect(func(_point: Vector2, _strength: float) -> void: _vibrate(IMPACT_MS))


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result, _point: Vector2) -> void:
	_vibrate(get_duration(hit, result))


## 0 — не вибрировать. Лёгкие удары молчат, иначе телефон дрожит без остановки.
static func get_duration(hit: HitInfo, result: HitInfo.Result) -> int:
	if hit.attacker is Fighter:
		var is_heavy := hit.attack.damage >= CombatEffects.HEAVY_DAMAGE
		return HEAVY_MS if hit.attacker is Player and is_heavy and result == HitInfo.Result.HIT else 0
	match result:
		HitInfo.Result.PARRIED: return PARRY_MS
		HitInfo.Result.BLOCKED: return BLOCK_MS
		HitInfo.Result.HIT: return HURT_MS
	return 0


func _vibrate(milliseconds: int) -> void:
	if milliseconds > 0 and GameSettings.get_current().vibration:
		Input.vibrate_handheld(milliseconds)
