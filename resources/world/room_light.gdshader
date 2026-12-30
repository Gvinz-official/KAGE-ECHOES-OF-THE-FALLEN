shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// Карта света комнаты: rgb — свет ламп, alpha — темнота.
// Мелкая сетка точек вместо гладкого перехода, чтобы свет был пиксельным.

varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 light = texture(TEXTURE, UV);
	vec2 dot_pos = mod(floor(spot), 2.0);
	float grain = (dot_pos.x * 0.5 + abs(dot_pos.x - dot_pos.y) * 0.25 - 0.375) / 48.0;
	COLOR = vec4(max(floor((light.rgb + grain) * 48.0 + 0.5) / 48.0, 0.0), clamp(floor((light.a + grain) * 48.0 + 0.5) / 48.0, 0.0, 1.0));
}
