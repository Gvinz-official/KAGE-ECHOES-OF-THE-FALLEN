shader_type canvas_item;
// Эхо и следы рывка: та же картинка, но из холодного света.

uniform vec3 shadow : source_color = vec3(0.05, 0.16, 0.42);
uniform vec3 light : source_color = vec3(0.72, 0.95, 1.0);

void fragment() {
	float brightness = dot(COLOR.rgb, vec3(0.35, 0.45, 0.2));
	COLOR.rgb = mix(shadow, light, smoothstep(0.02, 0.6, brightness));
}
