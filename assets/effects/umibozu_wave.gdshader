shader_type canvas_item;
// Вода Умибодзу: волна колышется тем сильнее, чем ниже от лица, по ней стекают блики.
// Только вид: на бой не влияет.
uniform vec2 size = vec2(280.0, 384.0);
uniform float calm_y = 170.0; // выше этой строки картинка почти не качается: там лицо
uniform float fade : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 at = floor(UV * size);
	float loose = 0.25 + clamp((at.y - calm_y) / 90.0, 0.0, 1.0);
	float shift = floor(sin(at.y * 0.055 - TIME * 1.7) * 3.0 * loose + 0.5);
	vec2 uv = UV + vec2(shift / size.x, 0.0);
	vec4 color = texture(TEXTURE, uv);
	if (uv.x < 0.0 || uv.x > 1.0) {
		color.a = 0.0;
	}
	// капли света бегут вниз по тёмной воде, но не по провалу под капюшоном
	float column = floor(at.x / 2.0);
	float seed = fract(sin(column * 12.9898) * 43758.5453);
	float run = fract(at.y / 150.0 - TIME * (0.22 + seed * 0.3) + seed * 7.0);
	float light = dot(color.rgb, vec3(0.3, 0.5, 0.2));
	if (seed > 0.72 && run > 0.93 && light > 0.09 && light < 0.5) {
		color.rgb = mix(color.rgb, vec3(0.62, 0.86, 0.88), (run - 0.93) * 9.0);
	}
	COLOR = vec4(color.rgb, color.a * (1.0 - fade));
}
