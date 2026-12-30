shader_type canvas_item;
// Акира, первый герой глав на двоих: зелёная одежда и рыжий шарф, чтобы
// его не путали с Рэем из основной истории.

void fragment() {
	vec3 c = COLOR.rgb;
	float light = dot(c, vec3(0.35, 0.45, 0.2));
	vec3 cloth = mix(vec3(0.07, 0.16, 0.16), vec3(0.5, 0.82, 0.62), smoothstep(0.03, 0.55, light));
	float outline = smoothstep(0.018, 0.045, light); // контур остаётся тёмным
	float warm = smoothstep(0.08, 0.2, c.r - c.b);
	vec3 scarf = vec3(1.0, 0.66, 0.24) * (0.35 + light * 1.7);
	vec3 color = mix(cloth, scarf, warm);
	float glow = smoothstep(0.3, 0.55, c.b - c.r);
	color = mix(color, vec3(0.7, 1.0, 0.8), glow);
	COLOR.rgb = mix(c, color, outline);
}
