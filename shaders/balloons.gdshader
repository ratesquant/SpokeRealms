shader_type spatial;
render_mode specular_disabled;
// Hot air balloons: the pattern of the cloth, slow drifting, and light from the burner in the evening.
// COLOR: first color, alpha = pattern. INSTANCE_CUSTOM: second color, alpha = own random number.
// UV: around and up the cloth. UV2.x: 1 = cloth, 0 = basket.

uniform float glow : hint_range(0.0, 1.0) = 0.0;

const float HOUR = 3600.0;   // TIME restarts every hour, so everything repeats within it
const float PATTERNS = 5.0;
const float PANELS = 24.0;

varying flat vec3 first;
varying flat vec3 second;
varying flat vec2 kind;      // pattern, own random number

void vertex() {
	first = COLOR.rgb;
	second = INSTANCE_CUSTOM.rgb;
	kind = vec2(COLOR.a * PATTERNS, INSTANCE_CUSTOM.a);
	float own = INSTANCE_CUSTOM.a;
	float slow = TAU * (floor(mix(4.0, 9.0, own)) * TIME / HOUR + own * 7.0);
	float turn = 0.6 * sin(slow * 2.0 + own * 9.0);
	mat2 round_it = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	VERTEX.xz = round_it * VERTEX.xz;
	NORMAL.xz = round_it * NORMAL.xz;
	// To the world and back, so all of them drift in metres.
	vec3 drift = vec3(20.0 * sin(slow), 5.0 * sin(3.0 * slow + own * 20.0), 12.0 * cos(slow));
	VERTEX += (inverse(MODEL_MATRIX) * vec4(drift, 0.0)).xyz;
}

vec3 linear(vec3 color) {
	return pow(color, vec3(2.2));
}

void fragment() {
	if (UV2.x < 0.5) {
		ALBEDO = UV.x < 0.25 ? vec3(0.20, 0.11, 0.05) : vec3(0.08);
	} else {
		float panel = floor(UV.x * PANELS);
		float up = UV.y;
		int pattern = int(kind.x + 0.5);
		float is_second;
		if (pattern == 0) {         // wide stripes from the mouth to the top
			is_second = step(1.5, mod(panel, 3.0));
		} else if (pattern == 1) {  // spiral
			is_second = step(0.5, fract(UV.x * 4.0 + up * 1.3));
		} else if (pattern == 2) {  // belts
			is_second = step(0.30, up) * step(up, 0.42) + step(0.52, up) * step(up, 0.60) + step(0.86, up);
		} else if (pattern == 3) {  // zigzag
			float zigzag = 0.10 * abs(fract(UV.x * 8.0) - 0.5) * 2.0;
			is_second = step(0.38 + zigzag, up) * step(up, 0.50 + zigzag) + step(0.62 + zigzag, up) * step(up, 0.72 + zigzag);
		} else {                    // checks
			is_second = mod(floor(UV.x * 12.0) + floor(up * 7.0), 2.0);
		}
		vec3 cloth = linear(mix(first, second, clamp(is_second, 0.0, 1.0)));
		// The panels bulge between their seams.
		float across = fract(UV.x * PANELS);
		cloth *= mix(0.82, 1.0, smoothstep(0.0, 0.25, across * (1.0 - across) * 4.0));
		ALBEDO = cloth;
		// Sunlight shines through the cloth a little. In the evening the burner lights it from inside,
		// a few seconds at a time.
		float burst = smoothstep(0.35, 0.75, sin(TAU * TIME * floor(mix(280.0, 420.0, kind.y)) / HOUR + kind.y * 40.0));
		vec3 warm = cloth * vec3(1.0, 0.72, 0.42);
		EMISSION = 0.10 * cloth * (1.0 - glow) + glow * warm * mix(1.0, 0.35, up) * mix(0.35, 1.9, burst);
	}
	ROUGHNESS = 1.0;
}
