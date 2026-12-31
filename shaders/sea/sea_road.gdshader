shader_type spatial;
// The road of an undersea track: the usual asphalt, with sand at its edge.
// UV.x = metres right of the centre line, UV.y = metres along the rail.

#include "res://shaders/road.gdshaderinc"
#include "res://shaders/sea/sand.gdshaderinc"

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 color;
	vec3 normal;
	float rough;
	vec2 edge;
	vec2 pixel = max(fwidth(UV), vec2(1e-4));
	road_surface(UV, abs(UV.x), pixel.xyx, vec2(1.0), color, normal, rough, edge);
	color = mix(color, sand_color(at), max(edge.x * 0.6, edge.y));
	ALBEDO = color * sea_tint(at.y, length(VERTEX)) * (1.0 + 1.5 * caustic_light(at, 1.0));
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = 1.0 - edge.y;
	ROUGHNESS = mix(rough, 1.0, max(edge.x, edge.y));
	SPECULAR = 0.35 * (1.0 - edge.y);
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 0.7);
}
