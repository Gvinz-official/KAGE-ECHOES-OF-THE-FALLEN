class_name LiveInputSource
extends InputSource
## Читает действия Input Map. Сенсорные кнопки нажимают те же самые действия,
## поэтому отдельного кода для клавиатуры, геймпада и тача здесь нет.

const BUTTON_ACTIONS: Dictionary[InputFrame.Btn, StringName] = {
	InputFrame.Btn.JUMP: &"jump",
	InputFrame.Btn.DODGE: &"dodge",
	InputFrame.Btn.LIGHT: &"light_attack",
	InputFrame.Btn.HEAVY: &"heavy_attack",
	InputFrame.Btn.BLOCK: &"block",
	InputFrame.Btn.ECHO: &"echo",
	InputFrame.Btn.RECORD: &"echo_record",
}


func next_frame() -> InputFrame:
	var frame := InputFrame.new()
	frame.move_x = roundi(signf(Input.get_axis(&"move_left", &"move_right")))
	frame.move_y = roundi(signf(Input.get_axis(&"move_up", &"move_down")))
	for button: InputFrame.Btn in BUTTON_ACTIONS:
		var action := BUTTON_ACTIONS[button]
		if Input.is_action_just_pressed(action):
			frame.pressed |= button
		if Input.is_action_pressed(action):
			frame.held |= button
	return frame
