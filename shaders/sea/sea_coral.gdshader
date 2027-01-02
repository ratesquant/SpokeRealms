shader_type spatial;
render_mode cull_disabled;
// As sea_plant, for dense reefs. A shader that leaves out pixels cannot skip what is hidden behind other
// corals, which took 2 ms more. So the next version comes from a little behind the old one to the front,
// along the line of sight, where no movement is seen: patch by patch it takes over. It also grows, because
// the simple version of a branching coral is lower.
#define HAS_VERSIONS
#define IS_DENSE
const float BEHIND = 0.6;        // m
uniform float grows = 0.6;       // share of its size
#include "res://shaders/sea/sea_object.gdshaderinc"
