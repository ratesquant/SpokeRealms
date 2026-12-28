shader_type spatial;
// Buildings with lit windows in the evening. The windows are places on the front of the model.

const int MOST = 8;

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform vec4 windows[MOST];        // left, bottom, right, top in m
uniform int window_count = 0;
uniform bool dark_panes = false;   // the glass is darker than the frame, else lighter
uniform float window_light = 0.0;

varying vec3 at;
varying float front;
varying flat float own;

void vertex() {
	at = VERTEX;
	front = -NORMAL.z;
	own = dot(floor(MODEL_MATRIX[3].xz), vec2(12.9898, 78.233));
}

void fragment() {
	vec3 color = texture(color_map, UV).rgb;
	ALBEDO = color * tint;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	if (window_light > 0.0 && front > 0.5) {
		float bright = dot(color, vec3(0.3333));
		float glass = dark_panes ? 1.0 - smoothstep(0.02, 0.12, bright) : smoothstep(0.08, 0.25, bright);
		for (int i = 0; i < window_count; i++) {
			vec4 w = windows[i];
			if (at.x > w.x && at.x < w.z && at.y > w.y && at.y < w.w) {
				// Somebody is at home, but not in every room.
				float lit = step(0.28, fract(sin(own + float(i) * 37.719) * 43758.5453));
				EMISSION = window_light * lit * glass * vec3(1.0, 0.60, 0.22);
			}
		}
	}
}
