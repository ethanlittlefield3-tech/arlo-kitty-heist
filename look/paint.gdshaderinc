// Color, shine and metal, plain or from pictures, and a glow: what Godot's StandardMaterial3D does,
// but standing in the light volume (look/light.gdshaderinc). LookPaint (look/look_paint.gd) makes
// materials of it. NEAR: what the pilot holds before the eye, drawn a little nearer than it is, so
// that it never goes into a wall.

#include "res://look/light.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform sampler2D t_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D t_orm : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;    // r: corners, g: rough, b: metal
uniform sampler2D t_glow : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float rough = 0.6;
uniform float metal = 0.0;
uniform float shine = 0.5;
uniform float corners = 0.0;        // how much the sun leaves out the corners
uniform float by_vertex = 0.0;      // 1: the mesh brings its color
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_energy = 0.0;

#ifdef NEAR
uniform float nearer = 0.42;
void vertex() {
	Z_CLIP_SCALE = nearer;
}
#endif

void fragment() {
	vec3 orm = texture(t_orm, UV).rgb;
	ALBEDO = color.rgb * texture(t_color, UV).rgb * mix(vec3(1.0), COLOR.rgb, by_vertex);
	ROUGHNESS = rough * orm.g;
	METALLIC = metal * orm.b;
	SPECULAR = shine;
	AO = orm.r;
	AO_LIGHT_AFFECT = corners;
	EMISSION = glow * glow_energy * texture(t_glow, UV).rgb;
	LOOK_LIGHT;
}
