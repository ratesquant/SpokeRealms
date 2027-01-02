shader_type spatial;
// Fish, turtles, rays and sharks. Each one swims along an ellipse around the origin of the node, and
// all movement is calculated here. INSTANCE_CUSTOM: place on the path (0 to 1), and the place in the
// school: outward, up (-1 to 1) and size.

#include "res://shaders/sea/sea.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float brightness = 1.0;
uniform float body = 1.0;        // m, length of the animal
uniform float beats = 2.0;       // per second
uniform float wiggle = 0.0;      // m, of the tail to the side
uniform float flap = 0.0;        // m, of the tips of the wings up and down
uniform float half_span = 1.0;   // m, from the middle to the tips of the wings
uniform float pulse = 0.0;       // a jellyfish opens and closes, share of its width
uniform float arms = 0.0;        // m, an octopus opens and closes its arms (UV2, see octopus.gdshader)
uniform float glow = 0.0;        // light of its own
uniform float roll = 0.0;        // lean into the bend

instance uniform vec2 radius = vec2(10.0, 6.0);  // m
instance uniform float laps = 60.0;    // around the path per hour, a whole number
instance uniform vec2 spread = vec2(0.0);  // m, of the school: outward and up
instance uniform float wave = 0.0;     // m, up and down along the path

varying vec3 at;
varying vec3 up;

void vertex() {
	float own = INSTANCE_CUSTOM.x;
	float share = own + laps * TIME / HOUR;
	float a = TAU * share;
	float outward = (INSTANCE_CUSTOM.y * 2.0 - 1.0) * spread.x;
	float higher = (INSTANCE_CUSTOM.z * 2.0 - 1.0) * spread.y;
	// Every fish wanders a little inside the school.
	float wander = TAU * (floor(150.0 + 200.0 * INSTANCE_CUSTOM.y) * TIME / HOUR + INSTANCE_CUSTOM.z * 7.0);
	outward += 0.12 * spread.x * sin(wander);
	higher += 0.12 * spread.y * cos(wander);
	vec2 size = radius + outward;
	vec3 place = vec3(cos(a) * size.x, higher + wave * sin(2.0 * a), sin(a) * size.y);
	vec3 ahead = vec3(-sin(a) * size.x, wave * 2.0 * cos(2.0 * a), cos(a) * size.y) * sign(laps);
	ahead = normalize(ahead);
	vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	vec3 inward = -normalize(vec3(cos(a), 0.0, sin(a)));
	vec3 top = normalize(cross(side, ahead) + inward * roll);
	side = normalize(cross(ahead, top));

	float time = TAU * (floor(beats * HOUR * mix(0.9, 1.1, INSTANCE_CUSTOM.y)) * TIME / HOUR + own * 31.0 + INSTANCE_CUSTOM.z * 5.0);
	float along = VERTEX.z / body + 0.5;  // 0 at the nose, 1 at the tail
	vec3 shape = VERTEX;
	shape.x += wiggle * (0.15 + along * along) * sin(5.0 * along - time);
	float out_of_middle = clamp(abs(VERTEX.x) / half_span, 0.0, 1.0);
	shape.y += flap * pow(out_of_middle, 1.4) * sin(time - 1.2 * along);
	shape.xz *= 1.0 + pulse * sin(time);
	shape.y *= 1.0 - 0.6 * pulse * sin(time);
	if (arms > 0.0) {
		float open = UV2.x * sqrt(UV2.x) * arms;
		// Slowly open, quickly closed, which pushes it ahead.
		float stroke = sin(time - 1.3 * UV2.x + 0.5 * sin(time));
		shape.xy += normalize(shape.xy + vec2(0.0001)) * open * (0.35 + 0.65 * stroke);
		shape.xy += 0.22 * open * vec2(sin(0.5 * time - 4.0 * UV2.x + TAU * 2.0 * UV2.y), cos(0.5 * time - 3.0 * UV2.x + TAU * 3.0 * UV2.y));
		shape.xy *= 1.0 + 0.09 * (1.0 - smoothstep(0.0, 0.2, UV2.x)) * smoothstep(0.0, -0.5, VERTEX.z) * sin(time + 1.6);
	}
	shape *= INSTANCE_CUSTOM.w * 2.0;
	mat3 turn = mat3(side, top, -ahead);
	VERTEX = place + turn * shape;
	NORMAL = turn * NORMAL;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	ALBEDO = texture(color_map, UV).rgb * brightness * sea_tint(at.y, length(VERTEX)) * (1.0 + 1.3 * caustic_light(at, up.y));
	if (glow > 0.0) {
		float edge = 1.0 - abs(dot(NORMAL, VIEW));
		EMISSION = glow * vec3(0.30, 0.62, 1.0) * texture(color_map, UV).g * (0.35 + edge * edge);
	}
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
