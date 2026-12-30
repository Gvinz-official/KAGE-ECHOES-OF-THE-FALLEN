class_name DuelRules
extends RefCounted
## Честный бой двух игроков: серия связывается, но не бесконечна, каждый
## следующий удар в ней слабее, а вечный блок ломается.
## Обычная игра правил не создаёт: там боец после раны просто неуязвим.

## Оглушение раненого — столько тиков плюс hitstop удара.
const STUN := 18
const MAX_HITS := 7 ## столько ударов серии можно получить подряд
## Удар с таким уроном сбивает с ног и заканчивает серию.
const KNOCKDOWN_DAMAGE := 28
const KNOCKDOWN_STUN := 34
const KNOCKDOWN_INVULNERABLE := 62
const FALLOFF := 0.85 ## во сколько раз слабее следующий удар серии
const MAX_DAMAGE := 44 ## больше не отнимет ни один удар
## Сколько тиков после оглушения серия ещё считается той же.
const STRING_GRACE := 8
## Парировали — нападавший открыт столько тиков.
const PARRIED_STUN := 34
const GUARD_MAX := 110.0
const GUARD_PER_TICK := 0.6
const GUARD_PAUSE := 40 ## тиков без ударов, после которых блок крепнет
const GUARD_BREAK_STUN := 52
const GUARD_BREAKER := 1.6 ## канабо стирает блок быстрее

var hits: int = 0
var guard: float = GUARD_MAX

var _string_left: int = 0
var _guard_pause: int = 0


func reset() -> void:
	hits = 0
	guard = GUARD_MAX
	_string_left = 0
	_guard_pause = 0


func tick(is_hurt: bool) -> void:
	_string_left = STRING_GRACE if is_hurt and hits > 0 else maxi(_string_left - 1, 0)
	if _string_left == 0:
		hits = 0
	_guard_pause = maxi(_guard_pause - 1, 0)
	if _guard_pause == 0:
		guard = minf(guard + GUARD_PER_TICK, GUARD_MAX)


## Удар серии прошёл. Возвращает урон с учётом того, какой он по счёту.
func take_damage(hit: HitInfo) -> int:
	var damage := maxi(roundi(mini(hit.damage, MAX_DAMAGE) * pow(FALLOFF, hits)), 1)
	hits += 1
	_string_left = STRING_GRACE
	return damage


## Этот удар закончил серию: дальше боец падает и ненадолго неуязвим.
func is_knockdown(hit: HitInfo) -> bool:
	return hits >= MAX_HITS or hit.attack.damage >= KNOCKDOWN_DAMAGE


func end_string() -> void:
	hits = 0
	_string_left = 0


## Удар пришёлся в блок. true — блок сломан.
func wear_guard(hit: HitInfo) -> bool:
	guard -= hit.attack.poise_damage * (GUARD_BREAKER if hit.attack.breaks_guard else 1.0)
	_guard_pause = GUARD_PAUSE
	if guard > 0.0:
		return false
	guard = GUARD_MAX
	return true
