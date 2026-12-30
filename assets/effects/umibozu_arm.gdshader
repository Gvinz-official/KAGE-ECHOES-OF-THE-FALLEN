shader_type canvas_item;
// Рука Умибодзу: струя бежит от плеча к ладони.
void fragment() {
	COLOR = texture(TEXTURE, vec2(fract(UV.x - TIME * 0.9), clamp(UV.y, 0.02, 0.98)));
}
