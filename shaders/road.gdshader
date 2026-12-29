shader_type spatial;
// UV.x = metres right of the centre line, UV.y = metres along the rail.

#include "res://shaders/road.gdshaderinc"

varying vec2 world_at;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 color;
	vec3 normal;
	float rough;
	vec2 edge;
	vec2 pixel = max(fwidth(UV), vec2(1e-4));
	road_surface(UV, abs(UV.x), pixel.xyx, vec2(1.0), color, normal, rough, edge);
	ALBEDO = mix(color, grass_color(world_at), edge.y);
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = 1.0 - edge.y;
	ROUGHNESS = mix(rough, 1.0, max(edge.x, edge.y));
	SPECULAR = 0.35 * (1.0 - edge.y);
}
