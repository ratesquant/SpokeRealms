shader_type spatial;
render_mode cull_disabled;
// Sailing boats. All movement is calculated here: the way around the course, leaning away from the
// wind, and sails that swing to the side the wind blows to.
// COLOR: first color, alpha = pattern of the sails. INSTANCE_CUSTOM: second color, alpha = place on the course.
// UV2.x: 0 = hull, 1 = mainsail, 2 = foresail, 3 = boom. UV2.y: m behind the front edge of the sail.
// UV of a sail: 0 to 1 from the front edge backward, and up.

#include "res://shaders/sea/sea.gdshaderinc"
#include "res://shaders/sea/boat_way.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 wind = vec2(0.707, 0.707);  // where it blows to, x and z
instance uniform float size = 1.0;

const float PATTERNS = 5.0;
const float DECK = 1.25;         // m, below it the side of the hull is painted

varying vec3 at;
varying vec3 shape;              // before all movement
varying flat vec3 first;
varying flat vec3 second;
varying flat vec2 kind;          // pattern, own number
varying float part;

vec3 linear(vec3 color) {
	return pow(color, vec3(2.2));
}

void vertex() {
	first = COLOR.rgb;
	second = INSTANCE_CUSTOM.rgb;
	float own = INSTANCE_CUSTOM.a;
	kind = vec2(COLOR.a * PATTERNS, own);
	part = UV2.x;
	shape = VERTEX;
	vec4 here = way((own + laps * TIME / HOUR) * lap_length());
	vec3 ahead = vec3(here.z, 0.0, here.w);
	vec3 right = vec3(-ahead.z, 0.0, ahead.x);
	vec3 blows = transpose(mat3(MODEL_MATRIX)) * vec3(wind.x, 0.0, wind.y);
	float across = dot(blows, right);
	float side = across / sqrt(across * across + 0.04);

	vec3 point = VERTEX;
	vec3 normal = NORMAL;
	if (UV2.x > 0.5) {
		float swing = side * mix(0.22, 1.2, smoothstep(-0.7, 1.0, dot(blows, ahead)));
		float behind = UV2.y;
		float belly = UV2.x < 2.5 ? 0.42 * behind * (1.0 - UV.x) * side : 0.0;  // the wind fills it
		float slope = UV2.x < 2.5 ? 0.42 * (1.0 - 2.0 * UV.x) * side : 0.0;
		float out_to = UV2.x < 2.5 ? belly : VERTEX.x;
		vec2 turn = vec2(cos(swing), sin(swing));
		point.z += -behind + behind * turn.x - out_to * turn.y;
		point.x = behind * turn.y + out_to * turn.x;
		if (UV2.x < 2.5) {
			normal = normalize(vec3(turn.x + slope * turn.y, 0.05, -turn.y + slope * -turn.x));
		}
	}
	float time = TAU * TIME / HOUR;
	float lean = 0.26 * across * (1.0 - 0.35 * dot(blows, ahead)) + 0.03 * sin(time * 760.0 + own * 40.0);
	float nod = 0.022 * sin(time * 1010.0 + own * 70.0);
	vec2 tilt = vec2(cos(lean), sin(lean));
	point.xy = vec2(point.x * tilt.x + point.y * tilt.y, point.y * tilt.x - point.x * tilt.y);
	normal.xy = vec2(normal.x * tilt.x + normal.y * tilt.y, normal.y * tilt.x - normal.x * tilt.y);
	point.y += nod * point.z + 0.07 * sin(time * 890.0 + own * 55.0);
	mat3 turned = mat3(right, vec3(0.0, 1.0, 0.0), -ahead);
	VERTEX = vec3(here.x, 0.0, here.y) + turned * point * size;
	NORMAL = turned * normal;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 sail(float across, float up) {
	int pattern = int(kind.x + 0.5);
	float is_second;
	if (part > 1.5) {                // the small one: plain, with a broad band
		is_second = pattern % 2 == 0 ? 1.0 - step(0.16, up) * step(up, 0.36) : step(0.5, up);
	} else if (pattern == 0) {       // broad stripes
		is_second = step(0.5, fract(up * 3.0));
	} else if (pattern == 1) {       // slanting stripes
		is_second = step(0.5, fract(up * 2.6 + across * 0.9));
	} else if (pattern == 2) {       // rays from the lower front corner
		is_second = step(0.5, fract(atan(up * 2.1, across * (1.0 - up) + 0.001) * 2.9));
	} else if (pattern == 3) {       // zigzag
		float zigzag = 0.07 * abs(fract(across * 2.0) - 0.5) * 2.0;
		is_second = step(0.18 + zigzag, up) * step(up, 0.32 + zigzag) + step(0.46 + zigzag, up) * step(up, 0.60 + zigzag);
	} else {                         // one color below, one above
		is_second = step(0.42 + 0.22 * across, up);
	}
	vec3 cloth = linear(mix(first, second, clamp(is_second, 0.0, 1.0)));
	// Seams between the lengths of cloth.
	float seam = abs(fract(up * 9.0) - 0.5) * 2.0;
	return cloth * mix(0.86, 1.0, smoothstep(0.0, 0.12, 1.0 - seam));
}

void fragment() {
	vec3 color;
	ROUGHNESS = 0.45;
	SPECULAR = 0.4;
	if (part > 0.5 && part < 2.5) {
		color = sail(UV.x, UV.y);
		EMISSION = 0.16 * color * sea_tint(at.y, length(VERTEX));  // the sun shines through
		ROUGHNESS = 1.0;
	} else if (part > 2.5) {
		color = vec3(0.05);
	} else {
		color = texture(color_map, UV).rgb;
		if (shape.y < -0.02) {
			color = linear(first) * 0.75;  // paint below the water
		} else if (shape.y < 0.16) {
			color = vec3(0.85);
		} else if (shape.y < DECK && fract(kind.y * 7.0) < 0.5) {
			color = mix(color, linear(second) * color * 1.1, step(0.5, min(color.r, min(color.g, color.b))) * step(shape.y, 1.05));
		}
	}
	ALBEDO = color * sea_tint(at.y, length(VERTEX)) * (1.0 + 2.0 * caustic_light(at, 0.5));
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
