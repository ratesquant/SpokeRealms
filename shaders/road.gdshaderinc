// Asphalt with painted lines, wheel tracks and a ragged gravel edge, for the road and its junctions.
// Everything repeats a whole number of times per lap, so the start line has no seam.

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://shaders/grass.gdshaderinc"
uniform float lap_length = 1609.344;
uniform float tile_size = 2.5;       // metres covered by one copy of the texture
uniform float brightness = 1.0;
uniform float half_width = 3.0;      // metres of asphalt on each side
uniform float dash_spacing = 6.2865; // metres, must divide lap_length

const float LINE_WIDTH = 0.11;
const float DASH_LENGTH = 2.0;
const float START_LINE = 0.6;
const vec3 PAINT = vec3(0.72, 0.73, 0.72);
const vec3 GRAVEL = vec3(0.24, 0.21, 0.17);

float hash(ivec2 cell) {
	uint n = uint(cell.x + 4096) * 1597334677u ^ uint(cell.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) & 0xffffu) / 65535.0;
}

// Smooth noise from 0 to 1 with blobs of about `size` metres.
float noise(vec2 metres, float size) {
	int cells = int(round(lap_length / size));
	vec2 p = vec2(metres.x / size, metres.y / lap_length * float(cells));
	ivec2 i = ivec2(floor(p));
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	int y0 = ((i.y % cells) + cells) % cells;
	int y1 = (y0 + 1) % cells;
	return mix(mix(hash(ivec2(i.x, y0)), hash(ivec2(i.x + 1, y0)), f.x),
			mix(hash(ivec2(i.x, y1)), hash(ivec2(i.x + 1, y1)), f.x), f.y);
}

// How much of the pixel a stripe covers; stays smooth in the distance.
float stripe(float from_middle, float width, float pixel) {
	float inside = clamp((0.5 * width - abs(from_middle)) / pixel + 0.5, 0.0, 1.0);
	return inside * min(1.0, width / pixel);
}

// at: metres right of the centre line and along the rail. across: metres from the middle, as seen
// from the edge. pixel: size of a pixel in `at` (xy) and `across` (z). markings: 1 = visible, dashes (x) and
// wheel tracks (y).
// Gives the color without grass, the normal from the texture, roughness, and gravel and grass.
void road_surface(vec2 at, float across, vec3 pixel, vec2 markings, out vec3 color, out vec3 normal,
		out float rough, out vec2 edge) {
	// Two differently turned copies, mixed in patches, hide the repetition.
	vec2 uv = vec2(at.x / tile_size, at.y / lap_length * round(lap_length / tile_size));
	vec2 turned = uv.yx + vec2(0.37, 0.61);
	float patches = smoothstep(0.35, 0.65, noise(at, 3.7));
	color = mix(texture(color_map, uv).rgb, texture(color_map, turned).rgb, patches);
	normal = mix(texture(normal_map, uv).rgb, texture(normal_map, turned).grb, patches);
	rough = mix(texture(roughness_map, uv).r, texture(roughness_map, turned).r, patches);

	float stones = clamp(dot(color, vec3(0.333)) * brightness * 6.0, 0.0, 2.0);

	// Slow changes in brightness, and darker, smoother wheel tracks in both lanes.
	color *= brightness * mix(0.86, 1.14, 0.6 * noise(at, 11.0) + 0.4 * noise(at, 2.3));
	float lane = (abs(at.x) - 1.5) / 0.75;
	float track = exp(-12.0 * (abs(lane) - 1.0) * (abs(lane) - 1.0));
	color *= 1.0 - 0.13 * track * markings.y;
	rough -= 0.06 * track * markings.y;

	// Painted lines, worn away in places. Stones stick out, so they lose paint first.
	float dash_at = mod(at.y + 0.5 * dash_spacing, dash_spacing) - 0.5 * dash_spacing;
	float paint = stripe(at.x, LINE_WIDTH, pixel.x) * stripe(dash_at, DASH_LENGTH, pixel.y) * markings.x;
	paint = max(paint, stripe(across - half_width + 0.25, LINE_WIDTH, pixel.z));
	float from_start = at.y - lap_length * round(at.y / lap_length);
	paint = max(paint, stripe(from_start, START_LINE, pixel.y) * step(across, half_width - 0.2) * markings.y);
	// The noise takes most of the time, so it is left out where it changes nothing.
	if (paint > 0.0) {
		float grain = dot(color, vec3(0.333));
		paint *= mix(0.62, 0.95, noise(at, 0.35)) - 0.25 * smoothstep(0.62, 0.9, noise(at, 1.3));
		color = mix(color, PAINT * mix(0.85, 1.1, clamp(grain * 2.5, 0.0, 1.0)), clamp(paint, 0.0, 1.0));
	}

	// Gravel, then grass, with an uneven border.
	edge = vec2(0.0);
	if (across > half_width - 0.25) {
		float ragged = 0.22 * (noise(at, 0.45) - 0.5) + 0.12 * (noise(at, 0.13) - 0.5);
		float gravel = smoothstep(-0.05, 0.1, across - half_width + ragged);
		float grass = smoothstep(0.2, 0.42, across - half_width + 1.6 * ragged);
		color = mix(color, GRAVEL * (0.25 + 0.85 * stones) * mix(0.8, 1.2, noise(at, 0.3)), gravel);
		edge = vec2(gravel, grass);
	}
}
