// =============================================================================
// person.gdshader — somebody near enough to have a body (PersonRig).
// =============================================================================
shader_type spatial;

#include "person_cloth.gdshaderinc"

/** Farther from the camera than that all of them is drawn, metres. */
instance uniform float all_from = 1.7;

instance uniform vec3 upper : source_color = vec3(0.4);
instance uniform vec3 lower : source_color = vec3(0.25);
instance uniform vec3 accent : source_color = vec3(0.75);

void fragment() {
	if (is_before_the_lens(VERTEX, FRAGCOORD.xy, all_from)) {
		discard;
	}
	vec3 garment = texture(worn, UV).rgb;
	ALBEDO = dress(texture(painted, UV).rgb, garment, upper, lower, accent);
	ROUGHNESS = mix(0.72, 0.86, clamp(garment.r + garment.g + garment.b, 0.0, 1.0));
	SPECULAR = 0.35;
}
