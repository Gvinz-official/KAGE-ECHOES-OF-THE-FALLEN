shader_type canvas_item;
// Оживляет слой фона: верхушки качает ветер, окна и фонари мерцают.
// Всё сдвигается на целые точки, чтобы рисунок оставался пиксельным.

uniform float sway = 0.0; // на сколько точек качаются верхушки
uniform float flicker = 0.0; // насколько тускнеют огни, 0..1
uniform float speed = 1.0;

varying vec4 paint; // оттенок узла

void vertex() {
	paint = COLOR;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 at = UV;
	if (sway > 0.0) {
		float wave = sin(TIME * 0.8 * speed + UV.x * 18.85) + 0.5 * sin(TIME * 1.9 * speed + UV.x * 43.98 + UV.y * 5.0);
		float bend = (1.0 - UV.y) * (1.0 - UV.y);
		at.x = fract(at.x + floor(wave * sway * bend + 0.5) * TEXTURE_PIXEL_SIZE.x);
	}
	vec4 color = texture(TEXTURE, at);
	if (flicker > 0.0) {
		float high = max(color.r, max(color.g, color.b));
		float low = min(color.r, min(color.g, color.b));
		float lamp = smoothstep(0.3, 0.5, high - low) * step(0.4, high);
		vec2 cell = floor(at * size / vec2(26.0, 22.0));
		float seed = fract(sin(dot(cell, vec2(12.99, 78.23))) * 437.58);
		float beat = 0.5 + 0.5 * sin(TIME * speed * (1.0 + seed * 5.0) + seed * 40.0);
		color.rgb *= 1.0 - flicker * lamp * floor(beat * 5.0 + 0.5) / 5.0;
	}
	COLOR = color * paint;
}
