shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/grass.gdshaderinc"

varying vec2 world_at;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ALBEDO = grass_color(world_at);
	ROUGHNESS = 1.0;
}
