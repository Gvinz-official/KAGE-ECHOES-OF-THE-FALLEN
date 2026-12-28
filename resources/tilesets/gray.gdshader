shader_type canvas_item;
// Мир без цвета: зал Палача.

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float light = dot(pixel.rgb, vec3(0.45, 0.4, 0.15));
	COLOR = vec4(vec3(0.94, 0.94, 1.0) * light * 1.15, pixel.a);
}
