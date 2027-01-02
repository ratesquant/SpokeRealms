// Soft change between the detailed and the simple versions of a tree or plant (scripts/detail.gd). Both
// are drawn for a few meters: pixel by pixel the next one appears over the old one, and only when it is
// complete the old one disappears. So a crown never has holes, although the outlines differ. Every plant
// changes by itself, also within a MultiMesh.

global uniform float detail_reach;            // 1 = on the slowest computer, more on faster ones
uniform vec2 shown = vec2(0.0);               // m, from where to where this version is used; 0 = no limit
const float SOFT = 0.12;                      // as in scripts/detail.gd

// What changes with the distance: share of the pixels that have appeared (x), and that have
// disappeared again (y), seen from near to far. Only vertex() itself may set it.
varying flat vec2 version;

vec2 version_at(vec3 foot, vec3 camera) {
	vec2 share = clamp((distance(foot, camera) / max(shown * detail_reach, vec2(0.001)) - 1.0 + vec2(SOFT, 0.0)) / SOFT, 0.0, 1.0);
	return vec2(shown.x > 0.0 ? share.x : 1.0, shown.y > 0.0 ? share.y : 0.0);
}

// Then the mesh should be folded up, which costs least.
bool is_unseen(vec2 now) {
	return now.x <= 0.0 || now.y >= 1.0;
}

bool is_other_version(vec2 pixel) {
	if (version.x >= 1.0 && version.y <= 0.0) {
		return false;
	}
	float own = 0.002 + 0.996 * fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
	return own > version.x || own <= version.y;
}
