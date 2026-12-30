class_name NetInputSource
extends InputSource
## Команды одного из двух игроков на текущий тик. Свои и чужие приходят
## из NetSession, поэтому на обоих устройствах они одинаковы.

var session: NetSession
var side: int = 0


func next_frame() -> InputFrame:
	return session.get_frame(side)
