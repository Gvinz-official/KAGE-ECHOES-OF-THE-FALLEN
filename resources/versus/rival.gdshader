shader_type canvas_item;
// Второй игрок — светлый ронин: одежда цвета кости, холодное сияние клинка
// становится багровым. Светлое на тёмном видно на любой арене.

void fragment() {
	vec3 c = COLOR.rgb;
	float light = dot(c, vec3(0.35, 0.45, 0.2));
	vec3 cloth = mix(vec3(0.34, 0.27, 0.31), vec3(1.0, 0.95, 0.86), smoothstep(0.03, 0.42, light));
	float outline = smoothstep(0.018, 0.045, light); // контур остаётся тёмным
	float warm = smoothstep(0.08, 0.2, c.r - c.b); // красный шарф не трогаем
	vec3 color = mix(cloth, c * 1.15, warm);
	float glow = smoothstep(0.3, 0.55, c.b - c.r);
	color = mix(color, vec3(1.0, 0.36, 0.3), glow);
	COLOR.rgb = mix(c, color, outline);
}
