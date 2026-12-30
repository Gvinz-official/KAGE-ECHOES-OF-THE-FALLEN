shader_type canvas_item;
// Всё, что ниже пола, не видно: Жила уходит под землю.

uniform float floor_y = 100000.0;
varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	if (world_y > floor_y) {
		discard;
	}
}
