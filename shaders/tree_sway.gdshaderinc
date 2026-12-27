// Gentle wind. Each frequency repeats a whole number of times per hour, because TIME
// restarts every hour.
vec3 sway(vec3 vertex, float amount, vec3 tree_at) {
	float phase = tree_at.x * 0.13 + tree_at.z * 0.17;
	float slow = sin(TIME * TAU * 0.21 + phase) + 0.5 * sin(TIME * TAU * 0.37 + 2.0 * phase);
	float quick = sin(TIME * TAU * 0.9 + phase + dot(vertex, vec3(1.7, 1.1, 1.3)));
	return vertex + amount * (vec3(0.07, 0.0, 0.05) * slow + vec3(0.02, 0.025, 0.02) * quick);
}
