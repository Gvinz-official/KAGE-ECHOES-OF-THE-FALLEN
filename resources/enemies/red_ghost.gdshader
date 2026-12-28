shader_type canvas_item;
// Эхо Палача: тот же силуэт, что у Эхо Рэя, но цвета крови.

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float light = dot(pixel.rgb, vec3(0.35, 0.45, 0.2));
	vec3 color = mix(vec3(0.3, 0.03, 0.08), vec3(1.0, 0.72, 0.66), smoothstep(0.04, 0.6, light));
	COLOR = vec4(color, pixel.a * 0.92) * COLOR;
}
