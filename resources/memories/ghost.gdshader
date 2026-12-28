shader_type canvas_item;
// Силуэт из прошлого: рисунок бойца в холодном синем свете Эхо.

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float light = dot(pixel.rgb, vec3(0.35, 0.45, 0.2));
	COLOR.rgb = mix(vec3(0.13, 0.22, 0.46), vec3(0.78, 0.94, 1.0), smoothstep(0.08, 0.7, light));
	COLOR.a = pixel.a * 0.92;
}
