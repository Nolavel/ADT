// =============================================================================
// person_hair.gdshader — loose hair and whatever else is a picture with holes in it.
// =============================================================================
shader_type spatial;
render_mode cull_disabled;

#include "person_cloth.gdshaderinc"

/** Farther from the camera than that all of them is drawn, metres. */
instance uniform float all_from = 1.7;

void fragment() {
	if (is_before_the_lens(VERTEX, FRAGCOORD.xy, all_from)) {
		discard;
	}
	vec4 strand = texture(painted, UV);
	ALBEDO = strand.rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	ALPHA = strand.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
