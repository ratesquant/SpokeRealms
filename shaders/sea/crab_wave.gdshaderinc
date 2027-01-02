// How a crab waves a sign above its head: claws and sign turn together around a point in its shell.

const vec2 WAVE_AROUND = vec2(0.0, 0.125);  // m, of the model

vec2 waved(vec2 at, float amount) {
	float angle = 0.20 * amount * sin(TAU * 2900.0 * TIME / 3600.0);
	return WAVE_AROUND + mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * (at - WAVE_AROUND);
}

// It hops with joy, twice in each wave.
float hop() {
	return 0.022 * abs(sin(TAU * 2900.0 * TIME / 3600.0));
}
