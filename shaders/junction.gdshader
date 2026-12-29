shader_type spatial;
// The part of a junction that has the asphalt of one road. UV as for the road.
// CUSTOM0: metres from the middle, as seen from the rounded edge; visible dashes and wheel tracks.

#include "res://shaders/road.gdshaderinc"

varying vec2 world_at;
varying vec3 look;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	look = CUSTOM0.xyz;
}

void fragment() {
	vec3 color;
	vec3 normal;
	float rough;
	vec2 edge;
	vec3 pixel = max(vec3(fwidth(UV), fwidth(look.x)), vec3(1e-4));
	road_surface(UV, look.x, pixel, look.yz, color, normal, rough, edge);
	ALBEDO = mix(color, grass_color(world_at), edge.y);
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = 1.0 - edge.y;
	ROUGHNESS = mix(rough, 1.0, max(edge.x, edge.y));
	SPECULAR = 0.35 * (1.0 - edge.y);
}
