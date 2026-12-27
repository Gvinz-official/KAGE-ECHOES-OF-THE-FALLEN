class_name Hurtbox
extends Area2D
## Зона, в которую можно попасть. Что делать с ударом, решает владелец:
## он записывает сюда функцию  func(hit: HitInfo) -> HitInfo.Result

var handler: Callable


func receive(hit: HitInfo) -> HitInfo.Result:
	return handler.call(hit) if handler.is_valid() else HitInfo.Result.IGNORED
