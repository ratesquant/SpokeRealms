shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// The rider of an earlier lap: gray and see-through, with a brighter outline.

uniform float strength = 1.0;
uniform vec3 body : source_color = vec3(0.74, 0.77, 0.80);
uniform vec3 outline : source_color = vec3(0.94, 0.97, 1.0);

void fragment() {
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	edge = edge * edge;
	ALBEDO = mix(body, outline, edge);
	ALPHA = mix(0.34, 0.85, edge) * strength;
}
