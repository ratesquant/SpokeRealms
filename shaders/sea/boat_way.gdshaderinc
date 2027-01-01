// The course of sailing boats: two legs along x and a half circle at each end. The same as
// Boats.way in boats.gd.

instance uniform vec2 course = vec2(40.0, 20.0);  // m, half a leg and the radius of the half circles
instance uniform float laps = 30.0;    // per hour, a whole number

// xy: place (x and z), zw: direction. gone: m since the start of the first leg.
vec4 way(float gone) {
	float leg = 2.0 * course.x;
	float half_lap = leg + PI * course.y;
	gone = mod(gone, 2.0 * half_lap);
	float back = step(half_lap, gone);
	gone -= back * half_lap;
	float turned = max(gone - leg, 0.0) / course.y;
	vec2 place = vec2(min(gone, leg) - course.x + course.y * sin(turned), -course.y * cos(turned));
	vec2 ahead = vec2(cos(turned), sin(turned));
	return vec4(place, ahead) * (1.0 - 2.0 * back);
}

float lap_length() {
	return 4.0 * course.x + TAU * course.y;
}
