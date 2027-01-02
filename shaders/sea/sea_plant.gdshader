shader_type spatial;
render_mode cull_disabled;
// As sea_object, for things with a detailed and a simple version.
#define HAS_VERSIONS
#include "res://shaders/sea/sea_object.gdshaderinc"
